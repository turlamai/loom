# Deployment acceptance / 生产部署验收

Loom 0.0.x remains a development preview. The integrated runtime regression passed Linux, Windows and macOS in PR #90 (CI run 46910515934; performance run 46910515830). This establishes the tested framework contracts, not production readiness or an independent security audit.

## Deployment contract

Run the application on a loopback listener behind an operator-managed HTTPS reverse proxy. Forward only intended routes, including explicit WebSocket upgrades where required. Reject untrusted Host and Origin values as appropriate to the application; never use arbitrary forwarded headers as authenticated identity or client address. Set body/header limits, connection and request deadlines, upgrade limits and rate limits at the edge. Use a dedicated unprivileged service account, restricted filesystem permissions, environment-provided secrets and least-privilege database credentials. Do not expose fixture routes or enable LOOM_TEST_DRAIN.

The runtime owns HTTP admission and handler accounting, the HTTP listener and its event sink. WebSocket listener ownership, database resources, detached tasks, response streaming and OS signal handling remain application responsibilities. Stop readiness at the load balancer, allow propagation, signal the runtime and wait for a successful drain; independently stop the WebSocket listener and other users before releasing shared resources. On timeout keep resources available for remaining users, investigate and retry, or apply an explicitly documented operator escalation policy. The runtime timeout is not a hard process deadline and does not prove all response bytes reached clients.

## Evidence required for stable release

Record candidate commit, OS/runtime versions, proxy configuration revision, workload, command, date, observed result and evidence location for each gate. Do not record secrets or raw session identifiers.

| Gate | Required observation | Evidence status |
| --- | --- | --- |
| Core runtime | Three-platform CI and browser shutdown regression pass on candidate | Integrated baseline passed; candidate pending |
| HTTP concurrency | Correct responses, exact metrics/log accounting and admission closure | Pending candidate run |
| WebSocket repeatability | Correct version progression, reconnect and shutdown | Pending candidate run |
| Representative load | Agreed throughput/error/latency targets; CPU, RSS and descriptor bounds | Not run |
| Long-duration soak | No unexplained resource growth, reconnect failures or stale subscriptions | Not run |
| Proxy/TLS | HTTPS, secure cookies, Origin checks, upgrade and limit enforcement | Not run |
| Persistence | Backup/restore drill, migration compatibility, transaction recovery, least privilege | Not run |
| Dependency review | Review resolved package/native dependency versions and advisories | Not run |
| Threat model | Review authentication, authorization, CSRF, abuse, trust boundaries and deployment secrets | Not run |
| Native crypto | Verify supported platform Argon2id availability and resource limits | Candidate pending |
| Release | Clean candidate CI, documented compatibility, immutable version tag and install smoke | Pending |

## 中文

当前仅具备开发预览版验收基础，不将自动化回归等同于生产安全审计。正式部署应通过 HTTPS 反向代理，限制请求体、连接、速率及 WebSocket Upgrade，使用最小权限和安全凭据管理。停机前先停止流量分配并等待传播，再协调 HTTP、WebSocket、日志、后台任务及数据库；排空超时不代表可以释放资源。上述生产环境测试应记录真实证据，不提前标记通过。

See also [security-release.md](security-release.md) and [production-runtime.md](production-runtime.md).
