#lang racket/base
(require racket/random web-server/http)
(provide observe-requests request-id-middleware current-request-id)
;; Generate a local correlation ID; never trust or echo inbound identifiers.
(define current-request-id (make-parameter #f))
(define hex "0123456789abcdef")
(define (fresh-request-id)
  (string->immutable-string
   (list->string
    (for*/list ([b (in-bytes (crypto-random-bytes 16))]
                [n (in-list (list (quotient b 16) (remainder b 16)))])
      (string-ref hex n)))))
(define (request-id-middleware next)
  (lambda (req)
    (define id (fresh-request-id))
    (parameterize ([current-request-id id])
      (define resp (next req))
      (struct-copy response resp
        [headers (cons (header #"X-Request-ID" (string->bytes/utf-8 id))
                       (filter (lambda (h)
                                 (not (string-ci=? (bytes->string/latin-1 (header-field h)) "X-Request-ID")))
                               (response-headers resp)))]))))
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
          (sink (if (current-request-id)
                    (hash-set event 'request_id (current-request-id))
                    event))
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
  (check-exn exn:fail:contract? (lambda () (observe-requests 1)))
  (define inbound (struct-copy request req
                    [headers/raw (list (header #"X-Request-ID" #"untrusted"))]))
  (define correlated
    (request-id-middleware
     (wrap (lambda (_)
             (check-true (regexp-match? #px"^[0-9a-f]{32}$" (current-request-id)))
             (struct-copy response original
               [headers (list (header #"x-request-id" #"old"))])))))
  (define one (correlated inbound))
  (define first-id (hash-ref (car events) 'request_id))
  (define ids (filter (lambda (h)
                       (string-ci=? (bytes->string/latin-1 (header-field h)) "X-Request-ID"))
                     (response-headers one)))
  (check-equal? (map header-value ids) (list (string->bytes/utf-8 first-id)))
  (check-false (current-request-id))
  (void (correlated inbound))
  (check-not-equal? (hash-ref (car events) 'request_id) first-id)
  (check-exn (lambda (e) (eq? e boom))
    (lambda () ((request-id-middleware (wrap (lambda (_) (raise boom)))) inbound)))
  (check-true (regexp-match? #px"^[0-9a-f]{32}$" (hash-ref (car events) 'request_id)))
  (check-false (current-request-id)))
