#lang racket/base
(require net/rfc6455 net/url json web-server/http "http.rkt" "session-http.rkt" "live-channel.rkt" "live-bus.rkt" "live-registry.rkt" "live-drain.rkt")
(provide serve-live-websocket)
;; Dedicated loopback listener. Deploy behind a TLS reverse proxy.
(define (serve-live-websocket store registry #:origin origin #:port [port 8081]
                              #:secure? [secure? #t] #:max-connections [maximum 64]
                              #:max-bytes [limit 16384]
                              #:bus [bus #f] #:resolve-topic [resolve-topic #f]
                              #:drain [drain #f])
  (unless (and (or (not drain) (live-drain? drain)) (string? origin) (regexp-match? #px"^https?://[A-Za-z0-9.:-]+$" origin)
               (or (and (not bus) (not resolve-topic))
                   (and bus (procedure? resolve-topic) (procedure-arity-includes? resolve-topic 2)))
               (exact-integer? maximum) (<= 1 maximum 1024)
               (exact-integer? limit) (<= 1 limit 65536))
    (error 'serve-live-websocket "invalid transport configuration"))
  (define slots (make-semaphore maximum))
  (define (allowed? req)
    (and (request? req)
         (equal? (request-header-values req #"Origin") (list (string->bytes/utf-8 origin)))
         (equal? (map path/param-path (url-path (request-uri req))) '("live"))
         (web-session-ref store req #:secure? secure?)))
  (define (handle conn req)
    (define token #f)
    (cond
      [(not (and (ws-conn-supports-fragmentation? conn) (allowed? req)))
       (ws-close! conn #:status 1008)]
      [(not (semaphore-try-wait? slots)) (ws-close! conn #:status 1013)]
      [(and drain (not (begin (set! token (live-drain-admit! drain)) token)))
       (semaphore-post slots)
       (ws-close! conn #:status 1012)]
      [else
       (define subscription #f)
       (define owner #f)
       (define notifier #f)
       (define stopper #f)
       (define reader #f)
       (define send-lock (make-semaphore 1))
       (define (lookup) (web-session-ref store req #:secure? secure?))
       (define (send result)
         (call-with-semaphore send-lock (lambda () (ws-send! conn (jsexpr->string result)))))
       (define (bind state id)
         (when bus
           (define topic (resolve-topic state id))
           (when topic
             (set! owner (web-session-csrf state))
             (set! subscription (live-subscribe! bus owner topic))
             (set! notifier
               (thread (lambda ()
                 (with-handlers ([exn:fail? (lambda (_) (void))])
                   (let loop ()
                     (when (eq? (sync (live-next-evt bus subscription)) 'changed)
                       (define current (lookup))
                       (when (and current (equal? owner (web-session-csrf current))
                                  (equal? topic (resolve-topic current id))
                                  (registry-snapshot registry owner id))
                         (send (hasheq 'type "invalidate"))
                         (loop)))))))))))
       (dynamic-wind
         void
         (lambda ()
           ;; Close idle transports on stop without running application code
           ;; in the shutdown coordinator. Serialize the close with sends.
           (when drain
             (set! stopper
               (thread
                (lambda ()
                  (sync (live-drain-stop-evt drain))
                  (with-handlers ([exn:fail? (lambda (_) (void))])
                    (call-with-semaphore send-lock
                      (lambda () (ws-close! conn #:status 1012))))
                  (void)))))
           (define channel (make-live-channel registry
                             lookup #:on-bind bind #:max-bytes limit))
           (with-handlers ([exn:fail? (lambda (_) (ws-close! conn #:status 1011))])
             (let loop ()
               (unless (ws-conn-closed? conn)
                 (define result-channel (make-channel))
                 (set! reader
                   (thread
                    (lambda ()
                      (define result
                        (with-handlers ([exn:break? (lambda (_) eof)]
                                        [exn:fail? values])
                          (define in (ws-recv-stream conn))
                          (define raw (read-bytes (add1 limit) in))
                          (unless (or (eof-object? raw) (> (bytes-length raw) limit))
                            (close-input-port in))
                          raw))
                      (channel-put result-channel result))))
                 (define raw
                   (if drain
                       (sync result-channel
                             (wrap-evt (live-drain-stop-evt drain) (lambda (_) eof)))
                       (sync result-channel)))
                 (kill-thread reader)
                 (set! reader #f)
                 (when (exn:fail? raw) (raise raw))
                 (cond
                   [(and drain (sync/timeout 0 (live-drain-stop-evt drain)))
                    ;; The stop watcher owns the 1012 close handshake.
                    (void)]
                   [(or (eof-object? raw) (ws-conn-closed? conn)) (ws-close! conn)]
                   [(> (bytes-length raw) limit) (ws-close! conn #:status 1009)]
                   [else
                    (define result (channel raw))
                    (send result)
                    (if (member (hash-ref result 'error #f) '("forbidden" "closed" "instance-not-found"))
                        (ws-close! conn #:status 1008)
                        (loop))])))))
         (lambda ()
           (when reader (kill-thread reader))
           (when stopper
             ;; Give the close watcher ownership of the restart handshake.
             ;; If shutdown is active, wait for it before releasing the token.
             (if (and drain (sync/timeout 0 (live-drain-stop-evt drain)))
                 (thread-wait stopper)
                 (kill-thread stopper)))
           (when notifier (kill-thread notifier))
           (when subscription (live-unsubscribe! bus owner subscription))
           (dynamic-wind void
             (lambda ()
               (semaphore-post slots)
               (unless (ws-conn-closed? conn)
                 (ws-close! conn #:status (if (and drain (sync/timeout 0 (live-drain-stop-evt drain))) 1012 1000))))
             (lambda () (when token (live-drain-release! drain token))))))]))
  (ws-serve handle
            #:conn-headers (lambda (_line _headers req) (values '() req))
            #:port port #:listen-ip "127.0.0.1"))
