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

- **[EN]** Browser cache: a resource the web view still holds as fresh is not requested at all, so native code gets
  no chance to answer it from a newer offline package. Serve package resources with `Cache-Control: no-cache` (the
  web view then asks every time and native code answers), or put a version in the file name.
- **[CN]** 浏览器缓存：WebView 认为仍然新鲜的资源根本不会发出请求，原生代码也就没有机会用更新的离线包来响应。离线包资源请使用
  `Cache-Control: no-cache`（WebView 每次都会请求，由原生代码响应），或在文件名中带上版本号。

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
  Since 2026-12-13 the body of an `async: false` request goes to the app in a header of a second synchronous request
  that `CYLJSBridgeAjaxURLProtocol` answers itself, not through the prompt: a prompt made WebKit hold back the
  request's events, so `onreadystatechange` ran after the code that follows `send`. A body over 512 KB after
  encoding still uses the prompt.
- **[CN]** （#43、#64）文本 body 的 `async: false` 请求与 `CYLJSBridge.syncCall` 通过 `window.prompt` 实现。Blob 与
  FormData 无法在主线程同步读取，仍为异步。prompt 由 `CYLWebView` 处理；使用普通 `WKWebView` 时，在 `UIDelegate` 的输入框方法中先调用
  `-handleSyncCallWithPrompt:defaultText:completionHandler:`。
  自 2026-12-13 起，`async: false` 请求的 body 放在第二个同步请求的请求头里交给 App（由 `CYLJSBridgeAjaxURLProtocol`
  直接应答），不再经过 prompt：prompt 会让 WebKit 推迟该请求的事件，导致 `onreadystatechange` 在 `send` 之后的代码之后才执行。
  编码后超过 512 KB 的 body 仍使用 prompt。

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

- **[EN]** In `.ajaxHook` mode the page's XMLHttpRequest is sent by native `URLSession`, with the cookies of
  `HTTPCookieStorage` for the target URL, and the response goes back to the page. No same-origin or CORS check is
  made: a script on any loaded page or iframe can read an authenticated answer from another site. Use this mode only
  for pages the app fully trusts, and name them with `allowedOriginRules`. Limits of the mode, not yet changed:
  responses are passed as text (`responseType` `arraybuffer` / `blob` does not work, invalid UTF-8 arrives empty),
  `xhr.timeout` is not passed on (30 s), and `withCredentials` is ignored (cookies are always sent). `Set-Cookie` is
  never shown to the page. `.protocolHook` mode (the default) leaves CORS to WebKit.
- **[CN]** `.ajaxHook` 模式下，页面的 XMLHttpRequest 由原生 `URLSession` 发送，带着 `HTTPCookieStorage` 中目标 URL
  的 cookie，响应交回页面。期间不做同源或 CORS 检查：任何已加载页面或 iframe 中的脚本都能读取其他站点的已登录响应。
  只对 App 完全信任的页面使用此模式，并用 `allowedOriginRules` 列出它们。该模式尚未改变的限制：响应按文本传递
  （`responseType` 为 `arraybuffer` / `blob` 不可用，无效的 UTF-8 得到空响应），不传递 `xhr.timeout`（固定 30 秒），
  忽略 `withCredentials`（总是发送 cookie）。`Set-Cookie` 不会提供给页面。`.protocolHook` 模式（默认）由 WebKit 处理 CORS。

## Cookie sync limits / Cookie 同步的限制

- **[EN]** What WKWebView does not give an app: since iOS 11 a response's `Set-Cookie` header is hidden from the
  navigation delegate, and a `WKHTTPCookieStoreObserver` is told about the first HTML request, not about Ajax responses
  or redirects. The core therefore does not use the observer. It copies the web view's cookie store to
  `HTTPCookieStorage` when a navigation response is decided, hooks `document.cookie` (`enableCookieSetHook`,
  `enableCookieGetHook`), and, with the Ajax hook on, the requests are sent by the app, so their `Set-Cookie` is
  stored by `URLSession` directly. Session cookies are copied as they are. A cookie the page deleted is removed from
  the app's store only with `CYLWebViewCookieManager.removesCookiesMissingInWebView = true`.
- **[CN]** WKWebView 不提供给 App 的内容：自 iOS 11 起 navigation delegate 看不到响应的 `Set-Cookie`；
  `WKHTTPCookieStoreObserver` 只在首个 HTML 请求时通知，Ajax 响应与重定向不通知。因此内核不使用 observer：在决定
  navigation response 时把 WebView 的 cookie store 复制到 `HTTPCookieStorage`，hook `document.cookie`
  （`enableCookieSetHook`、`enableCookieGetHook`）；开启 Ajax hook 后请求由 App 发出，`Set-Cookie` 由 `URLSession`
  直接保存。Session cookie 原样复制。页面删除的 cookie 只有在 `CYLWebViewCookieManager.removesCookiesMissingInWebView = true`
  时才会从 App 的存储中删除。
- **[EN]** Android and HarmonyOS have one cookie store for the app and the web view (`CookieManager`,
  `WebCookieManager`), so nothing has to be synced. The Android native `ajax` module writes the cookies it receives to
  `CookieManager` and flushes them to disk.
- **[CN]** Android 与 HarmonyOS 中 App 与 WebView 共用一个 cookie 存储（`CookieManager`、`WebCookieManager`），无需同步。
  Android 原生 `ajax` 模块把收到的 cookie 写入 `CookieManager` 并立即落盘。

## Single sign-on pages / 单点登录页面

- **[EN]** A login that jumps through several hosts depends on every cookie of every hop. With the Ajax hook on, the
  app sends the requests: each request gets the cookies `HTTPCookieStorage` holds for its URL (path matching included,
  a cookie for `/cas` and one for `/cas/` both go to `/cas/login`), and the `Set-Cookie` of every redirect hop is
  stored. If a login still fails with the hook on, load that page in a web view whose engine has
  `enableAjaxHook = false`: WebKit then does the whole login itself, and the cookies are copied to the app when the
  navigation ends.
- **[CN]** 在多个域名之间跳转的登录依赖每一跳的全部 cookie。开启 Ajax hook 后请求由 App 发出：每个请求带上
  `HTTPCookieStorage` 中与其 URL 匹配的 cookie（包含路径匹配，`/cas` 与 `/cas/` 的 cookie 都会发往 `/cas/login`），
  每一跳重定向的 `Set-Cookie` 都会保存。若开启 hook 后登录仍失败，请在 `enableAjaxHook = false` 的 WebView 中加载该页面：
  整个登录由 WebKit 自行完成，导航结束时 cookie 会复制到 App。

## White screen / 白屏

- **[EN]** A page turns white when the system ends the web content process, often while the app is in the background.
  iOS: WebKit loads the page again by itself when the navigation delegate does not implement
  `webViewWebContentProcessDidTerminate:`; this also holds for `CYLWebView` (a test kills the process and sees the
  page requested again). A delegate that implements the callback has taken the job: call `webView.reload()` there.
  Android: `CYLWebViewClient` handles `onRenderProcessGone`, so the app is not ended. Such a WebView cannot be used
  again: set `CYLWebView.onRenderProcessGone` and replace the web view there; without a listener it is removed from
  its parent.
- **[CN]** 系统结束 Web 内容进程时页面会变白，常见于 App 处于后台期间。iOS：navigation delegate 未实现
  `webViewWebContentProcessDidTerminate:` 时 WebKit 会自行重新加载，`CYLWebView` 同样如此（有测试：杀掉进程后页面被再次请求）。
  实现了该回调的 delegate 即接管了这件事：请在其中调用 `webView.reload()`。Android：`CYLWebViewClient` 处理
  `onRenderProcessGone`，App 不会被结束；该 WebView 已不可再用，请设置 `CYLWebView.onRenderProcessGone` 并在其中更换
  WebView；未设置监听时它会被从父视图移除。

## Content height / 内容高度

- **[EN]** The library has no height API; it is the hosting screen's job. Three ways, all checked by tests on iOS
  and on a real Android WebView (2026-12-13):
  - Native. iOS: observe `scrollView.contentSize` (`webView.scrollView.observe(\.contentSize)`); it follows the page
    as it grows; the web view must be in a window. Android: `webView.contentHeight` (CSS pixels; times the display
    density for view pixels), read when needed: there is no observer, and right after the load it can still be the old
    value. HarmonyOS (from the SDK, not run): `WebviewController.getPageHeight()`, or
    `.layoutMode(WebLayoutMode.FIT_CONTENT)` on the `Web` component.
  - From the page, the same on every platform:
    `new ResizeObserver(function () { CYLJSBridge.call('page', 'height', { height: document.documentElement.scrollHeight }) }).observe(document.documentElement)`
    with a module `page` registered in the app. Flutter and React Native size their view from that value.
  - A script read once when the page finished (`document.documentElement.scrollHeight`) is stale as soon as the page
    grows. (An earlier text here said the load callbacks may not come for a page with iframes: a test showed
    `didFinish` does come.)
  - Limits of all three: what an iframe's own document adds is not part of the page's height; a page shorter than
    the view reports the height of the view.
  - An iframe navigation on iOS is `navigationAction.targetFrame?.isMainFrame == false` with
    `navigationAction.sourceFrame.isMainFrame`. Moving the content offset by one point after going back is not needed.
- **[CN]** 本库不提供高度 API，这是承载页面的职责。三种做法，均已在 iOS 与真实 Android WebView 上用测试验证（2026-12-13）：
  - 原生。iOS：观察 `scrollView.contentSize`，它会随页面增长而变化；WebView 必须在 window 中。Android：`webView.contentHeight`
    （CSS 像素，乘以屏幕密度得到视图像素），需要时读取：没有观察者，刚加载完时可能还是旧值。HarmonyOS（来自 SDK，未运行）：
    `WebviewController.getPageHeight()`，或在 `Web` 组件上使用 `.layoutMode(WebLayoutMode.FIT_CONTENT)`。
  - 由页面上报，各平台写法相同：在页面中用 `ResizeObserver` 调用
    `CYLJSBridge.call('page', 'height', { height: document.documentElement.scrollHeight })`，App 注册 `page` 模块。
    Flutter 与 React Native 用该值设置视图高度。
  - 页面加载完成时用脚本读一次（`document.documentElement.scrollHeight`）：页面一变高就过期。（此处旧文称含 iframe 的页面
    可能收不到加载回调：测试表明 `didFinish` 会到来。）
  - 三种做法共同的限制：iframe 自身文档增加的高度不计入页面高度；页面比视图矮时得到的是视图的高度。
  - iOS 上 iframe 导航的判断：`navigationAction.targetFrame?.isMainFrame == false` 且 `navigationAction.sourceFrame.isMainFrame`。
    返回上一页后把内容偏移移动 1 pt 的做法已不需要。

## Prefetch / 预取

- **[EN]** `<link rel="prefetch">` in a small page that native code loads ahead of time warms the cache for static
  resources. Two rules: the preloader page and the resources must have the same origin, or the resource is requested
  again when it is used; it does nothing for API requests. Decide what to prefetch by state (for example the login
  page's resources only for a user who is not logged in). The web view pool does not render the target page ahead of
  time; it only has a web view ready.
- **[CN]** 由原生提前加载的一个小页面中使用 `<link rel="prefetch">`，可以预热静态资源缓存。两条规则：预加载页面与资源必须同源，
  否则资源在使用时会再次请求；对接口请求无效。按状态决定预取内容（例如仅对未登录用户预取登录页资源）。WebView 复用池不会提前渲染
  目标页面，只是提前准备好 WebView。

## User agent / 用户代理

- **[EN]** To read the user agent without an asynchronous script call: iOS, set `customUserAgent` yourself (then you
  know it); there is no public synchronous getter for the default value, so read `navigator.userAgent` once by script
  and keep it; Android,
  `WebSettings.getDefaultUserAgent(context)` or `webView.settings.userAgentString`; HarmonyOS,
  `WebviewController.getUserAgent()`.
- **[CN]** 不通过异步脚本读取 UA：iOS 自行设置 `customUserAgent`（即已知）；默认值没有公开的同步读取接口，请用脚本读取一次 `navigator.userAgent`
  并保存；Android 使用 `WebSettings.getDefaultUserAgent(context)` 或 `webView.settings.userAgentString`；HarmonyOS 使用
  `WebviewController.getUserAgent()`。

## Questions from the talk / 分享答疑

- **[EN]** Many bridge methods: group them in modules (`moduleName`, one method per call, one parameter object); a
  page calls `CYLJSBridge.call(module, method, params)`. Web views in list cells: take them from the web view pool and
  give them back when the cell goes away; the pool clears the page and its state, so old content does not show in the
  next cell. A screenshot made by the page: send the image data through a bridge module; a page cannot hand a file
  path to native code. Another rendering engine or server-side rendering is outside this library.
- **[CN]** 大量 bridge 方法：按模块组织（`moduleName`，每次调用一个方法、一个参数对象），页面调用
  `CYLJSBridge.call(module, method, params)`。列表 cell 中的 WebView：从复用池取出，cell 消失时归还；复用池会清理页面及其状态，
  旧内容不会出现在下一个 cell。页面生成的截图：通过 bridge 模块传递图片数据；页面无法把文件路径交给原生代码。更换渲染引擎或
  服务端渲染不属于本库范围。
