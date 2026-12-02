# Cooperative request drain / 请求排空

Use `loom/lifecycle` to stop admission of new application requests before releasing resources.

```racket
(require loom/main loom/lifecycle)
(define drain (make-request-drain))
(define app
  (make-app
   (list (route #"GET" "/" (lambda (_) (html-response '(p "OK")))))
   #:middleware (list (request-drain-middleware drain))))
;; From the application-owned shutdown coordinator:
(request-drain-stop! drain)
(request-drain-wait drain #:timeout 10)
```

The gate is one-way. New requests receive 503 with Cache-Control: no-store after stop. Previously admitted handlers continue. `request-drain-wait` returns #t after stop and all admitted handlers have exited; #f means the timeout elapsed. Never release resources merely because the wait returned: verify #t. Repeated stop and wait are supported. `request-drain-ready?` reports admission state and can be combined with dependency checks in a separate readiness handler. Place the drain gate around handlers using protected resources.

Suggested shutdown order: mark unready, close admission, stop new WebSocket upgrades and coordinate existing connections, wait for handlers and separately owned streaming/background work, drain logs, then release application-owned resources and stop listeners. Use an external shutdown coordinator, not an admitted handler waiting for itself. On timeout, retain resources or apply an explicit operator-owned termination policy.

The gate counts handler execution only, not response body streaming, socket transmission, WebSocket sessions or detached tasks. It does not install signal handlers, stop HTTP listeners, close database pools or own application resources. Forced thread/custodian termination is outside the cooperative cleanup guarantee. Integrate these steps with the application's real server lifecycle before claiming complete graceful shutdown.

中文：停止接收新业务请求后返回 503，已进入处理函数的请求继续执行；等待排空超时返回 #f，不得据此提前释放资源。此模块仅管理 HTTP handler，不包含响应流、WebSocket、后台任务、监听器及数据库连接池关闭。生产服务须由应用协调这些独立生命周期。
