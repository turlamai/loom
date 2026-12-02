# Application resource scopes / 应用资源作用域

Use `loom/resources` to coordinate explicit ownership of resources during startup and teardown.

```racket
(require loom/resources)
(call-with-resource-scope
 (lambda (scope)
   (define out
     (resource-acquire! scope
       (lambda () (open-output-file "app.log" #:exists 'append))
       close-output-port))
   (displayln "application started" out)))
```

Resources are released in reverse acquisition order, including after partial startup failure or ordinary body exceptions. Each acquisition returns one value and registers a release callback before asynchronous breaks are enabled again. Acquisition and release callbacks must be bounded, cooperative and responsible for cleaning up their own partially acquired resources if acquisition fails.

The scope belongs to the creating thread; acquisition is not permitted after closing or from another thread. The body may return multiple values. Ordinary release failures do not prevent later cleanup callbacks. If the body returns normally, the first release failure propagates; if the body raises, its original exception takes precedence and secondary cleanup errors are not returned. Applications needing records of secondary failures should instrument release callbacks.

Stop and drain users of a resource before leaving the scope. This is not a listener manager, signal handler, database pool closer or forced shutdown mechanism. Forced thread or custodian termination and noncooperative callbacks are outside the guarantee.

中文：资源按获取顺序的逆序释放；启动中途失败也会释放先前成功获取的资源。普通释放异常不阻止其他释放操作。业务异常优先传播，应用可在释放回调中记录次要异常。作用域归创建线程所有，离开前须先停止并排空资源使用者；本模块不是完整的服务停机控制器。
