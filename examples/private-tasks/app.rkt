#lang racket/base
(require loom loom/http loom/session loom/session-http loom/auth loom/auth-lifecycle
         loom/model loom/openapi loom/db loom/repository loom/security web-server/http)
(provide make-private-tasks)
(define-model task [id integer #t] [owner string #t] [title string #t])
(define-model title-input [title string #t])
(define-model problem [error string #t])
(define tasks (make-repository task #:table 'tasks #:key 'id))
;; Local demo with an externally supplied test credential. Never deploy this
;; simplified identity verifier or the development cookie configuration.
(define (make-private-tasks connect verify)
  (define store (make-session-store))
  (define (resolve data)
    (and (string? data) (make-principal data #:roles '(member))))
  (define (bootstrap req)
    (define (reply state cookie)
      (define resp (json-response (hasheq 'csrf (web-session-csrf state))))
      (struct-copy response resp [headers
        (append (list (header #"Cache-Control" #"no-store"))
                (if cookie (list cookie) '()) (response-headers resp))]))
    (define state (web-session-ref store req #:secure? #f))
    (if state (reply state #f)
        (let-values ([(id guest cookie) (start-web-session store 'guest #:secure? #f)])
          (reply guest cookie))))
  (define (owned conn id)
    (define row (and (exact-positive-integer? id) (repository-get conn tasks id)))
    (and row (equal? (hash-ref row 'owner) (principal-id (current-principal))) row))
  (define (missing) (api-result 404 (hasheq 'error "not-found")))
  (define api
    (make-api-app
      (list
        (api-operation #"GET" "/tasks/:id" "getTask"
          (lambda (_ data)
            (with-db connect (lambda (c)
              (or (owned c (string->number (route-param "id"))) (missing)))))
          #:output task #:responses (hasheq 404 problem) #:access 'member)
        (api-operation #"PATCH" "/tasks/:id" "updateTask"
          (lambda (_ data)
            (with-db connect (lambda (c)
              (with-transaction c (lambda (tx)
                (define row (owned tx (string->number (route-param "id"))))
                (if row
                    (let ([updated (hash-set row 'title (hash-ref data 'title))])
                      (repository-update! tx tasks updated)
                      updated)
                    (missing)))))))
          #:input title-input #:output task #:responses (hasheq 404 problem) #:access 'member))
      #:session-store store #:resolve-principal resolve #:secure? #f))
  (make-app
    (list (route #"GET" "/session" bootstrap)
          (route #"POST" "/login" (make-login-handler store verify #:secure? #f))
          (route #"POST" "/logout" (make-logout-handler store #:secure? #f))
          (route #"GET" "/tasks/:id" api)
          (route #"PATCH" "/tasks/:id" api)
          (route #"GET" "/openapi.json" api))
    #:middleware (list security-headers)))
(module+ main
  (require racket/runtime-path)
  (define-runtime-path db-path "private-tasks.db")
  (define (connect) (open-sqlite (or (getenv "LOOM_PRIVATE_TASKS_DB") db-path)))
  (with-db connect (lambda (c)
    (query-exec c "CREATE TABLE IF NOT EXISTS tasks (id INTEGER PRIMARY KEY, owner TEXT NOT NULL, title TEXT NOT NULL)")
    (query-exec c "INSERT OR IGNORE INTO tasks VALUES (1, 'alice', 'Alice task'), (2, 'bob', 'Bob task')")))
  (define secret (getenv "LOOM_DEMO_PASSWORD"))
  (unless (and secret (>= (string-length secret) 12))
    (error 'private-tasks "set a local test password of at least 12 characters"))
  (serve (make-private-tasks connect
    (lambda (body)
      (define user (hash-ref body 'username #f))
      (and (member user '("alice" "bob")) (equal? (hash-ref body 'password #f) secret) user)))
    #:port (or (and (getenv "LOOM_PRIVATE_TASKS_PORT") (string->number (getenv "LOOM_PRIVATE_TASKS_PORT"))) 18884)))
