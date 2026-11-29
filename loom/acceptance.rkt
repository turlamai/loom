#lang racket/base
(require racket/file racket/list racket/port racket/system json)
(provide read-acceptance run-acceptance)
;; Version 1 deliberately allows only known, non-mutating checks.
(define allowed '("raco loom test" "raco loom doctor" "raco loom inspect --json"))
(define (read-acceptance path)
  (define datum
    (call-with-input-file path
      (lambda (in)
        (parameterize ([read-accept-reader #f] [read-accept-lang #f]
                       [read-accept-graph #f] [read-accept-compiled #f])
          (define v (read in))
          (unless (eof-object? (read in))
            (error 'acceptance "unexpected trailing data"))
          v))))
  (unless (and (hash? datum) (= (hash-count datum) 2)
               (equal? (hash-ref datum 'version #f) 1)
               (let ([checks (hash-ref datum 'checks #f)])
                 (and (list? checks) (pair? checks)
                      (andmap (lambda (c) (member c allowed)) checks)
                      (= (length checks) (length (remove-duplicates checks))))))
    (error 'acceptance "invalid version 1 acceptance contract"))
  (hash-ref datum 'checks))
(define (run-acceptance path)
  (define checks (read-acceptance path))
  (define raco (find-executable-path "raco"))
  (unless raco (error 'acceptance "raco executable not found"))
  (define results
    (for/list ([check (in-list checks)])
      (define args
        (cond [(equal? check "raco loom test") '("loom" "test")]
              [(equal? check "raco loom doctor") '("loom" "doctor")]
              [else '("loom" "inspect" "--json")]))
      (define started (current-inexact-monotonic-milliseconds))
      (define ok?
        (parameterize ([current-output-port (current-error-port)])
          (apply system* raco args)))
      (hasheq 'check check 'passed (and ok? #t)
              'duration_ms (inexact->exact
                (round (- (current-inexact-monotonic-milliseconds) started))))))
  (hasheq 'schema_version 1 'passed (andmap (lambda (r) (hash-ref r 'passed)) results)
          'checks results))
(module+ test
  (require rackunit)
  (define p (make-temporary-file "loom-contract-~a"))
  (dynamic-wind void
    (lambda ()
      (define (put s) (display-to-file s p #:exists 'truncate))
      (put "#hash((version . 1) (checks . (\"raco loom test\")))")
      (check-equal? (read-acceptance p) '("raco loom test"))
      (for ([bad (in-list (list "#hash((version . 2) (checks . (\"raco loom test\")))"
                               "#hash((version . 1) (checks . ()))"
                               "#hash((version . 1) (checks . (\"raco loom migrate\")))"
                               "#hash((version . 1) (checks . (\"raco loom test\" \"raco loom test\")))"
                               "#hash((version . 1) (checks . (\"raco loom test\"))) extra"))])
        (put bad)
        (check-exn exn:fail? (lambda () (read-acceptance p)))))
    (lambda () (delete-file p))))
