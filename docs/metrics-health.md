# Metrics and health / 运行指标与健康检查

```racket
(require loom/main loom/metrics loom/health)
(define metrics (make-http-metrics))
(define app
  (make-app
   (list (route #"GET" "/livez" liveness-handler)
         (route #"GET" "/readyz" (make-readiness-handler (lambda () #t))))
   #:middleware (list (http-metrics-middleware metrics))))
```

Replace the example readiness predicate with a bounded, application-specific dependency check. Readiness returns 200 only for #t; other results and ordinary exceptions return 503 without exposing the exception. Liveness checks the handler only, not database or other dependencies. No endpoint is installed automatically.

`http-metrics-snapshot` returns an immutable process-local aggregate: started, active, completed (including exceptional exits), exceptions (exits without a response), duration_sum_ms, duration_max_ms, and status classes 1xx–5xx plus other. The semaphore protects aggregate updates and snapshots, not application execution. Counts and durations cover handler execution, not response transmission or WebSocket sessions. Average duration is sum/completed when completed is positive. Server-response error fraction is status_5xx/completed; include exceptions separately according to your operational policy. No route, request ID or user labels. This is not a histogram, Prometheus exporter, distributed aggregation or persistent store. Forced thread termination is outside the cleanup guarantee. Protect any exported metrics and restrict probe access as appropriate. Probes themselves are counted when wrapped by metrics middleware.

中文：指标按进程聚合，记录请求进入、活跃、完成、无响应退出、状态码类别及处理耗时总和和最大值。没有高基数标签，不包含网络发送时间。健康检查由应用显式挂载，就绪检查须由应用限制依赖检查耗时。异常返回 503，不泄漏内部错误。尚不提供直方图、跨进程聚合或 Prometheus 导出。
