# Loom

面向 Racket 的全栈 Web 框架。

**Human-first. Agent-native. Racket-first.**

[English](README.md) · 简体中文

[![CI](https://github.com/turlamai/loom/actions/workflows/ci.yml/badge.svg)](https://github.com/turlamai/loom/actions/workflows/ci.yml)

Loom 当前为开发预览版，尚未达到生产发布标准。框架结合显式 HTTP 路由、服务端渲染组件、类型化数据契约与可选实时交互，不强制引入前端构建流程。

## 快速开始

安装 Racket 后，安装已经通过验收的 v0.0.1 预览版：

```sh
raco pkg install --auto --name loom-dev https://github.com/turlamai/loom.git#v0.0.1
raco loom new my-app --fullstack
cd my-app
raco loom migrate
raco loom verify --json
raco loom dev --watch
```

访问 http://127.0.0.1:8080/tasks/1 或 http://127.0.0.1:8080/openapi.json。创建最小 HTML 应用时省略 `--fullstack`。Loom 已注册到 Racket 官方 Package Catalog，`raco pkg install loom` 可安装当前 main 开发预览。

开发框架本身时，改用 `raco pkg install --auto --name loom-dev --link /absolute/path/to/loom`。请选择一种安装方式，不要同时安装两个不同包名的 Loom。

## 框架功能

| 模块 | 能力 |
| --- | --- |
| HTTP | 显式路由、中间件、请求解析、重定向、受限 HTML 组件 |
| 数据 | SQLite、PostgreSQL、事务、连接池、迁移、模型、CRUD、筛选及关联 |
| 安全 | 会话、Cookie、CSRF、身份解析、角色及资源策略、登录限流、Argon2id 工具 |
| API | OpenAPI 3.1、类型化请求/查询/响应、业务错误、会话权限与受保护写操作 CSRF |
| 实时 | 版本化组件、会话归属注册表、HTTP 事件、快照、通知、WebSocket 推送及恢复 |
| 运行时（main） | 托管回环 HTTP 监听器、请求 ID、指标、健康检查、有界异步日志及协作式停机 |
| 工具 | 工程生成、开发自动重启、迁移 CLI、测试、JSON 检查与验收执行器 |

## 文档

- [Scribble 官方手册](loom/scribblings/loom.scrbl)：随包安装，通过 `raco docs loom` 查看。
- [模块指南](docs/)
- [托管运行时（main）](docs/production-runtime.md)
- [版本变更记录](CHANGELOG.md)
- [API 参考](docs/api-reference.md)
- [安全发布检查](docs/security-release.md)
- [发布流程](docs/releasing.md)
- [架构与路线图](docs/architecture.md)
- [工程契约](AGENTS.md)
- [OpenAPI 安全](docs/openapi-security.md)
- [Agent 验收](docs/agent-verify.md)
- [开发自动重启](docs/cli-watch.md)

## 示例

- [Hello](examples/hello.rkt)
- [Taskboard](examples/taskboard/)
- [认证示例](examples/auth-demo/)
- [私有任务 API](examples/private-tasks/)
- [实时计数器](examples/live-counter/)
- [实时任务看板](examples/live-taskboard/)
- [WebSocket 计数器](examples/websocket-counter/)

## 使用边界

默认仅监听本地回环地址。会话和实时状态为单进程内存数据，通知不持久化，开发自动重载通过重启应用实现。TLS、传输层限制、资源授权、凭据校验和部署策略需要显式配置。公开 API 不自动获得 CSRF 保护。迁移历史支持可选的调用方 SHA-256 校验值；旧迁移仅保留版本记录，不追溯验证内容。Agent 验收执行可信项目代码，并非沙箱。Linux CI 覆盖单元、数据库、HTTP 与浏览器验收；Windows 和 macOS 覆盖可移植核心测试。代表性生产负载和部署验收仍待完成。标注 main 的运行时功能不包含在 v0.0.1 标签中。

官网：https://loom.jrtx.site/ 。Rivet 和 Glaze 是独立的桌面框架。

## 许可证

[MIT](LICENSE)
