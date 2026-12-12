# Change list

## 3.1.0

新增：
- `proxy` 支持 `onFilter(config)`，返回 `false` 时该请求不进入任何钩子 #118
- `proxy` 支持 `removeEventListener`，同一监听器重复添加只生效一次，支持 `{once: true}`
- 导出 `version`（CDN 为 `ah.version`）#137
- `handler.next()` 可以不传参数 #53
- 类型定义：`XhrError` 增加 `error` #114，增加 `onFilter`、`version`

修复：
- 网络错误、超时、abort 在上层没有设置 `onerror` 等回调时拦截不到，上层一直等待 #33 #88 #112 #134
- 发生错误时上层收不到 `readystatechange`（只监听 `onreadystatechange` 的库，如 SockJS）#134
- `config.xhr` 改为不可枚举，`JSON.stringify(config)` 不再因循环引用报错 #95 #116
- 回调被置为 `null`（如 jQuery）后事件触发时报错 #29 #40
- 页面已经代理过 `XMLHttpRequest`（属性不可枚举）时拦截无效 #98 #105
- `Illegal invocation` #130；`unHook` 后未完成的请求报 `Cannot set property readyState` #132
- 不再修改原生 `XMLHttpRequest.prototype.constructor`；`XMLHttpRequest.prototype.open/send` 可以作用于代理对象（skywalking-client-js）#133
- `withCredentials` 改为在 `open` 之后设置，同一个 xhr 可以重复使用 #97

## 3.0.0
API签名相对2.x发生了变化，故增加大版本号，更新列表：
- 支持多次拦截请求，修改取消拦截的方式，调用 `proxy` 或 `unHook` 时返回 `unProxy` 或 `unHook` 方法
- fix #103

## 2.1.2

- 添加可选参数[window]，可以指定iframe的window对象来拦截同源iframe页面内的ajax请求。


## 2.0.3

- 兼容IE fix #49 #52

## 2.0.2

- fix #47

## 2.0

- 添加了两个新API:  `proxy(...)` 、 `unProxy()` 

- 将 `hookAjax(...)` 重命名为 `hook(...)` , `unHookAjax(...)` 重命名为 `unHook(...)`

- 通过`hook()`拦截时，2.0中，XHR事件回调钩子函数（以"on"开头的），如`onreadystatechange`、`onload`等，他们的拦截函数的第一个参数都为"**原生xhr对象**" ，而1.x中为**代理xhr对象**。

- npm包支持es6 module；cdn方式引入后API会挂在名为“ah”的全局变量下；

- 支持 TypeScript

  

