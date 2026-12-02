# Bounded event sink / 有界异步事件输出

`loom/event-sink` provides an opt-in worker for application-owned logging.

- `(make-event-sink writer #:capacity 256)`: start one FIFO worker. Capacity counts queued and currently writing events.
- `(event-sink-submit! sink event)`: return #t when accepted, #f when full or closed. Drop newest; never wait for available capacity. Pass immutable or otherwise safely owned values.
- `(event-sink-snapshot sink)`: immutable accepted, dropped, delivered, failed, pending and closed counters.
- `(event-sink-close! sink #:timeout 5)`: stop admission, drain accepted items and wait up to the given seconds. #f means the worker is still draining; close can be retried. #t means the worker exited, not that every event was delivered; inspect failed and pending.

The writer runs outside the queue lock; ordinary exn:fail? failures are counted without retry. Queue capacity limits item count, not bytes. Submission can briefly contend on the lock. Writer code must return in bounded time and must not kill or escape the worker. No durable storage, retries, lossless guarantee or forced cancellation of blocked I/O. Own the sink at application lifecycle scope and close it before releasing its output resources.

中文：队列满或关闭时丢弃新事件并计数；单工作线程按 FIFO 输出。容量包含正在写入的事件。关闭停止接收并限时等待排空；超时不会强制终止 I/O。写入异常计数但不自动重试。容量限制条数而非字节数，应用仍需限制单条大小及写入耗时。
