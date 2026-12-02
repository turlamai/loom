#lang racket/base
(provide call-with-resource-scope resource-scope? resource-acquire!)
;; A scope is owned by its creating thread. Acquire resources during setup,
;; stop and drain their users before leaving the scope.
(struct resource-scope (owner cleanups open?) #:mutable)
(define (resource-acquire! scope acquire release)
  (unless (and (resource-scope? scope)
               (eq? (current-thread) (resource-scope-owner scope))
               (resource-scope-open? scope))
    (error 'resource-acquire! "requires an open scope owned by current thread"))
  (unless (and (procedure? acquire) (procedure-arity-includes? acquire 0)
               (procedure? release) (procedure-arity-includes? release 1))
    (error 'resource-acquire! "expected acquisition and release procedures"))
  ;; Register release before allowing asynchronous breaks.
  (parameterize-break #f
    (define value (call-with-continuation-barrier acquire))
    (set-resource-scope-cleanups! scope
      (cons (lambda () (release value)) (resource-scope-cleanups scope)))
    value))
(define (call-with-resource-scope proc)
  (unless (and (procedure? proc) (procedure-arity-includes? proc 1))
    (raise-argument-error 'call-with-resource-scope "one-argument procedure" proc))
  (define scope (resource-scope (current-thread) '() #t))
  (define failures '())
  (define (cleanup)
    (parameterize-break #f
      (set-resource-scope-open?! scope #f)
      (define pending (resource-scope-cleanups scope))
      (set-resource-scope-cleanups! scope '())
      (for ([release (in-list pending)])
        (with-handlers ([exn:fail? (lambda (e) (set! failures (cons e failures)))])
          (call-with-continuation-barrier release)))))
  ;; Preserve the body exception if cleanup also fails. On normal return,
  ;; surface the first cleanup failure after all releases have been attempted.
  (call-with-values
   (lambda ()
     (call-with-continuation-barrier
      (lambda () (dynamic-wind void (lambda () (proc scope)) cleanup))))
   (lambda results
     (unless (null? failures) (raise (car (reverse failures))))
     (apply values results))))
(module+ test
  (require rackunit)
  (define seen '())
  (define (release v) (set! seen (append seen (list v))))
  (define saved #f)
  (check-equal?
   (call-with-resource-scope
    (lambda (s)
      (set! saved s)
      (resource-acquire! s (lambda () 'first) release)
      (resource-acquire! s (lambda () 'second) release)
      'result))
   'result)
  (check-equal? seen '(second first))
  (check-exn exn:fail? (lambda () (resource-acquire! saved void void)))
  (set! seen '())
  (check-exn #rx"acquire failed"
   (lambda ()
     (call-with-resource-scope
      (lambda (s)
        (resource-acquire! s (lambda () 'first) release)
        (resource-acquire! s (lambda () (error 'test "acquire failed")) release)))))
  (check-equal? seen '(first))
  (set! seen '())
  (check-exn #rx"release failed"
   (lambda ()
     (call-with-resource-scope
      (lambda (s)
        (resource-acquire! s (lambda () 'first) release)
        (resource-acquire! s void (lambda (_) (error 'test "release failed")))))))
  (check-equal? seen '(first))
  (check-exn #rx"body failed"
   (lambda ()
     (call-with-resource-scope
      (lambda (s)
        (resource-acquire! s void (lambda (_) (error 'test "release failed")))
        (error 'test "body failed")))))
  (check-equal? (call-with-values
                 (lambda () (call-with-resource-scope (lambda (_) (values 1 2))))
                 list)
                '(1 2)))
