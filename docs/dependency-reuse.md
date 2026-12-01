# Dependency reuse / 基础库复用

Decision for the development preview (#74): retain the current runtime dependency set. Optional interoperability is not a runtime dependency.

| Library | Decision | Evidence and boundary |
| --- | --- | --- |
| Validate | Retain Loom Model | Pinned comparison at a7540bd6d4d631e191a1fa6e502b87e94f2a8d0f passes and demonstrates incompatible unknown-field reporting and key normalization. The private tasks title input is the comparison contract. |
| Web-auth | Optional application-level reuse | Pinned comparison at f2a155d488f889b7e5ed38549b56a1a69b2fafb1 passes for a synthetic machine status route, with duplicate Authorization rejection before the guard. No existing session route is migrated. |
| WebSocket | Retain rfc6455 | Current adapter owns request-aware Origin/session checks, bounded reads, admission and subscription cleanup. Existing browser tests cover binding, isolation, recovery and invalidation. No replacement adapter has been validated. |
| SSE | Defer | Existing POST notification handler requires CSRF and reauthorization after waiting. No concrete streaming consumer requires changing that contract. |

The independent compatibility workflow installs Loom before optional libraries. The pinned revisions are evaluation baselines, not declared minimum supported versions. Applications choosing Web-auth own its installation, credential verification, TLS and rejection policy. Do not use query credentials by default. No new release ordering is needed for the current runtime.

Future adoption requires an actual consumer, exact contract preservation, clean installs and relevant security/browser regressions. For a WebSocket switch, also demonstrate upgrade authorization, frame/message bounds, reconnection and shutdown. Keep the existing adapter as fallback until these gates pass.

## 中文

开发预览版维持现有运行时依赖。Validate 对比测试已证明字段错误和键归一化语义存在差异，因此保留 Loom Model 和 OpenAPI 契约。Web-auth 可由应用在独立机器认证路由中选择使用，测试路由不代表已迁移真实业务；重复认证头须先拒绝，原有会话及 CSRF 机制保持不变。WebSocket 保留 rfc6455，直到替代适配器通过授权、消息限制、重连和退出清理验收。SSE 暂缓，现有通知机制已具备会话授权，尚无明确流式消费需求。

独立 CI 先安装 Loom，再安装固定版本的可选库；这些版本是评估基线，不是正式依赖版本下限。当前无需调整运行时发布顺序。未来引入依赖须以实际需求和兼容性回归为依据。
