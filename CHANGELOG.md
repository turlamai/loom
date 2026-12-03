# Changelog

## 0.0.2 — unreleased development preview

### Added

- Opt-in SHA-256 migration history checks, preserving the legacy migration API.
- Process-local HTTP metrics, liveness and readiness handlers.
- Structured request observation, generated request IDs and bounded asynchronous event sink.
- HTTP admission drain, resource scopes and managed loopback listener.
- WebSocket admission and restart close coordination.
- Integrated `loom/runtime` with shared cooperative shutdown budget and retryable timeouts.

### Validation

Integrated runtime baseline (#90) passed Linux, macOS, Windows and performance CI, including Chromium WebSocket shutdown regression. HTTP concurrency regression (#91) passed all three platforms and performance CI and is merged. The integrated release candidate at eea0cad passed Linux, Windows and performance CI, including repeatable WebSocket regression (#92); macOS and final candidate validation remain pending. Deployment acceptance documentation (#93) is included in the candidate. No production throughput, long-duration resource stability or independent security audit is claimed.

### Compatibility and boundaries

Existing `serve` and legacy migration APIs remain available. Runtime is opt-in and loopback-only; application owns TLS/proxy, streaming, detached tasks, database resources and WebSocket listener shutdown. Session/live state remains process-local. No production-stable compatibility guarantee yet.

## 0.0.1 — development preview

Initial tagged preview: explicit routing, HTML, data models and migrations, security helpers, OpenAPI, live HTTP/WebSocket components and project tooling. See [the original release](https://github.com/turlamai/loom/releases/tag/v0.0.1).
