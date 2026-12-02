#lang racket/base
(require "main.rkt" "listener.rkt" "lifecycle.rkt" "observe.rkt"
         "metrics.rkt" "event-sink.rkt" "live-drain.rkt" "health.rkt")
(provide start-runtime runtime? runtime-port runtime-snapshot runtime-stop!)
(struct runtime (listener drain metrics sink live stop-lock stopped?) #:mutable)
(define (start-runtime routes #:port [port 8080] #:write-event [writer void]
                       #:log-capacity [capacity 256]
                       #:ready? [ready? (lambda () #t)]
                       #:live-drain [live #f])
  (unless (and (procedure? ready?) (procedure-arity-includes? ready? 0))
    (raise-argument-error 'start-runtime "zero-argument procedure" ready?))
  (unless (or (not live) (live-drain? live))
    (raise-argument-error 'start-runtime "live-drain? or #f" live))
  (define drain (make-request-drain))
  (define metrics (make-http-metrics))
  (define sink (make-event-sink writer #:capacity capacity))
  (define listener #f)
  (define started? #f)
  (dynamic-wind
    void
    (lambda ()
      (define app
        (make-app
         (append (list (route #"GET" "/livez" liveness-handler)
                       (route #"GET" "/readyz"
                              (make-readiness-handler
                               (lambda () (and (request-drain-ready? drain) (ready?))))))
                 routes)
         #:middleware
         (list (request-drain-middleware drain)
               request-id-middleware
               (http-metrics-middleware metrics)
               (observe-requests (lambda (event) (event-sink-submit! sink event))))))
      (set! listener (start-http-listener app #:port port))
      (define result (runtime listener drain metrics sink live (make-semaphore 1) #f))
      (set! started? #t)
      result)
    (lambda ()
      (unless started?
        (when listener (http-listener-stop! listener))
        (event-sink-close! sink)))))
(define (runtime-port rt) (http-listener-port (runtime-listener rt)))
(define (runtime-snapshot rt)
  (hasheq 'http (request-drain-snapshot (runtime-drain rt))
          'metrics (http-metrics-snapshot (runtime-metrics rt))
          'logs (event-sink-snapshot (runtime-sink rt))
          'live (if (runtime-live rt) (live-drain-snapshot (runtime-live rt)) 'null)))
;; One timeout budget for cooperative waits, not a forced termination deadline.
;; Keep resources alive on timeout and allow an external coordinator to retry.
(define (runtime-stop! rt #:timeout [timeout 10])
  (unless (and (real? timeout) (<= 0 timeout) (< timeout +inf.0))
    (raise-argument-error 'runtime-stop! "finite nonnegative real" timeout))
  (call-with-semaphore (runtime-stop-lock rt)
    (lambda ()
      (define deadline (+ (current-inexact-monotonic-milliseconds) (* timeout 1000)))
      (define (remaining)
        (max 0 (/ (- deadline (current-inexact-monotonic-milliseconds)) 1000)))
      (cond [(runtime-stopped? rt) #t]
            [else
             (request-drain-stop! (runtime-drain rt))
             (when (runtime-live rt) (live-drain-stop! (runtime-live rt)))
             (and (request-drain-wait (runtime-drain rt) #:timeout (remaining))
                  (or (not (runtime-live rt))
                      (live-drain-wait (runtime-live rt) #:timeout (remaining)))
                  (event-sink-close! (runtime-sink rt) #:timeout (remaining))
                  (begin
                    (http-listener-stop! (runtime-listener rt))
                    (set-runtime-stopped?! rt #t)
                    #t))]))))
(module+ test
  (require rackunit net/url racket/port)
  (define entered (make-semaphore 0))
  (define release (make-semaphore 0))
  (define live (make-live-drain))
  (define token (live-drain-admit! live))
  (define rt
    (start-runtime
     (list (route #"GET" "/work"
                  (lambda (_)
                    (semaphore-post entered)
                    (unless (sync/timeout 5 release) (error 'test "timeout"))
                    (html-response '(p "work-ok")))))
     #:port 0 #:live-drain live))
  (define (get path)
    (call/input-url (string->url (format "http://127.0.0.1:~a~a" (runtime-port rt) path))
                    get-pure-port port->string))
  (dynamic-wind
    void
    (lambda ()
      (check-regexp-match #rx"ready" (get "/readyz"))
      (define worker (thread (lambda () (get "/work"))))
      (check-not-false (sync/timeout 5 entered))
      (check-false (runtime-stop! rt #:timeout 0))
      (check-false (hash-ref (hash-ref (runtime-snapshot rt) 'http) 'accepting))
      (check-false (live-drain-admit! live))
      (semaphore-post release)
      (check-not-false (sync/timeout 5 worker))
      (check-false (runtime-stop! rt #:timeout 0))
      (live-drain-release! live token)
      (check-true (runtime-stop! rt))
      (check-true (runtime-stop! rt))
      (check-equal? (hash-ref (hash-ref (runtime-snapshot rt) 'logs) 'pending) 0))
    (lambda ()
      (semaphore-post release)
      (live-drain-release! live token)
      (runtime-stop! rt))))
