# Loom

A Racket-first full-stack web framework.

**Human-first. Agent-native. Racket-first.**

English · [简体中文](README.zh-CN.md)

[![CI](https://github.com/turlamai/loom/actions/workflows/ci.yml/badge.svg)](https://github.com/turlamai/loom/actions/workflows/ci.yml)

Loom is a development preview, not a production-ready release. It combines explicit HTTP routes, server-rendered components, typed data contracts and optional live interactions without requiring a frontend build pipeline.

## Start here

Install the tested v0.0.1 preview with Racket installed:

```sh
raco pkg install --auto --name loom-dev https://github.com/turlamai/loom.git#v0.0.1
raco loom new my-app --fullstack
cd my-app
raco loom migrate
raco loom verify --json
raco loom dev --watch
```

Open http://127.0.0.1:8080/tasks/1 or http://127.0.0.1:8080/openapi.json. For a minimal HTML application, omit `--fullstack`. Loom is registered on the Racket package catalog; `raco pkg install loom` installs the current development preview from main.

For framework development, use `raco pkg install --auto --name loom-dev --link /absolute/path/to/loom` instead. Choose one installation method; do not install both package names together.

## Framework

| Area | Capabilities |
| --- | --- |
| HTTP | Explicit routing, middleware, request parsing, redirects, constrained HTML components |
| Data | SQLite and PostgreSQL, transactions, pooling, migrations, models, CRUD, filters and associations |
| Security | Sessions, cookies, CSRF, principal resolution, role and resource policies, login limits, Argon2id helpers |
| API | OpenAPI 3.1, typed request/query/response models, alternative errors, session access and protected write CSRF |
| Live | Versioned components, session-owned registry, HTTP events, snapshots, notifications, WebSocket push and recovery |
| Runtime (main) | Managed loopback HTTP listener, request IDs, metrics, health checks, bounded asynchronous logs and cooperative shutdown |
| Tools | Project scaffolding, development restart, migration CLI, tests, JSON inspection and acceptance runner |

## Documentation

- [Scribble manual](loom/scribblings/loom.scrbl) — installed with the package; use `raco docs loom`.
- [Module guides](docs/)
- [Managed runtime (main)](docs/production-runtime.md)
- [Changelog](CHANGELOG.md)
- [API reference](docs/api-reference.md)
- [Security release review](docs/security-release.md)
- [Release process](docs/releasing.md)
- [Architecture and roadmap](docs/architecture.md)
- [Engineering contract](AGENTS.md)
- [OpenAPI security](docs/openapi-security.md)
- [Agent verification](docs/agent-verify.md)
- [Development watcher](docs/cli-watch.md)

## Examples

- [Hello](examples/hello.rkt)
- [Taskboard](examples/taskboard/)
- [Authentication demo](examples/auth-demo/)
- [Private tasks API](examples/private-tasks/)
- [Live counter](examples/live-counter/)
- [Live taskboard](examples/live-taskboard/)
- [WebSocket counter](examples/websocket-counter/)

## Boundaries

The server listens on loopback by default. Session and live state are process-local, notifications are not durable, and development reload restarts the application. Configure TLS, transport limits, authorization, credential verification and deployment policies explicitly. Public APIs do not automatically receive CSRF protection. Migration history supports opt-in caller-supplied SHA-256 checksums; legacy entries remain versioned without content verification. Agent verification runs trusted project code, not a sandbox. Linux CI covers unit, database, HTTP and browser acceptance; portable core CI covers Windows and macOS. Representative production load and deployment validation remain outstanding. Runtime features listed for main are not included in the v0.0.1 tag.

The homepage is https://loom.jrtx.site/. Rivet and Glaze are independent desktop frameworks.

## License

[MIT](LICENSE)
