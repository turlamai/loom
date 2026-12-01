#lang racket/base
(require rackunit loom loom/http net/url racket/promise web-server/http)
(module+ main
  (define make-bearer-guard (dynamic-require 'web-auth 'make-bearer-guard))
  (define guard-with (dynamic-require 'web-auth 'guard-with))
  (define calls 0)
  (define guard (make-bearer-guard #:verify (lambda (token) (equal? token "trial-token"))))
  ;; Reject ambiguous credentials before the guard selects a header.
  (define protected
    (guard-with (lambda (_) (set! calls (add1 calls)) (json-response (hasheq 'ok #t))) guard))
  (define app
    (make-app (list (route #"GET" "/machine/status"
                          (lambda (req)
                            (if (= 1 (length (request-header-values req #"Authorization")))
                                (protected req)
                                (json-response (hasheq 'error "unauthorized") #:code 401)))))))
  (define (req headers [path "/machine/status"])
    (request #"GET" (string->url path) headers (delay '()) #f "localhost" 8080 "127.0.0.1"))
  (check-equal? (response-code (app (req '()))) 401)
  (check-equal? (response-code (app (req (list (header #"Authorization" #"Bearer wrong"))))) 401)
  (check-equal? (response-code (app (req (list (header #"Authorization" #"Bearer trial-token")
                                               (header #"authorization" #"Bearer wrong"))))) 401)
  (check-equal? calls 0)
  (check-equal? (response-code (app (req (list (header #"authorization" #"Bearer trial-token"))))) 200)
  (check-equal? calls 1))
