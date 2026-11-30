#lang racket/base
(require racket/runtime-path racket/system racket/port racket/string setup/getinfo rackunit)
(define-runtime-path root "..")
(define info (get-info/full root))
(define package-version (info 'version))
(check-true (and (string? package-version)
                 (regexp-match? #px"^[0-9]+[.][0-9]+[.][0-9]+$" package-version)))
(define raco (find-executable-path "raco"))
(unless raco (error 'release-version "raco not found"))
(define cli-version
  (string-trim
    (with-output-to-string
      (lambda ()
        (unless (system* raco "loom" "--version")
          (error 'release-version "CLI version command failed"))))))
(check-equal? cli-version package-version)
(define args (current-command-line-arguments))
(unless (zero? (vector-length args))
  (unless (= 1 (vector-length args)) (error 'release-version "expected a single tag"))
  (check-equal? (vector-ref args 0) (string-append "v" package-version)))
