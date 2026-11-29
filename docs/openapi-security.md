# Session API security / Session API 安全契约

Use `#:access 'authenticated` for authenticated users or `#:access 'admin` for a required role. Configure `make-api-app` with `#:session-store store` and `#:resolve-principal resolve` together to install authentication middleware automatically. The trusted resolver converts session data to a principal or #f. Safe-method operations also support externally installed authentication middleware for compatibility.

Protected POST, PUT, PATCH and DELETE operations require the integrated session configuration and exactly one valid session-bound X-Loom-CSRF header. Authentication and role checks precede CSRF verification, input validation and handler execution. Missing identity returns 401; insufficient role or invalid CSRF returns 403. OpenAPI declares both cookie and CSRF header security requirements together for protected mutations. Public operations remain unchanged and do not receive automatic CSRF protection.

Use the same store and secure mode for session issuance, login and logout. Default cookie is __Host-loom-session; #:secure? #f selects loom-dev-session for local development. Do not mutate state using safe methods. Resource-level authorization remains the application's responsibility. Session revocation does not cancel already authorized in-flight handlers. The OpenAPI document remains public.

通过 `#:access 'authenticated` 声明身份认证，或通过 `#:access 'admin` 声明角色。使用 `#:session-store` 和 `#:resolve-principal` 配置应用，自动安装认证中间件。受保护的 POST、PUT、PATCH、DELETE 必须配置该机制，并提交唯一、有效、绑定当前 Session 的 X-Loom-CSRF 请求头。认证、角色与 CSRF 验证均先于业务执行。未认证返回 401，权限或 CSRF 不通过返回 403。OpenAPI 自动生成 Cookie 与请求头的联合安全要求。公开接口保持兼容，不自动获得 CSRF 防护。Session 发放、登录、登出必须使用一致的 Store 和安全模式。资源级授权仍由应用负责；已授权的在途请求不会被撤销操作自动取消。文档接口仍公开。
