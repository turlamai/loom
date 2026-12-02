#lang racket/base
(require (prefix-in server: web-server/web-server)
         (prefix-in lift: web-server/dispatchers/dispatch-lift)
         racket/async-channel)
(provide start-http-listener http-listener? http-listener-port http-listener-stop!)
(struct http-listener (port custodian lock stopped?) #:mutable)
;; Windows may permit duplicate TCP binds. Serialize Loom-owned starts and
;; reserve actual ports within this process, independently of OS reuse policy.
(define registry-lock (make-semaphore 1))
(define active-ports (make-hasheqv))
;; Use the maintained web-server listener rather than a second HTTP stack.
;; Stop is a hard transport shutdown; drain handlers before calling it.
(define (start-http-listener app #:port [port 8080] #:startup-timeout [timeout 5])
  (call-with-semaphore registry-lock
    (lambda () (start-http-listener/locked app port timeout))))
(define (start-http-listener/locked app port timeout)
  (unless (and (procedure? app) (procedure-arity-includes? app 1))
    (raise-argument-error 'start-http-listener "one-argument procedure" app))
  (unless (and (exact-integer? port) (<= 0 port 65535))
    (raise-argument-error 'start-http-listener "integer between 0 and 65535" port))
  (unless (and (real? timeout) (< 0 timeout +inf.0))
    (raise-argument-error 'start-http-listener "finite positive real" timeout))
  (when (hash-has-key? active-ports port)
    (error 'start-http-listener "port already owned by a Loom listener"))
  (define owner (make-custodian))
  (define confirmation (make-async-channel))
  (define success? #f)
  (dynamic-wind
    void
    (lambda ()
      (parameterize ([current-custodian owner])
        (server:serve #:dispatch (lift:make app)
                      #:listen-ip "127.0.0.1"
                      #:port port #:confirmation-channel confirmation))
      (define result (sync/timeout timeout confirmation))
      (cond [(exn? result) (raise result)]
            [(not (and (exact-integer? result) (<= 1 result 65535)))
             (error 'start-http-listener "listener startup failed or timed out")]
            [else
             (when (hash-has-key? active-ports result)
               (error 'start-http-listener "assigned port already owned by a Loom listener"))
             (define listener (http-listener result owner (make-semaphore 1) #f))
             (hash-set! active-ports result listener)
             (set! success? #t)
             listener]))
    (lambda ()
      (unless success? (custodian-shutdown-all owner)))))
(define (http-listener-stop! listener)
  (call-with-semaphore registry-lock
    (lambda ()
      (unless (http-listener-stopped? listener)
        (custodian-shutdown-all (http-listener-custodian listener))
        (hash-remove! active-ports (http-listener-port listener))
        (set-http-listener-stopped?! listener #t)))))
(module+ test
  (require rackunit net/url racket/port "main.rkt")
  (define app (make-app (list (route #"GET" "/" (lambda (_) (html-response '(p "listener-ok")))))))
  (define listener (start-http-listener app #:port 0))
  (dynamic-wind
    void
    (lambda ()
      (define port (http-listener-port listener))
      (check-true (<= 1 port 65535))
      (call/input-url (string->url (format "http://127.0.0.1:~a/" port))
                      get-pure-port
                      (lambda (in) (check-regexp-match #rx"listener-ok" (port->string in))))
      (check-exn exn:fail? (lambda () (start-http-listener app #:port port))))
    (lambda () (http-listener-stop! listener)))
  (http-listener-stop! listener)
  (define replacement (start-http-listener app #:port (http-listener-port listener)))
  (http-listener-stop! replacement))
