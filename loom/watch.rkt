#lang racket/base
(require racket/file racket/path racket/port racket/system)
(provide source-snapshot watch-app)
(define excluded '(".git" "compiled" "node_modules" ".loom" "dist" "build" "vendor"))
(define (source-snapshot root)
  (define (walk dir out)
    (for/fold ([result out]) ([p (in-list (directory-list dir #:build? #t))])
      (cond
        [(link-exists? p) result]
        [(directory-exists? p)
         (if (member (path->string (file-name-from-path p)) excluded)
             result (walk p result))]
        [(and (file-exists? p) (regexp-match? #rx#"[.]rkt$" (path->bytes p)))
         (hash-set result p (call-with-input-file p port->bytes))]
        [else result])))
  (walk root (hash)))
(define (watch-app app #:interval [interval 0.35])
  (unless (and (real? interval) (<= 0.1 interval 10))
    (error 'watch-app "invalid polling interval"))
  (define racket (find-executable-path "racket"))
  (unless racket (error 'watch-app "racket executable not found"))
  (define root (path-only (path->complete-path app)))
  (define child #f)
  (define (stop!)
    (when child
      (when (eq? (subprocess-status child) 'running)
        (subprocess-kill child #t))
      (subprocess-wait child)
      (set! child #f)))
  (define (start!)
    (define-values (p out in err)
      (subprocess (current-output-port) #f (current-error-port)
                  racket (path->complete-path app)))
    (set! child p)
    (close-output-port in))
  (dynamic-wind
    void
    (lambda ()
      (define initial (source-snapshot root))
      (start!)
      (let loop ([previous initial] [candidate initial])
        (sleep interval)
        (define next
          (with-handlers ([exn:fail:filesystem? (lambda (_) #f)])
            (source-snapshot root)))
        (cond
          [(not next) (loop previous previous)]
          [(equal? next previous) (loop previous previous)]
          [(equal? next candidate)
           (stop!)
           (eprintf "Loom: source changed, restarting application\n")
           (start!)
           (loop next next)]
          [else (loop previous next)])))
    stop!))
(module+ test
  (require rackunit)
  (define root (make-temporary-file "loom-watch-~a" 'directory))
  (dynamic-wind void
    (lambda ()
      (define src (build-path root "app.rkt"))
      (display-to-file "one" src)
      (define first (source-snapshot root))
      (make-directory (build-path root "compiled"))
      (display-to-file "ignored" (build-path root "compiled" "ignored.rkt"))
      (display-to-file "ignored" (build-path root "app.db"))
      (check-equal? (source-snapshot root) first)
      (display-to-file "two" src #:exists 'truncate)
      (check-not-equal? (source-snapshot root) first)
      (delete-file src)
      (check-equal? (hash-count (source-snapshot root)) 0))
    (lambda () (delete-directory/files root))))
