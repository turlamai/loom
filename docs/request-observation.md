# Request observation / 请求观测

Use the optional middleware in `loom/observe` with an application-owned event sink.

```racket
(require loom/main loom/observe json)
(define app
  (make-app
    (list (route #"GET" "/" (lambda (_) (html-response '(p "OK")))))
    #:middleware
    (list (observe-requests
           (lambda (event)
             (displayln (jsexpr->string event)))))))
```

Each completed handler invocation emits one immutable hash with event, method, outcome, status and duration_ms fields. Method is normalized to the common HTTP verbs or OTHER. Handler exceptions produce outcome "exception" and JSON null status, then propagate unchanged. Ordinary sink failures do not replace the application result. No request URL, query, headers, body, client IP or exception message is included.

Timing uses a monotonic clock and measures handler execution only, not network delivery or streaming. Place the middleware outermost to observe other middleware responses. The sink runs synchronously in the request thread; use an application-owned bounded, concurrency-safe queue for slow destinations. The example is a minimal illustration, not a concurrent log writer. This feature does not provide distributed tracing, persistent metrics, exception reporting or a production logging service.

中文：该可选中间件记录低基数 HTTP 方法、响应状态、结果及处理耗时，不记录 URL、请求头、请求体、IP 或异常内容。应用负责日志输出、并发安全和有界缓冲；普通输出异常不影响业务响应。耗时不包含网络发送或流式输出。此功能不是分布式追踪或持久化监控系统。
