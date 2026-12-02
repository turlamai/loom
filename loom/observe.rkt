#lang racket/base
(require web-server/http)
(provide observe-requests)
;; The sink receives an immutable hash containing bounded, low-cardinality
;; fields only. It is responsible for persistence, buffering and concurrency.
;; Timing covers handler execution, not response streaming or socket writes.
(define (observe-requests sink)
  (unless (and (procedure? sink) (procedure-arity-includes? sink 1))
    (raise-argument-error 'observe-requests "procedure accepting one argument" sink))
  (lambda (next)
    (lambda (req)
      (define started (current-inexact-monotonic-milliseconds))
      (define method
        (case (request-method req)
          [(#"GET") "GET"] [(#"POST") "POST"] [(#"PUT") "PUT"]
          [(#"PATCH") "PATCH"] [(#"DELETE") "DELETE"] [(#"HEAD") "HEAD"]
          [(#"OPTIONS") "OPTIONS"] [else "OTHER"]))
      (define (emit outcome status)
        (define event
          (hasheq 'event "http.request"
                  'method method
                  'outcome outcome
                  'status status
                  'duration_ms (max 0.0 (- (current-inexact-monotonic-milliseconds) started))))
        ;; A failing observer must not replace a successful response or
        ;; mask the application's original exception.
        (with-handlers ([exn:fail? (lambda (_) (void))])
          (sink event)
          (void)))
      (define result
        (with-handlers ([exn:fail? (lambda (e) (emit "exception" 'null) (raise e))])
          (next req)))
      (emit "response" (response-code result))
      result)))
(module+ test
  (require rackunit net/url racket/promise "main.rkt")
  (define req (request #"GET" (string->url "http://localhost/private?token=secret")
                       (list (header #"Authorization" #"Bearer secret"))
                       (delay '()) #"secret-body" "localhost" 80 "127.0.0.1"))
  (define events '())
  (define wrap (observe-requests (lambda (event) (set! events (cons event events)))))
  (define original (response/xexpr '(p "ok")))
  (define app (make-app (list (route #"GET" "/private" (lambda (_) original)))
                        #:middleware (list wrap)))
  (check-eq? (app req) original)
  (check-equal? (length events) 1)
  (define event (car events))
  (check-equal? (hash-count event) 5)
  (check-equal? (hash-ref event 'status) 200)
  (check-equal? (hash-ref event 'method) "GET")
  (check-equal? (hash-ref event 'outcome) "response")
  (check-true (>= (hash-ref event 'duration_ms) 0))
  (check-true (immutable? event))
  (define boom (exn:fail "secret failure" (current-continuation-marks)))
  (check-exn (lambda (e) (eq? e boom)) (lambda () ((wrap (lambda (_) (raise boom))) req)))
  (check-equal? (length events) 2)
  (check-equal? (hash-ref (car events) 'outcome) "exception")
  (check-equal? (hash-ref (car events) 'status) 'null)
  (define broken (observe-requests (lambda (_) (error 'sink "failed"))))
  (check-eq? ((broken (lambda (_) original)) req) original)
  (check-exn (lambda (e) (eq? e boom)) (lambda () ((broken (lambda (_) (raise boom))) req)))
  (check-exn exn:fail:contract? (lambda () (observe-requests 1))))
