# WebSocket drain

Create `(make-live-drain)` from `loom/live-drain` and pass it as `#:drain` to `serve-live-websocket`. Calling `live-drain-stop!` closes admission for authorized connections and returns a broadcast event. Newly upgraded connections are closed with status 1012 when the drain gate is closed (other validation and capacity checks still apply). Existing handlers are tracked until cleanup. `live-drain-wait` returns #t when stopped and no tracked handlers remain, or #f on timeout. The gate is one-way and local to the process. Existing idle connections are NOT actively interrupted by this increment; clients must disconnect or the application must coordinate transport closure separately. The HTTP upgrade itself is not prevented. Do not release shared resources on a timeout. Forced thread termination is outside the guarantee.

中文：支持 WebSocket 停止准入、活动连接统计与限时等待排空；已建立的空闲连接不会主动断开，仍需后续传输层关闭协调。本功能不是完整的 WebSocket 优雅关闭。
