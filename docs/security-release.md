# Security release review / 发布安全检查

Loom 0.0.x is a development preview. This checklist records existing regression coverage and outstanding deployment gates; it is not an independent security audit.

| Area | Existing regression coverage | Deployment responsibility / outstanding work |
| --- | --- | --- |
| HTTP | JSON media type, buffered size and trailing data checks; local redirects | Reverse proxy request limits, timeouts, TLS, trusted forwarding |
| HTML | Constrained elements, attribute and URL checks | Trusted raw X-expressions; application CSP and untrusted content policy |
| Sessions | Random opaque IDs, capacity, expiration, rotation, atomic replacement | Process-local storage, secure cookie mode, no-store on sensitive responses |
| Authentication | Principal resolution, roles, resource denial, login/logout and session rotation | Credential storage, identity policy, resource-level authorization on every access |
| CSRF | Form token checks and protected API mutations, duplicate and cross-session token rejection | Public mutation endpoints require explicit protection; safe methods must not mutate |
| Passwords | Argon2id verification and bounded parameters on Linux | Native library verification on other platforms; operational cost and queue limits |
| Database | Parameterized repository values, validated identifiers, migration transactions and locks | Least-privilege accounts, TLS, backups, trusted migrations and pooled session-state policy |
| Live transport | Session ownership, version checks, origin checks, invalidation and reconnect | Reverse proxy upgrade limits, connection deadlines, topic authorization, deployment load tests |
| Agent CLI | Allowlisted acceptance commands, malformed contract rejection | Trusted project code only; no sandbox or execution timeout |

Before a preview tag, review current CI results on the intended main revision, outstanding security issues, documentation accuracy, and the release workflow. Before a stable production release, additionally complete threat-model review, dependency review, deployment load testing, and multi-platform native runtime validation. Do not describe existing tests as proof of absence of vulnerabilities.

## 中文

现有自动化测试覆盖请求解析、HTML 构造、会话轮换、认证授权、CSRF、数据库参数化查询及实时通信归属等基础安全契约。部署者仍须负责 TLS、传输层限制、资源授权、凭据管理、敏感响应禁止缓存及数据库最小权限。Agent 命令白名单不等同于代码沙箱。公开写接口不会自动获得 CSRF 保护。单进程会话与实时状态不支持跨进程共享。稳定生产版发布前仍需威胁建模、依赖审查、负载测试及原生运行时跨平台验收。不得将本清单视为独立安全审计报告。

Report suspected vulnerabilities privately using the repository owner's private security reporting channel if available. Avoid publishing credentials, session tokens or exploit details in public issues.

For the integrated runtime deployment contract and candidate-specific evidence gates, see [deployment acceptance](deployment-acceptance.md).
