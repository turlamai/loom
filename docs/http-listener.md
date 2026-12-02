# Managed HTTP listener / HTTP 监听器

`loom/listener` exposes `start-http-listener`, `http-listener-port` and `http-listener-stop!`. Start a loopback-only HTTP listener with an explicit port or port 0 for an OS-assigned port. Startup waits for server confirmation with a finite timeout and cleans up on failure. The returned listener owns a dedicated custodian; stop is idempotent and terminates its transport resources. Existing `loom/main` `serve` remains unchanged.

Stop is not graceful on its own. First stop admission and drain HTTP handlers and separately managed streams/background jobs; then stop the listener and release application resources. Do not call stop from a handler served by that listener. TLS, reverse proxy, signal handling and WebSocket shutdown remain application deployment responsibilities. This API uses the lower-level Racket web-server dispatcher, not the servlet environment's static file or continuation features.

中文：支持显式启动、端口确认及重复停止。关闭监听器会终止其所属传输资源，必须先协调请求排空和流式响应；该模块不自动完成完整优雅停机。
