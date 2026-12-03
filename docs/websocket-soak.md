# WebSocket repeatability and soak

The Chromium regression `repeated real socket traffic and reconnect preserve component state` runs six rounds by default. Each round opens four real sockets bound to the same component, applies eight sequential versioned mutations across the sockets, reads a snapshot from each socket, and closes all four connections. It checks exact counts and state versions. Existing origin/session isolation and shutdown tests remain unchanged.

Run from `tests/` after installing the package, Node dependencies and Chromium:

```sh
LOOM_WS_SOAK_ROUNDS=1000 npx playwright test --config playwright.config.mjs --grep 'repeated real socket traffic'
```

Set the environment variable using your shell's syntax on Windows. Supported rounds: 1 through 10000. Default CI is a short regression (24 connections, 48 mutations, 96 replies). The 1000-round opt-in exercises 4000 connections and 8000 mutations; it is not an elapsed-time guarantee. The test uses real sockets but serial mutations, not concurrent write throughput. A production soak must additionally measure memory, CPU, descriptors, latency and resource cleanup under a representative deployment. No long-duration run has been certified by adding this test.
