# FAQ / 常见问题

Answers to the upstream questions listed in [Issues.md](Issues.md). / 对 [Issues.md](Issues.md) 中上游问题的解答。

## Request bodies / 请求 body

- **[EN]** (#33) Since the iOS 17 change there is no `NSURLProtocol` road: nothing registers `http` / `https`, so WebKit
  sends form posts, `<input type="submit">` forms and, without the hook, `fetch(..., {keepalive})` itself with their
  bodies. In a hooked page `XMLHttpRequest` and `fetch` are sent by native code (the Ajax hook) with the body; a
  `keepalive` request goes on after the page is left, except with a `Blob` or `File` body; `navigator.sendBeacon` is sent by WebKit itself with its body. Your own `NSURLProtocol` is no longer needed to keep a body, and the library no longer touches the process-wide
  protocol registration. Tests: `testSendBeaconReachesTheServerWithItsBody`, `testSubmitButtonFormKeepsItsBody`.
- **[CN]** （#33）iOS 17 改造之后不再有 `NSURLProtocol` 方案：没有任何代码注册 `http` / `https`，WebKit 自己发送表单、
  `<input type="submit">` 表单，以及未 hook 时的 `fetch(..., {keepalive})`，并带 body。被 hook 页面的 `XMLHttpRequest`、`fetch`
  由原生代码（Ajax hook）发送并带 body；`keepalive` 请求在离开页面后继续执行，`Blob` 或 `File` 请求体除外；`navigator.sendBeacon` 由 WebKit 自己带 body 发送。保留 body 不再需要自己的 `NSURLProtocol`，本库也不再触碰进程级的
  protocol 注册。测试：`testSendBeaconReachesTheServerWithItsBody`、`testSubmitButtonFormKeepsItsBody`。

## Offline resources / 离线资源

- **[EN]** (#69, #86) The library does not cache pages. Offline packages are served by `CYLOfflinePackage`
  (`Sources/CYLWebViewController/Config/CYLOfflinePackage.swift`): a `WKURLSchemeHandler` on its own scheme,
  `cyl-offline://host/path`, with files from `directory/host/path` (or your `resolver`), and a fallback to
  `https://host/path` for what the package lacks. It is registered in every web view the library makes. Why not
  `https://`: the local proxy of the iOS 17 road tunnels https through CONNECT and cannot answer it from files, and
  WebKit refuses a scheme handler for http / https without a private API. Consequence: the page's origin is
  `cyl-offline://host`, so the page's own `document.cookie`, CORS and `localStorage` are separate from the https page.
  A file that the package lacks is still loaded from `https://host` with the app's cookies for that host
  (`HTTPCookieStorage.shared`), when WebKit lets the request carry cookies.
- **[CN]** （#69、#86）本库不负责缓存页面。离线包由 `CYLOfflinePackage` 提供：自有 scheme `cyl-offline://host/path` 上的
  `WKURLSchemeHandler`，文件取自 `directory/host/path`（或你的 `resolver`），包里没有的内容回退到 `https://host/path`。
  本库创建的每个 WebView 都会注册。为什么不用 `https://`：iOS 17 方案的本地代理对 https 走 CONNECT 隧道，无法用文件应答；
  不用私有 API 时 WebKit 也不允许给 http / https 注册 scheme handler。后果：页面 origin 是 `cyl-offline://host`，
  页面自己的 `document.cookie`、CORS、`localStorage` 与 https 页面分开。包里没有的文件仍从 `https://host` 加载，并在 WebKit 允许该请求携带
  cookie 时带上 App 为该主机保存的 cookie（`HTTPCookieStorage.shared`）。

- **[EN]** Browser cache: a resource the web view still holds as fresh is not requested at all. Serve package resources
  with a version in the file name.
- **[CN]** 浏览器缓存：WebView 认为仍然新鲜的资源根本不会发出请求。离线包资源请在文件名中带上版本号。

## Hook only some domains / 只 hook 部分域名

- **[EN]** (#60, #82) The switch is per web view: `engine.config.enableAjaxHook = NO` before loading a page whose
  domain you do not want intercepted (for example third-party pages such as reCAPTCHA). Keep a list of such domains
  in your app and decide when you create the web view. The value holds for the page that is shown and for every page
  loaded after it (a value set after the first page was ready used to be lost on the next page; fixed 2026-12-13).
- **[CN]** （#60、#82）开关按 WebView 设置：加载不想拦截的域名（例如 reCAPTCHA 等第三方页面）前设置
  `engine.config.enableAjaxHook = NO`。在 App 中维护域名名单，创建 WebView 时决定。该值对当前页面以及之后加载的每个页面都有效
  （此前在第一个页面就绪后设置的值会在下一个页面丢失；2026-12-13 已修复）。
- **[EN]** The interception is per web view and nothing is process-wide any more (the NSURLProtocol registration and the pause API are gone): a hooked web view and a plain `WKWebView` can share one screen.
- **[EN]** Since 2026-12-13 (second pass), three more ways to leave pages out, all covered by tests on the simulator:
  - the page itself: `window.CYLJSBridgeConfig.enableAjaxHook(0)` in JavaScript now reaches the app
    (`CYLJSBridgeConfig.pageRequestedAjaxHook`). The app stops intercepting this web view and then tells the page;
    until then the page keeps its hook, so a request sent in between keeps its body. The switch holds on the next
    pages, until the page calls `enableAjaxHook(1)` or the app sets `enableAjaxHook`. A page cannot turn on a hook
    that the app has off. (Before, only the flag in the page changed and every POST after it lost its body.)
  - a black list and a white list of pages: `CYLJSBridgeConfig.ajaxHookExcludedPageRules` and
    `ajaxHookIncludedPageRules` (origin rules, the syntax of `allowedOriginRules`). `CYLWebView` reads them at every
    main frame navigation; `engine.config.isAjaxHookActive` tells the result, `enableAjaxHook` keeps the app's value.
    Set them at any time, for example from a list your server sends.
    Android, HarmonyOS, Flutter and React Native have the two page lists too; they decide per frame (docs/AjaxHook.md).
    Android、HarmonyOS、Flutter 与 React Native 也有这两个页面名单，按 frame 决定（见 docs/AjaxHook.md）。
  - a black list for the cookie hook: `CYLJSBridgeConfig.cookieHookExcludedPageRules`. On such a page
    `document.cookie` is not hooked, and the cookies of that host are not copied into `HTTPCookieStorage`.
- **[EN]** Reporting (`CYLJSBridgeConfig.ajaxHookEventHandler`): a request that got an answer (`requestFinished`: method, final URL, status,
  size, time), a failed request (`requestFailed`, with the URL and the error) and a switch made by a page (`pageSwitchedHook`). All intercepted requests share one `URLSession` with
  `maximumConnectionsPerHost` (default 6).
- **[CN]** 上报（`CYLJSBridgeConfig.ajaxHookEventHandler`）：得到应答的请求（`requestFinished`：method、最终 URL、status、size、time）、
  失败的请求（`requestFailed`，带 URL 与错误）、页面所做的开关（`pageSwitchedHook`）。所有被拦截的请求共用一个 `URLSession`，受 `maximumConnectionsPerHost`（默认 6）限制。

- **[EN]** Android: `CYLJSBridgeEngine.isAjaxHookEnabled` turns the native Ajax module on and off while the app
  runs; the change holds from the next page.
- **[CN]** Android：`CYLJSBridgeEngine.isAjaxHookEnabled` 可在运行期间开关原生 Ajax 模块，自下一个页面起生效。

## Synchronous calls / 同步调用

- **[EN]** (#43, #64) `async: false` Ajax requests with a text body and `CYLJSBridge.syncCall` work through
  `window.prompt`. Blob and FormData bodies cannot be read synchronously in the main thread, so they stay
  asynchronous. The prompt is answered by `CYLWebView`; if your web view is a plain `WKWebView`, call
  `-cyl_handleSyncCallWithPrompt:defaultText:initiatedByFrame:completionHandler:` (pass the `initiatedByFrame` of the delegate method; the overload without the frame is deprecated, and with it `document.cookie` reads and synchronous Ajax do not work) first in your `UIDelegate`'s text input method.
  Since the iOS 17 change a synchronous request is sent by the Ajax hook directly (`syncCall`), and its first
  `readystatechange` (readyState 1) is raised when `open` is called, as in a browser.
- **[CN]** （#43、#64）文本 body 的 `async: false` 请求与 `CYLJSBridge.syncCall` 通过 `window.prompt` 实现。Blob 与
  FormData 无法在主线程同步读取，仍为异步。prompt 由 `CYLWebView` 处理；使用普通 `WKWebView` 时，在 `UIDelegate` 的输入框方法中先调用
  `-cyl_handleSyncCallWithPrompt:defaultText:initiatedByFrame:completionHandler:`（传入代理方法的 `initiatedByFrame`；不带 frame 的重载已弃用，使用它时 `document.cookie` 读取与同步 Ajax 不可用）。
  iOS 17 改造之后，同步请求由 Ajax hook 通过 `syncCall` 直接发送，调用 `open` 时与浏览器一致地触发第一个
  `readystatechange`（readyState 1）。
- **[EN]** On iOS 27.2 a synchronous call can wait until WebKit's Safe Browsing check of the page has ended (measured on
  the simulator only). Prefer `CYLJSBridge.call` and asynchronous requests. The library does not change
  `isFraudulentWebsiteWarningEnabled`, because it protects the user; an app that shows only its own pages can decide
  this itself.
- **[CN]** iOS 27.2 上，同步调用可能要等 WebKit 对页面的 Safe Browsing 检查结束（仅在模拟器上测得）。建议使用 `CYLJSBridge.call`
  与异步请求。本库不修改 `isFraudulentWebsiteWarningEnabled`，因为它保护用户；只显示自有页面的 App 可以自行决定。

## Upload progress / 上传进度

- **[EN]** (#67) A hooked request raises the `xhr.upload` events, but in one step: the app does not report progress while
  the body goes out. For a progress bar, turn the hook off for that page, or report progress from the app with an event
  (`engine dispatchEvent:`). Which bodies raise no events: [AjaxHook.md](AjaxHook.md#limits--限制).
- **[CN]** （#67）被 hook 的请求会触发 `xhr.upload` 事件，但只有一步：发送 body 期间 App 不上报进度。需要进度条时对该页面关闭 hook，
  或由 App 通过事件（`engine dispatchEvent:`）通知进度。哪些 body 不触发事件见 [AjaxHook.md](AjaxHook.md#limits--限制)。

## Android: `evaluateJavascript` right after `loadUrl` / Android：`loadUrl` 之后立即 `evaluateJavascript`

- **[EN]** On a web view that already showed a page, `evaluateJavascript` called right after `loadUrl` lost its callback 10 of 10 times; called after `onPageStarted`, `onPageCommitVisible` or `onPageFinished`, 0 of 10 (measured on an API 37 emulator). Wait for one of these.
- **[CN]** 对已经显示过页面的 WebView，在 `loadUrl` 之后立即调用 `evaluateJavascript`，回调 10 次丢失 10 次；在 `onPageStarted`、`onPageCommitVisible` 或 `onPageFinished` 之后调用，10 次丢失 0 次（API 37 模拟器实测）。请等这些回调之一。

## WebSocket

- **[EN]** (#80) WebSocket traffic does not go through `NSURLProtocol`, and its frames have no body to lose, so the
  library does not hook it. Hooking `window.WebSocket` and proxying it through the app would change its timing and is
  out of scope.
- **[CN]** （#80）WebSocket 不经过 `NSURLProtocol`，也不存在 body 丢失问题，本库不 hook 它。

## App Store review / 审核

- **[EN]** (#77) This package can use private WebKit API, and each use has a switch that is off by default:
  - `WKBrowsingContextController` and `registerSchemeForCustomProtocol:` are gone (removed with the NSURLProtocol road);
  - `_removeAllItems` / `_clear` on the back-forward list (web view pool, issue #78) and `_userAgent` (the user
    agent for `cylConfigCustomUA(.append)`): only with `WKWebView.cylAllowsPrivateWebKitAPI = true` (new on
    2026-12-13; before, these three were called without a switch). With the switch off the pool hands out only the
    web views it made ahead (a web view that has shown a page is not reused, because its back list cannot be emptied
    with public API), and the user agent is read with JavaScript.
  App Store Review Guideline 2.5.1 forbids non-public API. The names are written out in full (the split strings of
  the Objective-C code are gone, because hiding private API is treated more harshly than using it) and checked with
  `responds(to:)` before use. Upstream apps passed review with them, but review decisions can change: decide before
  you ship. If WebKit renames `_removeAllItems`, the call is skipped and the back list keeps the pool's placeholder
  page again.
- **[CN]** （#77）本包可以使用 WebKit 私有 API，每一处都有默认关闭的开关：
  - `WKBrowsingContextController` 与 `registerSchemeForCustomProtocol:` 已移除（随 NSURLProtocol 方案一起）；
  - 返回列表的 `_removeAllItems` / `_clear`（WebView 复用池，issue #78）与 `_userAgent`
    （`cylConfigCustomUA(.append)` 所需的 user agent）：仅在 `WKWebView.cylAllowsPrivateWebKitAPI = true` 时
    （2026-12-13 新增；此前这三处没有开关）。开关关闭时，复用池只发放提前创建的 WebView（展示过页面的 WebView
    不再复用，因为公开 API 无法清空其返回列表），user agent 改用 JavaScript 读取。
  App Store 审核指南 2.5.1 禁止使用非公开 API。名称已完整写出（去掉了 Objective-C 代码中的拆分字符串，因为隐藏私有
  API 比直接使用处理更严），并在调用前用 `responds(to:)` 检查。上游的 App 曾通过审核，但审核结果可能变化：发布前自行决定。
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
  `allowedOriginRules`. `.ajaxHook` is the only mode on iOS since iOS 17 (`.protocolHook` was removed); without the hook, WebKit applies CORS itself.
- **[CN]** `.ajaxHook` 模式（iOS）与 Android 原生 `ajax` 模块（`enableAjaxHook = true`）下，页面的 XMLHttpRequest 由原生
  代码发送，响应交回页面。自任务 25 起两者都遵循浏览器的源规则：只有 `withCredentials` 时才向其他源发送 cookie；发往其他源
  的非简单请求先由 `OPTIONS` 预检允许；其他源的应答需要 `Access-Control-Allow-Origin`；跨源重定向时去掉 `Authorization`；
  `arraybuffer` / `blob` 得到字节；`Set-Cookie` 不会提供给页面。对通过该模式读取其他源、而服务端没有 CORS 头的页面，这是
  破坏性变更。请求仍由原生代码在 WebKit 自身检查之外发送（差异见 [AjaxHook.md](AjaxHook.md) 的"限制"），因此只对 App
  信任的页面使用此模式，并用 `allowedOriginRules` 列出它们。iOS 17 起 iOS 只有 `.ajaxHook` 一种模式（`.protocolHook` 已删除）；不开启 hook 时由 WebKit 处理 CORS。

## Cookie sync limits / Cookie 同步的限制

- **[EN]** What WKWebView does not give an app: since iOS 11 a response's `Set-Cookie` header is hidden from the
  navigation delegate. The notes add that a `WKHTTPCookieStoreObserver` is told about the first HTML request only, not
  about Ajax responses or redirects; no test here checks that statement, and the core does not use the observer. It copies the web view's cookie store to
  `HTTPCookieStorage` when a navigation response is decided, hooks `document.cookie` (`enableCookieSetHook`,
  `enableCookieGetHook`), and, with the Ajax hook on, the requests are sent by the app, so their `Set-Cookie` is
  stored by `URLSession` directly. Session cookies are copied as they are. A cookie the page deleted is removed from
  the app's store only with `CYLWebViewCookieManager.removesCookiesMissingInWebView = true`.
- **[EN]** Which store is used (checked by `CYLWebViewControllerLoginRedirectTests`, 2026-12-13). Default mode, hook
  on: the app's `HTTPCookieStorage` is the only store that is read and written; the web view's own store is not
  written. When the hook is switched off, the app's cookies are copied to the web view's store once (asynchronous),
  because WebKit loads by itself from then on. `.ajaxHook` mode: WebKit loads pages with its own store, so a cookie
  that a native XMLHttpRequest received is written to both stores. `document.cookie = 'a=1'` without a path gets the
  directory of the page as its path, as in a browser (it was "/" before, which left two cookies of one name in the
  app after the next copy); a cookie set inside an iframe gets the host and directory of that iframe (the engine adds
  the frame's address to the message; before 2026-12-13 the top page's address was used). A copy between the two
  stores waits for WebKit at most `CYLWebViewCookieManager.cookieCopyTimeout` (5 seconds) and then calls its
  completion anyway, once: the notes report that WebKit's cookie callbacks sometimes never come.
- **[CN]** WKWebView 不提供给 App 的内容：自 iOS 11 起 navigation delegate 看不到响应的 `Set-Cookie`；
  笔记还提到 `WKHTTPCookieStoreObserver` 只在首个 HTML 请求时通知、Ajax 响应与重定向不通知；这里没有测试验证该说法，
  内核也不使用 observer：在决定
  navigation response 时把 WebView 的 cookie store 复制到 `HTTPCookieStorage`，hook `document.cookie`
  （`enableCookieSetHook`、`enableCookieGetHook`）；开启 Ajax hook 后请求由 App 发出，`Set-Cookie` 由 `URLSession`
  直接保存。Session cookie 原样复制。页面删除的 cookie 只有在 `CYLWebViewCookieManager.removesCookiesMissingInWebView = true`
  时才会从 App 的存储中删除。
- **[CN]** 使用哪个存储（由 `CYLWebViewControllerLoginRedirectTests` 验证，2026-12-13）。默认模式且 hook 开启：只读写 App 的
  `HTTPCookieStorage`，WebView 自己的存储不被写入。关闭 hook 时，App 的 cookie 会（异步）复制到 WebView 的存储一次，
  因为此后由 WebKit 自己加载。`.ajaxHook` 模式：页面由 WebKit 用自己的存储加载，因此原生 XMLHttpRequest 收到的 cookie
  会同时写入两个存储。未指定 path 的 `document.cookie = 'a=1'` 以页面所在目录为 path，与浏览器一致（此前为 "/"，
  下一次复制后 App 中会出现两个同名 cookie）；iframe 内设置的 cookie 使用该 iframe 的主机与目录（engine 把 frame 的地址
  写入消息；2026-12-13 之前使用的是顶层页面的地址）。两个存储之间的复制最多等待 WebKit
  `CYLWebViewCookieManager.cookieCopyTimeout`（5 秒），之后仍会调用 completion，且只调用一次：笔记提到 WebKit 的
  cookie 回调有时不会到来。
- **[EN]** Android and HarmonyOS have one cookie store for the app and the web view (`CookieManager`,
  `WebCookieManager`), so nothing has to be synced. The Android native `ajax` module writes the cookies it receives to
  `CookieManager` and flushes them to disk.
- **[CN]** Android 与 HarmonyOS 中 App 与 WebView 共用一个 cookie 存储（`CookieManager`、`WebCookieManager`），无需同步。
  Android 原生 `ajax` 模块把收到的 cookie 写入 `CookieManager` 并立即落盘。
- **[EN]** Android: a cookie received by a native request is on disk at once (`CookieManager.flush()`): it survived
  a killed process, and a cookie that was not flushed did not (`scripts/android-cookie-restart-test.sh`; a device
  reboot was not tried).
- **[CN]** Android：原生请求收到的 Cookie 立即落盘（`CookieManager.flush()`）：进程被杀死后仍然存在，而未 flush 的 Cookie 丢失
  （`scripts/android-cookie-restart-test.sh`；未试过设备重启）。

## Single sign-on pages / 单点登录页面

- **[EN]** A login that jumps through several hosts depends on every cookie of every hop. Replayed by
  `CYLWebViewControllerLoginRedirectTests` (both hook modes, redirect status 301 / 302 / 303 / 307 / 308): the app's
  site redirects to the identity provider on another host, the login form answers with a redirect back that sets an
  HttpOnly cookie for the path `/idp/`, one for `/`, one with `Secure` and an `Expires` date, and a later request to
  the identity provider must carry them. Two defects were found and fixed on 2026-12-13:
  - the `Cookie` header written for the first URL stayed on the redirected request, so a cookie of the identity
    provider was sent to the app's site, and the hop after a redirect carried the old header instead of the cookies
    that the redirect had just set. The header is now written again for the new URL at every hop;
  - in the `.ajaxHook` mode a login sent by XMLHttpRequest left its cookies in the app's store only, so the next page
    load (WebKit's own) went out without them. They are now also written to the web view's store.
  Also checked: a cookie for `/idp` and one for `/idp/` both go to `/idp/login`; HttpOnly cookies are not in
  `document.cookie`; a `Secure` cookie is not sent over http. For https, a test checks the place where the library
  writes the `Cookie` header: an https URL gets the `Secure` cookie, an http URL does not, and two cookies of one
  name (paths `/` and `/idp`) both go to `/idp/login`, the longer path first, which is why a header can show one name
  twice. Not done: a login over real TLS (the test server has none), and the failing variant of the note itself,
  which needs the original login system. If a login still fails with the hook on, load it in a web view whose engine has
  `enableAjaxHook = false`: WebKit then does the whole login itself.
- **[CN]** 在多个域名之间跳转的登录依赖每一跳的全部 cookie。`CYLWebViewControllerLoginRedirectTests` 重放了该流程
  （两种 hook 模式，重定向状态码 301 / 302 / 303 / 307 / 308）：业务站点重定向到另一个主机上的身份提供方，登录表单以重定向作答，
  并在该重定向上设置 path 为 `/idp/` 的 HttpOnly cookie、path 为 `/` 的 cookie、带 `Secure` 与 `Expires` 的 cookie，
  之后访问身份提供方的请求必须带上它们。2026-12-13 发现并修复了两个缺陷：
  - 按第一个 URL 写入的 `Cookie` 头被留在重定向后的请求上：身份提供方的 cookie 被发给了业务站点，重定向后的下一跳带的是旧请求头，
    而不是重定向刚设置的 cookie。现在每一跳都按新 URL 重新写入；
  - `.ajaxHook` 模式下用 XMLHttpRequest 发送的登录，其 cookie 只进入 App 的存储，下一次页面加载（由 WebKit 完成）不带它们。
    现在同时写入 WebView 的存储。
  同时验证：`/idp` 与 `/idp/` 的 cookie 都会发往 `/idp/login`；HttpOnly cookie 不出现在 `document.cookie` 中；`Secure` cookie
  不会经 http 发送。对于 https，有测试检查本库写入 `Cookie` 头的位置：https URL 会带上 `Secure` cookie，http URL 不会；
  同名的两个 cookie（path 为 `/` 与 `/idp`）都会发往 `/idp/login`，path 较长的在前，这就是请求头中同一名称出现两次的原因。
  未完成：真实 TLS 下的登录（测试服务没有 TLS），以及笔记自身的失败变体（需要原登录系统）。若开启 hook 后登录仍失败，请在
  `enableAjaxHook = false` 的 WebView 中加载：整个登录由 WebKit 自行完成。

## White screen / 白屏

- **[EN]** A page turns white when the system ends the web content process, often while the app is in the background.
  iOS: WebKit loads the page again by itself when the navigation delegate does not implement
  `webViewWebContentProcessDidTerminate:`; this also holds for `CYLWebView` (a test kills the process and sees the
  page requested again). A delegate that implements the callback has taken the job: call `webView.reload()` there
  (a test kills the process, sees the delegate called once and no reload by WebKit, then reloads).
  Android: `CYLWebViewClient` handles `onRenderProcessGone`, so the app is not ended. Such a WebView cannot be used
  again (`CYLWebView.isRenderProcessGone`). `CYLWebViewContainer` destroys it, makes a new one in its place and loads
  the address that was shown (`renderProcessRebuildCount`; a second loss within 10 seconds shows the error page with
  its retry button instead); `CYLWebViewPool` never keeps or hands out such a web view. With a `CYLWebView` of your
  own, set `onRenderProcessGone` and replace the web view there; without a listener it is removed from its parent.
  iOS, since 2026-12-13 (second pass): `CYLWebView` takes `webViewWebContentProcessDidTerminate:` itself, marks the
  web view `cylInvalid` (the pool then neither takes it back nor hands it out; before, the flag was only read and
  never set) and loads the page again unless the real delegate implements the callback. Tests: the process of a web
  view that is not on screen ends between the background and foreground notifications, and the page is there when
  the web view is shown again; a web view that waits in the pool and loses its process is not handed out. What the
  tests cannot do is let the system itself end the process of a suspended app; they end it with SIGKILL.
- **[CN]** 系统结束 Web 内容进程时页面会变白，常见于 App 处于后台期间。iOS：navigation delegate 未实现
  `webViewWebContentProcessDidTerminate:` 时 WebKit 会自行重新加载，`CYLWebView` 同样如此（有测试：杀掉进程后页面被再次请求）。
  实现了该回调的 delegate 即接管了这件事：请在其中调用 `webView.reload()`
  （有测试：杀掉进程后 delegate 收到一次回调、WebKit 不再自行刷新，随后手动 reload）。Android：`CYLWebViewClient` 处理
  `onRenderProcessGone`，App 不会被结束；该 WebView 已不可再用（`CYLWebView.isRenderProcessGone`）。`CYLWebViewContainer`
  会销毁它，在原位新建一个并加载原先显示的地址（`renderProcessRebuildCount`；10 秒内再次退出则改为显示带重试按钮的错误页）；
  `CYLWebViewPool` 不会保留或发放这样的 WebView。自行使用 `CYLWebView` 时，请设置 `onRenderProcessGone` 并在其中更换
  WebView；未设置监听时它会被从父视图移除。iOS 自 2026-12-13（第二轮）起：`CYLWebView` 自己接收
  `webViewWebContentProcessDidTerminate:`，把 WebView 标记为 `cylInvalid`（复用池因此既不收回也不发放它；此前该标志
  只被读取、从未被设置），并在真实 delegate 未实现该回调时重新加载页面。测试：不在屏幕上的 WebView 的进程在进入后台与
  回到前台的通知之间结束，WebView 再次显示时页面已恢复；在复用池中等待时失去进程的 WebView 不会被发放。测试无法做到的是
  让系统自己结束被挂起 App 的进程；测试用 SIGKILL 结束它。
- **[EN]** Flutter and React Native (Android): after a lost render process the container makes a new web view and
  the package puts its modules and callbacks on it again (before 2026-12-13 they stayed on the first web view, so
  the recovered page could not reach them). Run on an emulator with a killed render process.
- **[CN]** Flutter 与 React Native（Android）：渲染进程丢失后容器新建 WebView，包会把自己的模块与回调重新放到新 WebView 上
  （2026-12-13 之前它们只在第一个 WebView 上，恢复后的页面调不到）。已在模拟器上杀死渲染进程运行。

## Content height / 内容高度

- **[EN]** The library has no height API; it is the hosting screen's job. Three ways, all checked by tests on iOS
  and on a real Android WebView (2026-12-13):
  - Native. iOS: observe `scrollView.contentSize` (`webView.scrollView.observe(\.contentSize)`); it follows the page
    as it grows; the web view must be in a window. Android: `webView.contentHeight` (CSS pixels; times the display
    density for view pixels), read when needed: there is no observer, and right after the load it can still be the old
    value. HarmonyOS (run once on an emulator, 2026-12-13: 3000 for a page 3000 px high at `onPageEnd`, but 1811 for a short page, which is not its content height; `FIT_CONTENT` was not run): `WebviewController.getPageHeight()`, or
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
    （CSS 像素，乘以屏幕密度得到视图像素），需要时读取：没有观察者，刚加载完时可能还是旧值。HarmonyOS（2026-12-13 在模拟器上运行过一次：3000 px 高的页面在 `onPageEnd` 时为 3000，短页面为 1811，并非其内容高度；`FIT_CONTENT` 未运行）：
    `WebviewController.getPageHeight()`，或在 `Web` 组件上使用 `.layoutMode(WebLayoutMode.FIT_CONTENT)`。
  - 由页面上报，各平台写法相同：在页面中用 `ResizeObserver` 调用
    `CYLJSBridge.call('page', 'height', { height: document.documentElement.scrollHeight })`，App 注册 `page` 模块。
    Flutter 与 React Native 用该值设置视图高度。
  - 页面加载完成时用脚本读一次（`document.documentElement.scrollHeight`）：页面一变高就过期。（此处旧文称含 iframe 的页面
    可能收不到加载回调：测试表明 `didFinish` 会到来。）
  - 三种做法共同的限制：iframe 自身文档增加的高度不计入页面高度；页面比视图矮时得到的是视图的高度。
  - iOS 上 iframe 导航的判断：`navigationAction.targetFrame?.isMainFrame == false` 且 `navigationAction.sourceFrame.isMainFrame`。
    返回上一页后把内容偏移移动 1 pt 的做法已不需要。
- **[EN]** Flutter and React Native: the page reports `document.documentElement.scrollHeight` from a
  `ResizeObserver` to a module (`Example-Shared/web/height.html`, method `demo.contentHeight`); the Dart or
  JavaScript module receives the number in CSS px (3000, then 4500 after the page grew; API 35 emulator).
- **[CN]** Flutter 与 React Native：页面通过 `ResizeObserver` 把 `document.documentElement.scrollHeight` 报告给模块
  （`Example-Shared/web/height.html`，方法 `demo.contentHeight`）；Dart 或 JavaScript 模块收到以 CSS px 为单位的数值
  （API 35 模拟器上为 3000，页面增高后为 4500）。

## Prefetch / 预取

- **[EN]** Measured on the iOS 26.5 simulator (test `testWhatWebKitDoesWithPrefetchAndPreloadLinks`): WebKit
  ignores `<link rel="prefetch">` (no request), and fetches `<link rel="preload" as="script">`. So a preloader page
  for iOS should use `rel="preload"` or simply include the resources. The earlier text of this entry ("prefetch
  warms the cache", "the preloader page and the resources must have the same origin") repeated the note without a
  test and is withdrawn.
- **[EN]** What the library offers since 2026-12-13:
  - `CYLWebViewPreloader.shared.preload(urls) { loaded in }` loads each URL (a preloader page or the page itself) in
    a hidden web view and releases it; responses the server lets the cache keep are then served without a request
    (test: the first real page gets a `max-age` script with no second request). It does nothing for responses
    without caching headers, for requests with a body, or for web views with a non-default data store. Whether to
    call it and with which URLs is the app's decision (its own switch, a list from its server).
  - `CYLWebViewPreloader.shared.prerender(request, webViewClass:configure:)` renders a page off screen in a pool web
    view; `takePrerenderedWebView(for:holder:)` hands it out once, loaded (test: showing it sends no request).
  - the pool: the first page of a new `CYLWebView` finished after 431 to 462 ms, of a web view the pool had made
    ahead after 21 to 25 ms (five runs each, local page, iOS 26.5 simulator on an Apple silicon Mac; test
    `testFirstPageTimeWithAndWithoutThePool`). The numbers are for this machine; the order of the difference is the
    cost of starting the web content process.
  - `Cache-Control`: a `max-age` resource is not requested again, so the app cannot intercept it; a `no-cache`
    resource is requested (revalidated) every time (test `testNoCacheResourcesAreRequestedEveryTimeAndCachedOnesAreNot`).
- **[CN]** iOS 26.5 模拟器实测（测试 `testWhatWebKitDoesWithPrefetchAndPreloadLinks`）：WebKit 忽略
  `<link rel="prefetch">`（不发请求），会获取 `<link rel="preload" as="script">`。因此 iOS 的预加载页应使用
  `rel="preload"`，或直接引用资源。本条目此前的文字（“prefetch 可以预热缓存”“预加载页与资源必须同源”）只是复述笔记、
  没有测试，现已撤回。
- **[CN]** 自 2026-12-13 起本库提供：
  - `CYLWebViewPreloader.shared.preload(urls) { loaded in }`：在隐藏的 WebView 中依次加载每个 URL（预加载页或页面本身）
    后释放；服务端允许缓存的响应之后无需请求即可得到（测试：首个真实页面拿到带 `max-age` 的脚本，没有第二次请求）。
    对没有缓存头的响应、带 body 的请求、使用非默认数据存储的 WebView 无效。是否调用、用哪些 URL 由 App 决定
    （自己的开关、服务端下发的列表）。
  - `CYLWebViewPreloader.shared.prerender(request, webViewClass:configure:)`：在复用池的 WebView 中离屏渲染页面；
    `takePrerenderedWebView(for:holder:)` 只发放一次，且已加载完成（测试：展示它不会发出请求）。
  - 复用池：新建 `CYLWebView` 的首个页面在 431～462 ms 后完成，复用池提前创建的 WebView 为 21～25 ms
    （各 5 次，本地页面，Apple 芯片 Mac 上的 iOS 26.5 模拟器；测试 `testFirstPageTimeWithAndWithoutThePool`）。
    数值只代表这台机器；差距的量级即启动 WebContent 进程的开销。
  - `Cache-Control`：带 `max-age` 的资源不会再次请求，App 也就无从拦截；带 `no-cache` 的资源每次都会请求（重新校验）
    （测试 `testNoCacheResourcesAreRequestedEveryTimeAndCachedOnesAreNot`）。
- **[EN]** Android: `CYLWebViewPreloader.preload` opens preloader pages in a hidden web view and destroys it; in the
  next process the real page got the script from the HTTP cache (0 requests). It does not help answers that cannot
  be cached. `CYLWebViewPreloader.prerender` loads one page in a hidden web view of the pool and
  `takePrerenderedWebView` hands it out loaded (the page's scripts run while it is hidden). On WebView 124 a page of another site also got the cached script; keep the
  preloader page and the real page on one site anyway. Measured on the API 35 emulator: the first web view of a
  process takes 210–302 ms to create, later ones 11–25 ms, a prepared one is taken in 0–1 ms; the first page finishes
  in 338–578 ms cold and 107–135 ms with a prepared web view.
- **[CN]** Android：`CYLWebViewPreloader.preload` 在隐藏的 WebView 中打开预加载页后销毁；下一个进程中正式页面从 HTTP 缓存取得脚本
  （0 次请求）。对不可缓存的应答无效。`CYLWebViewPreloader.prerender` 在取自复用池的隐藏 WebView 中加载一个页面，
  `takePrerenderedWebView` 交出已加载好的 WebView（页面脚本在隐藏期间就会运行）。在 WebView 124 上，另一个站点的页面同样拿到了缓存的脚本；但仍建议让预加载页与正式
  页面同站。API 35 模拟器实测：进程中首个 WebView 创建耗时 210–302 ms，之后为 11–25 ms，取出提前创建的只需 0–1 ms；首个页面加载完成
  冷启动为 338–578 ms，使用提前创建的 WebView 为 107–135 ms。
- **[EN]** Flutter (`useWebViewPool`) and React Native (`CYLWebViewHost.usesWebViewPool`) take their web view from
  the core pool on Android. Their iOS sides are not written.
- **[CN]** Flutter（`useWebViewPool`）与 React Native（`CYLWebViewHost.usesWebViewPool`）在 Android 上从核心复用池取 WebView。
  两者的 iOS 侧尚未编写。
- **[EN]** Flutter and React Native can show a page that was loaded off screen (Android). Flutter:
  `await CYLWebViewPreloader.prerender(url)`, then `CYLWebView(usePrerenderedPage: true)` whose controller loads the
  same address. React Native: `CYLWebViewHost.usesPrerenderedPages = true` and the host calls
  `CYLWebViewPreloader.prerender(context, url)`. The page is not requested again. It is used only when the view's
  configuration and `CYLWebViewPool.config` have the same `allowedOriginRules`, `requiresOriginScoping`, `enableAjaxHook`,
  `ajaxSameSiteHosts`, `ajaxMaxResponseBytes` and `ajaxConnectionFactory` (the same object). The page runs before modules are
  registered, so a page that calls a module while it loads must call it again.
- **[CN]** Flutter 与 React Native 可以显示离屏加载好的页面（Android）。Flutter：`await CYLWebViewPreloader.prerender(url)`，然后使用
  `CYLWebView(usePrerenderedPage: true)` 并由其 controller 加载同一地址。React Native：设置
  `CYLWebViewHost.usesPrerenderedPages = true`，宿主调用 `CYLWebViewPreloader.prerender(context, url)`。页面不会再次请求。
  仅当视图的配置与 `CYLWebViewPool.config` 的 `allowedOriginRules`、`requiresOriginScoping`、`enableAjaxHook`、`ajaxSameSiteHosts`、`ajaxMaxResponseBytes`、`ajaxConnectionFactory` 都相同（最后一项为同一对象）时才使用。页面在模块注册之前就已运行，因此加载过程中调用模块的
  页面需要重新调用。

## Camera and microphone / 摄像头与麦克风

- **[EN]** A page that calls `getUserMedia` makes WebKit ask its UI delegate (iOS 15 and later). `CYLWebView` is its
  own UI delegate: with `mediaCapturePermissionHandler` nil (the default) it answers `.prompt`, so the system asks
  the user as in a plain `WKWebView`; set the handler to decide in the app, for example grant only your own origins
  (test `testThePermissionHandlerDecidesAMediaCaptureRequest`: the handler is called with the origin and the type,
  and its denial reaches the page as `NotAllowedError`). The app still needs `NSCameraUsageDescription` /
  `NSMicrophoneUsageDescription`. Android: `CYLWebChromeClient.onPermissionRequest`, see the Android package's
  README.
- **[CN]** 页面调用 `getUserMedia` 时，WebKit 会询问 UI delegate（iOS 15 及以上）。`CYLWebView` 是自己的 UI delegate：
  `mediaCapturePermissionHandler` 为 nil（默认）时应答 `.prompt`，由系统询问用户，与普通 `WKWebView` 相同；设置该 handler
  后由 App 决定，例如只允许自有来源（测试 `testThePermissionHandlerDecidesAMediaCaptureRequest`：handler 收到来源与类型，
  其拒绝以 `NotAllowedError` 传达给页面）。App 仍需声明 `NSCameraUsageDescription` / `NSMicrophoneUsageDescription`。
  Android：`CYLWebChromeClient.onPermissionRequest`，见 Android 包的 README。
- **[EN]** Android: a page that asks for the camera or microphone is refused by default; override
  `onPermissionRequest` of `CYLWebChromeClient` or `CYLWebViewContainer` to grant (the Flutter widget forwards to the
  same hook).
- **[CN]** Android：页面请求摄像头或麦克风时默认拒绝；重写 `CYLWebChromeClient` 或 `CYLWebViewContainer` 的
  `onPermissionRequest` 以授权（Flutter 的 widget 转发到同一个入口）。

## Downloads / 下载

- **[EN]** Downloads are not supported: none of the libraries handles a download that a page starts.
  - iOS: a download that a page starts is not handled.
  - Android: a download that a page starts is not handled.
  - HarmonyOS: a download that a page starts is not handled.
  - Flutter: a download that a page starts is not handled.
  - React Native: a download that a page starts is not handled.
  - WeChat Mini Program: a download that a page starts is not handled.
- **[CN]** 不支持下载：各库都不处理页面发起的下载。
  - iOS：不处理页面发起的下载。
  - Android：不处理页面发起的下载。
  - HarmonyOS：不处理页面发起的下载。
  - Flutter：不处理页面发起的下载。
  - React Native：不处理页面发起的下载。
  - 微信小程序：不处理页面发起的下载。

## Debugging a page / 调试页面

- **[EN]** Web inspector: iOS 16.4 and later, set `webView.isInspectable = true` (the library does not set it; do it
  in debug builds), then Safari's Develop menu shows the page; Android, `WebView.setWebContentsDebuggingEnabled(true)`
  and `chrome://inspect`. Packet capture: with the Ajax hook on, the page's requests are sent by the app with a
  default `URLSession` configuration, so a proxy set in the system settings sees them like any other request of the
  app. `console` is not hooked and not part of the bridge's message queue: the web inspector shows the page's log
  lines as usual. HTTPDNS: set `CYLJSBridgeConfig.ajaxDelegateManager`; it gets every intercepted request and sends
  it with the app's own network code, which is where the host is resolved (test
  `testTheNetworkLibraryDelegateSendsTheRequest`; redirects are then followed by that code, see the protocol's
  comment). To keep the built-in path (redirects of issue #66, cookie sync) and only change the network stack under
  it, set `CYLJSBridgeConfig.sessionConfigurationHandler` instead, for example to install Cronet into the shared
  session's configuration (test `testTheSessionConfigurationHandlerCustomizesTheSharedSession`).
  Android: `CYLJSBridgeXMLHttpRequest` has the matching hook, see the package's README.
- **[CN]** Web 检查器：iOS 16.4 及以上设置 `webView.isInspectable = true`（本库不会设置，请在 Debug 构建中自行设置），
  之后 Safari 的“开发”菜单可看到页面；Android 调用 `WebView.setWebContentsDebuggingEnabled(true)` 并打开
  `chrome://inspect`。抓包：开启 Ajax hook 后页面请求由 App 用默认 `URLSession` 配置发出，系统设置中的代理可以像抓取 App
  其他请求一样看到它们。`console` 未被 hook，也不在 bridge 的消息队列中：Web 检查器照常显示页面日志。
  HTTPDNS：设置 `CYLJSBridgeConfig.ajaxDelegateManager`，它会拿到每个被拦截的请求并用 App 自己的网络代码发送，
  主机解析即在其中完成（测试 `testTheNetworkLibraryDelegateSendsTheRequest`；此时重定向由该网络代码跟随，
  见协议的注释）。若要保留内置路径（issue #66 的重定向处理、Cookie 同步），只替换其下的网络栈，改为设置
  `CYLJSBridgeConfig.sessionConfigurationHandler`，例如把 Cronet 装入共享 session 的配置（测试
  `testTheSessionConfigurationHandlerCustomizesTheSharedSession`）。Android：`CYLJSBridgeXMLHttpRequest` 有对应的接入点，见该包的 README。
- **[EN]** Android HTTPDNS: `CYLJSBridgeAjaxConnectionFactory` (`CYLJSBridgeConfig.ajaxConnectionFactory`) opens
  every hop of a native request, and each preflight. For https to an IP address the app sets SNI and host name verification itself.
- **[CN]** Android HTTPDNS：`CYLJSBridgeAjaxConnectionFactory`（`CYLJSBridgeConfig.ajaxConnectionFactory`）为原生请求的每一跳
  打开连接，每个预检也一样。对 IP 发起 https 时，SNI 与主机名校验由 App 自行设置。

- **[EN]** Android: requests that the Ajax hook sends (`enableAjaxHook`) do not use the host mapping by default: they use the system DNS
  unless the app sets `CYLJSBridgeConfig.ajaxConnectionFactory`. On iOS the built-in session of hooked requests follows the mapping.
- **[CN]** Android：Ajax hook 发出的请求（`enableAjaxHook`）默认不使用主机映射：除非 App 设置 `CYLJSBridgeConfig.ajaxConnectionFactory`，
  否则使用系统 DNS。iOS 上被 hook 请求的内置 session 遵循该映射。

## User agent / 用户代理

- **[EN]** To read the user agent without an asynchronous script call: iOS, set `customUserAgent` yourself (then you
  know it); there is no public synchronous getter for the default value, so read `navigator.userAgent` once by script
  and keep it. The core's `cylConfigCustomUA(.append)` does that since 2026-12-13: it reads `navigator.userAgent` in
  a web view of its own and registers "<system> <custom>" a moment later (the new variant with `completion` tells
  when, and with which string); only with `WKWebView.cylAllowsPrivateWebKitAPI = true` does it use the private
  `_userAgent` and register at once. When the system value cannot be read nothing is registered (before, " <custom>"
  alone became the whole user agent). Android,
  `WebSettings.getDefaultUserAgent(context)` or `webView.settings.userAgentString`; HarmonyOS,
  `WebviewController.getUserAgent()`.
- **[CN]** 不通过异步脚本读取 UA：iOS 自行设置 `customUserAgent`（即已知）；默认值没有公开的同步读取接口，请用脚本读取一次 `navigator.userAgent`
  并保存。内核的 `cylConfigCustomUA(.append)` 自 2026-12-13 起即如此：在自己创建的 WebView 中读取 `navigator.userAgent`，
  稍后注册 "<系统> <自定义>"（带 `completion` 的新方法会告知时机与字符串）；只有设置
  `WKWebView.cylAllowsPrivateWebKitAPI = true` 时才使用私有的 `_userAgent` 并立即注册。读不到系统值时不注册任何内容
  （此前会把 " <自定义>" 注册成完整的 user agent）。Android 使用 `WebSettings.getDefaultUserAgent(context)` 或 `webView.settings.userAgentString`；HarmonyOS 使用
  `WebviewController.getUserAgent()`。

## WKWebView processes and why a request body is lost / WKWebView 的进程与请求 body 丢失

- **[EN]** Source: the owner's Q&A of 2026-12-13, recorded as given; not verified here against WebKit source or on
  every iOS version.
- **[EN]** Is a WKWebView a separate process from the app? Yes. WebKit runs three kinds of process: Network, Storage
  and WebContent. Network and Storage are shared, independent processes. WebContent is one process per web view: an app
  with several web views has several WebContent processes, so one web view that crashes does not take the others down.
  Network traffic is therefore also done in a separate process, not inside the app.
- **[EN]** Can `NSURLProtocol` intercept it, and does it run in the app process? Normally every WebContent request goes
  to the Network process, which has its own URL protocol interception. When your app registers an `NSURLProtocol` for
  WKWebView through the private API (`cyl_registerScheme:`), the Network process forwards those requests to the
  matching `NSURLProtocol` in the app process. The response goes back the same way, the same road in reverse.
- **[EN]** Why is the body lost? On this road the request body does not arrive in the app process, so an
  `NSURLProtocol` sees POST requests without it. This is why the library hooks Ajax / Fetch / form bodies in the page
  and sends them through the bridge (history: the road removed in the iOS 17 change; see "Request bodies" above).
- **[EN]** Does `WKURLSchemeHandler` lose the body too? Also, but in fewer scenarios: it is better than
  `NSURLProtocol` and its range of use is wider. It is not free of the loss.
- **[CN]** 来源：负责人 2026-12-13 的问答，按原意记录；未在此处对照 WebKit 源码或各 iOS 版本验证。
- **[CN]** WKWebView 跟 App 是独立进程吗？是。WebKit 主要有三类进程：Network、Storage 与 WebContent。Network 和
  Storage 是共享的独立进程；WebContent 是每个 WKWebView 一个进程，一个 App 有多个 WebView 就有多个 WebContent
  进程，所以一个 WebView 崩溃不会影响其他 WebView。网络通信也在单独的进程里完成，而不在 App 进程内。
- **[CN]** `NSURLProtocol` 能拦截吗，它在 App 进程内吗？通常所有 WebContent 的请求都发给 Network 进程处理，Network
  进程本身带有 URLProtocol 拦截。如果 App 通过私有 API（`cyl_registerScheme:`）为 WKWebView 注册了 `NSURLProtocol`，Network
  进程会把请求转发到 App 进程里对应的 `NSURLProtocol`；响应结果原路返回。
- **[CN]** 为什么会丢 body？在这条路径上，请求 body 不会传到 App 进程，`NSURLProtocol` 看到的 POST 请求没有 body。所以本库在页面里
  hook Ajax / Fetch / 表单的 body，再通过 bridge 发送（历史说明：这是 iOS 17 改造中移除的方案；见上文“请求 body”）。
- **[CN]** `WKURLSchemeHandler` 也会丢 body 吗？也会，但场景更少，比 `NSURLProtocol` 好一些，可用范围也更广；不是完全不丢。

## Questions from the talk / 分享答疑

- **[EN]** Many bridge methods: group them in modules (`moduleName`, one method per call, one parameter object); a
  page calls `CYLJSBridge.call(module, method, params)`. Web views in list cells: take them from the web view pool and
  give them back when the cell goes away; the pool clears the page and its state (page, history, `sessionStorage`,
  modules), so old content does not show in the next cell (tested on both platforms:
  `testAWebViewTakenAgainFromThePoolIsClean`, `aWebViewGivenBackComesOutClean`; `localStorage` and cookies are kept).
  A screenshot made by the page: send the image data through a bridge module; a page cannot hand a file
  path to native code. Another rendering engine or server-side rendering is outside this library.
- **[CN]** 大量 bridge 方法：按模块组织（`moduleName`，每次调用一个方法、一个参数对象），页面调用
  `CYLJSBridge.call(module, method, params)`。列表 cell 中的 WebView：从复用池取出，cell 消失时归还；复用池会清理页面及其状态（页面、历史、`sessionStorage`、模块），
  旧内容不会出现在下一个 cell（两端均有测试：`testAWebViewTakenAgainFromThePoolIsClean`、`aWebViewGivenBackComesOutClean`；
  `localStorage` 与 cookie 会保留）。页面生成的截图：通过 bridge 模块传递图片数据；页面无法把文件路径交给原生代码。更换渲染引擎或
  服务端渲染不属于本库范围。
