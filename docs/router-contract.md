# Router contract / 路由契约

`make-app` rejects duplicate method/shape pairs and overlapping same-method templates with equal literal-segment counts. GET /admin/:id and GET /:scope/settings intersect at /admin/settings and cannot be registered together. More-specific paths retain precedence independently of method; unsupported methods return 405 rather than falling through. Different methods at equal specificity remain supported. Standalone `resolve-route` does not validate the application contract. Overlap checks are pairwise within startup groups, not per request. This is deterministic routing, not resource authorization.

`make-app` 拒绝同方法、同优先级且匹配范围重叠的模板，避免注册顺序决定业务及权限处理器。更具体的路径优先，不支持的方法返回 405，不回退到通用路由。不同方法的同优先级路由仍可使用。独立 `resolve-route` 不执行构建校验。重叠检查在启动阶段分组两两比较，不增加每次请求的检查开销，不能替代资源授权。
