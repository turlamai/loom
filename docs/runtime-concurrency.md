# Runtime concurrency regression

Run `raco test tests/runtime-concurrency.rkt` after installing Loom. This bounded loopback regression exercises eight client threads, each issuing sixteen successful requests, then eight simultaneous held handlers. It checks admission closure, 503 response, retryable timeout, completion of admitted handlers, exact aggregate metrics, exact log accounting and unique request IDs. The event sink capacity is deliberately larger than the test load to distinguish concurrency defects from intentional drops. No machine-dependent throughput or latency floor is imposed. All three CI platforms run the same test.

This is a functional concurrency regression, not a load capacity claim or long-duration soak. Production sizing still requires deployment-specific workloads, connection limits, latency percentiles, memory monitoring, reverse proxy/TLS and database testing. WebSocket soak and production deployment acceptance remain separate.
