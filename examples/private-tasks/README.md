# Private tasks / 私有任务

Local integration example for session rotation, typed OpenAPI, resource ownership, CSRF and SQLite transactions. From the repository root, after installing Loom:

```sh
bash examples/private-tasks/smoke.sh
```

The acceptance script starts a loopback server on port 18884 with a temporary database, logs in as two test users, checks cross-account denial, invalid CSRF headers, typed input rejection, authorized writes and logout, then verifies persisted rows independently using Python sqlite3. The process and database are cleaned up on exit. Requires Bash, curl and Python 3. Run with the port free.

For manual experimentation set `LOOM_DEMO_PASSWORD` to a local-only password of at least 12 characters and run `racket examples/private-tasks/app.rkt`. Optional `LOOM_PRIVATE_TASKS_DB` and `LOOM_PRIVATE_TASKS_PORT` select the database and port. `/openapi.json` describes the API; `/session` bootstraps a CSRF token before login. This example uses a shared test password, simplified verifier, non-secure local cookie mode and no live UI. Do not deploy as production authentication; see the auth-demo for password hashing and rate limiting.

中文：该案例演示会话轮换、OpenAPI、资源归属授权、CSRF 与 SQLite 事务。执行上述 smoke 脚本可验证双账号隔离及数据库持久化。测试仅使用临时数据库和本地监听。共享测试密码及简化验证器仅供开发验收，不可直接部署为生产认证服务。
