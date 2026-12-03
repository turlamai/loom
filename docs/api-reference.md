# API reference — development preview / API 参考

Signatures below use Racket keyword notation; brackets indicate optional arguments, not literal brackets. Import the named module. This reference covers the main application, data and security entry points; low-level helpers are documented in module guides.

## HTTP — `loom`

| API | Contract |
| --- | --- |
| `(route method path handler)` | Method is uppercase bytes, path is a slash-prefixed string with optional named segments, handler accepts one request. |
| `(make-app routes #:middleware [middleware '()])` | Returns a request handler. Middleware wraps in declaration order, outermost first. |
| `(route-param name [default #f])` | Returns the request-scoped path parameter or default. |
| `(resolve-route routes method actual)` | Returns three values: matched route or #f, parameter hash, allowed method list. Actual is a list of path strings. |
| `(html-response tree)` | Returns an HTML response from trusted X-expressions. |
| `(serve app #:port [port 8080])` | Starts the loopback development listener. |

## Managed runtime — `loom/runtime`

```racket
(start-runtime routes #:port [port 8080]
  #:write-event [writer void] #:log-capacity [capacity 256]
  #:ready? [ready? (lambda () #t)] #:live-drain [live #f])
```

Starts a managed loopback HTTP listener with request admission, correlation IDs, metrics, health routes and asynchronous logging. Port zero requests an ephemeral port. The health routes /livez and /readyz are reserved.

- `(runtime-port rt)`: actual bound port.
- `(runtime-snapshot rt)`: component-level HTTP, metrics, logs and live snapshots, not a globally atomic snapshot.
- `(runtime-stop! rt #:timeout [timeout 10])`: cooperative stop; returns #t on completion or #f on timeout, retryable. Call outside admitted handlers. Does not guarantee response transmission or own the WebSocket listener or database resources.

See [runtime guide](production-runtime.md) and [deployment acceptance](deployment-acceptance.md).

## Models and data

### `loom/model`

- `(field name type required?)`: symbol name, supported type symbol, boolean required flag.
- `(make-model name fields)`: validates declaration, rejects duplicate names.
- `(define-model name [key type required?] ...)`: declaration macro.
- `(validate-model model values)`: returns ordered structured errors; empty list means valid. Input is a hash, field keys are symbols.
- `(model-schema model)`: JSON Schema hash. Supported types: string, integer, boolean, number. Nonfinite numbers are rejected.

### `loom/db`

- `(open-sqlite path #:mode [mode 'create])`: path or 'memory.
- `(open-postgres #:database database #:user user #:password password #:server [server "localhost"] #:port [port 5432] #:ssl [ssl 'yes])`: explicit connection parameters.
- `(with-db connect proc)`: calls zero-argument connection factory and passes connection to proc, disconnects on exit.
- `(with-transaction conn proc)`: transaction callback receives connection.

### `loom/db-pool`

- `(make-db-pool connect #:max-connections [maximum 16] #:max-idle-connections [idle (min maximum 4)])`: bounded pool, positive idle <= maximum <= 10000.
- `(with-pooled-db pool proc)`: leases connection for callback. Do not retain leased connections or assume complete session-state reset.

### `loom/migrate`

- `(migration version description up)`: positive consecutive version, nonempty description, one-argument connection callback.
- `(checked-migration version description checksum up)`: same contract, with a caller-computed SHA-256 digest of the migration source (64 lowercase hexadecimal characters). Loom stores and compares the supplied digest; it does not hash a Racket procedure or automatically read source files. Compute the digest from reproducible source inputs in the application build. Use checked migrations for new versions only; existing unchecked entries cannot be silently certified. Changing or dropping a recorded checksum fails before pending callbacks run. The checksum ledger is updated in the same locked transaction as the migration. Do not run older Loom versions against databases using checked migrations: older code does not enforce these checks.
- `(migrate! conn plan)`: applies pending versions transactionally, returns applied version list. Cannot run inside another transaction.
- `(applied-migrations conn)`: reads migration history.

### `loom/repository`

- `(make-repository schema #:table [table (model-name schema)] #:key key)`: explicit required integer/string key and lowercase SQL identifiers.
- `(repository-insert! conn repo data)`, `(repository-update! conn repo data)`: validated parameterized writes; update replaces non-key fields.
- `(repository-get conn repo id)`: row hash or #f.
- `(repository-delete! conn repo id)`: parameterized delete.
- `(repository-list conn repo #:limit [limit 100] #:offset [offset 0])`: bounded deterministic pagination.
- `(repository-find conn repo #:where [filters (hasheq)] #:order-by [order key] #:descending? [descending? #f] #:limit [limit 100] #:offset [offset 0])`: schema-checked equality filters and ordering. Default order is repository key.
- `(repository-count conn repo #:where [filters (hasheq)])`: matching row count.
- `(make-association child parent #:foreign-key foreign-key)`: explicit compatible foreign-key relationship.

## Sessions and authorization

### `loom/session-http`

- `(start-web-session store data #:secure? [secure? #t])`: returns ID, state and Set-Cookie header as three values.
- `(web-session-ref store req #:secure? [secure? #t])`: current state or #f; rejects ambiguous cookies.
- `(end-web-session store req #:secure? [secure? #t])`: revokes current session, returns clearing cookie header.
- `(transition-web-session store req expected data #:secure? [secure? #t])`: atomic session transition or #f.
- `(web-session-valid-csrf? state submitted-values)`: requires exactly one matching token string.
- `(web-session-data state)`, `(web-session-csrf state)`: trusted session data and token.

### `loom/auth`

- `(make-principal id #:roles [roles '()])`: nonempty string ID up to 256 characters, list of role symbols.
- `(principal-has-role? principal role)`: membership predicate.
- `(current-principal)`: request-scoped principal or #f.
- `(authentication-middleware store resolve #:secure? [secure? #t])`: resolver maps trusted session data to principal or #f.
- `(require-authentication next)`: 401 on missing principal.
- `(require-role role next)`: 401 without principal, 403 without role.
- `(require-resource load allowed? next)`: resource policy wrapper; absent and denied resources return 404.

## Typed APIs — `loom/openapi`

```racket
(api-operation method path id handler
  #:summary [summary ""]
  #:input [input #f]
  #:output [output #f]
  #:status [status 200]
  #:query [query #f]
  #:responses [responses (hasheq)]
  #:access [access #f])
```

Handler accepts request and validated input hash. Input/output/query are optional model declarations. Access is #f for public, 'authenticated for any principal, or a role symbol. Successful codes: 200, 201, 202, 204. Alternative response models use declared 4xx codes excluding 400; 401/403 are reserved when access is declared.

- `(api-result status body)`: returns a declared alternative response from handler.
- `(current-api-query)`: request-scoped typed query hash.
- `(openapi-document operations #:title [title "Loom API"] #:version [version "0.1.0"] #:secure? [secure? #t])`: OpenAPI 3.1 document hash.
- `(make-api-app operations #:title [title "Loom API"] #:version [version "0.1.0"] #:middleware [middleware '()] #:secure? [secure? #t] #:session-store [store #f] #:resolve-principal [resolve #f])`: application handler and public /openapi.json. Protected writes require both session configuration arguments and a single X-Loom-CSRF header.

## Live transport — `loom/live-websocket`

```racket
(serve-live-websocket store registry #:origin origin
  #:port [port 8081] #:secure? [secure? #t]
  #:max-connections [maximum 64] #:max-bytes [limit 16384]
  #:bus [bus #f] #:resolve-topic [resolve-topic #f]
  #:drain [drain #f])
```

Dedicated loopback listener. Origin must match the allowed origin. Bus and trusted two-argument topic resolver are configured together. Use a TLS reverse proxy for deployment; session state and notifications are process-local. Optionally pass a drain from `(make-live-drain)` in `loom/live-drain`. Stop with `live-drain-stop!`, await cleanup with `live-drain-wait` and inspect `live-drain-snapshot`. See [live drain](live-drain.md) for shutdown limits.

## CLI

```text
raco loom --version
raco loom new <directory> [--fullstack]
raco loom dev [--watch]
raco loom test
raco loom doctor
raco loom inspect --json
raco loom verify --json
raco loom migrate [--json]
```

## 中文使用说明

上表签名以实际 Racket 关键字参数为准，方括号表示可选参数。HTTP 层负责路由及中间件；数据层使用明确的连接生命周期、模型与参数化查询；认证层使用服务端可信会话及资源级授权；受保护写接口必须同时校验身份及 CSRF。Live WebSocket 使用独立本地监听，部署需配置 TLS 反向代理。本参考覆盖主要应用入口，尚非全部导出函数的完整契约；进一步细节参阅各模块指南及源码测试。
