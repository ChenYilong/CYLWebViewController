# FAQ / 常见问题

Answers to the upstream KKJSBridge questions listed in [Issues.md](Issues.md). / 对 [Issues.md](Issues.md) 中上游问题的解答。

## Your own NSURLProtocol / 自定义 NSURLProtocol

- **[EN]** (#33) The body fix needs the engine (`[CYLJSBridgeEngine bridgeForWebView:]`) with the Ajax hook on. For
  resource interception (offline files) register your own protocol next to it, as `CYLWebViewControllerDemo/CYLWebViewControllerDemo/HtmlURLProtocol.swift`
  does: skip requests already marked by your protocol, and leave requests that carry `CYLJSBridge-RequestId` to the
  library's protocol.
- **[CN]** （#33）修复 body 丢失需要接入 engine 并开启 Ajax hook。资源拦截（离线包）另外注册自己的 protocol，参考
  `CYLWebViewControllerDemo/CYLWebViewControllerDemo/HtmlURLProtocol.swift`：跳过自己已标记的请求，带 `CYLJSBridge-RequestId` 的请求交给本库处理。

## Offline resources / 离线资源

- **[EN]** (#69, #86) The library keeps request bodies; it does not cache pages. Offline packages are served by your
  own `NSURLProtocol` (or a `WKURLSchemeHandler` for a custom scheme) that maps a URL, real or virtual domain, to files
  in the sandbox. The demo's Baidu page is not stored, so it does not open offline. With a virtual domain, Ajax and
  Fetch bodies on that page are still handled by the library.
- **[CN]** （#69、#86）本库负责保留请求 body，不负责缓存页面。离线包需要自己的 `NSURLProtocol`（或自定义 scheme 的
  `WKURLSchemeHandler`）把 URL（真实或虚拟域名）映射到沙盒文件。Demo 的百度页面没有被存储，所以断网打不开。使用虚拟域名时，
  页面中的 Ajax / Fetch body 仍由本库处理。

## Hook only some domains / 只 hook 部分域名

- **[EN]** (#60, #82) The hook is switched per web view: `engine.config.enableAjaxHook = NO` before loading a page
  whose domain you do not want intercepted (for example third-party pages such as reCAPTCHA). Keep a list of such
  domains in your app and decide when you create the web view.
- **[CN]** （#60、#82）hook 按 WebView 开关：加载不想拦截的域名（例如 reCAPTCHA 等第三方页面）前设置
  `engine.config.enableAjaxHook = NO`。在 App 中维护域名名单，创建 WebView 时决定。

## Synchronous calls / 同步调用

- **[EN]** (#43, #64) `async: false` Ajax requests with a text body and `CYLJSBridge.syncCall` work through
  `window.prompt`. Blob and FormData bodies cannot be read synchronously in the main thread, so they stay
  asynchronous. The prompt is answered by `CYLWebView`; if your web view is a plain `WKWebView`, call
  `-handleSyncCallWithPrompt:defaultText:completionHandler:` first in your `UIDelegate`'s text input method.
- **[CN]** （#43、#64）文本 body 的 `async: false` 请求与 `CYLJSBridge.syncCall` 通过 `window.prompt` 实现。Blob 与
  FormData 无法在主线程同步读取，仍为异步。prompt 由 `CYLWebView` 处理；使用普通 `WKWebView` 时，在 `UIDelegate` 的输入框方法中先调用
  `-handleSyncCallWithPrompt:defaultText:completionHandler:`。

## Upload progress / 上传进度

- **[EN]** (#67) `xhr.upload` progress events do not fire for hooked requests: JS reads the whole body, sends it to the
  app as base64, then the real request starts. Turn the hook off for pages that need upload progress, or report
  progress from the app with an event (`engine dispatchEvent:`).
- **[CN]** （#67）被 hook 的请求不会触发 `xhr.upload` 进度事件：JS 一次性读取 body，以 base64 发给 App 后才发出真实请求。需要上传进度的页面关闭
  hook，或由 App 通过事件（`engine dispatchEvent:`）通知进度。

## WebSocket

- **[EN]** (#80) WebSocket traffic does not go through `NSURLProtocol`, and its frames have no body to lose, so the
  library does not hook it. Hooking `window.WebSocket` and proxying it through the app would change its timing and is
  out of scope.
- **[CN]** （#80）WebSocket 不经过 `NSURLProtocol`，也不存在 body 丢失问题，本库不 hook 它。

## App Store review / 审核

- **[EN]** (#77) This package uses private WebKit API: the class `WKBrowsingContextController` and its
  `registerSchemeForCustomProtocol:` / `unregisterSchemeForCustomProtocol:` (only in `.protocolHook` mode with
  `enableAjaxHook` on), and `_removeAllItems` on the back-forward list (web view pool, issue #78). App Store Review
  Guideline 2.5.1 forbids non-public API. The names are written out in full (the split strings of the Objective-C code
  are gone, because hiding private API is treated more harshly than using it) and checked with `responds(to:)`
  before use. Upstream apps passed review with them, but review decisions can change: decide before you ship, and
  keep the switches that turn the private API off. If WebKit renames `_removeAllItems`, the call is skipped and the
  back list keeps the pool's placeholder page again.
- **[CN]** （#77）本包使用 WebKit 私有 API：`WKBrowsingContextController` 类及其
  `registerSchemeForCustomProtocol:` / `unregisterSchemeForCustomProtocol:`（仅在 `.protocolHook` 模式且开启
  `enableAjaxHook` 时），以及返回列表的 `_removeAllItems`（WebView 复用池，issue #78）。App Store 审核指南 2.5.1
  禁止使用非公开 API。名称已完整写出（去掉了 Objective-C 代码中的拆分字符串，因为隐藏私有 API 比直接使用处理更严），
  并在调用前用 `responds(to:)` 检查。上游的 App 曾通过审核，但审核结果可能变化：发布前自行决定，并保留关闭私有 API 的开关。
  如果 WebKit 把 `_removeAllItems` 改名，此调用会被跳过，返回列表会重新保留复用池的占位页。

## `.ajaxHook` mode: trusted pages only / `.ajaxHook` 模式：仅用于受信任的页面

- **[EN]** In `.ajaxHook` mode (iOS) and with Android's native `ajax` module (`enableAjaxHook = true`) the page's
  XMLHttpRequest is sent by native code, and the response goes back to the page. Since task 25 both follow the
  browser's origin rules: cookies go to another origin only with `withCredentials`; a non-simple request to another
  origin is first allowed by an `OPTIONS` preflight; the answer of another origin needs `Access-Control-Allow-Origin`;
  `Authorization` is dropped on a cross-origin redirect; `arraybuffer` / `blob` get bytes; `Set-Cookie` is never shown
  to the page. This is a breaking change for pages that read other origins through the mode without CORS headers.
  Native code still sends the request, outside WebKit's own checks (see the differences listed in
  [AjaxHook.md](AjaxHook.md), "Limits"), so use the mode only for pages the app trusts, named with
  `allowedOriginRules`. `.protocolHook` mode (the default) leaves CORS to WebKit.
- **[CN]** `.ajaxHook` 模式（iOS）与 Android 原生 `ajax` 模块（`enableAjaxHook = true`）下，页面的 XMLHttpRequest 由原生
  代码发送，响应交回页面。自任务 25 起两者都遵循浏览器的源规则：只有 `withCredentials` 时才向其他源发送 cookie；发往其他源
  的非简单请求先由 `OPTIONS` 预检允许；其他源的应答需要 `Access-Control-Allow-Origin`；跨源重定向时去掉 `Authorization`；
  `arraybuffer` / `blob` 得到字节；`Set-Cookie` 不会提供给页面。对通过该模式读取其他源、而服务端没有 CORS 头的页面，这是
  破坏性变更。请求仍由原生代码在 WebKit 自身检查之外发送（差异见 [AjaxHook.md](AjaxHook.md) 的"限制"），因此只对 App
  信任的页面使用此模式，并用 `allowedOriginRules` 列出它们。`.protocolHook` 模式（默认）由 WebKit 处理 CORS。
