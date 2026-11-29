# Typed application responses / 类型化业务响应

Declare `#:responses (hasheq 404 problem 409 problem)` on an `api-operation`. A handler can return `(api-result 404 (hasheq 'error "missing"))` instead of its normal success value. Each alternative response is documented in OpenAPI and validated against its declared model before emission. Undeclared codes or invalid bodies return 500. Supported alternatives are 401–499; 400 and 500 remain framework-owned. Existing success status and output behavior are unchanged. This feature does not authenticate or authorize requests, and middleware responses are outside this contract.

在 `api-operation` 中通过 `#:responses` 声明业务错误状态及模型，处理函数通过 `api-result` 返回对应状态与数据。OpenAPI 文档自动包含这些响应；运行时拒绝未声明状态或不符合模型的数据，并返回 500。当前支持 401–499 的业务错误响应，400 和 500 由框架保留。默认成功响应保持兼容。本功能不代替认证、授权，也不约束中间件响应。
