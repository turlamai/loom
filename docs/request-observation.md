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

## Request correlation / 请求关联

Place `request-id-middleware` before `observe-requests` in the middleware list:

```racket
(list request-id-middleware
      (observe-requests (lambda (event) (displayln (jsexpr->string event)))))
```

The outer middleware generates a fresh 128-bit random local identifier, exposes it through `(current-request-id)` during handler execution, and sets exactly one X-Request-ID response header on returned responses. The observation event includes request_id when a correlation context is active. Inbound identifiers are ignored. Exceptions propagate unchanged; an outer server error response may not carry the generated header. IDs are for log correlation, not authentication or metrics labels, and must not be used as high-cardinality metric dimensions. Context is local to the dynamic handler extent; this is not distributed tracing or automatic background-task propagation.

中文：将 request-id-middleware 放在观测中间件之前。每个请求生成本地随机 ID，正常返回的响应携带唯一 X-Request-ID，日志通过 request_id 关联。忽略客户端提供的 ID；异常继续向外传播。请求 ID 不能作为认证凭据或监控指标标签，不代表分布式追踪。
