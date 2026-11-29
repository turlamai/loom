# Agent verification / Agent 工程验收

Run `raco loom verify --json` in a trusted project. It reads `loom-acceptance.rktd` version 1 and executes the declared checks in order. Allowed checks: `raco loom test`, `raco loom doctor`, `raco loom inspect --json`. No shell evaluation. Standard output contains one JSON result with `schema_version`, `passed`, and `checks` (each with `check`, `passed`, `duration_ms`). Check logs go to standard error. Failed checks produce a nonzero exit status; malformed contracts fail before execution and do not guarantee JSON. Tests execute trusted project code, not a sandbox; they may mutate project state or require external services. No execution timeout is imposed yet.

在可信项目中运行 `raco loom verify --json`，按版本 1 验收契约顺序执行白名单检查。标准输出为结构化结果，检查日志输出到 stderr，失败返回非零退出码。非法契约直接拒绝，不保证 JSON 错误格式。测试属于可信项目代码执行，并非安全沙箱，可能产生副作用，当前未设置执行超时。
