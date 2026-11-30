#lang racket/base
(require racket/file racket/path racket/list racket/system json "db.rkt" "migrate.rkt" "watch.rkt" "acceptance.rkt")
(provide run-cli)
(define version "0.0.1")
(define (usage)
  (displayln "raco loom new <directory> [--fullstack] | dev [--watch] | test | doctor | inspect --json | migrate [--json] | verify --json | --version"))
(define app-source "#lang racket/base\n(require loom)\n(define app (make-app (list (route #\"GET\" \"/\" (lambda (req) (html-response '(html (head (title \"Loom\")) (body (h1 \"Hello, Loom!\")))))))))\n(module+ main (serve app))\n")
(define (write-new path content)
  (call-with-output-file path (lambda (out) (display content out)) #:exists 'error))
(define fullstack-files
  (list
    (cons "app.rkt" "#lang racket/base\n(require loom loom/db loom/openapi loom/repository \"models.rkt\" \"migrations.rkt\")\n(provide app)\n(define app\n  (make-api-app\n    (list (api-operation #\"GET\" \"/tasks/:id\" \"getTask\"\n            (lambda (_ data)\n              (define id (string->number (route-param \"id\")))\n              (or (and (exact-positive-integer? id)\n                       (with-db connect (lambda (c) (repository-get c tasks id))))\n                  (api-result 404 (hasheq 'error \"not-found\"))))\n            #:output task #:responses (hasheq 404 problem)))))\n(module+ main (serve app))\n(module+ test\n  (require rackunit loom/migrate)\n  (with-db (lambda () (open-sqlite 'memory))\n    (lambda (c)\n      (check-equal? (migrate! c migrations) '(1))\n      (check-equal? (repository-get c tasks 1) (hasheq 'id 1 'title \"First task\")))))\n")
    (cons "models.rkt" "#lang racket/base\n(require loom/model loom/repository)\n(provide task tasks problem)\n(define-model task [id integer #t] [title string #t])\n(define-model problem [error string #t])\n(define tasks (make-repository task #:table 'tasks #:key 'id))\n")
    (cons "migrations.rkt" "#lang racket/base\n(require loom/db loom/migrate racket/runtime-path)\n(provide connect migrations)\n(define-runtime-path database-path \"app.db\")\n(define (connect) (open-sqlite database-path))\n(define migrations\n  (list (migration 1 \"create tasks\"\n          (lambda (c)\n            (query-exec c \"CREATE TABLE tasks (id INTEGER PRIMARY KEY, title TEXT NOT NULL)\")\n            (query-exec c \"INSERT INTO tasks VALUES (1, 'First task')\")))))\n")
    (cons ".gitignore" "app.db\napp.db-*\ncompiled/\n")
    (cons "README.md" "# Loom application\n\nRun `raco loom migrate`, `raco loom test`, then `raco loom dev --watch`. Visit http://127.0.0.1:8080/tasks/1 or /openapi.json. Local development only; add authentication and deployment policy before public use.\n")))
(define (scaffold target #:fullstack? [fullstack? #f])
  (when (or (file-exists? target) (directory-exists? target) (link-exists? target))
    (error 'loom "target already exists"))
  (make-directory target)
  (if fullstack?
      (for ([entry (in-list fullstack-files)])
        (write-new (build-path target (car entry)) (cdr entry)))
      (write-new (build-path target "app.rkt") app-source))
  (write-new (build-path target "AGENTS.md") "# Application\n\nRun raco loom test before submitting changes. Keep routes and data contracts explicit.\n")
  (write-new (build-path target "loom-acceptance.rktd") "#hash((version . 1) (checks . (\"raco loom test\")))\n")
  (displayln "Created Loom application. Run raco loom dev from its directory."))
(define (project-app)
  (unless (file-exists? "app.rkt") (error 'loom "app.rkt not found in current directory"))
  (path->complete-path "app.rkt"))
;; Trusted project module exports a connection factory and an ordered plan.
(define (run-migrations json?)
  (unless (file-exists? "migrations.rkt")
    (error 'loom "migrations.rkt not found in current directory"))
  (define module-path (path->complete-path "migrations.rkt"))
  (define connect (dynamic-require module-path 'connect))
  (define plan (dynamic-require module-path 'migrations))
  (unless (and (procedure? connect) (procedure-arity-includes? connect 0))
    (error 'loom "migrations.rkt must export a zero-argument connect procedure"))
  (define applied
    (with-db connect (lambda (c) (migrate! c plan))))
  (if json?
      (begin (write-json (hasheq 'schema_version 1 'applied applied)) (newline))
      (if (null? applied)
          (displayln "Database is up to date.")
          (printf "Applied migrations: ~a\n" applied))))
(define (run-cli args)
  (cond
    [(equal? args '("--version")) (displayln version)]
    [(equal? args '("verify" "--json"))
     (project-app)
     (define result (run-acceptance "loom-acceptance.rktd"))
     (write-json result) (newline)
     (unless (hash-ref result 'passed) (exit 1))]
    [(equal? args '("doctor"))
     (write-json (hasheq 'racket (version-string) 'loom version 'project (file-exists? "app.rkt"))) (newline)]
    [(equal? args '("inspect" "--json"))
     (write-json (hasheq 'schema_version 1 'framework "loom" 'version version
                         'project (file-exists? "app.rkt") 'entrypoint "app.rkt"
                         'acceptance (file-exists? "loom-acceptance.rktd")
                         'migrations (file-exists? "migrations.rkt"))) (newline)]
    [(and (= (length args) 3) (equal? (car args) "new") (equal? (caddr args) "--fullstack"))
     (scaffold (cadr args) #:fullstack? #t)]
    [(and (= (length args) 2) (equal? (car args) "new")) (scaffold (cadr args))]
    [(equal? args '("dev" "--watch")) (watch-app (project-app))]
    [(equal? args '("dev")) (dynamic-require (list 'submod (project-app) 'main) #f)]
    [(equal? args '("migrate")) (run-migrations #f)]
    [(equal? args '("migrate" "--json")) (run-migrations #t)]
    [(equal? args '("test"))
     (define app (project-app))
     (define raco (find-executable-path "raco"))
     (unless (and raco (system* raco "test" (path->string app)))
       (error 'loom "tests failed"))]
    [(or (null? args) (equal? args '("--help"))) (usage)]
    [else (usage) (error 'loom "unknown command")]))
(define (version-string) (system-type 'vm) (racket-version))
(define racket-version (dynamic-require 'racket/base 'version))
(run-cli (vector->list (current-command-line-arguments)))
