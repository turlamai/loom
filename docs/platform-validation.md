# Platform validation / 跨平台验收

Linux retains PostgreSQL, Argon2id, HTTP and Chromium integration. Windows and macOS jobs run package installation, portable core unit tests, SQLite migration, generated projects, Agent verification and Scribble rendering. The portable test creates directories containing spaces. Native Argon2 runtime, PostgreSQL service integration, browser acceptance and actual watcher subprocess shutdown on Windows/macOS remain outside this matrix; passing it is not a production compatibility guarantee.

Linux 保留 PostgreSQL、Argon2id、HTTP 与 Chromium 集成验收。Windows 和 macOS 新增安装、可移植核心单元测试、SQLite 迁移、工程生成、Agent 验收与 Scribble 构建，测试路径包含空格。两平台原生 Argon2 运行时、PostgreSQL 服务、浏览器端到端以及实际重启进程清理尚未覆盖，不应据此宣称完整生产兼容性。
