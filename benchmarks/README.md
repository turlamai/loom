# Performance baseline / 性能基线

Run `racket benchmarks/core.rkt 10000` after installing Loom. JSON reports five timed samples per workload, median elapsed milliseconds and median-derived operations per second, after warm-up. Workloads cover route hits/misses at 10/100/1000 routes, model validation, HTML construction, live dispatch, session lookup and misses, and in-memory SQLite lookup, 20-row pagination and insert/delete pairs. One insert/delete pair counts as one operation. Results are sequential microbenchmarks, not HTTP throughput, concurrent capacity or durable disk performance. Compare identical Racket versions, machines, iteration counts and workload definitions. No timing threshold is enforced; shared runners are noisy.

安装 Loom 后执行 `racket benchmarks/core.rkt 10000`。输出 JSON，包含预热后的五轮耗时、中位数和吞吐量。覆盖路由、模型、HTML、实时事件、会话查询及内存 SQLite 查询、分页、插入删除组合。一次插入删除组合计为一个操作。当前为单线程微基准，不代表 HTTP 吞吐、并发容量或持久化磁盘性能；仅在相同环境下比较。不设置共享 CI 耗时阈值。
