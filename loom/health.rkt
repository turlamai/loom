#lang racket/base
(require "http.rkt")
(provide liveness-handler make-readiness-handler)
(define (liveness-handler _)
  (json-response (hasheq 'status "alive")))
;; Checks are application-owned, synchronous, and must have bounded duration.
;; Return #t only for readiness; do not expose internal failure details.
(define (make-readiness-handler check)
  (unless (and (procedure? check) (procedure-arity-includes? check 0))
    (raise-argument-error 'make-readiness-handler "zero-argument procedure" check))
  (lambda (_)
    (define ready?
      (with-handlers ([exn:fail? (lambda (_) #f)])
        (eq? (check) #t)))
    (json-response (hasheq 'status (if ready? "ready" "not_ready"))
                   #:code (if ready? 200 503))))
(module+ test
  (require rackunit web-server/http)
  (check-equal? (response-code (liveness-handler #f)) 200)
  (check-equal? (response-code ((make-readiness-handler (lambda () #t)) #f)) 200)
  (check-equal? (response-code ((make-readiness-handler (lambda () #f)) #f)) 503)
  (check-equal? (response-code ((make-readiness-handler (lambda () 'unknown)) #f)) 503)
  (check-equal? (response-code ((make-readiness-handler (lambda () (error 'db "secret"))) #f)) 503)
  (check-exn exn:fail:contract? (lambda () (make-readiness-handler 1))))
