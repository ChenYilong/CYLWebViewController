# Changelog

## Unreleased
- **[EN]** FIX: a prerendered web view that was taken or discarded is released at once, not after `prerenderLifetime`.
- **[CN]** FIX：已取走或丢弃的预渲染 WebView 立即释放，不再等到 `prerenderLifetime` 之后。
- **[EN]** iOS: `CYLWebViewPreloader.prerender` returns Bool; new `discardPrerenderedPages()` and `CYLWebBrowserViewController.showLoadedPage(_:)`.
- **[CN]** iOS：`CYLWebViewPreloader.prerender` 返回 Bool；新增 `discardPrerenderedPages()` 与 `CYLWebBrowserViewController.showLoadedPage(_:)`。
- **[EN]** FIX: a prerendered `CYLWebView` taken from the preloader (or expired) no longer loses its navigation delegate.
- **[CN]** FIX：从预加载器取出（或过期）的预渲染 `CYLWebView` 不再丢失 navigation delegate。
- **[EN]** iOS local server: `allowedHosts` (other `Host` names get a 403; off by default) and `addExampleRoutes()`, which the demo now uses.
- **[CN]** iOS 本地服务器：新增 `allowedHosts`（其他 `Host` 名返回 403，默认关闭）与 `addExampleRoutes()`，演示 App 现使用它。
- **[EN]** iOS: `CYLWebHostMapping.connectTimeout` (seconds, default 10).
- **[CN]** iOS：`CYLWebHostMapping.connectTimeout`（秒，默认 10）。
- **[EN]** iOS: `engine.config.ajaxSameSiteHosts` and `engine.config.ajaxMaxResponseBytes` set the two Ajax hook values for one web view; unset, the static values apply as before.
- **[CN]** iOS：`engine.config.ajaxSameSiteHosts` 与 `engine.config.ajaxMaxResponseBytes` 为单个 WebView 设置这两项 Ajax hook 值；未设置时仍用静态值。
- **[EN]** iOS: a page without a tab bar and its events, for embedding: `CYLWebBrowserViewController` has `showsTabBar`, `showsAddressBar`, `showsSuggestions`, `allowsPullToRefresh`, `searchesTypedText`, `addressBarTapHandler`, `pageEventHandler` (`CYLWebPageEvent`), `loadPage(_:)`, `submitAddress(_:)`, `goBackInPage()`, `reloadPage()`, `stopLoadingPage()`. Defaults are unchanged.
- **[CN]** iOS：用于嵌入的无 TabBar 页面及其事件：`CYLWebBrowserViewController` 新增 `showsTabBar`、`showsAddressBar`、`showsSuggestions`、`allowsPullToRefresh`、`searchesTypedText`、`addressBarTapHandler`、`pageEventHandler`（`CYLWebPageEvent`）、`loadPage(_:)`、`submitAddress(_:)`、`goBackInPage()`、`reloadPage()`、`stopLoadingPage()`。默认行为不变。
- **[EN]** iOS: modules made from closures (`CYLJSBridgeModuleRegister.registerModule(name:methods:mapper:handler:)`, `unregisterClosureModule(name:)`), and a ready flag reset per page (`CYLJSBridgeEngine.isPageBridgeReady`, `pageBridgeReadyCallback`).
- **[CN]** iOS：以闭包创建的模块（`CYLJSBridgeModuleRegister.registerModule(name:methods:mapper:handler:)`、`unregisterClosureModule(name:)`），以及按页面重置的就绪标志（`CYLJSBridgeEngine.isPageBridgeReady`、`pageBridgeReadyCallback`）。
- **[EN]** **Behaviour change**, iOS: a call with a callback that cannot be done is answered with {error, message}; check data.error, an answer alone no longer means that the method exists.
- **[CN]** **行为变化**（iOS）：无法完成的带回调调用现在会得到 {error, message} 应答；请检查 data.error，仅收到应答不再表示方法存在。
- **[EN]** iOS: page rules of the Ajax hook and of the cookie hooks match an IPv6 host written with brackets, and a rule that is only a scheme matches an address without a host.
- **[CN]** iOS：Ajax hook 与 cookie hook 的页面规则可匹配带方括号的 IPv6 主机；仅含协议的规则可匹配没有主机的地址。
- **[EN]** iOS: `ajaxHookEventHandler` has a new event, `requestFinished`, for a hooked request that got an answer (method, final url, status, size, time; on the main thread). A request ends in exactly one of `requestFinished` and `requestFailed`, also one refused by CORS; one the page aborted reports nothing. A Swift `switch` over the event needs the new case.
- **[CN]** iOS：`ajaxHookEventHandler` 新增事件 `requestFinished`，用于得到应答的被 hook 请求（method、最终 url、status、size、time；在主线程）。一个请求恰好以 `requestFinished` 与 `requestFailed` 之一结束，被 CORS 拒绝的请求也是；被页面中止的请求不上报。对该事件做 `switch` 的 Swift 代码需要处理新的 case。
- **[EN]** iOS: page rules of the Ajax hook and of the cookie hooks switch the page on screen when a page commits, so a link that is cancelled or fails before that leaves the shown page as it was. An app with its own web view also calls `pageCommitted(forPageURL:)` from `webView(_:didCommit:)`.
- **[CN]** iOS：Ajax hook 与 cookie hook 的页面规则在页面提交时切换屏幕上的页面，因此在此之前被取消或失败的链接不改变当前页面。使用自己 web view 的 App 还需在 `webView(_:didCommit:)` 中调用 `pageCommitted(forPageURL:)`。
- **[EN]** iOS: page rules judge a `blob:` address by the address inside it.
- **[CN]** iOS：页面规则按 `blob:` 地址内部的地址判断。
- **[EN]** iOS: a call whose module or method name is empty is answered with `moduleNotFound`, like one without the name; a call with an empty `callbackId` gets no answer.
- **[CN]** iOS：模块名或方法名为空的调用与缺少名称一样，以 `moduleNotFound` 应答；`callbackId` 为空的调用不应答。
- **[EN]** iOS: `CYLWebBrowserViewController` has `keepsServerErrorPage` (default false): a 401, 403 or 404 keeps the server's page, which counts as loaded; an answer with `Content-Length: 0` still shows the error page.
- **[CN]** iOS：`CYLWebBrowserViewController` 新增 `keepsServerErrorPage`（默认 false）：401、403、404 保留服务器的页面并按已加载处理；`Content-Length: 0` 的应答仍显示错误页。
- **[EN]** iOS error page: when another address fails over the entry of an address that WebKit refused, the error page names that other address.
- **[CN]** iOS 错误页：在被 WebKit 拒绝的地址的历史条目之下另一个地址失败时，错误页显示那个地址。
- **[EN]** iOS local server: the port is also held on `[::1]` when the system has an IPv6 loopback (another port is taken if it is in use there); `start(token:)` refuses an empty token (pass nil for none).
- **[CN]** iOS 本地服务：系统有 IPv6 回环时，同一端口在 `[::1]` 上也被占住（该处已被占用时换一个端口）；`start(token:)` 拒绝空令牌（不要令牌时传 nil）。
- **[EN]** iOS Ajax hook: a UTF-8 answer (or one that names no charset) with bytes that do not decode still gives the page its text, with U+FFFD for them; before, the page got no text.
- **[CN]** iOS Ajax hook：含无法解码字节的 UTF-8 应答（或未声明 charset 的应答）仍向页面提供文本，这些字节显示为 U+FFFD；以前页面得不到文本。
- **[EN]** iOS: with `CYLJSBridgeConfig.ajaxTransport` set (for example Cronet), the CORS preflight goes through that transport too, so a mapping given to it applies to the `OPTIONS` request.
- **[CN]** iOS：设置了 `CYLJSBridgeConfig.ajaxTransport`（例如 Cronet）时，CORS 预检也经该传输层发送，因此给它的域名映射同样适用于 `OPTIONS` 请求。
- **[EN]** iOS: after the host mappings change while the mapping is active, the next hooked request sent by the library's own session uses a new session, not a connection kept to the old address.
- **[CN]** iOS：映射生效期间修改域名映射后，经本库自带 session 发送的下一个被 hook 请求使用新的 session，而不是沿用到旧地址的连接。
- **[EN]** iOS: a page timeout of a hooked request reports `requestFailed` once, also through `CYLJSBridgeCronet` (which reported nothing before), and a request the page aborts no longer reports it. `requestFinished` and `requestFailed` both arrive on the main thread.
- **[CN]** iOS：被 hook 请求的页面超时上报一次 `requestFailed`，经 `CYLJSBridgeCronet` 时也是（以前不上报）；被页面中止的请求不再上报它。`requestFinished` 与 `requestFailed` 两个事件都在主线程到达。
- **[EN]** iOS: `install(hostMappings:)` of `CYLJSBridgeCronet` and `CYLJSBridgeNetworkEngine` merges over the table in force (the hosts passed win); before, a later call replaced the table. The new public `CYLWebHostMapping.hostMappingsInForce` gives that table.
- **[CN]** iOS：`CYLJSBridgeCronet` 与 `CYLJSBridgeNetworkEngine` 的 `install(hostMappings:)` 合并到生效的表之上（同名主机以传入值为准）；以前后一次调用会替换整张表。新增公开属性 `CYLWebHostMapping.hostMappingsInForce` 返回该表。
- **[EN]** Ajax hook: a hooked request raises the `xhr.upload` events, in one step, and `responseType` `document` gives a Document, also for a synchronous request (text before). Limits: `docs/AjaxHook.md`.
- **[CN]** Ajax hook：被 hook 的请求触发 `xhr.upload` 事件（只有一步）；`responseType` 为 `document` 时得到 Document，同步请求也是（以前是文本）。限制见 `docs/AjaxHook.md`。
- **[EN]** Ajax: with responseType document, document keeps text/xml, application/xhtml+xml and image/svg+xml; on a page that requires Trusted Types the hook uses the policy "cylwebview" and document is null when the page refuses it; overrideMimeType set before open is kept.
- **[CN]** Ajax：responseType 为 document 时保留 text/xml、application/xhtml+xml、image/svg+xml 类型；要求 Trusted Types 的页面使用 "cylwebview" 策略，页面拒绝时 document 为 null；open 之前设置的 overrideMimeType 保留。
- **[EN]** Ajax: a UTF-8 byte order mark is not part of responseText or response, as in a browser.
- **[CN]** Ajax：与浏览器一致，responseText 与 response 不包含 UTF-8 BOM。
- **[EN]** Ajax upload events: none for a body that is a number, boolean, plain object or array; a second send without open starts no second upload.
- **[CN]** Ajax 上传事件：body 为数字、布尔、普通对象或数组时不触发；未重新 open 的再次 send 不开始第二次上传。
- **[EN]** Ajax: fetch(request, options) keeps the request's referrer and policy when no known option has a value.
- **[CN]** Ajax：没有任何已知选项带值时，fetch(request, options) 保留请求的 referrer 与策略。
- **[EN]** fetch: a copied Request keeps a valid referrer and no longer sends ".../null" or throws on about:blank.
- **[CN]** fetch：复制的 Request 保留有效的 referrer，不再发送 ".../null"，在 about:blank 上也不再抛错。
- **[EN]** Ajax hook: changing the page rules no longer breaks the page that is shown; on Android and HarmonyOS an excluded page cannot turn the hook on for itself; HarmonyOS matches app scheme pages as the other side of the bridge does.
- **[CN]** Ajax hook：修改页面规则不再让当前页面的请求失效；Android 与 HarmonyOS 上被排除的页面无法自行开启 hook；HarmonyOS 上应用自定义协议页面的匹配在桥两侧一致。
- **[EN]** Android, Flutter, React Native, HarmonyOS: the app can receive requestFinished and requestFailed for hooked requests.
- **[CN]** Android、Flutter、React Native、HarmonyOS：应用可接收被 hook 请求的 requestFinished 与 requestFailed 事件。
- **[EN]** Android, HarmonyOS (also Flutter and React Native on Android): when a page calls window.CYLJSBridgeConfig.enableAjaxHook(0/1), the app receives pageSwitchedHook with enabled and url. The switch holds until that document next load, for the calling document only (on iOS it holds for the whole web view).
- **[CN]** Android、HarmonyOS（Flutter 与 React Native 在 Android 上同样）：页面调用 window.CYLJSBridgeConfig.enableAjaxHook(0/1) 时，应用收到带 enabled 与 url 的 pageSwitchedHook。该开关仅持续到此文档下次加载，且只对调用它的文档生效（iOS 上对整个 WebView 生效）。
- **[EN]** Android, Flutter, React Native, HarmonyOS: keepsServerErrorPage (default false) keeps the server's own page for 401, 403 and 404; an empty 404 still shows the error page.
- **[CN]** Android、Flutter、React Native、HarmonyOS：keepsServerErrorPage（默认 false）对 401、403、404 保留服务器自己的页面；空的 404 仍显示错误页。
- **[EN]** Android: web pages can choose files (input type=file) through the system picker.
- **[CN]** Android：网页可以通过系统选择器选择文件（input type=file）。
- **[EN]** Flutter: a file input opens the system chooser in a plain FlutterActivity too, with no line in the app.
- **[CN]** Flutter：普通的 FlutterActivity 中点击文件输入框也会打开系统选择器，App 无需添加任何代码。
- **[EN]** Android, source change: a subclass of CYLWebChromeClient declares the three parameters of onShowFileChooser without question marks.
- **[CN]** Android，源码变更：CYLWebChromeClient 的子类声明 onShowFileChooser 的三个参数时不带问号。
- **[EN]** Android file chooser: save and folder modes are not opened; a second request replaces the first; accept accepts file endings such as .csv; only addresses the app may hand to the page are returned.
- **[CN]** Android 文件选择器：不打开保存和文件夹模式；第二次请求替换第一次；accept 支持 .csv 等扩展名；只返回应用可以交给页面的地址。
- **[EN]** Android: when an app's file opener opens nothing, the hosting package's opener is asked.
- **[CN]** Android：App 的文件选择器未打开任何界面时，改问宿主包的选择器。
- **[EN]** Android bridge: a call whose module or method name is null has no name.
- **[CN]** Android bridge：模块名或方法名为 null 的调用视为没有名称。
- **[EN]** Android: CYLWebViewHttpDns.proxiesAjax (off by default) sends the Ajax hook's requests through the local proxy, so they use the host mapping.
- **[CN]** Android：CYLWebViewHttpDns.proxiesAjax（默认关闭）让 Ajax hook 的请求经由本地代理，从而使用域名映射。
- **[EN]** Android: a stopped load, a download link and a load that never starts no longer leave the loading state open or change the address bar to a page that is not shown.
- **[CN]** Android：停止的加载、下载链接以及从未开始的加载，不再让加载状态一直不结束，也不会让地址栏显示并未展示的页面地址。
- **[EN]** Android: reload and Back work over a page given as HTML; page events of prerendered, failed and replaced pages go to the right page.
- **[CN]** Android：以 HTML 方式给出的页面可正常刷新与后退；预渲染、失败和被替换页面的页面事件会发给正确的页面。
- **[EN]** Android: reloading a page that came from a form asks before sending it again (CYLWebViewContainer.confirmFormResubmission).
- **[CN]** Android：刷新表单提交得到的页面时，会先询问是否重新提交（CYLWebViewContainer.confirmFormResubmission）。
- **[EN]** Android: over an error page a form is not sent again; its address is loaded with GET, also after an HTTP error.
- **[CN]** Android：错误页上不再重新提交表单，而是以 GET 加载其地址，HTTP 错误之后也是如此。
- **[EN]** Android: one form resubmission question at a time; a new load, stopLoading() or destroy() closes it, and no event follows destroy().
- **[CN]** Android：同一时间只有一个表单重新提交询问；新的加载、stopLoading() 或 destroy() 会关闭它，destroy() 之后不再发出事件。
- **[EN]** Android: each load is reported finished once; pushState and replaceState no longer report it. A download link or a 204 ends the loading state on WebView 149 to 159 too.
- **[CN]** Android：每次加载只上报一次结束；pushState 与 replaceState 不再上报。下载链接与 204 在 WebView 149 至 159 上也会结束加载状态。
- **[EN]** Android: Back during an error answer reports "finished" once.
- **[CN]** Android：错误应答期间按返回只上报一次 "finished"。
- **[EN]** Android: a pooled web view no longer keeps the history of the screen before. A CYLWebViewClient subclass must call super in onPageStarted and doUpdateVisitedHistory.
- **[CN]** Android：复用池中的 WebView 不再保留上一个页面的历史。CYLWebViewClient 的子类须在 onPageStarted 与 doUpdateVisitedHistory 中调用 super。
- **[EN]** Android: a prerendered page that called replaceState keeps its committed address.
- **[CN]** Android：调用过 replaceState 的预渲染页面保留其提交地址。
- **[EN]** Android: a link answered without a page (204) no longer writes its address into the field.
- **[CN]** Android：没有页面的应答（204）不再把链接地址写入地址栏。
- **[EN]** React Native and Flutter: the history state is right after a detach or a lost render process; React Native stops giving an HTML page again when it crashes the render process repeatedly.
- **[CN]** React Native 与 Flutter：视图分离或渲染进程丢失后历史状态正确；React Native 中反复导致渲染进程崩溃的 HTML 页面不再被一再重新加载。
- **[EN]** React Native Android: after a lost render process a site opened from an HTML source comes back as the site, a repeated loss reports "failed" once, and Retry gives the HTML only for that error.
- **[CN]** React Native Android：渲染进程丢失后，从 HTML 源打开的站点恢复为该站点；再次丢失只上报一次 "failed"；仅该错误的“重试”重新给出 HTML。
- **[EN]** Flutter and React Native: CYLLocalServer starts the local web server on Android (start, stop, origin).
- **[CN]** Flutter 与 React Native：CYLLocalServer 可在 Android 上启动本地 Web 服务器（启动、停止、origin）。
- **[EN]** Flutter, React Native: CYLLocalServer.start() has exampleRoutes off by default; with it on there is always a token, returned as token.
- **[CN]** Flutter、React Native：CYLLocalServer.start() 的 exampleRoutes 默认关闭；开启时总有令牌，并以 token 返回。
- **[EN]** Local server on Android, Flutter, React Native and HarmonyOS: listens on 127.0.0.1 and ::1; answers only loopback Host names and allowedHosts (403 otherwise); refuses an empty token; logs at most 4 KiB of a body, and the Flutter and React Native server logs nothing.
- **[CN]** Android、Flutter、React Native、HarmonyOS 的本地服务：监听 127.0.0.1 与 ::1；只应答回环主机名与 allowedHosts（否则 403）；拒绝空令牌；请求日志每个请求体最多 4 KiB，Flutter 与 React Native 的服务不记录日志。
- **[EN]** Android, Flutter: stopping the local server no longer blocks the main thread while a handler runs.
- **[CN]** Android、Flutter：处理器运行时停止本地服务不再阻塞主线程。
- **[EN]** Android local server example routes: /sso/final answers text when the app has no sso.html; the test cookies expire after 60 s (HarmonyOS example too).
- **[CN]** Android 本地服务示例路由：应用没有 sso.html 时 /sso/final 以文本应答；测试 Cookie 60 秒后过期（HarmonyOS 示例同样）。
- **[EN]** Flutter and React Native examples: a Showcase group in the Test panel opens the demo pages with a "What to look at" banner; the local server cards run on Android.
- **[CN]** Flutter 与 React Native 示例：测试面板新增展示（Showcase）组，打开演示页面并显示 “What to look at” 横幅；本地服务器卡片可在 Android 上运行。
- **[EN]** Examples (Flutter, React Native, HarmonyOS): a card with its own host mapping does not run unless the mapping has an entry for each of its hosts.
- **[CN]** 示例（Flutter、React Native、HarmonyOS）：自带域名映射的卡片，只有映射包含它的每个域名时才运行。
- **[EN]** HarmonyOS example: the Test panel has the Showcase group; /echo says who sent the request (sentBy).
- **[CN]** HarmonyOS 示例：测试面板新增“展示（Showcase）”组；/echo 返回请求的发送者（sentBy）。
- **[EN]** HarmonyOS host mapping proxy: responses are delivered whole; it holds at most 64 MiB per connection and 160 MiB in total; a plain http body over 16 MiB gets 413; a failed send or a cancelled request ends the connection; each address has 10 s to connect.
- **[CN]** HarmonyOS 域名映射代理：应答完整送达；每个连接最多缓存 64 MiB，总计 160 MiB；超过 16 MiB 的明文 http body 返回 413；发送失败或请求取消时结束连接；每个地址的连接时限 10 秒。
- **[EN]** HarmonyOS: a mapped IPv6 address written with brackets now connects.
- **[CN]** HarmonyOS：带方括号写的映射 IPv6 地址现在可以连接。
- **[EN]** HarmonyOS: an excluded top page with a sandbox CSP is no longer hooked, so its requests work.
- **[CN]** HarmonyOS：带沙盒 CSP 的被排除顶层页面不再被 hook，请求恢复正常。
- **[EN]** HarmonyOS: hooked requests of a page given with loadData and a base address work on a narrowed included list.
- **[CN]** HarmonyOS：收窄包含列表时，以 loadData 加基地址给出的页面其 hook 请求可用。
- **[EN]** HarmonyOS: a form resubmission answered after its view is gone is handled once; page resources are released from the second page on; restarting the local server reports the port before and after.
- **[CN]** HarmonyOS：视图销毁后的表单重新提交只处理一次；页面资源从第二个页面起释放；重启本地服务器时返回前后端口。
- **[EN]** HarmonyOS: host mapping falls back to the system DNS when every mapped address fails (`fallbackToSystemDns`, default true).
- **[CN]** 鸿蒙：映射地址全部失败时回退到系统 DNS（`fallbackToSystemDns`，默认 true）。
- **[EN]** HarmonyOS: new `CYLWebHostMapping.bypassRules` leaves hosts out of the proxy.
- **[CN]** 鸿蒙：新增 `CYLWebHostMapping.bypassRules`，可让指定主机不经代理。
- **[EN]** HarmonyOS: host mapping sends data to the server in order and closes after the last write.
- **[CN]** 鸿蒙：主机映射按顺序向服务器发送数据，最后一次写入完成后才关闭。
- **[EN]** HarmonyOS: a late answer to a call is dropped once its page was left.
- **[CN]** 鸿蒙：页面离开后才到达的调用应答会被丢弃。
- **[EN]** HarmonyOS: a page from a form POST asks before a reload sends the form again (`confirmFormResubmission`).
- **[CN]** 鸿蒙：来自表单 POST 的页面在刷新重新发送表单前先询问（`confirmFormResubmission`）。
- **[EN]** HarmonyOS: `cylAddressForInput` follows the address field's rule (IP literals and localhost names get http); a text that already has a scheme (also `javascript:`, `data:`, `mailto:`) stays as it is, and an empty text stays empty.
- **[CN]** 鸿蒙：`cylAddressForInput` 遵循地址栏规则（IP 字面量与 localhost 名称补 http）；已带协议的文本（含 `javascript:`、`data:`、`mailto:`）保持原样，空文本仍为空。
- **[EN]** HarmonyOS example: below API 15 the cards that need the host mapping and run by themselves, and all DNS cards that need it, say why they cannot run; and two quick starts give one local server.
- **[CN]** 鸿蒙示例：API 15 以下，需要主机映射的非手动卡片以及所有需要它的 DNS 卡片说明无法运行的原因；快速两次启动只产生一个本地服务器。
- **[EN]** iOS demo: after a test case the earlier host mapping is back, a blank mapping is refused by the switch, and only an IP literal is taken as the real IP. A run is cancelled when its browser screen is left, and the switches and fields take no input during a run.
- **[CN]** iOS 演示应用：测试用例结束后恢复原来的主机映射，开关拒绝空白映射，真实 IP 只接受 IP 字面量。离开浏览器页面时取消运行；运行期间开关与输入框不接受输入。
- **[EN]** Android, HarmonyOS, Flutter, React Native: page rules of the Ajax hook (`docs/AjaxHook.md`).
- **[CN]** Android、HarmonyOS、Flutter、React Native：Ajax hook 的页面规则（见 `docs/AjaxHook.md`）。
- **[EN]** Flutter `onHistoryChanged`, React Native `onHistoryChange`: whether the page can go back or forward.
- **[CN]** Flutter `onHistoryChanged`、React Native `onHistoryChange`：页面能否后退或前进。
- **[EN]** Android: Back, reload and Retry after a failed or stopped load go to the right page.
- **[CN]** Android：加载失败或停止后，后退、重新加载与重试回到正确的页面。
- **[EN]** Android example: a case without a host mapping of its own, run with nothing typed, leaves the mapping off and says so in its result.
- **[CN]** Android 示例：自身不带主机映射且未输入映射的用例在映射关闭状态下运行，并在结果中注明。
- **[EN]** HarmonyOS example server: a route matches whole path parts; asset names are percent-decoded once and a backslash is refused.
- **[CN]** 鸿蒙示例服务器：路由按完整路径段匹配；资源文件名做一次百分号解码，拒绝反斜杠。
- **[EN]** Android: `CYLWebViewContainer` has `reload()` and `stopLoading()`.
- **[CN]** Android：`CYLWebViewContainer` 新增 `reload()` 与 `stopLoading()`。
- **[EN]** **Behaviour change**, Android: an app whose subclass of `CYLWebViewContainer` already has a method `reload()`, `stopLoading()` or `willLoad()` no longer compiles until it renames it (the new methods are final); its own `onPageCommitted`, `onHistoryChanged` or `onLoadProgressShown` with the same parameters now needs `override`.
- **[CN]** **行为变化**（Android）：`CYLWebViewContainer` 的子类如果已有 `reload()`、`stopLoading()` 或 `willLoad()` 方法，需改名后才能编译（新方法是 final 的）；参数相同的自有 `onPageCommitted`、`onHistoryChanged` 或 `onLoadProgressShown` 现在需要加 `override`。
- **[EN]** Flutter: `CYLWebViewController` has `goBack()`, `reload()` and `stopLoading()`.
- **[CN]** Flutter：`CYLWebViewController` 新增 `goBack()`、`reload()` 与 `stopLoading()`。
- **[EN]** React Native: the `CYLWebView` ref has `goBack`, `reload` and `stopLoading`.
- **[CN]** React Native：`CYLWebView` 的 ref 新增 `goBack`、`reload` 与 `stopLoading`。
- **[EN]** Flutter and React Native: `CYLWebViewHttpDns` has `setConnectTimeoutMillis` and `setHostAddresses`.
- **[CN]** Flutter 与 React Native：`CYLWebViewHttpDns` 新增 `setConnectTimeoutMillis` 与 `setHostAddresses`。
- **[EN]** Flutter (Android): an app can set the transport of hooked requests with `CYLFlutterWebViewPlugin.ajaxConnectionFactory`.
- **[CN]** Flutter（Android）：App 可通过 `CYLFlutterWebViewPlugin.ajaxConnectionFactory` 设置被接管请求的传输层。
- **[EN]** React Native: `CYLWebViewHostControl.getAllowedOriginRules()` reads the origin rules; the example's About page lists them.
- **[CN]** React Native：`CYLWebViewHostControl.getAllowedOriginRules()` 读取来源规则；示例的 About 页列出这些规则。
- **[EN]** Android example: a Test panel run stops when its view is destroyed. During a run the switches, "Open demo", Go and "Run all" are locked. After each case the earlier host mapping is back. Results and status texts are also in Chinese.
- **[CN]** Android 示例：测试面板的视图销毁时运行随之停止。运行期间开关、“打开示例”、“前往”与“全部运行”被锁定。每个用例结束后恢复原来的主机映射。结果与状态文字提供中文。
- **[EN]** **Behaviour change**, Android: the local server answers 403, not 500, to a token that cannot be decoded. A route matches whole path parts, as on iOS (`/echo` no longer answers `/echoes`). A file name with two dots is served.
- **[CN]** **行为变化**（Android）：本地服务器对无法解码的令牌返回 403，而不是 500。路由按完整路径段匹配，与 iOS 一致（`/echo` 不再匹配 `/echoes`）。文件名内含两个点可以访问。
- **[EN]** Android: the preloader goes on at once when a page finishes before its start event, and does not report it as loaded.
- **[CN]** Android：页面在开始事件之前结束时，预加载器立即继续，且不将其计为加载成功。
- **[EN]** iOS demo: the Showcase (`docs/Example-Showcase.md`) is the first group of the Test panel, with the shared catalog and pages (eight demos); the example server's `/echo` says who sent a request (`sentBy`), and the `demo` module of the shared bridge page is there.
- **[CN]** iOS 演示应用：展示（Showcase，`docs/Example-Showcase.md`）是测试面板的第一组，使用共享的清单与页面（八个示例）；示例服务的 `/echo` 会说明请求由谁发送（`sentBy`），并提供共享 bridge 页面所需的 `demo` 模块。
- **[EN]** **Behaviour change**: the Ajax hook sends the page's own address (without the fragment) as `Referer` instead of the address of the page before it, and follows a meta referrer of `no-referrer`, `origin`, `strict-origin` or `same-origin`, and the `fetch` options `referrerPolicy` and `referrer: ''` (a `referrer` of the page's own origin is followed, one of another origin is not); an address over 4096 characters is cut to the origin; Android and HarmonyOS now send the same as iOS for a directly opened page.
- **[CN]** **行为变化**：Ajax hook 以页面自身地址（不含片段）作为 `Referer`，不再使用上一个页面的地址，并遵循 meta referrer 的 `no-referrer`、`origin`、`strict-origin` 与 `same-origin`，以及 `fetch` 的 `referrerPolicy` 与 `referrer: ''`（页面自身源的 `referrer` 地址会遵循，其他源的不遵循）；超过 4096 个字符的地址截为源；直接打开的页面在 Android、HarmonyOS 与 iOS 上发送一致。
- **[EN]** With the Ajax hook, `xhr.responseURL` is set from readyState 2 on.
- **[CN]** 启用 Ajax hook 时，`xhr.responseURL` 从 readyState 2 起即有值。
- **[EN]** `fetch('')` works in a `srcdoc` iframe. Only a `srcdoc` document claims its `document.referrer`; other `about:` documents send no `Referer`. The referrer policies and the 4096 cut apply in `srcdoc` too, and `fetch('')` follows a `<base href>`.
- **[CN]** `srcdoc` iframe 中的 `fetch('')` 现在可用。只有 `srcdoc` 文档声明其 `document.referrer`；其他 `about:` 文档不发送 `Referer`。referrer 策略与 4096 字符的截断在 `srcdoc` 中同样适用；`fetch('')` 按 `<base href>` 解析。
- **[EN]** Ajax request ids start in a wider range.
- **[CN]** Ajax 请求 id 的起始值取自更大的范围。
- **[EN]** `fetch` keeps the `keepalive` option. A text, `URLSearchParams`, `ArrayBuffer` or `FormData` (without files) body is handed over at once and the request goes on after the page is left; a `Blob` or `File` body is read first, and the request is lost when the page is left before that.
- **[CN]** `fetch` 保留 `keepalive` 选项。文本、`URLSearchParams`、`ArrayBuffer` 与不含文件的 `FormData` 请求体立即交出，离开页面后请求继续执行；`Blob` 或 `File` 请求体要先读取，若在此之前离开页面，请求丢失。
- **[EN]** Android and HarmonyOS: a page's `xhr.timeout` is reported to the Ajax event handler as `requestFailed` ("The request timed out."), also when it runs out before the request is sent.
- **[CN]** Android 与 HarmonyOS：页面的 `xhr.timeout` 以 `requestFailed`（"The request timed out."）上报给 Ajax 事件处理器，在请求发送之前到期时也是如此。
- **[EN]** HarmonyOS: when the native HTTP client times out first, the page gets a timeout (`timeout`, or `error` when it set no `xhr.timeout`) and the app the same `requestFailed`, instead of a network error code.
- **[CN]** HarmonyOS：原生 HTTP 客户端先超时时，页面得到超时（`timeout`；未设置 `xhr.timeout` 时为 `error`），App 得到同样的 `requestFailed`，不再是网络错误码。
- **[EN]** A page restored from the back/forward cache gets an error event for every request that was still open, instead of waiting for ever, and aborts it in native code (not `keepalive`). A relative request address follows `<base href>` and is fixed when `open` is called, and on HarmonyOS `keepalive` requests have their own slots. A second `send` without `open` leaves the running request alone; an xhr opened again (also while its body is read, in `readystatechange`, or after the hook is switched off) gets no events and no values of the earlier request; a body that cannot be read ends with `error`.
- **[CN]** 从后退/前进缓存恢复的页面，对仍未结束的每个请求收到 error 事件，而不是一直等待，并在原生中止该请求（`keepalive` 除外）。请求的相对地址按 `<base href>` 解析，并以调用 `open` 时为准；HarmonyOS 上 `keepalive` 请求使用单独的并发名额。未重新 `open` 的第二次 `send` 不影响正在进行的请求；重新 `open` 的 xhr（包括读取请求体期间、`readystatechange` 中或关闭 hook 之后）不再收到旧请求的事件与值；无法读取的请求体以 `error` 结束。
- **[EN]** **Behaviour change**, HarmonyOS: hooked answers have a size limit by default (`ajaxMaxResponseBytes`: a sixteenth of the memory the app can still use); a larger answer ends with status 0.
- **[CN]** **行为变化**（HarmonyOS）：hook 请求的应答默认有大小上限（`ajaxMaxResponseBytes`：App 仍可使用内存的十六分之一）；更大的应答以状态 0 结束。
- **[EN]** The Mini Program completes a typed address like CYLSearchViewController: http for `localhost`, `*.localhost` and IP literals.
- **[CN]** 小程序按 CYLSearchViewController 的规则补全地址：`localhost`、`*.localhost` 与 IP 字面量用 http。
- **[EN]** Examples: the test panels ask a failed probe again for a few seconds and restart the host mapping proxy for each mapped case. On Android, HarmonyOS, Flutter and React Native a card that could not start keeps no older status, and Run all names it with the reason.
- **[CN]** 示例：测试面板会在数秒内重问失败的检查，并为每个带映射的用例重启主机映射代理。Android、HarmonyOS、Flutter 与 React Native 上，未能启动的卡片不保留旧状态，Run all 会列出它及原因。
- **[EN]** **Behaviour change**, iOS: running hooked requests end when another page replaces the page; a `fetch` with `keepalive` goes on. An app with its own `WKWebView` calls `cancelAjaxRequests()` from `webView(_:didCommit:)`.
- **[CN]** **行为变化**（iOS）：页面被另一个页面取代时，正在进行的 hook 请求随之结束；带 `keepalive` 的 `fetch` 继续。使用自己 `WKWebView` 的 App 在 `webView(_:didCommit:)` 中调用 `cancelAjaxRequests()`。
- **[EN]** **Behaviour change**, iOS: hooked answers have a size limit by default (`ajaxMaxResponseBytes`: a sixteenth of the memory the app can still use); a larger answer ends with status 0.
- **[CN]** **行为变化**（iOS）：hook 请求的应答默认有大小上限（`ajaxMaxResponseBytes`：App 仍可使用内存的十六分之一）；更大的应答以状态 0 结束。
- **[EN]** **Behaviour change**, iOS: an https page can no longer request an http address (`localhost`, `127.0.0.0/8` and `[::1]` stay allowed).
- **[CN]** **行为变化**（iOS）：https 页面不能再请求 http 地址（`localhost`、`127.0.0.0/8` 与 `[::1]` 仍允许）。
- **[EN]** **Behaviour change**, iOS: `CYLWebBrowserViewController` shows its error page for a main page with status 400 or more.
- **[CN]** **行为变化**（iOS）：主页面状态码不小于 400 时，`CYLWebBrowserViewController` 显示错误页。
- **[EN]** **Behaviour change**, iOS: for a network error the page gets a fixed text; the full error goes to `ajaxHookEventHandler`.
- **[CN]** **行为变化**（iOS）：网络错误时页面得到固定文本；完整错误交给 `ajaxHookEventHandler`。
- **[EN]** iOS: an address that WebKit refuses to open (such as port 9) shows the browser's error page with the typed address. iOS 26.5 reports no failure and showed a blank page before; `CYLWebView.navigationRefusedHandler` reports it there. iOS 27.2 reports `WebKitErrorDomain` 103 and stays on the page before it.
- **[CN]** iOS：WebKit 拒绝打开的地址（如 9 端口）显示浏览器的错误页及输入的地址。iOS 26.5 不报告失败，此前显示空白页；该系统上由 `CYLWebView.navigationRefusedHandler` 报告。iOS 27.2 报告 `WebKitErrorDomain` 103，并停留在之前的页面。
- **[EN]** iOS: while the error page is shown, the address field shows the address that failed, not that of the page before it.
- **[CN]** iOS：错误页显示期间，地址栏显示失败的地址，而不是之前页面的地址。
- **[EN]** iOS: `CYLWebView` also implements the navigation policy method with preferences; a delegate that has only the plain method is asked as before, and a `CYLWebView` subclass that overrides the plain method is called as before.
- **[CN]** iOS：`CYLWebView` 现在也实现带 preferences 的导航决策方法；只实现普通方法的 delegate 照旧被询问，重写普通方法的 `CYLWebView` 子类照旧被调用。
- **[EN]** iOS error page: after a form POST that was answered with status 400 or more, Retry and refresh load the address with GET; the form is not sent again. Known cost: after Back and Forward to that page a refresh sends it again.
- **[CN]** iOS 错误页：表单 POST 得到 400 及以上状态码后，重试与刷新以 GET 加载该地址，不再次发送表单。已知代价：后退再前进回到该页面后，刷新会再次发送。
- **[EN]** iOS: text that the user types into the address field stays while a page loads or fails; when editing ends without a submit, the page's address is back.
- **[CN]** iOS：用户在地址栏输入的内容在页面加载或失败期间保留；未提交就结束编辑时，恢复显示页面地址。
- **[EN]** iOS: in a frame without an origin (sandboxed, `data:`, `file:`), the answer of a hooked request runs only when the scheme and host (with port) of the frame's document fit those of the address that asked; where that address is empty, `about:` or `javascript:`, the document must be an `about:` or `file:` one.
- **[CN]** iOS：没有源的 frame（sandbox、`data:`、`file:`）中，hook 请求的应答仅在 frame 当前文档的 scheme 与 host（含端口）同发起请求的地址一致时执行；该地址为空、`about:` 或 `javascript:` 时，文档须为 `about:` 或 `file:` 文档。
- **[EN]** iOS local server (`CYLLocalServerKit`): the folder is resolved for each request, and `start()` reports a listener that failed instead of waiting for its time limit.
- **[CN]** iOS 本地服务器（`CYLLocalServerKit`）：每个请求都重新解析目录；监听器失败时 `start()` 直接报告，而不是等到超时。
- **[EN]** iOS: `CYLWebHostMapping.setHostAddresses` takes several addresses per host: the proxy of the web pages tries them in order, and a silent one takes 10 s (`CYLLocalProxy.shared.connectTimeout`, the default) before the next; Cronet and the libcurl engine use the first address only. `CYLWebHostMapping.fallbackToSystemDns` (default true) decides what happens when every mapped address of a host fails; a host without a mapping, or without a valid IP literal in its list, always goes to the system DNS. It is the value of `CYLLocalProxy.shared`, not a copy of its own.
- **[CN]** iOS：`CYLWebHostMapping.setHostAddresses` 每个域名可给多个地址：网页的代理按顺序尝试，不应答的地址占用 10 秒（`CYLLocalProxy.shared.connectTimeout` 默认值）后才试下一个；Cronet 与 libcurl 引擎只用第一个地址。某域名映射的地址全部失败时如何处理由 `CYLWebHostMapping.fallbackToSystemDns`（默认 true）决定；没有映射、或列表中没有有效 IP 字面量的域名总是使用系统 DNS。它就是 `CYLLocalProxy.shared` 的值，没有自己的副本。
- **[EN]** **Behaviour change**, iOS: `CYLJSBridgeCronet.install(hostMappings:)` returns false and changes nothing while another module's transport is set (before, it replaced it without a word); `uninstall()` removes only its own.
- **[CN]** **行为变化**（iOS）：其他模块的传输层已设置时，`CYLJSBridgeCronet.install(hostMappings:)` 返回 false 且不改变任何东西（此前会不作提示地替换）；`uninstall()` 只移除自己设置的内容。
- **[EN]** Examples: the burst case (M) loads its page from 127.0.0.1 and sends the requests to `api.cyl.test`, so it also runs with the host mapping off and counts 50 failures. `burst.html` takes `host=api.cyl.test` only. The example servers send `Access-Control-Allow-Origin` on `/status/<n>`.
- **[CN]** 示例：并发用例（M）从 127.0.0.1 加载页面、向 `api.cyl.test` 发请求，因此映射关闭时也能运行，并统计出 50 个失败。`burst.html` 只接受 `host=api.cyl.test`。示例服务在 `/status/<n>` 上返回 `Access-Control-Allow-Origin`。
- **[EN]** **Action needed**, Android, Flutter, React Native: the HTTPDNS proxy is now `io.github.chenyilong:cyl-curl-networking-local-proxy:1.101.2` (CYLCURLNetworking 1.101.2); the Kotlin package is unchanged. An app that added the group `com.chenyilong` to its own Gradle files changes the Maven address to commit `dc46c8d1` and the filter to this module (docs/HTTPDNS-Android.md).
- **[CN]** **需要操作**（Android、Flutter、React Native）：HTTPDNS 代理改为 `io.github.chenyilong:cyl-curl-networking-local-proxy:1.101.2`（CYLCURLNetworking 1.101.2），Kotlin 包名不变。在自己的 Gradle 文件里添加过 group `com.chenyilong` 的 App，需要把 Maven 地址改到提交 `dc46c8d1`，过滤改为这一个模块（见 docs/HTTPDNS-Android.md）。
- **[EN]** Android, Flutter, React Native: an app with HTTPDNS on could stop with an uncaught `SocketException` "Socket is closed"; CYLCURLNetworking 1.101.2 repairs it.
- **[CN]** Android、Flutter、React Native：启用 HTTPDNS 的 App 可能因未捕获的 `SocketException` “Socket is closed” 退出；CYLCURLNetworking 1.101.2 已修复。
- **[EN]** iOS: CYLCURLNetworking is required by version (1.101.2 up to the next minor version) instead of by commit.
- **[CN]** iOS：CYLCURLNetworking 改为按版本号依赖（1.101.2 起、下一个次版本号之前），不再按提交固定。
- **[EN]** iOS, with the libcurl engine: a 3xx answer without a `Location` header now reaches the page with its real status and body; before, the page got status 0.
- **[CN]** iOS（libcurl 引擎）：不带 `Location` 头的 3xx 应答现在以真实的状态码和内容到达页面；此前页面得到状态 0。
- **[EN]** iOS, Ajax: `X-HTTP-Method`, `X-HTTP-Method-Override` and `X-Method-Override` set by a page are dropped when the value names `CONNECT`, `TRACE` or `TRACK`.
- **[CN]** iOS，Ajax：页面设置的 `X-HTTP-Method`、`X-HTTP-Method-Override`、`X-Method-Override`，当值中含 `CONNECT`、`TRACE` 或 `TRACK` 时被丢弃。
- **[EN]** **Behaviour change**, iOS, Ajax: a redirect to an address with a user name or password ends in a network error when the target is of another origin than the page or the chain has left the page's origin.
- **[CN]** **行为变化**（iOS，Ajax）：重定向到带用户名或密码的地址时，若目标与页面不同源，或链条已经离开过页面的源，请求以网络错误结束。
- **[EN]** iOS: setting `enableCookieSetHook` or `enableCookieGetHook` no longer turns the cookie hooks on for a page of `cookieHookExcludedPageRules`.
- **[CN]** iOS：设置 `enableCookieSetHook` 或 `enableCookieGetHook` 不再为 `cookieHookExcludedPageRules` 中的页面开启 cookie hook。
- **[EN]** iOS, `CYLWebBrowserViewController`: Retry and refresh after a failed load load the address that failed, not the page before it; the error page shows that address. A failed refresh stays a reload, after a failed app link the page before it comes back, and after a failed Back or Forward the history entries are kept.
- **[CN]** iOS，`CYLWebBrowserViewController`：加载失败后的重试与刷新加载失败的那个地址，而不是它之前的页面；错误页显示该地址。刷新失败时仍按重新加载处理，app 链接失败后回到它之前的页面，后退或前进失败后历史记录保持不变。
- **[EN]** iOS, `CYLWebHostMapping`: `stop()` while the proxy is still starting is no longer undone by the late start, and every completion of `setHostMappings` is called once (`false` after `stop()`).
- **[CN]** iOS，`CYLWebHostMapping`：代理仍在启动时调用的 `stop()` 不再被稍后完成的启动撤销；`setHostMappings` 的每个 completion 都调用一次（`stop()` 之后为 `false`）。
- **[EN]** iOS, `CYLWebHostMapping`: `stop()` also clears the mapping of the installed Cronet or libcurl engine and calls `mappingsHandler` with an empty dictionary.
- **[CN]** iOS，`CYLWebHostMapping`：`stop()` 同时清除已安装的 Cronet 或 libcurl 引擎的映射，并以空字典调用 `mappingsHandler`。
- **[EN]** **Behaviour change**, iOS and Android, Ajax: once a redirect chain has left the page's origin, the request stays cross-origin, also when it comes back: every answer needs CORS and cookies need `withCredentials`, and after another origin has redirected to a different one `Origin` is `null`.
- **[CN]** **行为变化**（iOS、Android，Ajax）：重定向链一旦离开页面的源，请求即保持跨源，回到页面的源也一样：之后每个应答都需要 CORS，cookie 需要 `withCredentials`；其他源重定向到另一个源之后，`Origin` 为 `null`。
- **[EN]** **Behaviour change**, HarmonyOS, Ajax: an https page can request only https addresses, redirect targets included; `localhost`, `127.0.0.0/8` and `[::1]` stay allowed over http.
- **[CN]** **行为变化**（HarmonyOS，Ajax）：https 页面只能请求 https 地址，重定向目标也一样；`localhost`、`127.0.0.0/8` 与 `[::1]` 仍可用 http。
- **[EN]** iOS: a `document.cookie` read through the cookie get hook, when native code gives no answer, returns the browser's own value and no longer throws (the other platforms turn that hook off).
- **[CN]** iOS：经 cookie get hook 读取 `document.cookie` 时，若原生代码没有应答，返回浏览器自身的值，不再抛出异常（其他平台关闭该 hook）。
- **[EN]** **Behaviour change**, iOS, Android, HarmonyOS, Flutter, React Native: the bridge script no longer adds `allow-scripts` to a sandboxed iframe.
- **[CN]** **行为变化**（iOS、Android、HarmonyOS、Flutter、React Native）：桥接脚本不再给沙箱 iframe 添加 `allow-scripts`。
- **[EN]** Android: a certificate error of a form POST or of Back shows the error page; before, the page stayed as it was without a message. Not covered: a POST that the server redirects with 307 or 308.
- **[CN]** Android：表单 POST 或后退时的证书错误会显示错误页；此前页面原样停留且没有任何提示。未覆盖：服务器以 307 或 308 重定向的 POST。
- **[EN]** Android and HarmonyOS: `xhr.responseURL` and `response.url` give the final address after redirects, without a default port (`https://app.example:443/login` is given as `https://app.example/login`).
- **[CN]** Android、HarmonyOS：`xhr.responseURL` 与 `response.url` 给出重定向之后的最终地址，不含默认端口（`https://app.example:443/login` 给出为 `https://app.example/login`）。
- **[EN]** HarmonyOS: the web view loads the address of the page again (`loadUrl`) after its render process ended, so a page that answered a form POST is asked for with GET and the form is not sent again (Retry on the error page does the same); a second loss within 10 seconds goes to `onPageLoadFailed` (the error page of `CYLWebViewContainer`); new callback `onRenderProcessGone`. Not run on a device or emulator yet.
- **[CN]** HarmonyOS：渲染进程退出后 WebView 按页面地址重新加载（`loadUrl`），因此表单 POST 得到的页面改用 GET 请求，表单不会再次提交（错误页上的重试也一样）；10 秒内再次退出时调用 `onPageLoadFailed`（`CYLWebViewContainer` 显示错误页）；新增回调 `onRenderProcessGone`。尚未在设备或模拟器上运行。
- **[EN]** **Behaviour change**, iOS, Android and HarmonyOS, Ajax: of an answer from another origin, a page gets only the safelisted headers and those named in `Access-Control-Expose-Headers` (`*` counts only without credentials).
- **[CN]** **行为变化**（iOS、Android、HarmonyOS，Ajax）：对于来自其他源的应答，页面只能得到安全名单内的响应头以及 `Access-Control-Expose-Headers` 列出的响应头（`*` 仅在不带凭据时有效）。
- **[EN]** **Behaviour change**, iOS, default Ajax path: headers a browser forbids to scripts (`Cookie`, `Origin`, `Referer`, `Host`, `Sec-*`, `Proxy-*` and the others of the Fetch standard) are dropped when a page sets them; before, they were passed to `URLSession`.
- **[CN]** **行为变化**（iOS 默认 Ajax 路径）：页面设置浏览器禁止脚本设置的请求头（`Cookie`、`Origin`、`Referer`、`Host`、`Sec-*`、`Proxy-*` 及 Fetch 标准的其他项）现在被丢弃；此前会交给 `URLSession`。
- **[EN]** **Behaviour change**, iOS, default Ajax path: native code decides `Referer` (the rule is in docs/AjaxHook.md, "Differences between the platforms"); before, the value of `document.referrer` was sent, or none.
- **[CN]** **行为变化**（iOS 默认 Ajax 路径）：`Referer` 由原生代码决定（规则见 docs/AjaxHook.md“各平台差异”）；此前发送 `document.referrer` 的值，或不发送。
- **[EN]** **Behaviour change**, iOS, built-in session: every redirect hop to another origin needs CORS; before, only the final answer counted.
- **[CN]** **行为变化**（iOS 内置 session）：发往其他源的每一跳重定向都需要 CORS；此前只看最终应答。
- **[EN]** **Behaviour change**, iOS: a request to another origin for which the app's `ajaxDelegateManager` passes a nil response now ends with an error.
- **[CN]** **行为变化**（iOS）：发往其他源的请求，若 App 的 `ajaxDelegateManager` 传入 nil 应答，现在以错误结束。
- **[EN]** iOS: the text of a CORS error no longer contains the address. Unchanged: a network error still carries the system message.
- **[CN]** iOS：CORS 错误的文字不再包含地址。未改变：网络错误仍带有系统信息。
- **[EN]** iOS: an app's module finds the address of the calling iframe under `CYLJSBridgeEngine.frameURLKey`, absent for the main frame, as released. New: also for `syncCall` and for calls without data (such a call from an iframe now has parameters instead of nil), and the text `"null"` when the address is unknown (sandboxed, `data:`). A value the page sends under this key is removed. A synchronous call that an app forwards through the deprecated `cylHandleSyncCall(withPrompt:defaultText:completionHandler:)` (no frame) carries no address, as before.
- **[CN]** iOS：App 模块在 `CYLJSBridgeEngine.frameURLKey` 下得到调用方 iframe 的地址，主 frame 没有该键，与已发布版本一致。新增：`syncCall` 与无数据的调用也带有它（来自 iframe 的此类调用现在有参数而不是 nil）；地址未知（沙箱、`data:`）时为文字 `"null"`。页面用该键发送的值会被删除。App 通过已弃用的 `cylHandleSyncCall(withPrompt:defaultText:completionHandler:)`（不带 frame）转发的同步调用没有地址，与以前相同。
- **[EN]** **Behaviour change**, HarmonyOS: a `withCredentials` Ajax request to another site carries no cookie at all, sibling subdomains included (`shop.example.org` to `img.example.org`); hosts listed in `ajaxSameSiteHosts` keep them.
- **[CN]** **行为变化**（HarmonyOS）：发往其他站点的 `withCredentials` Ajax 请求不携带任何 Cookie，兄弟子域名也一样（`shop.example.org` 发往 `img.example.org`）；列在 `ajaxSameSiteHosts` 中的主机照常携带。
- **[EN]** **Behaviour change**, HarmonyOS: the default Ajax transport is Remote Communication Kit (`rcp`) with redirects off, no longer `@ohos.net.http`.
- **[CN]** **行为变化**（HarmonyOS）：默认 Ajax 传输层改为关闭重定向的 Remote Communication Kit（`rcp`），不再是 `@ohos.net.http`。
- **[EN]** HarmonyOS host mapping: `host=ip1,ip2` tries the addresses in order (node tests; not run on a device or emulator). **Behaviour change**: the exported `cylParseHostMappings` now returns `Map<string, string[]>`.
- **[CN]** HarmonyOS 主机映射：`host=ip1,ip2` 按顺序尝试各地址（node 测试；未在设备或模拟器上运行）。**行为变化**：导出的 `cylParseHostMappings` 现在返回 `Map<string, string[]>`。
- **[EN]** Android and HarmonyOS: the text of a CORS error no longer contains the address.
- **[CN]** Android、HarmonyOS：CORS 错误的文字不再包含地址。
- **[EN]** **Behaviour change**, Android and HarmonyOS: when a request fails in the network, the error text in the bridge message is a short name (for example `UnknownHostException`) or `network error <code>`, no longer the message of the system.
- **[CN]** **行为变化**（Android、HarmonyOS）：请求因网络失败时，桥消息中的错误文字是简短名称（例如 `UnknownHostException`）或 `network error <code>`，不再是系统的原始信息。
- **[EN]** React Native (Android): component props `ajaxSameSiteHosts` and `ajaxMaxResponseBytes`, as in Flutter.
- **[CN]** React Native（Android）：组件属性 `ajaxSameSiteHosts` 与 `ajaxMaxResponseBytes`，与 Flutter 一致。
- **[EN]** Android: `CYLJSBridgeEngine.ajaxSameSiteHosts` and `ajaxMaxResponseBytes` can be changed at run time, on the main thread.
- **[CN]** Android：`CYLJSBridgeEngine.ajaxSameSiteHosts` 与 `ajaxMaxResponseBytes` 可在运行期间于主线程修改。
- **[EN]** **Behaviour change**, iOS: a `document.cookie` read through the bridge needs the exact host of the calling frame. Before, a parent or child domain of the page's host was accepted.
- **[CN]** **行为变化**（iOS）：经桥读取 `document.cookie` 现在要求地址的主机与调用方 frame 的主机完全相同。此前页面主机的父域或子域也被接受。
- **[EN]** **Behaviour change**, iOS: the bridge never sends a cookie marked Secure over http, neither in Ajax requests nor in `fixRequest`. iOS 27 itself sends them to loopback addresses (`localhost`, `127.0.0.1`); before, the bridge's requests to these addresses carried them there too.
- **[CN]** **行为变化**（iOS）：桥绝不经 http 发送标记为 Secure 的 cookie，Ajax 请求与 `fixRequest` 都一样。iOS 27 系统自身会把它们发给回环地址（`localhost`、`127.0.0.1`）；此前桥发往这些地址的请求在 iOS 27 上也会带上。
- **[EN]** **Behaviour change**, iOS: through the bridge a page sets cookies only for its own host or a parent domain of it, and an Ajax answer only for the host that answered or a parent domain of it.
- **[CN]** **行为变化**（iOS）：页面经桥只能为自己的主机或其父域设置 cookie，Ajax 应答只能为应答的主机或其父域设置。
- **[EN]** **Behaviour change**, iOS `CYLJSBridgeNetworkEngine`: the bridge follows redirects itself, hop by hop. A POST answered 307 or 308 keeps its method and body (the 307 gap noted below is closed), and `Authorization` is dropped on a redirect to another origin.
- **[CN]** **行为变化**（iOS `CYLJSBridgeNetworkEngine`）：重定向由桥自己逐跳跟随。应答为 307 或 308 的 POST 保留方法与请求体（下文记录的 307 缺口已补上），重定向到其他源时去掉 `Authorization`。
- **[EN]** **Behaviour change**, iOS: while `CYLJSBridgeNetworkEngine` is installed, the engine's own cookie storage is off for the whole process (the app's other libcurl traffic too); `uninstall` puts the old value back.
- **[CN]** **行为变化**（iOS）：`CYLJSBridgeNetworkEngine` 安装期间，引擎自带的 cookie 存储在整个进程内关闭（应用的其他 libcurl 流量也一样）；`uninstall` 恢复原值。
- **[EN]** **Behaviour change**, iOS: a `file:` page stays same-origin with every address, as before, but sets no cookie through the bridge. Another frame without a host (`data:`, sandboxed, HTML loaded without a base address) now needs CORS for an Ajax request. Before, a `data:` page or HTML without a base address counted as same-origin with everything, and a sandboxed frame as the origin of its address. The `about:blank` and `srcdoc` iframes of a `file:` page keep its rule. An `about:blank` or `srcdoc` frame of a web page now counts as that page's origin.
- **[CN]** **行为变化**（iOS）：`file:` 页面与之前一样和所有地址同源，但经桥不设置任何 cookie。其他没有主机的 frame（`data:`、沙箱、不带基准地址加载的 HTML）的 Ajax 请求现在需要 CORS。此前 `data:` 页面与不带基准地址的 HTML 和任何地址都算同源，沙箱 frame 按其地址的源计算。`file:` 页面中的 `about:blank` 与 `srcdoc` iframe 沿用该页面的规则。网页中的 `about:blank` 或 `srcdoc` frame 现在按该页面的源计算。
- **[EN]** Ajax hook: a relative address in a `srcdoc` iframe is resolved against the parent page.
- **[CN]** Ajax hook：`srcdoc` iframe 中的相对地址按父页面解析。
- **[EN]** **Behaviour change**, iOS: a page of a custom scheme without a host (`myapp:///...`) now needs CORS for a request to another origin, like a page with a host. Before, it counted as same-origin with every target.
- **[CN]** **行为变化**（iOS）：没有主机的自定义 scheme 页面（`myapp:///...`）请求其他源时现在需要 CORS，与有主机的页面相同。此前它与任何目标都算同源。
- **[EN]** **Behaviour change**, iOS: `cylHandleSyncCall(withPrompt:defaultText:completionHandler:)` (without the frame) is deprecated and logs a warning. The caller is unknown without a frame: a hooked `document.cookie` read is empty, `setCookie` sets nothing and a synchronous Ajax request fails. Use `cylHandleSyncCall(withPrompt:defaultText:initiatedBy:completionHandler:)` with the `initiatedByFrame` of the prompt delegate method; `CYLWebView` does.
- **[CN]** **行为变化**（iOS）：`cylHandleSyncCall(withPrompt:defaultText:completionHandler:)`（不带 frame）已弃用并记录警告。没有 frame 时调用方未知：被 hook 的 `document.cookie` 读取为空、`setCookie` 不设置任何内容、同步 Ajax 请求失败。请使用 `cylHandleSyncCall(withPrompt:defaultText:initiatedBy:completionHandler:)` 并传入 prompt 代理方法的 `initiatedByFrame`；`CYLWebView` 已经这样做。
- **[EN]** **Behaviour change**, iOS: a `withCredentials` Ajax request to another site no longer carries cookies marked Strict or Lax, unless the hosts are related, the cookie's `Domain` covers the page's host, or both hosts are in `CYLJSBridgeConfig.ajaxSameSiteHosts`. A cookie without a SameSite mark is sent as before (a known limit). `cylFrameOrigin` and `cylFrameInfo` reach the built-in modules only (`cylFrameURL`: see the `frameURLKey` line).
- **[CN]** **行为变化**（iOS）：发往其他站点的 `withCredentials` Ajax 请求不再携带标记为 Strict 或 Lax 的 Cookie，除非两个主机相关、Cookie 的 `Domain` 覆盖页面主机，或两个主机都在 `CYLJSBridgeConfig.ajaxSameSiteHosts` 中。没有 SameSite 标记的 Cookie 照旧发送（已知限制）。`cylFrameOrigin` 与 `cylFrameInfo` 只传给内置模块（`cylFrameURL` 见 `frameURLKey` 一条）。
- **[EN]** **Behaviour change**, HarmonyOS below 6.0 (API 20): native Ajax serves only frames of the top page's origin; other frames use the browser's own `XMLHttpRequest` and do not go through the app's transport.
- **[EN]** **Behaviour change**, HarmonyOS: a sandboxed or `about:` (`srcdoc` too) iframe uses the browser's own `XMLHttpRequest`.
- **[CN]** **行为变化**（HarmonyOS 6.0 即 API 20 以下）：原生 Ajax 只服务与顶层页面同源的 frame；其他 frame 使用浏览器自带的 `XMLHttpRequest`，不经过 App 的传输层。
- **[CN]** **行为变化**（HarmonyOS）：沙箱或 `about:`（含 `srcdoc`）iframe 使用浏览器自带的 `XMLHttpRequest`。
- **[EN]** **Behaviour change**, Android and HarmonyOS: a header value from a page is stripped of spaces, tabs and line breaks at both ends, as in a browser. For the form type of a request only the three HTML form types are accepted.
- **[CN]** **行为变化**（Android、HarmonyOS）：页面给出的请求头值与浏览器一样去掉两端的空格、制表符与换行。请求的表单类型只接受三种 HTML 表单类型。
- **[EN]** **Behaviour change**, Android: new setting `CYLWebViewHttpDns.connectTimeoutMillis`, default 10000 ms as before. It limits the connection to every address the proxy tries, also hosts without a mapping and the system DNS fallback. A value is 1 to 2147483647, or null for the default; another value is refused.
- **[CN]** **行为变化**（Android）：新增设置 `CYLWebViewHttpDns.connectTimeoutMillis`，默认仍为 10000 毫秒。它限制代理尝试的每个地址的连接时间，包括没有映射的主机与系统 DNS 回退。取值为 1 到 2147483647，null 为默认值；其他值会被拒绝。
- **[EN]** **Behaviour change**, iOS offline packages (`CYLOfflinePackage`): a page that fetches another host through the network fallback now needs that host's CORS header (the fallback adds no `Access-Control-Allow-Origin: *` of its own; files of the package still carry it). The fallback refuses a redirect to another origin, and a sibling folder of the package folder is no longer served.
- **[CN]** **行为变化**（iOS 离线包 `CYLOfflinePackage`）：经网络回退请求其他主机的页面现在需要该主机的 CORS 头（回退不再自行添加 `Access-Control-Allow-Origin: *`，包内文件仍带有）。回退拒绝跨源重定向，离线包目录的同级目录不再可读。
- **[EN]** **Behaviour change**, Android (HarmonyOS: see its own line): a `withCredentials` Ajax request to another site no longer carries cookies marked Strict or Lax, unless their `Domain` covers the page's host (setting `ajaxSameSiteHosts`; Flutter: `CYLWebView(ajaxSameSiteHosts:)`).
- **[CN]** **行为变化**（Android；HarmonyOS 见单独一条）：发往其他站点的 `withCredentials` Ajax 请求不再携带标记为 Strict 或 Lax 的 Cookie，除非其 `Domain` 覆盖页面主机（设置 `ajaxSameSiteHosts`；Flutter：`CYLWebView(ajaxSameSiteHosts:)`）。
- **[EN]** **Behaviour change**, Android: an Ajax answer over `ajaxMaxResponseBytes` (default: a sixteenth of the largest heap) ends with status 0 and an error. A `dispatchCall` `send` of a synchronous request answers later, from a network thread.
- **[CN]** **行为变化**（Android）：超过 `ajaxMaxResponseBytes`（默认最大堆内存的十六分之一）的 Ajax 应答以状态 0 和错误结束。同步请求经 `dispatchCall` 发送 `send` 时改为稍后在网络线程回调。
- **[EN]** Android and HarmonyOS: an Ajax address is parsed once and only http and https are sent; header names must be HTTP tokens and values hold no line break. See [docs/AjaxHook.md](docs/AjaxHook.md).
- **[CN]** Android 与 HarmonyOS：Ajax 地址只解析一次，仅发送 http 与 https；请求头名称须为 HTTP token，值不含换行。见 [docs/AjaxHook.md](docs/AjaxHook.md)。
- **[EN]** **Behaviour change**, Android apps with their own `WebViewClient`: `onPageStarted()` without the address is deprecated, use `onPageStarted(url)`. With the old one, Ajax from `file:` pages counts as an origin of its own and needs CORS. On a WebView without `DOCUMENT_START_SCRIPT` and `WEB_MESSAGE_LISTENER` the Ajax hook now stays off.
- **[CN]** **行为变化**（自带 `WebViewClient` 的 Android App）：不带地址的 `onPageStarted()` 已弃用，请用 `onPageStarted(url)`。使用旧方法时，`file:` 页面的 Ajax 按独立的源处理，需要 CORS。不支持 `DOCUMENT_START_SCRIPT` 与 `WEB_MESSAGE_LISTENER` 的 WebView 上 Ajax hook 现在保持关闭。
- **[EN]** Android, React Native, Flutter: an app with R8 on and without Google Material no longer stops with `Missing class com.google.android.material.appbar.AppBarLayout`; the core's consumer rules cover it and the React Native and Flutter packages pass them on.
- **[CN]** Android、React Native、Flutter：开启 R8 且未使用 Google Material 的 App 不再因 `Missing class com.google.android.material.appbar.AppBarLayout` 中止；核心的 consumer 规则已覆盖，React Native 与 Flutter 包会传递这些规则。
- **[EN]** **Behaviour change**, Android and HarmonyOS: the origin of an Ajax request is the origin the web view reports for the calling frame, never a value from the page. A frame without one (`data:`, `about:` by address, sandboxed) needs CORS; `file:` pages keep same-origin access. See [docs/AjaxHook.md](docs/AjaxHook.md).
- **[CN]** **行为变化**（Android、HarmonyOS）：Ajax 请求的源取自 WebView 为调用方 frame 报告的源，绝不取页面传来的值。没有源的 frame（`data:`、按地址打开的 `about:`、沙箱）需要 CORS；`file:` 页面保持同源访问。见 [docs/AjaxHook.md](docs/AjaxHook.md)。
- **[EN]** Ajax hook (Android, HarmonyOS): `blob:` pages get the origin inside, every redirect hop is checked (CORS, new preflight, too many redirects is an error). **Behaviour change** for existing apps: custom HarmonyOS transports must return `url`. **Behaviour change**: React Native `fallbackToSystemDns()` now returns a Promise.
- **[CN]** Ajax hook（Android、HarmonyOS）：`blob:` 页面使用内部地址的源，每个重定向跳转都检查（CORS、重新预检、重定向过多为错误）。对现有应用的**行为变化**：鸿蒙自定义传输层必须返回 `url`。**行为变化**：React Native 的 `fallbackToSystemDns()` 改为返回 Promise。
- **[EN]** **Behaviour change**, HarmonyOS: redirect chains of an Ajax request follow the Fetch standard. Once a URL of the chain is not of the page's origin, every later answer needs CORS and cookies need `withCredentials`, also on the page's own origin. After another origin has redirected to a different one, `Origin` is `null`, in the preflight too, and the answer must allow `null` (or `*` without credentials).
- **[CN]** **行为变化**（HarmonyOS）：Ajax 请求的重定向链遵循 Fetch 标准。链中一旦出现不属于页面源的地址，之后每个应答都需要 CORS，Cookie 需要 `withCredentials`，回到页面自己的源也一样。其他源重定向到另一个源之后，`Origin` 为 `null`（预检中也是），应答必须允许 `null`（不带凭据时也可为 `*`）。
- **[EN]** Android and HarmonyOS: a page without an origin (`data:`; on Android also a sandboxed one) is allowed by `Access-Control-Allow-Origin: null`, with and without credentials, and only by that text (or `*` without credentials).
- **[CN]** Android 与 HarmonyOS：没有源的页面（`data:`；Android 上还包括沙箱页面）由 `Access-Control-Allow-Origin: null` 允许（带或不带凭据），且只认这个文本（不带凭据时也可为 `*`）。
- **[EN]** Android and HarmonyOS: every redirect to another origin than the page's that needs a preflight gets one, also when the host stays the same. A redirect that turns the request into a GET also drops `Content-Encoding`, `Content-Language` and `Content-Location`.
- **[CN]** Android 与 HarmonyOS：每个指向非页面源且需要预检的重定向都会预检，主机不变时也一样。把请求变成 GET 的重定向还会去掉 `Content-Encoding`、`Content-Language` 与 `Content-Location`。
- **[EN]** Android: `CYLWebViewPool` puts `ajaxSameSiteHosts` and `ajaxMaxResponseBytes` back to the configuration when a web view is given back.
- **[CN]** Android：归还 WebView 时 `CYLWebViewPool` 把 `ajaxSameSiteHosts` 与 `ajaxMaxResponseBytes` 恢复为配置值。
- **[EN]** **Behaviour change**, HarmonyOS host mapping: `100.64.0.0/10`, and a local IPv4 inside NAT64 (`64:ff9b::/96`) or 6to4 (`2002::/16`), count as local. An https host without a mapping that resolves to one gets 502; map it (`host=ip`) to reach it.
- **[CN]** **行为变化**（HarmonyOS 主机映射）：`100.64.0.0/10`，以及 NAT64（`64:ff9b::/96`）或 6to4（`2002::/16`）中嵌入的本地 IPv4，都算作本地地址。没有映射的 https 主机解析到这类地址时返回 502；要访问它请添加映射（`host=ip`）。
- **[EN]** Docs: the feature table of docs/CrossPlatform.md and the HarmonyOS README match the code again (Ajax hook, preloading, iOS origin rules and browser), and the Flutter texts no longer say the native Ajax hook makes no CORS check.
- **[CN]** 文档：docs/CrossPlatform.md 的功能表与鸿蒙 README 重新与代码一致（Ajax hook、预加载、iOS 来源规则与浏览器），Flutter 的说明不再称原生 Ajax hook 不做 CORS 检查。
- **[EN]** iOS demo: a scene lifecycle (`SceneDelegate`, scene manifest) so it starts on the iOS 27 runtime (`Application failed to launch: UIScene`); `NSAllowsLocalNetworking` removed from its `Info.plist` because next to `NSAllowsArbitraryLoads` it made ATS refuse plain http to the mapped hosts (-1022), so the HTTPDNS rows and scenario G never opened. Test `CYLDemoInfoPlistTests`.
- **[CN]** iOS 演示应用：加入场景生命周期（`SceneDelegate` 与 scene manifest），使其能在 iOS 27 运行时启动（`Application failed to launch: UIScene`）；从 `Info.plist` 删除 `NSAllowsLocalNetworking`，因为它与 `NSAllowsArbitraryLoads` 同时存在时 ATS 会拒绝对映射域名的明文 http（-1022），导致 HTTPDNS 条目与场景 G 一直打不开。测试 `CYLDemoInfoPlistTests`。
- **[EN]** HarmonyOS (commit `1e0265e`, Windows session), **behaviour change**: an https host without a mapping that resolves to a loopback, private or link-local address (an intranet name) now gets 502; map it (`host=ip`) to reach it. So the CONNECT proxy refuses such unmapped hosts (a mapping is the allow-list), `disable()` closes open tunnels, `enable()` and `disable()` run in order; the example local server checks a random token and a Host allow-list and has one deadline per connection; the HAP builds (`hvigorw assembleHap`), node tests 125 of 125; not run on a device.
- **[CN]** 鸿蒙（提交 `1e0265e`，Windows 会话），**行为变化**：没有映射的 https 主机如果解析到回环、私有或链路本地地址（例如内网域名），现在返回 502；要访问它请添加映射（`host=ip`）。即 CONNECT 代理拒绝这类未映射域名（映射即白名单），`disable()` 关闭已打开的隧道，`enable()` 与 `disable()` 按顺序执行；示例本地服务校验随机令牌与 Host 白名单，每个连接有一个期限；HAP 可构建（`hvigorw assembleHap`），node 测试 125 项全部通过；未在设备上运行。
- **[EN]** Android panel (commit `10517ec`): the run rules (queue, restore, load timeout, stale events, probe deadline) are in `CYLExamplePanelRunner.kt` with JVM tests, the panel's words are string resources (en, zh), Compare restores the declared switch value. React Native panel (commit `8f4492d`): a run-flow test renders the panel (Run, Compare, the 30 s cut, Run all).
- **[CN]** Android 面板（提交 `10517ec`）：运行规则（队列、恢复、加载超时、过期事件、探针期限）移到 `CYLExamplePanelRunner.kt` 并有 JVM 测试，面板文字改为字符串资源（en、zh），Compare 恢复声明的开关值。React Native 面板（提交 `8f4492d`）：运行流程测试渲染面板（Run、Compare、30 秒截断、Run all）。
- **[EN]** iOS `CYLLocalServer`: the 64 KB header limit (431) also holds when the whole request, blank line included, arrives in one read (a 70 KB header answered 200; found by running the demo on a simulator). One test added (18 of 18 pass). CI now runs only compile checks; the test jobs run on a manual trigger (docs/CI.md).
- **[CN]** iOS `CYLLocalServer`：整个请求（含空行）一次读完时，同样执行 64 KB 的头上限（431）（70 KB 的头曾返回 200；在模拟器上运行演示应用时发现）。新增一个测试（18 个全部通过）。CI 现在只运行编译检查；测试任务改为手动触发（docs/CI.md）。
- **[EN]** Android (review of #69): an SSL error counts as the main frame's when its address is the one the main frame was asked to load, including each redirect target and tapped link (`shouldOverrideUrlLoading`, API 24+), or the one the web view shows; addresses are compared without fragment and trailing slash, scheme and host in lower case (`CYLSslErrorText.isMainFrame`). JVM tests for the decision.
  **[CN]** Android（#69 评审）：SSL 错误的地址是主 frame 被要求加载的地址（包括每个重定向目标与点击的链接，`shouldOverrideUrlLoading`，API 24+）或 WebView 显示的地址时，算主 frame 的错误；比较地址时忽略片段与末尾斜杠，scheme 与主机小写（`CYLSslErrorText.isMainFrame`）。该判断有 JVM 测试。
- **[EN]** HarmonyOS CONNECT proxy (review of #70): a resolve or connect that never answers ends with a 502 after 15 s (`CYL_CONNECT_TIMEOUT_MS`, a third constructor argument of `CYLConnectSession`), and a connection that comes up late is closed. Node tests (78 pass); UNVERIFIED on a device (the ArkTS compiles since `1e0265e`).
  **[CN]** 鸿蒙 CONNECT 代理（#70 评审）：一直不应答的解析或连接在 15 秒后以 502 结束（`CYL_CONNECT_TIMEOUT_MS`，`CYLConnectSession` 的第三个构造参数），晚到的连接会被关闭。node 测试（78 通过）；未在设备上验证（ArkTS 自 `1e0265e` 起可编译）。
- **[EN]** Example panels (review of #53, #54): the rule "which page end ends the wait" is a tested function in Flutter (`cylEndBelongsToLoad`) and React Native (same name, origin based); card counts in the panel tests come from the shared file instead of `4 + 8 + 14`. Docs: platform matrix of the switches, Showcase notes of HarmonyOS re-checked, the panels put back the previous system-DNS value (docs said the default).
  **[CN]** 示例面板（#53、#54 评审）：“哪个页面的结束会结束等待”现在是 Flutter（`cylEndBelongsToLoad`）与 React Native（同名，按源判断）中经过测试的函数；面板测试中的卡片数量取自共用文件，不再写死 `4 + 8 + 14`。文档：开关的平台矩阵、复查了鸿蒙的展示组说明，面板恢复的是之前的系统 DNS 值（文档曾写默认值）。
- **[EN]** iOS `CYLLocalServer.stop()` returns once the system reports the listener cancelled (at most 1 s), so a `start()` right after it binds again (review of #57). Repeated header lines are joined: `, ` for most, `; ` for `Cookie` (before, the last line won). Android has the same rule now, and reads every line of a repeated header (the Ktor CIO `entries()` gave only the last one). Local run: 17 XCTest cases on an own simulator, `:cylwebview:testDebugUnitTest` and `:app:testDebugUnitTest`.
  **[CN]** iOS `CYLLocalServer.stop()` 在系统报告监听器已取消后才返回（最多 1 秒），之后立即 `start()` 可再次绑定（#57 评审）。同名头的多行会合并：多数用 `, `，`Cookie` 用 `; `（之前只保留最后一行）。Android 现在规则相同，并读取重复头的每一行（Ktor CIO 的 `entries()` 只给最后一行）。本机运行：自建模拟器上 17 个 XCTest 用例，以及 `:cylwebview:testDebugUnitTest`、`:app:testDebugUnitTest`。
- **[EN]** iOS `CYLJSBridgeNetworkEngine` (review of #67): `install` throws `anotherTransportInstalled` while another module's Ajax transport is set (nothing changes then); `uninstall` ends the engine's session. New tests: GET through 301/302/307, a POST answered 302 ends as a GET, Set-Cookie round trip, a refused connection ends with status 0 (8 tests, run locally). **Known gap, pinned by an expected failure in the test:** a POST answered 307 ends with status 0 (CYLCURLNetworking, another repository). Not tested yet: HTTPS with a mapped host.
  **[CN]** iOS `CYLJSBridgeNetworkEngine`（#67 评审）：其他模块的 Ajax 传输层已设置时，`install` 抛出 `anotherTransportInstalled`（此时不改变任何东西）；`uninstall` 结束引擎的 session。新测试：GET 经 301/302/307、被 302 应答的 POST 以 GET 结束、Set-Cookie 往返、连接被拒绝以状态码 0 结束（8 个测试，本机运行）。**已知缺口，由测试中的预期失败固定：** 被 307 应答的 POST 以状态码 0 结束（属于 CYLCURLNetworking，另一个仓库）。尚未测试：映射主机上的 HTTPS。
- **[EN]** HarmonyOS CONNECT proxy: a client may send at most 1 MiB before its tunnel is up; more answers 400 and closes (review of #70). Node test; UNVERIFIED on a device (the ArkTS compiles since `1e0265e`).
  **[CN]** 鸿蒙 CONNECT 代理：隧道建立前客户端最多发送 1 MiB，超过则应答 400 并关闭（#70 评审）。node 测试；未在设备上验证（ArkTS 自 `1e0265e` 起可编译）。
- **[EN]** Flutter example: a test of the run flow (about:blank first, a page that never ends is a timeout, the system-DNS flag is set and put back on every run); with the Flutter plugin change of C9a: `flutter analyze` clean, 21 plugin tests and 19 example tests pass locally.
  **[CN]** Flutter 示例：运行流程测试（先加载 about:blank、一直不结束的页面算超时、每次运行设置并恢复系统 DNS 开关）；连同 C9a 的 Flutter 插件改动：`flutter analyze` 无问题，本机通过 21 个插件测试与 19 个示例测试。
- **[EN]** Flutter and React Native example panels put back the previous system-DNS fallback value after a run (not `true`); new `CYLWebViewHttpDns.fallbackToSystemDns` getter (Flutter) and `fallbackToSystemDns()` (React Native). The React Native test ran locally; the Dart test ran later (2026-12-23). The Flutter getter is now a `Future<bool>` read from the native side.
  **[CN]** Flutter 与 React Native 示例面板在运行后恢复之前的系统 DNS 回退值（不是 `true`）；新增读取方法（Flutter `CYLWebViewHttpDns.fallbackToSystemDns`，React Native `fallbackToSystemDns()`）。RN 测试已在本机运行；Dart 测试后来（2026-12-23）已运行。Flutter 的读取方法现为从原生侧读取的 `Future<bool>`。
- **[EN]** iOS `CYLLocalServer`: the assets route refuses `..` as a path component only, so a file such as `a..b.txt` is served. CI also runs the React Native example's Test panel logic tests.
- **[CN]** iOS `CYLLocalServer`：资源路由只拒绝作为路径段的 `..`，因此 `a..b.txt` 这类文件可以访问。CI 同时运行 React Native 示例的测试面板逻辑测试。
- **[EN]** iOS `CYLJSBridgeNetworkEngine.uninstall()` (review of #67) undoes only what `install` set: a transport another module installed afterwards stays; the test no longer hard-codes the engine name. Compile-checked by CI only; redirects, cookies, errors and HTTPS/SNI tests are still open.
  **[CN]** iOS `CYLJSBridgeNetworkEngine.uninstall()`（#67 评审）只撤销 `install` 设置的内容：之后由其他模块装入的传输层保留；测试不再写死引擎名。仅由 CI 编译检查；重定向、Cookie、错误、HTTPS/SNI 测试仍待补。

- **[EN]** iOS: optional product `CYLWebViewControllerNetworkEngine` with `CYLJSBridgeNetworkEngine.install(hostMappings:configure:)`: the requests the Ajax hook takes over are sent by `CYLNetworkEngine` of CYLCURLNetworking (libcurl by default) through a `URLSession` the engine installed itself into, so HTTPDNS answers and the native stack apply to hooked Ajax; the page gets real response headers and the streamed body; `CYLWebHostMapping.setHostMappings` feeds it too (exclusive with `CYLJSBridgeCronet`: one `mappingsHandler`). Opt-in, off by default; the built-in path and the local-proxy road are unchanged. `Package.swift` now pins CYLCURLNetworking by revision `4135ac9` (master with PR 19 to 21; 0.3.0 has no libcurl engine), with a TODO to go back to a version. New tests `CYLJSBridgeNetworkEngineTests` (3).
- **[CN]** iOS：新增可选产品 `CYLWebViewControllerNetworkEngine` 与 `CYLJSBridgeNetworkEngine.install(hostMappings:configure:)`：Ajax hook 接管的请求由 CYLCURLNetworking 的 `CYLNetworkEngine`（默认 libcurl）通过引擎自行装入的 `URLSession` 发送，HTTPDNS 答案与原生网络栈因此对被 hook 的 Ajax 生效；页面拿到真实响应头与流式响应体；`CYLWebHostMapping.setHostMappings` 也会供给它（与 `CYLJSBridgeCronet` 互斥：只有一个 `mappingsHandler`）。需主动开启，默认关闭；内置路径与本地代理路径不变。`Package.swift` 现按 revision `4135ac9` 依赖 CYLCURLNetworking（含 PR 19 至 21 的 master；0.3.0 不含 libcurl 引擎），并留有改回版本号的 TODO。新增测试 `CYLJSBridgeNetworkEngineTests`（3 个）。
- **[EN]** HarmonyOS: the new optional DNS case field `fallbackToSystemDns` (case B: false) is not read by the panel and does not need to be: the HarmonyOS host-mapping proxy (`CYLHostMappingProxy`, static code, UNVERIFIED) sends only unmapped hosts to the system resolver and never falls back from a mapped IP, so case B already runs as the field asks. The rewritten B and D texts come from the shared file. Node tests: `entry/test` and `cylwebview/test` 111 (104 run, 7 skipped stand-ins, 0 failed) after merging `feat/panel-v2-harmony` and `feat/harmony-local-server`; `scripts/shared-scenarios.test.js` 12 of 12, `shared-checks.test.js` 5 of 5. Case B was run on the emulator on 2026-12-19 (Passed, `ERR_TUNNEL_CONNECTION_FAILED`).
- **[CN]** 鸿蒙：新增的可选 DNS 用例字段 `fallbackToSystemDns`（用例 B：false）不被面板读取，也不需要：鸿蒙的域名映射代理（`CYLHostMappingProxy`，静态代码，未验证）只把未映射的主机交给系统解析，对已映射的 IP 从不回退，所以用例 B 本来就按该字段的要求运行。B 与 D 的新文字来自共用文件。node 测试：合并 `feat/panel-v2-harmony` 与 `feat/harmony-local-server` 之后 `entry/test` 与 `cylwebview/test` 共 111 项（运行 104 项，7 项为占位跳过，0 失败）；`scripts/shared-scenarios.test.js` 12 项通过，`shared-checks.test.js` 5 项通过。用例 B 已于 2026-12-19 在模拟器上运行（Passed，`ERR_TUNNEL_CONNECTION_FAILED`）。
- **[EN]** Android: `CYLWebViewHttpDns.fallbackToSystemDns` (default true; applies to the running proxy and a later one; `docs/HTTPDNS-Android.md`). DNS case B now runs with it off (new optional case field `fallbackToSystemDns` in `cyl_webview_scenarios.json`, checked by `scripts/shared-scenarios.test.js`), so it fails the same way on every platform and clean network; case D keeps it on and says so; the Android panel sets it before a run and restores the default. Texts of B and D rewritten (`docs/Example-DNS-Pollution.md`, task 37).
- **[CN]** Android：新增 `CYLWebViewHttpDns.fallbackToSystemDns`（默认 true；作用于正在运行的代理和之后创建的代理；`docs/HTTPDNS-Android.md`）。DNS 用例 B 现在关闭它运行（`cyl_webview_scenarios.json` 新增可选用例字段 `fallbackToSystemDns`，由 `scripts/shared-scenarios.test.js` 校验），因此在各平台、干净网络上失败的方式一致；用例 D 保持开启并说明；Android 面板运行前设置、运行后恢复默认值。B 与 D 的文字已重写（`docs/Example-DNS-Pollution.md`，任务 37）。
- **[EN]** HarmonyOS Test panel: `eventLog` is disabled again with a `notReady` reason (the data file named an API, but the example has no event tags, so the enabled tag did nothing); Compare ON vs OFF and the live switches are documented as they are now (`ajaxHook`, `hostMapping`, `webViewPool`).
- **[CN]** 鸿蒙测试面板：`eventLog` 重新禁用并给出 `notReady` 原因（数据文件曾指明 API，但示例没有事件标签，启用的标签没有作用）；Compare ON vs OFF 与可用开关的文档已与现状一致（`ajaxHook`、`hostMapping`、`webViewPool`）。
- **[EN]** HarmonyOS Test panel: a card with a host mapping field (DNS cases B, C, D) now runs with the mapping of its field while `hostMapping` is on; before, the proxy kept the start parameter's empty mapping and case B loaded the real page (found on the emulator; after the fix case B passes with `ERR_TUNNEL_CONNECTION_FAILED`).
- **[CN]** 鸿蒙测试面板：带主机映射输入框的卡片（DNS 用例 B、C、D）在 `hostMapping` 开启时使用其输入框中的映射；之前代理沿用启动参数的空映射，用例 B 会加载到真实页面（在模拟器上发现；修复后用例 B 以 `ERR_TUNNEL_CONNECTION_FAILED` 通过）。
- **[EN]** HarmonyOS Test panel: `eventLog` is disabled again with a `notReady` reason (the data file named an API, but the example has no event tags, so the enabled tag did nothing); Compare ON vs OFF stays disabled (the compare run is not written for HarmonyOS yet) and the live switches are documented as they are now, with the emulator run (hostMapping: GitHub login 9 of 9 with a GitHub IP, `ERR_TUNNEL_CONNECTION_FAILED` with a wrong one) (`ajaxHook`, `hostMapping`, `webViewPool`).
- **[CN]** 鸿蒙测试面板：`eventLog` 重新禁用并给出 `notReady` 原因（数据文件曾指明 API，但示例没有事件标签，启用的标签没有作用）；Compare ON vs OFF 仍为禁用（鸿蒙的对比运行尚未编写），可用开关的文档已与现状一致，并附模拟器运行结果（hostMapping：GitHub IP 时 GitHub 登录页 9/9，错误 IP 时 `ERR_TUNNEL_CONNECTION_FAILED`）（`ajaxHook`、`hostMapping`、`webViewPool`）。
- **[EN]** HarmonyOS Test panel v2: a 30 s timeout is its own result "Timed out" (`cylRunRows(..., timedOut)`), never a pass for `expectLoadFail`; the empty switch list says "None: every switch is off for this scenario." Node test added (13 of 13 in `CYLExampleScenarioLogic.test.mjs`); the ArkTS page was not built (no hvigor run).
- **[CN]** 鸿蒙测试面板 v2：30 秒超时是单独的结果“Timed out（超时）”（`cylRunRows(..., timedOut)`），对 `expectLoadFail` 绝不算通过；空开关列表显示 “None: every switch is off for this scenario.”。新增 node 测试（`CYLExampleScenarioLogic.test.mjs` 13/13）；ArkTS 页面未构建（没有运行 hvigor）。
- **[EN]** iOS `CYLLocalServer` (review of #57): a route prefix matches whole path segments (`/echo` no longer answers `/echoes`); a failed restart after the app returns from the background is kept for the next `start()` instead of dropped; the demo `/status/<n>` accepts only 200–599; stale "not compiled" notes removed. Compile-checked by CI only.
  **[CN]** iOS `CYLLocalServer`（#57 评审）：路由前缀按完整路径段匹配；App 回到前台时重启失败会留给下一次 `start()`；演示的 `/status/<n>` 只接受 200–599；删除过时的“未编译”说明。仅由 CI 编译检查。

- **[EN]** HarmonyOS: `CYLWebViewPreloader` (engine warm-up, preconnect, page prefetch; ArkWeb has no reusable Web instance, so this is not an instance pool) and `CYLWebHostMapping` (a local CONNECT proxy on `TCPSocketServer` plus `ProxyController.applyProxyOverride`, HTTPDNS for ArkWeb pages), **UNVERIFIED static code** (task 33): the rules and the proxy session have 9 node tests; **compiled with `hvigorw assembleHap` (2026-12-19, BUILD SUCCESSFUL, head `b85b0a5`)**, `hostMapping` run on the emulator (githubLogin 9 of 9 with a GitHub IP, `ERR_TUNNEL_CONNECTION_FAILED` with a wrong IP), `webViewPool` and a device not run. See [docs/HarmonyOS-Pool-HostMapping.md](docs/HarmonyOS-Pool-HostMapping.md).
- **[CN]** 鸿蒙：`CYLWebViewPreloader`（引擎预热、预连接、页面预取；ArkWeb 没有可复用的 Web 实例，因此不是实例池）与 `CYLWebHostMapping`（`TCPSocketServer` 上的本地 CONNECT 代理加 `ProxyController.applyProxyOverride`，ArkWeb 页面的 HTTPDNS），**未验证的静态代码**（任务 33）：规则与代理会话有 9 个 node 测试；**已用 `hvigorw assembleHap` 编译通过（2026-12-19，BUILD SUCCESSFUL）**，`hostMapping` 已在模拟器运行（GitHub IP 时 githubLogin 9/9，错误 IP 时 `ERR_TUNNEL_CONNECTION_FAILED`），`webViewPool` 与真机未运行。见 [docs/HarmonyOS-Pool-HostMapping.md](docs/HarmonyOS-Pool-HostMapping.md)。
- **[EN]** HarmonyOS default Ajax transport: at most 6 Remote Communication Kit sessions (`net.http` clients before `e36cbe6`) at once, the rest wait in order (UNVERIFIED on a run; compiled together with the hook, see `docs/HarmonyOS-Parity.md`). **[CN]** HarmonyOS 默认 Ajax 传输层：同时最多 6 个 Remote Communication Kit 会话（`e36cbe6` 之前为 `net.http` 客户端），其余按顺序等待（未在运行中验证；已随 hook 一起编译，见 `docs/HarmonyOS-Parity.md`）。
- **[EN]** iOS: `CYLLocalServer` on Network.framework `NWListener` in a new SwiftPM target / product `CYLLocalServerKit` (the library `CYLWebViewController` stays server-free): bound to 127.0.0.1 with a system port, `start(token:)` waits until `.ready`, `stop()`, `port`, `origin(host:)`, longest-prefix routes, `assetRoute` (MIME, `..` refused), token, repeated `Set-Cookie`, restart on foreground; the demo gets the Android example routes (`CYLExampleLocalServer`), two home rows and `NSAllowsLocalNetworking`; 13 XCTest cases. **Written without a Swift toolchain; compiled by CI on a macOS runner (library, demo app) and the 13 XCTest cases passed on an iOS simulator there (run 50181726793); NOT run in the demo app or on a device**; the owner's remaining test steps are in [docs/Local-Server.md](docs/Local-Server.md) (task 34). The Test panel group waits for the Mac-side panel.
- **[CN]** iOS：基于 Network.framework `NWListener` 的 `CYLLocalServer`，放在新的 SwiftPM target / product `CYLLocalServerKit`（库 `CYLWebViewController` 仍不含服务器）：绑定 127.0.0.1 与系统端口，`start(token:)` 等到 `.ready`，`stop()`、`port`、`origin(host:)`、最长前缀路由、`assetRoute`（MIME、拒绝 `..`）、令牌、重复 `Set-Cookie`、回到前台时重启；演示应用获得 Android 示例的路由（`CYLExampleLocalServer`）、首页两个条目与 `NSAllowsLocalNetworking`；13 个 XCTest 用例。**在没有 Swift 工具链的机器上编写；CI 已在 macOS 上编译（库、演示应用），13 个 XCTest 用例在那里的 iOS 模拟器上通过（run 50181726793）；未在演示应用或真机中运行**；负责人剩余的测试步骤见 [docs/Local-Server.md](docs/Local-Server.md)（任务 34）。测试面板组等待 Mac 端的面板。
- **[EN]** Android core, review items of #60: `CYLLocalServer` keeps the request log under one lock (no over-trimming from several handler threads). CI: new job `android-r8` builds `:app:assembleMinified` (a debug-signed `minified` build type with R8 on), which guards `cylwebview/consumer-rules.pro`. Not done: emulator A to H on this head and the `shrinkResources` crash (see the PR).
- **[CN]** Android 核心，#60 的评审项：`CYLLocalServer` 用同一把锁维护请求记录（多个处理线程下不会过度裁剪）。CI：新增 `android-r8` 任务，构建 `:app:assembleMinified`（开启 R8、使用 debug 签名的 `minified` 构建类型），守住 `cylwebview/consumer-rules.pro`。未完成：此提交上的模拟器 A 至 H 与 `shrinkResources` 崩溃（见 PR）。
- **[EN]** React Native `CYLWebViewHttpDns`: `setFallbackToSystemDns` is optional on the native type (an older native module without it still enables); a failed `enable` (false or thrown) puts the flag back to the value this API set before (default true). Tested in `src/__tests__/CYLWebViewHttpDns.test.mjs`.
- **[CN]** React Native `CYLWebViewHttpDns`：原生类型中 `setFallbackToSystemDns` 为可选（没有它的旧原生模块仍可启用）；`enable` 失败（返回 false 或抛错）时，把开关恢复为本 API 之前设置的值（默认 true）。测试在 `src/__tests__/CYLWebViewHttpDns.test.mjs`。
- **[EN]** React Native: `CYLWebViewHttpDns.setFallbackToSystemDns` and `enable(map, { fallbackToSystemDns })` over the new Android option (native method `setFallbackToSystemDns`); the example panel applies the case field `fallbackToSystemDns` (DNS case B off, default restored after the run), so B no longer opens through the system DNS and behaves like Android. Node tests with a fake native module and for the panel logic (15 pass); the changed files pass `tsc --strict`; the Kotlin module and the panel `.tsx` were not compiled (no Gradle or Metro run).
- **[CN]** React Native：在新的 Android 选项之上新增 `CYLWebViewHttpDns.setFallbackToSystemDns` 与 `enable(map, { fallbackToSystemDns })`（原生方法 `setFallbackToSystemDns`）；示例面板应用用例字段 `fallbackToSystemDns`（DNS 用例 B 关闭，运行后恢复默认值），因此 B 不再经系统 DNS 打开，与 Android 表现一致。使用假原生模块的 node 测试与面板逻辑测试（15 项通过）；改动的文件通过 `tsc --strict`；Kotlin 模块与面板 `.tsx` 未编译（没有运行 Gradle 或 Metro）。
- **[EN]** React Native example: fixed the one type error of the Test panel (`setTimeout(resolve, ...)` in `loadAndProbe`) found by the first `tsc` run over `example/src` and `App.tsx`; the package now type-checks clean.
- **[CN]** React Native 示例：修复测试面板唯一的类型错误（`loadAndProbe` 中的 `setTimeout(resolve, ...)`），它在首次对 `example/src` 与 `App.tsx` 运行 `tsc` 时发现；整个包现在类型检查通过。
- **[EN]** React Native Test panel v2: a 30 s timeout is its own result "Timed out" (`timedOut` of the run, shared with the Android wording), never a pass for `expectLoadFail`; the empty switch list says "None: every switch is off for this scenario." The late end of a previous page already could not end a run here (the wait matches the address by origin, and `about:blank` first). Node tests added (26 pass); `tsc --strict` on the logic files.
- **[CN]** React Native 测试面板 v2：30 秒超时是单独的结果“Timed out（超时）”（运行的 `timedOut`，措辞与 Android 相同），对 `expectLoadFail` 绝不算通过；空开关列表显示 “None: every switch is off for this scenario.”。上一个页面迟到的结束事件在这里本来就不能结束本次运行（等待按地址的 origin 匹配，且先加载 `about:blank`）。新增 node 测试（26 项通过）；逻辑文件通过 `tsc --strict`。
- **[EN]** Flutter: `CYLWebViewHttpDns.setFallbackToSystemDns` and `enable(..., fallbackToSystemDns:)` over the new Android option; the example panel applies the case field `fallbackToSystemDns` (DNS case B off, default restored after the run), so B no longer opens through the system DNS and behaves like Android. Dart tests (mocked channel, panel logic); `flutter analyze --no-pub` clean; the Kotlin plugin change was not compiled.
- **[CN]** Flutter：在新的 Android 选项之上新增 `CYLWebViewHttpDns.setFallbackToSystemDns` 与 `enable(..., fallbackToSystemDns:)`；示例面板应用用例字段 `fallbackToSystemDns`（DNS 用例 B 关闭，运行后恢复默认值），因此 B 不再经系统 DNS 打开，与 Android 表现一致。Dart 测试（模拟 channel、面板逻辑）；`flutter analyze --no-pub` 无问题；Kotlin 插件的改动未编译。
- **[EN]** Flutter example Android build: fixed `Namespace 'com.cyl.tabbar' is used in multiple modules` (the follow-up of #46). `example/android/settings.gradle.kts` sets `cylAndroidRoot` for the `cyl_tab_bar_controller` plugin only (to a folder without `cyltabbar/src/main/kotlin`), so the plugin uses the published coordinate, which the included build already resolves to `:cyltabbar`; the sources are built once. Verified: `flutter build apk --debug --no-pub` of the example succeeds. Not run: the app on an emulator or device.
- **[CN]** Flutter 示例 Android 构建：修复 `Namespace 'com.cyl.tabbar' is used in multiple modules`（#46 的后续）。`example/android/settings.gradle.kts` 只对 `cyl_tab_bar_controller` 插件设置 `cylAndroidRoot`（指向没有 `cyltabbar/src/main/kotlin` 的目录），插件因此使用已发布的坐标，而 included build 已把它解析为 `:cyltabbar`；源码只构建一次。已验证：示例的 `flutter build apk --debug --no-pub` 成功。未运行：模拟器或设备上的应用。
- **[EN]** Flutter Test panel v2: the late end of a previous page can no longer end a run (the wait takes the end of `about:blank` only while it waits for `about:blank`, and ignores it while it waits for the target, as Android's `blankFirst`); a 30 s timeout is its own result "Timed out", never a pass for `expectLoadFail`; the empty switch list says "None: every switch is off for this scenario." Dart tests added; `flutter analyze --no-pub` clean.
- **[CN]** Flutter 测试面板 v2：上一个页面迟到的结束事件不再能结束本次运行（等待 `about:blank` 时只认它自己的结束，等待目标页面时忽略它，同 Android 的 `blankFirst`）；30 秒超时是单独的结果“Timed out（超时）”，对 `expectLoadFail` 绝不算通过；空开关列表显示 “None: every switch is off for this scenario.”。新增 Dart 测试；`flutter analyze --no-pub` 无问题。
- **[EN]** Android Test panel v2: a run that neither finishes nor fails in 30 s is now its own result, "Timed out" (never a pass, not even for `expectLoadFail`: a hanging page is not a refused one; before, the limit counted as "Page did not load: expected"), with `CYLPanelRun.timedOut` and a JVM test; the detail view of a scenario with no switch on says "None: every switch is off for this scenario." instead of "needs no switch" (`docs/Example-Test-Panel.md`).
- **[CN]** Android 测试面板 v2：30 秒内既没有结束也没有失败的运行现在是单独的结果“Timed out（超时）”（绝不算通过，即使有 `expectLoadFail`：一直挂起的页面不等于被拒绝的页面；此前该上限被计为“Page did not load: expected”），新增 `CYLPanelRun.timedOut` 与 JVM 测试；没有开启任何开关的场景，详情页显示 “None: every switch is off for this scenario.”，不再写 “needs no switch”（`docs/Example-Test-Panel.md`）。
- **[EN]** Android example: Test panel v2 (task 34, `docs/Example-Test-Panel.md` section Panel v2). Scenario cards (title by device language, one sentence, state as a CVCM tag) for the real pages, the local server and the DNS pollution cases; a detail view (what happens / what you should see / what it proves, the switches as CVCM tags, the mapping in CYLSearch); a **Compare ON vs OFF** button that runs a scenario with its key switch on and off and shows two columns with a tick or cross per check and a one-line verdict; manual cases as a checklist with I saw it / I did not; a summary strip with Run all automated (30 s per scenario). Logic in `CYLExamplePanelModel.kt` with 7 JVM tests; optional `compareSwitch` / `expectLoadFail` in the shared file (validated in CI). On the emulator: local DNS case ON 2/2, OFF 0/2; echo and GitHub login same with the Ajax hook off; Run all 16 scenarios, 15 passed, DNS case B failed (the library falls back to the system DNS, the case text says the page must not open). Other platforms are TODO.
- **[CN]** Android 示例：测试面板 v2（任务 34，`docs/Example-Test-Panel.md` 的 Panel v2 一节）。真实页面、本地服务、DNS 污染用例都是场景卡片（标题随设备语言、一句话、状态为 CVCM 标签）；详情页（发生了什么 / 你应该看到什么 / 它证明什么，开关用 CVCM 标签，映射用 CYLSearch）；**对比开 / 关** 按钮：以关键开关开启和关闭各运行一次，显示两列、每项检查一个对勾或叉号和一行结论；手动用例为带“我看到了 / 我没看到”的清单；汇总条带“全部自动运行”（每个场景 30 秒）。逻辑在 `CYLExamplePanelModel.kt`，7 个 JVM 测试；共用文件新增可选 `compareSwitch` / `expectLoadFail`（CI 校验）。模拟器上：本地 DNS 用例开 2/2、关 0/2；回显与 GitHub 登录在关闭 Ajax 钩子后结果相同；全部运行 16 个场景，15 通过，DNS 用例 B 失败（库回退到系统 DNS，而用例文字写页面不应打开）。其他平台待办。

- **[EN]** HarmonyOS example: Test panel v2. Scenario and DNS pollution cases as cards with a status chip (Not run / Passed / Failed / Manual / Not ported / Not available here), a detail view, manual checklists, a summary strip and 'Run all automated'; Compare ON vs OFF is disabled with 'this platform cannot flip this switch' because no switch is live on HarmonyOS. The logic is `entry/src/main/ets/example/CYLExampleScenarioLogic.ts` with 12 node tests (wording aligned with the Android panel, PR #61, on 2026-12-18: status names, verdict sentences, `<real IP>` refusal, `about:blank` before each run, first-row 'Page loads', `compareSwitch` / `expectLoadFail`); `hvigorw assembleHap` compiled and packaged; not run on a device.
- **[CN]** 鸿蒙示例：测试面板 v2。场景与 DNS 污染用例以带状态标签（Not run / Passed / Failed / Manual / Not ported / Not available here）的卡片显示，含详情页、手动清单、汇总条与“Run all automated”；鸿蒙没有可用开关，Compare ON vs OFF 禁用并写明“this platform cannot flip this switch”。逻辑为 `entry/src/main/ets/example/CYLExampleScenarioLogic.ts`，含 12 个 node 测试（2026-12-18 措辞与 Android 面板 PR #61 对齐：状态名、结论句子、`<real IP>` 拒绝提示、每次运行前加载 `about:blank`、第一行“Page loads”、`compareSwitch` / `expectLoadFail`）；`hvigorw assembleHap` 已编译并打包；未在设备上运行。

- **[EN]** Android core: `CYLLocalServer`, a small dependency-free HTTP server on JDK sockets (127.0.0.1 only, system port, routes by path prefix, optional token, `assetRoute` serving Android assets with MIME by extension incl. `.wasm`, `origin("127.0.0.1")` / `origin("localhost")` as two origins), for test pages and `http://localhost` needs; not NanoHTTPD / AndroidAsync (stale). Example: `CYLExampleLocalServer` with `/echo`, an SSO redirect chain over two origins, `/status`, `/slow`, `/cookie`, `/dns`; pages in `Example-Shared/web/local`; a Test panel group "Local server" from the new key `localServerScenarios` (8 scenarios, all run on the emulator); the example's Network Security Config moved from debug to main (adds `api.cyl.test`). Fixed in the panel: the Ajax hook switch showed a false "no web view" error. Docs: [docs/Local-Server.md](docs/Local-Server.md) (task 33). iOS, Flutter / React Native wrappers and HarmonyOS are TODO; Mini Program is impossible.
- **[CN]** Android 核心：`CYLLocalServer`，基于 JDK socket 的无依赖小型 HTTP 服务（仅 127.0.0.1、系统分配端口、按路径前缀路由、可选令牌、`assetRoute` 从 Android assets 提供文件并按扩展名设置 MIME（含 `.wasm`）、`origin("127.0.0.1")` / `origin("localhost")` 两个来源），用于测试页面与 `http://localhost` 需求；不使用已停更的 NanoHTTPD / AndroidAsync。示例：`CYLExampleLocalServer`（`/echo`、跨两个来源的 SSO 重定向链、`/status`、`/slow`、`/cookie`、`/dns`）；页面在 `Example-Shared/web/local`；测试面板新增“Local server”组，数据来自新键 `localServerScenarios`（8 个场景，均已在模拟器上运行）；示例的 Network Security Config 由 debug 移到 main（新增 `api.cyl.test`）。面板中修复：Ajax 钩子开关的错误提示“no web view”。文档：[docs/Local-Server.md](docs/Local-Server.md)（任务 33）。iOS、Flutter / React Native 封装与 HarmonyOS 待办；小程序无法实现。
- **[EN]** Android example: the Test panel (task 31). A "Test" item at the top right of the Browser tab opens CVCM tags for the switches (live: `ajaxHook`, `hostMapping` with a CYLSearch `host=ip` field, `webViewPool` for the next Browser view; the other ten disabled with the reason of the shared file) and a list of scenarios that runs the GitHub login page with exactly its `runWith` switches and shows PASS / FAIL per probe. Logic in `CYLExampleScenarios` with 3 JVM unit tests (run, pass). Built; on the emulator the GitHub login scenario passed 8 of 8; the other scenarios and the off-switch comparison were not run.
- **[CN]** Android 示例：测试面板（任务 31）。Browser 页右上角的“Test”打开面板：开关用 CVCM 标签（可用：`ajaxHook`、带 CYLSearch `host=ip` 输入框的 `hostMapping`、对之后 Browser 视图生效的 `webViewPool`；其余十项禁用并显示共用文件中的原因）和场景列表：以恰好其 `runWith` 的开关运行 GitHub 登录页，并逐项显示 PASS / FAIL。逻辑在 `CYLExampleScenarios`，有 3 个 JVM 单元测试（已运行，通过）。已构建；在模拟器上 GitHub 登录场景 8 项全部通过；其余场景与关闭开关的对照未运行。
- **[EN]** React Native example: Test panel v2. Scenarios and DNS cases are cards with a status chip (Not run / Passed / Failed / Manual / Not ported / Not available here), a detail view (what happens, what you should see, what it proves, the switches as live tags, the host mapping in a CYLSearch field), "Compare ON vs OFF" with two columns and a verdict line, a checklist for manual cases, and a strip with "Run all automated". Pure logic in `example/src/cylPanelV2Logic.ts` (6 node tests pass; `tsc --strict` clean for it and for the panel against the library sources); not run on an emulator.
- **[CN]** React Native 示例：测试面板 v2。场景与 DNS 用例是带状态标签（未运行 / 通过 / 失败 / 手动 / 未移植 / 本平台不可用）的卡片，详情页（发生了什么、应该看到什么、证明了什么、开关标签、CYLSearch 中的主机映射）、两列并排并带结论行的 "Compare ON vs OFF"、手动用例的检查清单，以及带 "Run all automated" 的统计条。纯逻辑在 `example/src/cylPanelV2Logic.ts`（6 个 node 测试通过；它与面板对照库源码的 `tsc --strict` 均无错误）；未在模拟器上运行。
- **[EN]** React Native example: Test panel v2 aligned with the Android panel v2 (PR #61, 2026-12-18): same statuses (Not run / Passed / Failed / Manual / Not ported; "Not available here" is gone), summary strip, verdict sentences, plain-word checks with the value found, the load as the first row, `expectLoadFail` and `compareSwitch` from the shared file, `about:blank` before each run, 30 s per run, I saw it / I did not checklist, `<real IP>` refusal and the Run all queue; the cards now include the 8 local server scenarios (Not run, "Cannot run yet"). The logic is in `cylPanelV2Logic.ts` with 9 Node tests.
- **[CN]** React Native 示例：测试面板 v2 与 Android 面板 v2（PR #61，2026-12-18）对齐：状态相同（Not run / Passed / Failed / Manual / Not ported，取消 "Not available here"）、汇总条、结论句、带找到的值的白话检查项、“页面是否加载”为第一行、使用共用文件的 `expectLoadFail` 与 `compareSwitch`、每次运行前加载 `about:blank`、每次运行 30 秒、I saw it / I did not 清单、`<real IP>` 拒绝提示与 Run all 队列；卡片现包含 8 个本地服务场景（Not run，"Cannot run yet"）。逻辑在 `cylPanelV2Logic.ts`，有 9 个 Node 测试。
- **[EN]** Flutter example: Test panel v2. Scenario cards with a status chip (Not run / Passed / Failed / Manual / Not ported / Not available here), a detail view (what happens, what you should see, what it proves, the switches, host mapping prefilled), `Compare ON vs OFF` with two columns and a summary, a manual checklist, and a Passed / Failed / Not run strip with `Run all automated`. Pure logic in `example/lib/cyl_example_panel_logic.dart` with tests. Aligned with the Android panel v2 (PR #61, 2026-12-18): same status wording (`✓ Passed` / `✗ Failed`), verdict sentences (`ON 4/4, OFF 2/4: the switch matters (changed: form, fields)`, `Same result (ON 4/4, OFF 4/4): this switch does not matter here`, `Page did not load: expected`), the page-loads first row, `expectLoadFail` and `compareSwitch` of the shared file, `about:blank` before each run, Run all rules, refusal messages and group headings; kept for Flutter: `Not available here` for cases that need Android's local server and native probes shown as skipped.
- **[CN]** Flutter 示例：测试面板 v2。带状态标签（未运行 / 通过 / 失败 / 人工 / 未移植 / 此处不可用）的场景卡片，详情页（发生什么、应看到什么、证明什么、所用开关、预填域名映射），两列并排并给出结论的“开/关对照”，人工清单，以及带“Run all automated”的通过 / 失败 / 未运行汇总条。纯逻辑在 `example/lib/cyl_example_panel_logic.dart`，附测试。已与 Android 面板 v2（PR #61，2026-12-18）对齐：状态文字（`✓ Passed` / `✗ Failed`）、结论句子（`ON 4/4, OFF 2/4: the switch matters (changed: form, fields)`、`Same result (ON 4/4, OFF 4/4): this switch does not matter here`、`Page did not load: expected`）、首行“页面是否加载”、共用文件的 `expectLoadFail` 与 `compareSwitch`、每次运行前加载 `about:blank`、全部运行规则、拒绝运行提示与分组标题；Flutter 保留：需要 Android 本地服务的用例显示 `Not available here`，原生检查显示为跳过。

- **[EN]** Android core: a certificate error on the main frame now shows the component's error page (`CYLWebViewContainer.onReceivedSslError`, words in `CYLSslErrorText`, 2 JVM tests); it was a blank page without any callback. Example: `/echo` answers `sentBy` (`app` or `web view`) and the Showcase Ajax inspector shows it, so hook ON and OFF differ on Android. Checked on the emulator: the error page against a local self-signed server, `sent by` ON / OFF, dark mode of `bridge`, `cookies`, `sso`, `network` (no change needed). `docs/Example-Showcase.md` has its Chinese text in every section; the root README names the Showcase.
- **[CN]** Android 核心：主框架上的证书错误现在显示组件的错误页（`CYLWebViewContainer.onReceivedSslError`，文字在 `CYLSslErrorText`，2 个 JVM 测试）；此前是没有任何回调的空白页。示例：`/echo` 返回 `sentBy`（`app` 或 `web view`），Showcase 的 Ajax 检查器显示它，因此 Android 上钩子开启与关闭有了差别。已在模拟器上验证：对本机自签名服务的错误页、开启 / 关闭的 `sent by`、`bridge`、`cookies`、`sso`、`network` 的深色模式（无需修改）。`docs/Example-Showcase.md` 每一节都有中文文本；根 README 提到了 Showcase。
- **[EN]** Android example: the Showcase (task 38, `docs/Example-Showcase.md`), the first group of the Test panel. Nine demo sites that make a feature visible: our own pages in `Example-Shared/web/showcase/` on the app's own server (where did my request go with the host mapping on and off, Ajax inspector, JSBridge playground, cookie jar, single sign-on chain, slow network and errors; bilingual, dark mode, one `withToken` snippet, only routes of the Android server, which the iOS and HarmonyOS servers of #57 and #62 also have) and three real sites (GitHub login, an httpbin redirect with a cookie, a plain http page that the component's error page answers). Cards with a promise, the switches as CVCM tags and Open demo; a dismissable "What to look at" banner; ON / OFF side by side for the Ajax inspector (`CYLExampleCompareActivity`, two web views, the hook is per web view) and one after the other with a banner button for the host mapping (process wide) and the Browser tab's Ajax hook. Data: `showcase` in `cyl_webview_scenarios.json`, validated in `scripts/shared-scenarios.test.js` (16 tests); 7 JVM tests; every demo looked at on the emulator. `local/sso.html` shows each hop as a card (ids kept). Found, not fixed: a certificate error shows nothing (no `onReceivedSslError` in the core). Other platforms are TODO.
- **[CN]** Android 示例：展示（Showcase，任务 38，`docs/Example-Showcase.md`），测试面板的第一组。九个让功能看得见的演示网站：我们自己的页面在 `Example-Shared/web/showcase/`、由 App 自带的服务提供（主机映射开 / 关下“请求去了哪里”、Ajax 检查器、JSBridge 试验场、Cookie 罐、单点登录链、慢网络与错误；双语、深色模式、统一的 `withToken` 代码、只用 Android 服务的路由，#57 与 #62 的 iOS 与 HarmonyOS 服务也有这些路由），以及三个真实网站（GitHub 登录、带 Cookie 的 httpbin 重定向、由组件错误页回应的明文 http 页面）。卡片含承诺、用 CVCM 标签显示的开关和 Open demo；可隐藏的“What to look at”横幅；Ajax 检查器的开 / 关并排显示（`CYLExampleCompareActivity`，两个 WebView，钩子属于单个 WebView），主机映射（作用于整个进程）与 Browser 页的 Ajax 钩子则先后各一次并用横幅按钮切换。数据：`cyl_webview_scenarios.json` 的 `showcase`，由 `scripts/shared-scenarios.test.js` 校验（16 项）；7 个 JVM 测试；每个示例都在模拟器上看过。`local/sso.html` 把每一跳显示为卡片（保留 id）。发现但未修复：证书错误时什么都不显示（核心没有 `onReceivedSslError`）。其他平台待办。
- **[EN]** Android example server token, tests: a JVM test runs the real `CYLExampleLocalServer` object (`startWithoutPages`, `stopForTest`) and expects 403 without its token on every route; the `/web/` prefix needs the token; `scripts/shared-scenarios.test.js` checks the referrer meta of the four pages, the link and form rewriting, and `token={token}` of the local `dnsPollutionCases`.
- **[CN]** Android 示例服务令牌，测试：JVM 测试运行真实的 `CYLExampleLocalServer` 对象（`startWithoutPages`、`stopForTest`），在没有令牌时每条路由都应返回 403；`/web/` 前缀需要令牌；`scripts/shared-scenarios.test.js` 检查四个页面的 referrer meta、链接与表单的改写，以及本地 `dnsPollutionCases` 的 `token={token}`。
- **[EN]** Example (token server): the four shared pages send no Referer (`<meta name="referrer" content="no-referrer">`, the token is in their address); the redirect handlers go through `CYLExampleLocalServer.redirectWithToken`; tests for a wrong token on every step of the `/sso` chain.
- **[CN]** 示例（令牌服务）：四个共享页面不发送 Referer（令牌在它们的地址里）；重定向处理器统一走 `CYLExampleLocalServer.redirectWithToken`；新增 `/sso` 链每一步错误令牌的测试。
- **[EN]** Android example: the local server now runs with `CYLLocalServer.randomToken()` (task 35). The panel resolves `{token}` in scenario URLs, the shared pages (`Example-Shared/web/local/*.html`, `dns/burst.html`) carry the `token` of their address into every request and link (no token: unchanged), the `/sso/*` redirects copy it into `Location`. No core change; works with the pre-Ktor and the Ktor core. JVM tests for the placeholder, the redirect copy and the 403 without a token; `shared-scenarios.test.js` checks `{token}` and the page snippet. Still open: an app that can read the WebView address or sniff loopback is not stopped (`docs/Local-Server.md`).
- **[CN]** Android 示例：本地服务现在使用 `CYLLocalServer.randomToken()`（任务 35）。面板解析场景 URL 中的 `{token}`，共用页面（`Example-Shared/web/local/*.html`、`dns/burst.html`）把自己地址里的 `token` 带进每个请求与链接（没有令牌则不变），`/sso/*` 重定向把它复制进 `Location`。核心不变；预 Ktor 与 Ktor 核心都可用。新增占位符、重定向复制、无令牌 403 的 JVM 测试；`shared-scenarios.test.js` 检查 `{token}` 与页面代码。仍未解决：能读取 WebView 地址或嗅探回环的 App 挡不住（`docs/Local-Server.md`）。
- **[EN]** Android example: Test panel v2 (task 34, `docs/Example-Test-Panel.md` section Panel v2). Scenario cards (title by device language, one sentence, state as a CVCM tag) for the real pages, the local server and the DNS pollution cases; a detail view (what happens / what you should see / what it proves, the switches as CVCM tags, the mapping in CYLSearch); a **Compare ON vs OFF** button that runs a scenario with its key switch on and off and shows two columns with a tick or cross per check and a one-line verdict; manual cases as a checklist with I saw it / I did not; a summary strip with Run all automated (30 s per scenario). Logic in `CYLExamplePanelModel.kt` with 8 JVM tests; optional `compareSwitch` / `expectLoadFail` in the shared file (validated in CI). On the emulator: local DNS case ON 2/2, OFF 0/2; echo and GitHub login same with the Ajax hook off; Run all 16 scenarios, 15 passed, DNS case B failed (the library falls back to the system DNS, the case text says the page must not open). Other platforms are TODO.
- **[CN]** Android 示例：测试面板 v2（任务 34，`docs/Example-Test-Panel.md` 的 Panel v2 一节）。真实页面、本地服务、DNS 污染用例都是场景卡片（标题随设备语言、一句话、状态为 CVCM 标签）；详情页（发生了什么 / 你应该看到什么 / 它证明什么，开关用 CVCM 标签，映射用 CYLSearch）；**对比开 / 关** 按钮：以关键开关开启和关闭各运行一次，显示两列、每项检查一个对勾或叉号和一行结论；手动用例为带“我看到了 / 我没看到”的清单；汇总条带“全部自动运行”（每个场景 30 秒）。逻辑在 `CYLExamplePanelModel.kt`，8 个 JVM 测试；共用文件新增可选 `compareSwitch` / `expectLoadFail`（CI 校验）。模拟器上：本地 DNS 用例开 2/2、关 0/2；回显与 GitHub 登录在关闭 Ajax 钩子后结果相同；全部运行 16 个场景，15 通过，DNS 用例 B 失败（库回退到系统 DNS，而用例文字写页面不应打开）。其他平台待办。

- **[EN]** Android core: `CYLLocalServer` reads at most `maxConnections` request bodies at once (a `Semaphore` around the body read; test `onlyMaxConnectionsBodiesAreReadAtOnce`); `docs/Local-Server.md` says that the server was run only on an API 37 emulator.
- **[CN]** Android 核心：`CYLLocalServer` 同时最多读取 `maxConnections` 个请求体（读取外加 `Semaphore`；测试 `onlyMaxConnectionsBodiesAreReadAtOnce`）；`docs/Local-Server.md` 注明该服务只在 API 37 模拟器上运行过。
- **[EN]** Android core (task 35, owner decision 2026-12-18): `CYLLocalServer` now runs on the Ktor server with the CIO engine (3.3.5, the newest release built with Kotlin 2.2; the project stays on Kotlin 2.2.20) instead of its own socket code. The public API is unchanged and shows no Ktor type; the 8 existing JVM tests pass unchanged, 8 were added (16 in total: 413 for declared and chunked bodies over 8 MiB, malformed request = 400, `Content-Type` header overrides, request log capped at 200, `startAsync`; `start()` waits 3 s at most). Costs measured: +0.70 MiB in a minified release APK (+2.0 MiB unminified), +8,290 method references minified, `start()` 71 to 399 ms in a debug build on the emulator and 9 ms minified; Ktor, kotlinx-coroutines and slf4j are now `implementation` dependencies of the core (they reach the app's APK). New `cylwebview/consumer-rules.pro` (`-dontwarn java.lang.management.**`, without it R8 stops), `slf4j-nop` added to silence slf4j's "no providers" lines. Test panel groups A to H give the same results as before, in debug and minified builds. iOS (`NWListener`), the Flutter / React Native / HarmonyOS wrappers are TODO. See [docs/Local-Server.md](docs/Local-Server.md).
- **[CN]** Android 核心（任务 35，负责人 2026-12-18 的决定）：`CYLLocalServer` 现在运行在 Ktor server 的 CIO 引擎上（3.3.5，用 Kotlin 2.2 构建的最新版本；项目仍使用 Kotlin 2.2.20），不再用自己的 socket 代码。公开 API 不变且不出现 Ktor 类型；原来的 8 项 JVM 测试不改全部通过，新增 8 项（共 16 项：声明与分块请求体超过 8 MiB 返回 413、格式错误请求返回 400、`Content-Type` 头覆盖、请求记录上限 200、`startAsync`；`start()` 最多等 3 秒）。实测代价：R8 压缩的 release APK 增加 0.70 MiB（未压缩 +2.0 MiB），压缩后方法引用 +8,290，模拟器上调试版 `start()` 71 至 399 ms、压缩版 9 ms；Ktor、kotlinx-coroutines、slf4j 成为核心的 `implementation` 依赖（会进入 App 的 APK）。新增 `cylwebview/consumer-rules.pro`（`-dontwarn java.lang.management.**`，没有它 R8 会中止），并加入 `slf4j-nop` 以消除 slf4j 的“找不到 provider”输出。测试面板 A 至 H 组在调试版与压缩版中的结果与此前相同。iOS（`NWListener`）、Flutter / React Native / HarmonyOS 封装为待办。见 [docs/Local-Server.md](docs/Local-Server.md)。
- **[EN]** Android core (first version, replaced by the Ktor version above): `CYLLocalServer`, a small dependency-free HTTP server on JDK sockets (127.0.0.1 only, system port, routes by path prefix, optional token, `assetRoute` serving Android assets with MIME by extension incl. `.wasm`, `origin("127.0.0.1")` / `origin("localhost")` as two origins), for test pages and `http://localhost` needs; not NanoHTTPD / AndroidAsync (stale). Example: `CYLExampleLocalServer` with `/echo`, an SSO redirect chain over two origins, `/status`, `/slow`, `/cookie`, `/dns`; pages in `Example-Shared/web/local`; a Test panel group "Local server" from the new key `localServerScenarios` (8 scenarios, all run on the emulator); the example's Network Security Config moved from debug to main (adds `api.cyl.test`). Fixed in the panel: the Ajax hook switch showed a false "no web view" error. Docs: [docs/Local-Server.md](docs/Local-Server.md) (task 33). iOS, Flutter / React Native wrappers and HarmonyOS are TODO; Mini Program is impossible.
- **[CN]** Android 核心（第一版，已被上面的 Ktor 版本取代）：`CYLLocalServer`，基于 JDK socket 的无依赖小型 HTTP 服务（仅 127.0.0.1、系统分配端口、按路径前缀路由、可选令牌、`assetRoute` 从 Android assets 提供文件并按扩展名设置 MIME（含 `.wasm`）、`origin("127.0.0.1")` / `origin("localhost")` 两个来源），用于测试页面与 `http://localhost` 需求；不使用已停更的 NanoHTTPD / AndroidAsync。示例：`CYLExampleLocalServer`（`/echo`、跨两个来源的 SSO 重定向链、`/status`、`/slow`、`/cookie`、`/dns`）；页面在 `Example-Shared/web/local`；测试面板新增“Local server”组，数据来自新键 `localServerScenarios`（8 个场景，均已在模拟器上运行）；示例的 Network Security Config 由 debug 移到 main（新增 `api.cyl.test`）。面板中修复：Ajax 钩子开关的错误提示“no web view”。文档：[docs/Local-Server.md](docs/Local-Server.md)（任务 33）。iOS、Flutter / React Native 封装与 HarmonyOS 待办；小程序无法实现。
- **[EN]** Docs: HarmonyOS added to the local web server plan (`TCPSocketServer`, `WebSchemeHandler`, `ProxyController`), with a spike list; documentation only, nothing tried on HarmonyOS. See [docs/Local-Server-CrossPlatform.md](docs/Local-Server-CrossPlatform.md).
- **[CN]** 文档：把 HarmonyOS 加入本地 Web 服务方案（`TCPSocketServer`、`WebSchemeHandler`、`ProxyController`）并列出探针清单；仅文档，未在 HarmonyOS 上试过。见 [docs/Local-Server-CrossPlatform.md](docs/Local-Server-CrossPlatform.md)。
- **[EN]** Docs: Android has no official HTTP server (only sockets, `WebViewAssetLoader`, `ProxyController`, `NsdManager`); table in [docs/Local-Server.md](docs/Local-Server.md).
- **[CN]** 文档：Android 没有官方 HTTP 服务端（只有 socket、`WebViewAssetLoader`、`ProxyController`、`NsdManager`），对照表见 [docs/Local-Server.md](docs/Local-Server.md)。
- **[EN]** Docs: iOS as a web server with Network.framework (`NWListener`): answer, comparison with BSD sockets and GCDWebServer, rules and a hand-off for the Mac session, in [docs/Local-Server.md](docs/Local-Server.md). The Swift sketch is not compiled.
- **[CN]** 文档：iOS 用 Network.framework（`NWListener`）当 Web 服务器：结论、与 BSD socket 和 GCDWebServer 的对比、规则与给 Mac 会话的转交提示，见 [docs/Local-Server.md](docs/Local-Server.md)。Swift 示意代码未编译。

- **[EN]** HarmonyOS: the phone as a web server (task 36). `CYLLocalServer` on NetworkKit `TCPSocketServer` (loopback only, port 0, re-listen after `stop`, at most 16 connections), `CYLExampleLocalServer` with the same routes as Android and `/web/` over rawfile, a pure TypeScript HTTP parser, router and routes (`CYLLocalHttp.ts`, `CYLExampleLocalRoutes.ts`, 15 node tests, run in CI; size limits 431 / 413 / 501, `..` refused also percent-encoded), and the panel group **Local server** from `localServerScenarios` (a failed load can be the pass; host-mapping cards stay "Not available here"). Spike on the Mate 70 Pro emulator (API 21): listening on port 0 and loading `http://127.0.0.1:<port>` work; the proxy spike (c) was not tried, so no HTTPDNS. Ran: A, B, C, E, F, D and H on the emulator; a Restart server button on the local cards ran stop then start on the emulator (new port, card passes again); not run: a real phone. See [docs/Local-Server.md](docs/Local-Server.md).
- **[CN]** 鸿蒙：手机当 Web 服务器（任务 36）。基于 NetworkKit `TCPSocketServer` 的 `CYLLocalServer`（仅回环、端口 0、`stop` 后可重新监听、最多 16 个连接）、与 Android 路由相同并经 rawfile 提供 `/web/` 的 `CYLExampleLocalServer`、纯 TypeScript 的 HTTP 解析器、路由器与路由（`CYLLocalHttp.ts`、`CYLExampleLocalRoutes.ts`，15 项 node 测试，在 CI 中运行；大小限制 431 / 413 / 501，`..` 包括百分号编码形式均被拒绝），以及来自 `localServerScenarios` 的面板分组 **Local server**（加载失败可以是通过；需要主机映射的卡片仍为 “Not available here”）。Mate 70 Pro 模拟器（API 21）探针：端口 0 监听与加载 `http://127.0.0.1:<port>` 可行；代理探针（c）未试，因此没有 HTTPDNS。已运行：模拟器上的 A、B、C、E、F、D、H；本地卡片的 Restart server 按钮在模拟器上运行了先停止再启动（端口改变，卡片再次通过）；未运行：真机。见 [docs/Local-Server.md](docs/Local-Server.md)。
- **[EN]** `burst.html` bounds its input: `n` at most 500, `c` at most 16, `path` only a path of this origin (default `/status/200`); tested in `scripts/shared-scenarios.test.js`.
- **[CN]** `burst.html` 限制输入：`n` ≤ 500、`c` ≤ 16、`path` 只接受本源路径（默认 `/status/200`）；测试在 `scripts/shared-scenarios.test.js`。
- **[EN]** HarmonyOS default Ajax transport: at most 6 `net.http` clients at once, the rest wait in order (UNVERIFIED, not compiled). **[CN]** HarmonyOS 默认 Ajax 传输层：同时最多 6 个 `net.http` 客户端，其余按顺序等待（未验证，未编译）。
- **[EN]** HarmonyOS Ajax hook review fixes (PR 59): 4 compile errors (no global `URL`, `Base64Helper` instance), `abort` by request id, `PATCH` an explicit error, default `Content-Type`, status text, no leak after abort before send; limits of `@ohos.net.http` documented (no `PATCH`, POST stays POST after 302); `--pb ajaxHook true` debug parameter; `scripts/origin-test-server.js` checks `redirectCookie`, `twoCookies`.
- **[CN]** 鸿蒙 Ajax hook 评审修复（PR 59）：4 个编译错误（无全局 `URL`、`Base64Helper` 为实例类）、`abort` 按请求 id、`PATCH` 明确报错、默认 `Content-Type`、状态文本、先 abort 后不泄漏；记录 `@ohos.net.http` 的限制（无 `PATCH`，POST 遇 302 仍为 POST）；调试参数 `--pb ajaxHook true`；`scripts/origin-test-server.js` 新增检查 `redirectCookie`、`twoCookies`。
- **[EN]** HarmonyOS: the Ajax hook, **compiled and run on the emulator** (task 32): `CYLJSBridgeConfig.enableAjaxHook` sends the page's XMLHttpRequest and fetch from native code (module `ajax`, port of Android's; `@ohos.net.http`, ArkWeb cookie store, replaceable `ajaxTransport` for HTTPDNS). Synchronous XMLHttpRequest is not supported. The HarmonyOS suite has 67 node tests (14 for the Ajax module); compiled with `hvigorw assembleHap` (the 6-client cap included, 2026-12-19); on the emulator 100 parallel requests reach the server at most 6 at a time (12 with the hook off), and a cross-origin redirect carries no cookie or `Authorization` header. See [docs/HarmonyOS-Parity.md](docs/HarmonyOS-Parity.md).
- **[CN]** 鸿蒙：Ajax hook，**已编译并在模拟器上运行**（任务 32）：`CYLJSBridgeConfig.enableAjaxHook` 让页面的 XMLHttpRequest 与 fetch 由原生发送（模块 `ajax`，移植自 Android；`@ohos.net.http`、ArkWeb Cookie 存储、可替换的 `ajaxTransport` 用于 HTTPDNS）。不支持同步 XMLHttpRequest。鸿蒙套件有 67 个 node 测试（Ajax 模块 14 个）；已用 `hvigorw assembleHap` 编译（含 6 个客户端上限，2026-12-19），并在模拟器上验证：100 个并发请求在服务端同时最多 6 个（关闭 hook 时 12 个），跨源重定向不带 Cookie 与 `Authorization` 头。见 [docs/HarmonyOS-Parity.md](docs/HarmonyOS-Parity.md)。
- **[EN]** Examples: `Example-Shared/web/dns/burst.html` (n requests, c at a time, result in `window.cylBurstResult`) and DNS cases M (burst) and N (speed ranking, not ported), taken from the simulation task of lizhangqu/HttpDNS (no licence, stub tests: behaviour only; its non-verifying hostname check is deliberately not ported). See [docs/Example-DNS-Pollution.md](docs/Example-DNS-Pollution.md).
- **[CN]** 示例：新增 `Example-Shared/web/dns/burst.html`（n 个请求、每次并发 c 个、结果在 `window.cylBurstResult`）与 DNS 用例 M（并发）、N（测速排序，未移植），来自 lizhangqu/HttpDNS 的模拟任务（无许可证、测试只是桩：只借用行为；其不校验域名的做法有意不移植）。见 [docs/Example-DNS-Pollution.md](docs/Example-DNS-Pollution.md)。
- **[EN]** Android: `CYLWebViewHttpDns.setHostAddresses` (several ordered IPs per host; the proxy uses the next one when a connection fails), tested on loopback (`CYLWebViewHttpDnsFailoverTest`). Docs: DNS pollution cases H to L taken from the behaviour of CNSRE/HTTPDNSLib (no tests and no licence there: nothing copied), see [docs/Example-DNS-Pollution.md](docs/Example-DNS-Pollution.md).
- **[CN]** Android：新增 `CYLWebViewHttpDns.setHostAddresses`（每个域名多个有序 IP，连接失败时代理使用下一个），已在回环上测试（`CYLWebViewHttpDnsFailoverTest`）。文档：取自 CNSRE/HTTPDNSLib 行为的 DNS 污染用例 H 到 L（该仓库没有测试也没有许可证：未复制任何内容），见 [docs/Example-DNS-Pollution.md](docs/Example-DNS-Pollution.md)。
- **[EN]** Docs: corrected the HarmonyOS HTTPDNS status: the earlier text read as if HarmonyOS had no WebView proxy; only CYLCURLNetworking lacks one, ArkWeb itself documents `ProxyController.applyProxyOverride` (API 15+). Still not integrated, not tried on a device.
- **[CN]** 文档：更正 HarmonyOS HTTPDNS 状态：之前的写法像是 HarmonyOS 没有 WebView 代理；实际只有 CYLCURLNetworking 没有，ArkWeb 本身提供 `ProxyController.applyProxyOverride`（API 15+）。仍未集成，未在设备上试过。
- **[EN]** Docs and data: DNS pollution test cases (7: baseline, simulated 127.0.0.1 pollution, the fix, a dead answer, IP in the URL, NXDOMAIN hijack, broken device DNS) with sources, in `dnsPollutionCases` of the shared scenarios file, and the Enhancements scenarios rewritten as on / off checks: [docs/Example-DNS-Pollution.md](docs/Example-DNS-Pollution.md). The panels do not run them yet; nothing was run on a device.
- **[CN]** 文档与数据：DNS 污染测试用例（7 个：基线、模拟 127.0.0.1 污染、修复、失效答案、URL 写 IP、NXDOMAIN 劫持、设备 DNS 改坏），含来源，写在共用场景文件的 `dnsPollutionCases` 中；Enhancements 中的场景改写为“开 / 关”检查：[docs/Example-DNS-Pollution.md](docs/Example-DNS-Pollution.md)。面板尚未运行它们；未在设备上运行。
- **[EN]** Mini Program example: Test panel (`pages/test`, opened by the Test tag at the top right of the Browser tab; `docs/Example-Test-Panel.md`). Data read from `cyl_webview_scenarios.json` through `shared/cyl_shared.js`. All 13 switches are disabled tags with the platform's `notReady` reason (a web-view page cannot be scripted and the library has none of these features); a scenario opens its url in the web-view page; its probes are listed as unavailable with the reason (no evaluateJavaScript for a web-view). 92 node tests pass (2 new); not run in WeChat DevTools.
- **[CN]** 小程序示例：测试面板（`pages/test`，由 Browser 页右上角的“Test”标签打开；`docs/Example-Test-Panel.md`）。数据经 `shared/cyl_shared.js` 读取 `cyl_webview_scenarios.json`。13 个开关全部显示为带本平台 `notReady` 原因的不可用标签（web-view 页面无法被脚本控制，库也没有这些功能）；场景在 web-view 页面打开其 url；探针显示为“不可用”并给出原因（web-view 没有 evaluateJavaScript）。92 个 node 测试通过（新增 2 个）；未在微信开发者工具中运行。
- **[EN]** HarmonyOS example: Test panel (task 31). A top-right Test button on the Browser tab opens the 13 switches of `cyl_webview_scenarios.json` as tags (all disabled with their `notReady` reason: the file names no HarmonyOS API) and the scenarios, which load their URL and show PASS / FAIL per probe (`runJavaScript`, `WebCookieManager`). Compiled (ArkTS), not run on a device.
- **[CN]** 鸿蒙示例：测试面板（任务 31）。浏览器标签页右上角的 Test 按钮打开面板：`cyl_webview_scenarios.json` 的 13 个开关以标签显示（全部不可用并给出 `notReady` 原因：文件未给出鸿蒙 API），以及场景（加载其 URL，逐项显示 PASS / FAIL，使用 `runJavaScript`、`WebCookieManager`）。ArkTS 已编译，未在设备上运行。
- **[EN]** React Native example (Android): the top-right Test button and panel of docs/Example-Test-Panel.md (CVCM tag per switch, CYLSearch input, scenarios with page probes). New `CYLWebViewHostControl` (native module `CYLWebViewHostControl`: `getState`, `setAjaxHook`, `setUsesWebViewPool`, `evaluateJavaScript`) over `CYLJSBridgeEngine.isAjaxHookEnabled`, `CYLWebViewHost.usesWebViewPool` and `evaluateJavascript`. Live switches: `ajaxHook`, `webViewPool`, `hostMapping`; the others are disabled with their reason. Only the Node tests were run; the TypeScript and Kotlin were not compiled.
- **[CN]** React Native 示例（Android）：docs/Example-Test-Panel.md 的右上角测试按钮与面板（每个开关一个 CVCM 标签、CYLSearch 输入、带页面探针的场景）。新增 `CYLWebViewHostControl`（原生模块 `CYLWebViewHostControl`：`getState`、`setAjaxHook`、`setUsesWebViewPool`、`evaluateJavaScript`），封装 `CYLJSBridgeEngine.isAjaxHookEnabled`、`CYLWebViewHost.usesWebViewPool` 与 `evaluateJavascript`。可用开关：`ajaxHook`、`webViewPool`、`hostMapping`；其余禁用并显示原因。只运行了 Node 测试；TypeScript 与 Kotlin 未编译。
- **[EN]** Flutter example: Test button at the top right of the Browser tab opening the Test panel of `docs/Example-Test-Panel.md` (switches as CVCM tags, host mapping input in CYLSearch, scenarios with per-probe pass or fail). Live: `ajaxHook`, `webViewPool`, `hostMapping` (`CYLWebViewHttpDns`); the other switches are disabled with their reason. New plugin call `CYLWebViewController.evaluateJavascript` (Android `WebView.evaluateJavascript`). Compiled only, not run on a device.
- **[CN]** Flutter 示例：Browser 页右上角的测试按钮，打开 `docs/Example-Test-Panel.md` 的测试面板（开关为 CVCM 标签，域名映射输入用 CYLSearch，场景逐项显示探针通过或失败）。可用：`ajaxHook`、`webViewPool`、`hostMapping`（`CYLWebViewHttpDns`）；其余开关不可用并给出原因。插件新增 `CYLWebViewController.evaluateJavascript`（Android 的 `WebView.evaluateJavascript`）。仅编译，未在设备上运行。
- **[EN]** Example redesign (task 31, score 72): shared data `Example-Shared/catalog/cyl_webview_scenarios.json` (13 feature switches, GitHub login and redirect scenarios, a TODO switch for remote bridge script delivery) validated by `scripts/shared-scenarios.test.js` in CI; design in [docs/Example-Test-Panel.md](docs/Example-Test-Panel.md). The Test panel UI of every platform is TODO, not written or run.
- **[CN]** 示例重新设计（任务 31，72 分）：共享数据 `Example-Shared/catalog/cyl_webview_scenarios.json`（13 个功能开关、GitHub 登录与重定向场景、远程下发 bridge 脚本的待办开关），由 CI 中的 `scripts/shared-scenarios.test.js` 校验；设计见 [docs/Example-Test-Panel.md](docs/Example-Test-Panel.md)。各平台测试面板界面为待办，未编写也未运行。
- **[EN]** Docs: `issues/enhancement` TODO markers re-checked against the code (task 30): no TODO can be removed (HarmonyOS steps, unwatched videos, the sso login system); 16 "done" rows that cited code removed in #25 now say what replaced them; `docs/Enhancements.md` has a "Fourth pass" table.
- **[CN]** 文档：`issues/enhancement` 的 TODO 标记已对照代码复核（任务 30）：没有 TODO 可以移除（HarmonyOS 步骤、未观看的视频、sso 登录系统）；16 行引用了 #25 已移除代码的“done”现在写明了替代方式；`docs/Enhancements.md` 新增“第四轮”表。
- **[EN]** Fix: the Flutter and React Native Android wrappers (`CrossPlatform/flutter_cylwebview/android/build.gradle.kts`, `CrossPlatform/react-native-cylwebview/android/build.gradle`) compile the core's sources but did not declare `api("io.github.chenyilong:cyl-tab-bar-controller:pinned")` as `Example-Android/cylwebview` does, so `CYLWebBrowser.kt` failed with 46 unresolved `CYLTabBar` / `CYLTabBarItem` errors (`flutter build apk --debug`). The app's settings substitute the coordinate (`Example-Android/cyl-search.settings.gradle.kts`). The Kotlin compile of the plugin now passes; the Flutter example's APK still stops at the manifest merge (namespace `com.cyl.tabbar` in both `:cyl_tab_bar_controller` and the included build's `:cyltabbar`), not fixed here. React Native not built.
- **[CN]** 修复：Flutter 与 React Native 的 Android 封装（`CrossPlatform/flutter_cylwebview/android/build.gradle.kts`、`CrossPlatform/react-native-cylwebview/android/build.gradle`）直接编译核心源码，却没有像 `Example-Android/cylwebview` 那样声明 `api("io.github.chenyilong:cyl-tab-bar-controller:pinned")`，导致 `CYLWebBrowser.kt` 出现 46 个 `CYLTabBar` / `CYLTabBarItem` 未解析错误（`flutter build apk --debug`）。App 的 settings 会替换该坐标（`Example-Android/cyl-search.settings.gradle.kts`）。插件的 Kotlin 编译现已通过；Flutter 示例的 APK 仍卡在清单合并（`:cyl_tab_bar_controller` 与 included build 的 `:cyltabbar` 命名空间同为 `com.cyl.tabbar`），此处未修复。React Native 未构建。

- **[EN]** Flutter and React Native (Android): opt-in HTTPDNS switch `CYLWebViewHttpDns` (`enable(hostMappings)`, `setHostMappings`, `disable`, `isEnabled()`) over the Android core's `CYLWebViewHttpDns`; method channel `com.cyl.webview/CYLWebViewHttpDns` (Flutter) and native module `CYLWebViewHttpDns` (React Native); other platforms do nothing and report false. Tested with a mocked channel / fake native side; not run on a device.
- **[CN]** Flutter 与 React Native（Android）：可选启用的 HTTPDNS 开关 `CYLWebViewHttpDns`（`enable(hostMappings)`、`setHostMappings`、`disable`、`isEnabled()`），封装 Android 核心的 `CYLWebViewHttpDns`；Flutter 用 method channel `com.cyl.webview/CYLWebViewHttpDns`，React Native 用原生模块 `CYLWebViewHttpDns`；其他平台不做任何事并返回 false。用模拟 channel / 假原生侧做了测试；未在设备上运行。

- **[EN]** Docs: Android native `ajax` requests through Cronet with the existing `ajaxConnectionFactory` (no core dependency on cylcronet), see [docs/HTTPDNS-Android.md](docs/HTTPDNS-Android.md); not compiled or run.
- **[CN]** 文档：Android 原生 `ajax` 请求经现有 `ajaxConnectionFactory` 使用 Cronet（核心不依赖 cylcronet），见 [docs/HTTPDNS-Android.md](docs/HTTPDNS-Android.md)；未编译、未运行。
- **[EN]** iOS demo: the iOS 17 checks are data. The 23 cases (A1–D3: body, redirect, cookie, events) are `Example-Shared/catalog/cyl_webview_checks.json` (steps and expectations, one file for every platform), run by the shared page `Example-Shared/web/checks.html`; the demo bundles `Example-Shared` as a folder reference (no copy) and shows the results as a CollectionViewClassifyMenu tag list with Liquid Glass tags (a check or a cross per case, why and detail on a long press). `Resources/ios17-checks.html` is gone. `scripts/shared-checks.test.js` checks the ids, the step and operator names and the paths of the JSON against the page; changing one expectation in the JSON flips exactly that tag (seen on the simulator). Other platforms: not wired yet.
- **[CN]** iOS 示例：iOS 17 检查改为数据驱动。23 个用例（A1–D3：body、重定向、cookie、事件）放在 `Example-Shared/catalog/cyl_webview_checks.json`（步骤与期望，各平台共用一个文件），由共享页面 `Example-Shared/web/checks.html` 运行；示例把 `Example-Shared` 作为文件夹引用打进 App（不复制），结果以 CollectionViewClassifyMenu 液态玻璃标签列表展示（每个用例一个对勾或叉号，长按看原因与详情）。删除 `Resources/ios17-checks.html`。`scripts/shared-checks.test.js` 校验 JSON 的 id、步骤与运算符名称、路径与页面一致；在 JSON 中改一个期望，恰好该标签翻成失败（已在模拟器上验证）。其他平台：尚未接入。

- **[EN]** iOS side-effect check of the `proxyConfigurations` road (simulator, iOS 26.5): hosts that are not mapped still load through the proxy; offline-package pages (own scheme) are not touched; nothing changes until `setHostMappings`; `stop()` restores direct loading, but WebKit applies the removal asynchronously (a load right after `stop()` can still use the proxy, about 3 s in the test). Known limits: the proxy sits on `WKWebsiteDataStore.default()`, so an app's own web views that use the default store are proxied too (call `stop()` or use your own store); requests the bridge takes over do not use the proxy (they need `CYLJSBridgeCronet` or `ajaxDelegateManager` for HTTPDNS); the first load right after the proxy starts can lose the race once on a cold simulator.
- **[CN]** iOS 对 `proxyConfigurations` 方案的副作用核对（模拟器 iOS 26.5）：未映射的域名照常经代理加载；离线包页面（自有 scheme）不受影响；调用 `setHostMappings` 之前不改变任何行为；`stop()` 恢复直连，但 WebKit 异步生效（`stop()` 后立即加载仍可能走代理，测试中等待约 3 秒）。已知限制：代理设在 `WKWebsiteDataStore.default()` 上，App 自己使用默认数据存储的 web view 也会被代理（调用 `stop()` 或使用自己的数据存储）；被桥接接管的请求不走代理（HTTPDNS 需 `CYLJSBridgeCronet` 或 `ajaxDelegateManager`）；冷启动模拟器上代理刚启动后的首次加载可能输掉一次竞争。
- **[EN]** iOS **BREAKING**: iOS 17 is the minimum (was 15). The NSURLProtocol road is removed: `CYLJSBridgeAjaxURLProtocol`, `ajaxHookMode` / `CYLJSBridgeAjaxHookMode`, `cylRegisterScheme` / `cylUnregisterScheme`, the pause/resume API, `ajaxHookBodySizeReportThreshold`, `syncsCookiesForInterceptedRequests` and the body-cache events. The Ajax hook (native sends the request) is the only one; HTTPDNS uses Apple's `proxyConfigurations` (on `WKWebsiteDataStore`).
- **[CN]** iOS **破坏性变更**：最低系统升到 iOS 17（原 15）。移除 NSURLProtocol 方案：`CYLJSBridgeAjaxURLProtocol`、`ajaxHookMode` / `CYLJSBridgeAjaxHookMode`、`cylRegisterScheme` / `cylUnregisterScheme`、暂停/恢复 API、`ajaxHookBodySizeReportThreshold`、`syncsCookiesForInterceptedRequests` 与 body 缓存事件。仅保留 Ajax hook（由原生发送请求）；HTTPDNS 使用苹果的 `proxyConfigurations`（在 `WKWebsiteDataStore` 上）。
- **[EN]** iOS: the behaviours of the removed protocol road are covered on the native road: `navigator.sendBeacon` and submit-button forms are sent by WebKit with their body (no hook needed: the loss was a NSURLProtocol problem); the app-to-page `document.cookie` read works again (`CYLJSBridgeConfig.ajaxHook` is now set by the page script); `responseURL` carries the URL after redirects; `requestFailed` is reported; a synchronous XHR raises `readystatechange` 1; the page's `enableAjaxHook(0 / 1)` reaches the app again. Android keeps switching the hook directly (the relay starts only when the native side calls with a second argument).
- **[CN]** iOS：已移除的协议方案的行为在原生方案上全部覆盖：`navigator.sendBeacon` 与提交按钮表单由 WebKit 带 body 发送（无需 hook：丢失的原因是 NSURLProtocol）；App 到页面的 `document.cookie` 读取恢复（`CYLJSBridgeConfig.ajaxHook` 现由页面脚本设置）；`responseURL` 为重定向之后的 URL；上报 `requestFailed`；同步 XHR 触发 `readystatechange` 1；页面的 `enableAjaxHook(0 / 1)` 重新到达 App。Android 仍直接切换 hook（只有原生端带第二个参数调用后才开始转发）。
- **[EN]** iOS: offline packages return as `CYLOfflinePackage`, a `WKURLSchemeHandler` on its own scheme (`cyl-offline://host/path`, files from `directory/host/path`, optional network fallback to https); an https tunnel cannot be answered from files. Registered in every web view the library makes.
- **[CN]** iOS：离线包以 `CYLOfflinePackage` 回归，是挂在自有 scheme（`cyl-offline://host/path`，文件取自 `directory/host/path`，可选回退 https）上的 `WKURLSchemeHandler`；https 隧道无法用文件应答。本库创建的每个 WebView 都会注册。
- **[EN]** iOS: our own network library CYLCURLNetworking (pinned by commit 2358b7b), opt-in. `CYLWebHostMapping.setHostMappings` gives web pages HTTPDNS through `CYLLocalProxy` (iOS 17+). `CYLJSBridgeConfig.ajaxTransport` plus the optional product `CYLWebViewControllerCronet` (`CYLJSBridgeCronet.install(hostMappings:)`) send the requests the JavaScript bridge takes over through Cronet with the same mapping; Cronet follows redirects itself and returns the whole response. A first-level browser shows no back button; level 2 and deeper do (`isFirstLevel`).
- **[CN]** iOS：集成自家网络库 CYLCURLNetworking（按提交 2358b7b 固定），需主动开启。`CYLWebHostMapping.setHostMappings` 经 `CYLLocalProxy` 为网页提供 HTTPDNS（iOS 17+）。`CYLJSBridgeConfig.ajaxTransport` 与可选产品 `CYLWebViewControllerCronet`（`CYLJSBridgeCronet.install(hostMappings:)`）让 JavaScript 桥所接管的请求经 Cronet 以同一映射发出；Cronet 自行跟随重定向并整体返回响应。一级浏览器不显示返回按钮，二级及以上显示（`isFirstLevel`）。
- **[EN]** Android: opt-in HTTPDNS for WebView pages, `CYLWebViewHttpDns.enable(hostMappings)` (CYLCURLNetworking's `CYLLocalProxy` 0.1.0, pinned by commit `2358b7bd`): a local proxy relays `CONNECT host:443` to the mapped IP, so SNI and the certificate check stay on the host name. Default behaviour is unchanged; nothing starts until the app calls it. Flutter and React Native (Android) compile the core and got the same dependency. HarmonyOS has no WebView proxy in CYLCURLNetworking; a Mini Program cannot connect to an IP at all. Details: [docs/HTTPDNS-Android.md](docs/HTTPDNS-Android.md).
- **[CN]** Android：可选启用的 WebView 页面 HTTPDNS，`CYLWebViewHttpDns.enable(hostMappings)`（CYLCURLNetworking 的 `CYLLocalProxy` 0.1.0，按提交 `2358b7bd` 固定）：本地代理把 `CONNECT host:443` 转发到映射的 IP，SNI 与证书校验仍以域名进行。默认行为不变；App 不调用就不启动。Flutter 与 React Native（Android）编译该核心，已加入同样的依赖。CYLCURLNetworking 没有 HarmonyOS 的 WebView 代理；小程序根本无法连接 IP。详见 [docs/HTTPDNS-Android.md](docs/HTTPDNS-Android.md)。
- **[EN]** iOS: a failed load shows CYLSearch's error page over the page, and its Retry button reloads (`addressBar.loadRetryHandler`); each page's refresh handler is removed when the page deallocates, through CYLSearch's `CYLSearchPageLifecycle` (CYLDeallocBlockExecutor). CYLSearch is pinned by its master commit `0f06d696` until it tags 0.1.6.
- **[CN]** iOS：加载失败时在页面上显示 CYLSearch 的错误页，其“重试”按钮重新加载（`addressBar.loadRetryHandler`）；页面释放时经 CYLSearch 的 `CYLSearchPageLifecycle`（CYLDeallocBlockExecutor）移除其刷新回调。CYLSearch 在发布 0.1.6 前按 master 提交 `0f06d696` 固定。
- **[EN]** iOS fix: `CYLWebBrowserViewController` no longer takes the navigation delegate slot of the web views it opens: an app's own delegate set in `makeWebView` hears failures again. `CYLWebView.navigationFailureHandler` reports every navigation failure before the app's delegate.
- **[CN]** iOS 修复：`CYLWebBrowserViewController` 不再占用其打开的 WebView 的 navigation delegate：App 在 `makeWebView` 中设置的 delegate 重新能收到加载失败回调。`CYLWebView.navigationFailureHandler` 在 App 的 delegate 之前报告每次导航失败。
- **[EN]** Examples: the Browser rows of the demo catalog (tab bar, search bar) are now in the one shared file `Example-Shared/catalog/cyl_webview_catalog.json` as a section `Browser` whose rows have the new optional field `native` (`browser.tabBar`, `browser.searchBar`) and no `page`. Android reads them from the file and opens `CYLExampleWebBrowserActivity` in the matching style (the code that added them is removed); Flutter, React Native, HarmonyOS and the Mini Program skip rows with `native` (and a section left empty). The iOS reader must open or skip them too.
- **[CN]** 示例：目录中的 Browser 行（TabBar、SearchBar 两种样式）现在写在唯一的共用文件 `Example-Shared/catalog/cyl_webview_catalog.json` 的 `Browser` 分组中，行带新的可选字段 `native`（`browser.tabBar`、`browser.searchBar`），没有 `page`。Android 从该文件读取并以对应样式打开 `CYLExampleWebBrowserActivity`（移除了原先在代码中追加的写法）；Flutter、React Native、HarmonyOS 与小程序跳过带 `native` 的行（以及因此变空的分组）。iOS 读取方也须打开或跳过这些行。
- **[EN]** Android: `CYLWebBrowser` follows iOS `CYLWebBrowserViewController` more closely. While the address is edited the field has a cross in a grey circle that ends editing; in the `SearchBar` style a cross at the start of the bar leaves the browser (`closeHandler`, default: the context's `Activity` finishes) and hides while typing. New `suggestionView` (a `CYLTagListView` of Liquid Glass tags over the page) lists the addresses submitted in the browser from CYLSearch's suggestion cache (`suggestionCache`, named `CYLWebBrowser`, kept between launches); a tap loads one. The example app lists the browser (tab bar and search bar styles) in a section Browser of the Demos and About tabs; `--ez browser true` still works.
- **[CN]** Android：`CYLWebBrowser` 与 iOS `CYLWebBrowserViewController` 更接近。编辑地址时地址框带灰色圆形的 ✕，点击结束编辑；`SearchBar` 样式中栏首的 ✕ 离开浏览器（`closeHandler`，默认结束 context 所属的 `Activity`），输入时隐藏。新增 `suggestionView`（页面之上的液态玻璃标签 `CYLTagListView`），列出本浏览器提交过的地址（来自 CYLSearch 的建议缓存 `suggestionCache`，名为 `CYLWebBrowser`，重启后仍在），点击即加载。示例 App 在 Demos 与 About 页的 Browser 分组中列出浏览器（TabBar 与搜索栏两种样式）；`--ez browser true` 仍可用。
- **[EN]** iOS: `CYLWebBrowserViewController` shows the load of a page. `pageLoadState` (CYLSearch's `CYLSearchPageLoadState`) holds one value from 0 to 1 (`estimatedProgress`); the top progress bar (CYLTableViewPlaceHolder's HUD, through CYLSearch) and the search button's animated magnifier follow it. `CYLWebPlusButton` (context `CYLWeb.browser`) is the tab bar's plus button: larger than the items, on their centre line, a tap adds a page, no plus child view controller. The app names the animated icon engine with `browser.addressBar.preferredSearchIconEngine`; with several engines and none named, frames play. CYLSearch is pinned by commit (pull request 67) until it releases.
- **[CN]** iOS：`CYLWebBrowserViewController` 展示页面加载。`pageLoadState`（CYLSearch 的 `CYLSearchPageLoadState`）保存 0 到 1 的唯一进度值（`estimatedProgress`），顶部进度条（CYLTableViewPlaceHolder 的 HUD，经 CYLSearch）与搜索按钮的放大镜动画都由它驱动。`CYLWebPlusButton`（context `CYLWeb.browser`）是 TabBar 的加号按钮：比其他按钮大、与其中心线对齐、点击新增页面、无 PlusChildViewController。App 用 `browser.addressBar.preferredSearchIconEngine` 指定动效库；多个且未指定时播放帧动画。CYLSearch 在发布前按提交固定（PR 67）。
- **[EN]** Android: `CYLWebBrowser` (`Example-Android/cylwebview`), the twin of iOS `CYLWebBrowserViewController`, on CYLTabBarController's standalone `CYLTabBar`: back, forward, new page and the page list have their own click actions (`CYLTabBarItem.cyl_tapBlock`); `navigationStyle` `TabBar` (default) or `SearchBar`. The tab bar library is pinned by commit (CYLTabBarController pull request 852) until it is merged. iOS: the safe dictionary enumeration test is stable.
- **[CN]** Android：新增 `CYLWebBrowser`（`Example-Android/cylwebview`），对应 iOS 的 `CYLWebBrowserViewController`，使用 CYLTabBarController 单独的 `CYLTabBar`：后退、前进、新建页面、页面列表各有点击动作（`CYLTabBarItem.cyl_tapBlock`）；`navigationStyle` 为 `TabBar`（默认）或 `SearchBar`。TabBar 库在 CYLTabBarController 的 PR 852 合并前按提交固定。iOS：安全字典枚举测试已稳定。
- **[EN]** Docs: research `docs/HTTPDNS-Network-Research.md` (replace the NSURLProtocol road, iOS 17 API, HTTPDNS, Chromium); no code changed.
- **[CN]** 文档：新增调研 `docs/HTTPDNS-Network-Research.md`（替换 NSURLProtocol 方案、iOS 17 新 API、HTTPDNS、Chromium）；未改代码。
- **[EN]** Docs: FAQ section "WKWebView processes and why a request body is lost" (Network / Storage / WebContent processes, how `NSURLProtocol` and `WKURLSchemeHandler` lose the body).
- **[CN]** 文档：FAQ 新增“WKWebView 的进程与请求 body 丢失”（Network / Storage / WebContent 进程，`NSURLProtocol` 与 `WKURLSchemeHandler` 丢 body 的原因）。
- **[EN]** iOS: `CYLJSBridgeConfig.sessionConfigurationHandler`, called once with the configuration of the shared
  session of intercepted requests before it is made. The app can install another network stack there (for example
  Cronet, for HTTPDNS with the right SNI) and keep the built-in path: redirects of issue #66, cookie sync and the
  connection limit. Details: [docs/AjaxHook.md](docs/AjaxHook.md).
- **[CN]** iOS：新增 `CYLJSBridgeConfig.sessionConfigurationHandler`，在被拦截请求的共享 session 创建前以其配置调用一次。App 可在
  此装入其他网络栈（例如 Cronet，用于 SNI 正确的 HTTPDNS），同时保留内置路径：issue #66 的重定向处理、Cookie 同步与连接数上限。
  详见 [docs/AjaxHook.md](docs/AjaxHook.md)。

- **[EN]** iOS: `CYLWebBrowserViewController` reports a failed main frame load to `pageLoadState.pageFailed(_:description:)` (not -999, not WebKit's 102 download) and has `retry()` (`retryStarted()`, then reload). Every page's scroll view has CYLSearch's pull to refresh (`CYLSearchView.setRefreshHandler(_:for:)`): `refreshStarted()` and a reload; the end of the load ends it. The error page itself is not shown yet: CYLSearch has no error page view on iOS (docs/Lifecycle.md). Lifecycle through CYLDeallocBlockExecutor is not wired: CYLSearch does not expose it.
- **[CN]** iOS：`CYLWebBrowserViewController` 把主框架加载失败（排除 -999 与 WebKit 的 102 下载）上报给 `pageLoadState.pageFailed(_:description:)`，并提供 `retry()`（`retryStarted()` 后重新加载）。每个页面的滚动视图带 CYLSearch 的下拉刷新（`CYLSearchView.setRefreshHandler(_:for:)`）：`refreshStarted()` 并重新加载，加载结束时结束刷新。错误页面本身暂不显示：CYLSearch 在 iOS 上尚无错误页视图（见 docs/Lifecycle.md）。通过 CYLDeallocBlockExecutor 管理生命周期尚未接入：CYLSearch 未对外暴露它。
- **[EN]** iOS: `CYLWebBrowserViewController`, a browser screen after Chrome, with two navigation styles
  (`CYLWebNavigationStyle`): `tabBar` (CYLTabBarController's flat tab bar: back, forward, `+` for a new page, an optional
  page count, the app's own items) and `searchBar` (back and forward on CYLSearch's address field, hidden while typing). In a navigation controller the address field is in the navigation
  bar. Suggestions while
  typing are CollectionViewClassifyMenu Liquid Glass tags. The core now depends on CYLTabBarController (`traits: []`) and
  on CYLSearch (0.1.5 up to, not including, 0.2.0). **Breaking for older toolchains:** `Package.swift` moves from tools 5.9 to 6.1
  (Xcode 16.3 or later) for `traits`; the sources stay in Swift 5 mode. The demo web pages draw their links and buttons
  with CollectionViewClassifyMenu's `<cyl-tag-list>` (copied at `c55592da`).
- **[CN]** iOS：新增 `CYLWebBrowserViewController`，参考 Chrome 的浏览器页面，两种导航样式（`CYLWebNavigationStyle`）：`tabBar`
  （CYLTabBarController 扁平 TabBar：后退、前进、`+` 新增页面、可选的页面计数、App 自定义项）与 `searchBar`（后退、前进位于
  CYLSearch 地址栏上，输入时隐藏）。在导航控制器中地址栏位于导航栏。输入时备选地址为 CollectionViewClassifyMenu 液态玻璃标签。核心库新增依赖 CYLTabBarController
  （`traits: []`）与 CYLSearch（0.1.5 起，低于 0.2.0）。**旧工具链不兼容：** `Package.swift` 的 tools 版本从 5.9 升到 6.1（Xcode 16.3
  或更高版本），以使用 `traits`；源码仍为 Swift 5 模式。示例网页的链接与按钮改用 CollectionViewClassifyMenu 的 `<cyl-tag-list>`
  （复制自 `c55592da`）。

- **[EN]** iOS: `CYLWebBrowserViewController()` (also `new` from Objective-C) is the tab bar style: the navigation bar is
  too narrow for more buttons, so back and forward are in the navigation bar only with `.searchBar`. Edge swipes go back
  and forward on every page by default (`allowsBackForwardNavigationGestures`); while the page can go back, the
  navigation controller's swipe to pop is paused.
- **[CN]** iOS：`CYLWebBrowserViewController()`（Objective-C 中为 `new`）即 TabBar 样式：导航栏空间太窄，只有 `.searchBar`
  才在导航栏放后退、前进。默认开启边缘滑动后退、前进（`allowsBackForwardNavigationGestures`）；网页可后退时暂停导航控制器的滑动返回。

- **[EN]** iOS: in the `.searchBar` style the navigation bar's back button shows a cross (it leaves the browser) and hides
  while typing, so the field's chevron is the only one.
- **[CN]** iOS：`.searchBar` 样式中导航栏返回按钮显示 ✕（离开浏览器），输入时隐藏，只保留地址框的后退箭头。

- **[EN]** iOS: the browser's address field no longer capitalizes or autocorrects what is typed.
- **[CN]** iOS：浏览器地址栏不再把首字母大写，也不自动纠错。

- **[EN]** iOS example: a search history item on the tab bar (every submitted search and address, kept in a local database,
  shown as CollectionViewClassifyMenu tags; a tap opens a new page).
- **[CN]** iOS 示例：TabBar 上的搜索记录（提交过的搜索与网址存入本地数据库，以 CollectionViewClassifyMenu 标签展示，点击新建页面打开）。

- **[EN]** Android, Flutter, React Native: the web view pool refills itself. A pooled `CYLWebViewContainer`
  (`usesWebViewPool`, Flutter `useWebViewPool`, React Native `CYLWebViewHost.usesWebViewPool`) that leaves the pool
  empty makes a spare when the main thread is idle; the app no longer needs `CYLWebViewPool.prepare`. Turn it off with
  `CYLWebViewPool.refillsWhenIdle = false`.
- **[CN]** Android、Flutter、React Native：WebView 复用池自行补充。使用复用池的 `CYLWebViewContainer`（`usesWebViewPool`、Flutter
  `useWebViewPool`、React Native `CYLWebViewHost.usesWebViewPool`）在取用使复用池变空时，会在主线程空闲时补充一个；App 不再需要调用
  `CYLWebViewPool.prepare`。用 `CYLWebViewPool.refillsWhenIdle = false` 关闭。
- **[EN]** Android, Flutter, React Native, third pass over the notes (task 21, 2026-12-13; run on an API 35
  emulator).
  - New (Android): `CYLJSBridgeEngine.isAjaxHookEnabled` (run-time switch, from the next page);
    `CYLWebViewPreloader.preload`, `prerender`, `takePrerenderedWebView`; `CYLJSBridgeAjaxConnectionFactory` / `CYLJSBridgeConfig.ajaxConnectionFactory`
    (HTTPDNS entry point); `CYLWebViewContainer.usesWebViewPool`; `onPermissionRequest` of `CYLWebChromeClient` and
    `CYLWebViewContainer` (camera and microphone are refused by default); `scripts/android-cookie-restart-test.sh`.
  - New (Flutter, React Native, Android side): `useWebViewPool` / `CYLWebViewHost.usesWebViewPool`;
    `CYLWebViewContainer.loadPage(url)` with the opt-in `usesPrerenderedPages` shows the web view
    `CYLWebViewPreloader.prerender` holds for the address (no second page request); Flutter
    `CYLWebView(usePrerenderedPage:)` and the Dart class `CYLWebViewPreloader`; React Native
    `CYLWebViewHost.usesPrerenderedPages`; examples: a content height page (`Example-Shared/web/height.html`) and a
    prerender case.
  - Fixed (Flutter, React Native): after a lost render process the modules and callbacks were only on the first web
    view, so the recovered page could not reach them.
  - Fixed (all platforms but iOS): the shared tail script turned the Ajax hook off with a call that now goes to native
    code first (`enableAjaxHook(false, true)`).
- **[CN]** Android、Flutter、React Native，笔记第三轮复核（任务 21，2026-12-13；在 API 35 模拟器上运行）。
  - 新增（Android）：`CYLJSBridgeEngine.isAjaxHookEnabled`（运行期开关，自下一个页面起生效）；`CYLWebViewPreloader.preload`、`prerender`、`takePrerenderedWebView`；
    `CYLJSBridgeAjaxConnectionFactory` / `CYLJSBridgeConfig.ajaxConnectionFactory`（HTTPDNS 接入点）；
    `CYLWebViewContainer.usesWebViewPool`；`CYLWebChromeClient` 与 `CYLWebViewContainer` 的 `onPermissionRequest`
    （摄像头与麦克风默认拒绝）；`scripts/android-cookie-restart-test.sh`。
  - 新增（Flutter、React Native 的 Android 侧）：`useWebViewPool` / `CYLWebViewHost.usesWebViewPool`；
    `CYLWebViewContainer.loadPage(url)` 与可选开关 `usesPrerenderedPages` 直接显示 `CYLWebViewPreloader.prerender` 为该地址保存的
    WebView（不会再次请求页面）；Flutter `CYLWebView(usePrerenderedPage:)` 与 Dart 类 `CYLWebViewPreloader`；React Native
    `CYLWebViewHost.usesPrerenderedPages`；示例：新增内容高度页面（`Example-Shared/web/height.html`）与预渲染用例。
  - 修复（Flutter、React Native）：渲染进程丢失后模块与回调只在第一个 WebView 上，恢复后的页面调不到。
  - 修复（iOS 之外的所有平台）：共用的收尾脚本关闭 Ajax hook 的调用现在会先发给原生，已改为 `enableAjaxHook(false, true)`。
- **[EN]** iOS, third pass over the notes (task 21, 2026-12-13; every row below has a test in
  `CYLWebViewControllerSecondPassTests` or `CYLWebViewControllerAjaxHookSwitchTests`).
  - Breaking, private API: `_removeAllItems`, `_clear` (back list) and `_userAgent` are now only called with
    `WKWebView.cylAllowsPrivateWebKitAPI = true` (default false). With the default the pool hands out only the web
    views it made ahead; a web view that has shown a page is not reused. `cylConfigCustomUA(.append)` reads the user
    agent with JavaScript and registers a moment later (new variant with `completion`); when the system value cannot
    be read nothing is registered (it was " <custom>").
  - Breaking, page script: `window.CYLJSBridgeConfig.enableAjaxHook(value)` with one argument no longer changes the
    page flag by itself; it asks the app (see "New" below). An app that evaluated `enableAjaxHook(true)` in JavaScript
    to turn the hook on sets `CYLJSBridgeEngine.bridge(for:).config.enableAjaxHook = true` instead; with the app's
    switch off the page's call is refused.
  - New: a page can turn the hook of its web view off and on (`window.CYLJSBridgeConfig.enableAjaxHook(0 / 1)`
    reaches `CYLJSBridgeConfig.pageRequestedAjaxHook`); page white list / black list
    (`ajaxHookIncludedPageRules`, `ajaxHookExcludedPageRules`, `cookieHookExcludedPageRules`,
    `isAjaxHookActive`, `applyPageRules(forPageURL:)`); reporting (`ajaxHookEventHandler`,
    `ajaxHookBodySizeReportThreshold`); `syncsCookiesForInterceptedRequests`; `maximumConnectionsPerHost`;
    `CYLWebViewPreloader` (HTTP cache preload, off-screen prerender); `CYLWebView.mediaCapturePermissionHandler`;
    `CYLWebViewCookieManager.cookieCopyTimeout`; `CYLWebViewPool.isWaitingInPool`, `waitingWebViewCount(with:)`.
  - Fixed: a CORS preflight took the cached body of the POST that followed it (the POST then went out empty); forty
    requests of a page opened forty connections (one session per request; now one shared session, six per host);
    a synchronous body over 512 KB went through `prompt` and its callback came late (now sent in parts);
    `cylInvalid` was never set, so the pool handed out web views without a web content process; a cookie set inside
    an iframe got the top page's host and path; a copy between the cookie stores never completed when WebKit did not
    answer; the multipart body stream hopped to the main thread with `main.sync` (deadlock when the main thread
    waited for the reader); `CYLJSBridgeSafeDictionary` handed its own enumerator out of its queue; an engine
    released on a background thread touched WebKit there; `ajaxDelegateManager` was an unguarded global;
    `reloadAllReusableWebViews` called the web views while it held the pool's lock.
- **[CN]** iOS，笔记第三轮复核（任务 21，2026-12-13；以下每一项在 `CYLWebViewControllerSecondPassTests` 或
  `CYLWebViewControllerAjaxHookSwitchTests` 中都有测试）。
  - 破坏性变更，私有 API：`_removeAllItems`、`_clear`（返回列表）与 `_userAgent` 现在只在
    `WKWebView.cylAllowsPrivateWebKitAPI = true` 时调用（默认 false）。默认情况下复用池只发放提前创建的 WebView，
    展示过页面的 WebView 不再复用。`cylConfigCustomUA(.append)` 改用 JavaScript 读取 user agent，稍后完成注册
    （新增带 `completion` 的方法）；读不到系统值时不注册任何内容（此前会注册 " <自定义>"）。
  - 不兼容变更，页面脚本：只带一个参数的 `window.CYLJSBridgeConfig.enableAjaxHook(value)` 不再自行修改页面标志，而是先询问 App
    （见下方“新增”）。此前通过执行 JavaScript `enableAjaxHook(true)` 开启 hook 的 App 请改为设置
    `CYLJSBridgeEngine.bridge(for:).config.enableAjaxHook = true`；App 的开关关闭时，页面的调用会被拒绝。
  - 新增：页面可以关闭并重新开启所在 WebView 的 hook（`window.CYLJSBridgeConfig.enableAjaxHook(0 / 1)` 会到达
    `CYLJSBridgeConfig.pageRequestedAjaxHook`）；页面白名单 / 黑名单（`ajaxHookIncludedPageRules`、
    `ajaxHookExcludedPageRules`、`cookieHookExcludedPageRules`、`isAjaxHookActive`、`applyPageRules(forPageURL:)`）；
    上报（`ajaxHookEventHandler`、`ajaxHookBodySizeReportThreshold`）；`syncsCookiesForInterceptedRequests`；
    `maximumConnectionsPerHost`；`CYLWebViewPreloader`（HTTP 缓存预加载、离屏预渲染）；
    `CYLWebView.mediaCapturePermissionHandler`；`CYLWebViewCookieManager.cookieCopyTimeout`；
    `CYLWebViewPool.isWaitingInPool`、`waitingWebViewCount(with:)`。
  - 修复：CORS 预检取走了随后 POST 的缓存 body（POST 因此不带 body）；一个页面的四十个请求会打开四十个连接
    （每个请求一个 session；现为一个共享 session，单主机六个）；超过 512 KB 的同步请求 body 走 `prompt`，回调变晚
    （现改为分段传递）；`cylInvalid` 从未被设置，复用池会发放没有 WebContent 进程的 WebView；iframe 内设置的 cookie
    使用了顶层页面的主机与 path；WebKit 不应答时 cookie 存储之间的复制永远不会完成；multipart body 流用 `main.sync`
    切到主线程（主线程等待读取线程时死锁）；`CYLJSBridgeSafeDictionary` 把自身的枚举器交到队列之外；在后台线程释放的
    engine 在该线程访问 WebKit；`ajaxDelegateManager` 是无保护的全局变量；`reloadAllReusableWebViews` 在持有复用池锁时
    调用 WebView。
- **[EN]** iOS `.ajaxHook` mode and Android's native `ajax` module (task 25). Breaking on iOS for pages that call
  another origin through the mode: as on Android, such a request carries cookies only with `withCredentials`, its
  answer needs `Access-Control-Allow-Origin`, and `Authorization` is dropped on a cross-origin redirect. Both
  platforms now send a CORS preflight (`OPTIONS`) before a non-simple request to another origin, and the `Origin`
  header with every cross-origin request. iOS: `responseType` `arraybuffer` / `blob` get bytes (`responseBase64`);
  new `CYLJSBridgeXMLHttpRequest.open(_:url:userAgent:referer:async:pageUrl:withCredentials:)`.
- **[CN]** iOS `.ajaxHook` 模式与 Android 原生 `ajax` 模块（任务 25）。对经该模式访问其他源的 iOS 页面是破坏性变更：与
  Android 一致，这类请求只在 `withCredentials` 时携带 cookie，应答需要 `Access-Control-Allow-Origin`，跨源重定向时去掉
  `Authorization`。两个平台在发往其他源的非简单请求之前都会发送 CORS 预检（`OPTIONS`），所有跨源请求都带 `Origin` 头。
  iOS：`responseType` 为 `arraybuffer` / `blob` 时得到字节（`responseBase64`）；新增
  `CYLJSBridgeXMLHttpRequest.open(_:url:userAgent:referer:async:pageUrl:withCredentials:)`。
- **[EN]** Android, native `ajax` module (pull request 4 review). Breaking for pages that call another origin through
  it: such a request carries cookies only with `withCredentials`, and its answer needs `Access-Control-Allow-Origin`
  (as in a browser); `Authorization` is dropped on a cross-origin redirect. Also: `responseType` `arraybuffer` /
  `blob` get bytes (`responseBase64`); a synchronous XMLHttpRequest no longer blocks the main thread (new
  `CYLJSBridgeModule.syncCallExecutor`); a new page gets no late message of the old page's requests; request ids start
  at a random value below 10^9 in every frame.
- **[CN]** Android 原生 `ajax` 模块（PR 4 评审）。对经它访问其他源的页面是破坏性变更：这类请求只在 `withCredentials`
  时携带 cookie，应答需要 `Access-Control-Allow-Origin`（与浏览器一致）；跨源重定向时去掉 `Authorization`。另外：
  `responseType` 为 `arraybuffer` / `blob` 时得到字节（`responseBase64`）；同步 XMLHttpRequest 不再阻塞主线程（新增
  `CYLJSBridgeModule.syncCallExecutor`）；新页面不会收到旧页面请求迟到的消息；每个 frame 的请求 id 从 10^9 以下的随机值开始。
- **[EN]** Breaking: removed the legacy alias `window.KK…` and the event `KK…Ready` on every platform. Only
  `window.CYLJSBridge` and `CYLJSBridgeReady` exist; a page written for the upstream project must switch to them.
- **[CN]** 破坏性变更：各平台删除旧别名 `window.KK…` 与事件 `KK…Ready`，只保留 `window.CYLJSBridge` 与
  `CYLJSBridgeReady`；为上游项目编写的页面需改用新名称。
- **[EN]** Fixed, found when every note was replayed by tests (`docs/Enhancements.md`):
  - iOS, redirects: the `Cookie` header written for the first URL stayed on the redirected request, so a cookie of one
    host went to another host, and the hop after a redirect missed the cookies that the redirect set (default mode
    and `.ajaxHook` mode). The header is written again for the new URL at every hop.
  - iOS, `.ajaxHook` mode: a cookie received by a native `XMLHttpRequest` is also written to the web view's store, so
    the next page load carries it. Default mode: when the hook is switched off, the app's cookies are copied to the
    web view's store.
  - iOS, hook switch: a value of `enableAjaxHook` set after the first page was ready was lost on the next page;
    replacing one user script removed all the others (the bridge script too); the schemes stayed registered after the
    last hooked web view was released.
  - iOS, pages that must not be hooked: new `CYLJSBridgeConfig.pauseAjaxHookInterception()` /
    `resumeAjaxHookInterception()`; a `CYLWebView` whose hook is off pauses the interception while it is shown
    (`pausesAjaxHookForShownUnhookedWebView`). Before, such a page lost its POST bodies while a hooked web view was
    alive.
  - iOS, cookie hook: `document.cookie = 'a=1'` without a path gets the page's directory as its path (it was "/").
  - iOS, pool: the first page a reused web view opened was missing from the back list, so the page after it had no
    way back (the issue #78 clean-up removed the current item too; it now keeps it, private `_clear`, with the old
    call as the fallback).
  - Android: `CYLWebViewContainer` makes a new web view and loads the page again after the render process is gone
    (`renderProcessRebuildCount`, `onWebViewRenderProcessGone`); `CYLWebViewPool` drops such web views
    (`CYLWebView.isRenderProcessGone`) and clears `sessionStorage` on reuse.
  - Tests: `CYLWebViewControllerLoginRedirectTests` (both modes), `CYLWebViewControllerAjaxHookSwitchTests`,
    `CYLWebViewControllerNoteReviewTests`; Android `CYLWebViewPoolInstrumentedTest`.
- **[CN]** 修复（用测试重放每篇笔记时发现，见 `docs/Enhancements.md`）：
  - iOS，重定向：按第一个 URL 写入的 `Cookie` 头被留在重定向后的请求上，导致某个主机的 cookie 被发往另一个主机，
    且重定向后的下一跳不带重定向刚设置的 cookie（默认模式与 `.ajaxHook` 模式）。现在每一跳都按新 URL 重新写入。
  - iOS，`.ajaxHook` 模式：原生 `XMLHttpRequest` 收到的 cookie 同时写入 WebView 的存储，下一次页面加载即可带上。
    默认模式：关闭 hook 时把 App 的 cookie 复制到 WebView 的存储。
  - iOS，hook 开关：第一个页面就绪后设置的 `enableAjaxHook` 在下一个页面丢失；替换一个用户脚本时其余脚本（包括 bridge 脚本）
    全部被移除；最后一个被 hook 的 WebView 释放后 scheme 仍保持注册。
  - iOS，不应被 hook 的页面：新增 `CYLJSBridgeConfig.pauseAjaxHookInterception()` / `resumeAjaxHookInterception()`；
    hook 关闭的 `CYLWebView` 在显示期间自动暂停拦截（`pausesAjaxHookForShownUnhookedWebView`）。此前只要有被 hook 的
    WebView 存活，这类页面的 POST body 就会丢失。
  - iOS，cookie hook：未指定 path 的 `document.cookie = 'a=1'` 以页面所在目录为 path（此前为 "/"）。
  - iOS，复用池：复用的 WebView 打开的第一个页面不在返回列表中，之后的页面无法返回到它（issue #78 的清理把当前项也
    移除了；现在保留当前项，使用私有的 `_clear`，不存在时回退到原来的调用）。
  - Android：渲染进程退出后 `CYLWebViewContainer` 新建 WebView 并重新加载页面（`renderProcessRebuildCount`、
    `onWebViewRenderProcessGone`）；`CYLWebViewPool` 丢弃这类 WebView（`CYLWebView.isRenderProcessGone`），复用时清除
    `sessionStorage`。
  - 测试：`CYLWebViewControllerLoginRedirectTests`（两种模式）、`CYLWebViewControllerAjaxHookSwitchTests`、
    `CYLWebViewControllerNoteReviewTests`；Android `CYLWebViewPoolInstrumentedTest`。
- **[EN]** From the owner's notes, on all platforms (`docs/Enhancements.md`, section "All platforms"). iOS: the
  Ajax body cache is bounded (`maximumCachedBodyAge`, `maximumCachedBodyCount`). Android: `CYLWebViewPool` (web views created ahead of time), `onRenderProcessGone` is
  handled (`CYLWebView.onRenderProcessGone`), cookies received by the native `ajax` module are flushed to disk. New
  FAQ answers: cookie limits, single sign-on, white screen, content height, prefetch, user agent. Fixed: in the default
  hook mode the callback of a synchronous `XMLHttpRequest` ran after the code that follows `send`; the body now
  reaches the app without `window.prompt` (bodies up to 512 KB after encoding). Tests: the cases of the Ajax hook
  note are replayed (`CYLWebViewControllerAjaxNoteCaseTests`). Android: cookie tests on a real WebView
  (`CYLWebViewCookieInstrumentedTest`, `gradle :cylwebview:connectedDebugAndroidTest`).
- **[CN]** 来自负责人笔记、面向所有平台的改进（`docs/Enhancements.md`“所有平台”一节）。iOS：Ajax body 缓存设上限
  （`maximumCachedBodyAge`、`maximumCachedBodyCount`）。Android：新增 `CYLWebViewPool`
  （提前创建 WebView），处理 `onRenderProcessGone`（`CYLWebView.onRenderProcessGone`），原生 `ajax` 模块收到的 cookie 立即落盘。
  FAQ 新增：cookie 限制、单点登录、白屏、内容高度、预取、UA。修复：默认 hook 模式下同步
  `XMLHttpRequest` 的回调在 `send` 之后的代码之后才执行；现在 body 不再经过 `window.prompt` 交给 App（编码后不超过 512 KB）。
  测试：重放 Ajax hook 笔记中的用例（`CYLWebViewControllerAjaxNoteCaseTests`）。Android：在真实 WebView 上运行的 Cookie 测试
  （`CYLWebViewCookieInstrumentedTest`，`gradle :cylwebview:connectedDebugAndroidTest`）。
- **[EN]** Android: the native `ajax` module. `CYLJSBridgeConfig(enableAjaxHook = true)` (off by default) lets native
  code send the page's `XMLHttpRequest` and `fetch`, as `.ajaxHook` does on iOS: WebView cookies, redirects,
  multipart bodies, timeout, abort, synchronous requests. No same-origin / CORS check: trusted pages only. Flutter:
  `CYLWebView(enableAjaxHook: true)`; React Native: `CYLWebViewHost.config`. Details: `docs/AjaxHook.md`.
- **[CN]** Android：新增原生 `ajax` 模块。`CYLJSBridgeConfig(enableAjaxHook = true)`（默认关闭）让原生代码发送页面的
  `XMLHttpRequest` 与 `fetch`，与 iOS 的 `.ajaxHook` 相同：WebView Cookie、重定向、multipart body、超时、中止、同步请求。
  不做同源 / CORS 检查：仅用于受信任的页面。Flutter：`CYLWebView(enableAjaxHook: true)`；React Native：`CYLWebViewHost.config`。
  详见 `docs/AjaxHook.md`。
- **[EN]** `.ajaxHook` mode (iOS): the hook now runs on ajax-hook 3.1.0 with its open issues and pull requests
  applied (the folder `cyl-ajax-hook`, merged into `TS/src/hook/CYLJSBridgeAjaxHook.ts`). A page now gets `error`,
  `timeout`, `abort` and `loadend`, also through `addEventListener`; `xhr.timeout` is honoured; an xhr can be used
  again; `open(method, url)` is asynchronous. The native `ajax` module reports `errorType` and takes `timeout`.
  The default mode is not affected. Details: `docs/AjaxHook.md`.
- **[CN]** `.ajaxHook` 模式（iOS）：hook 改为运行在应用了未关闭 issue 与 PR 的 ajax-hook 3.1.0 之上（`cyl-ajax-hook`
  文件夹，已合并进 `TS/src/hook/CYLJSBridgeAjaxHook.ts`）。页面现在能收到 `error`、`timeout`、`abort`、`loadend`
  （包括通过 `addEventListener`）；`xhr.timeout` 生效；同一个 xhr 可以重复使用；`open(method, url)` 为异步。原生 `ajax`
  模块上报 `errorType` 并接收 `timeout`。默认模式不受影响。详见 `docs/AjaxHook.md`。

- **[EN]** Renamed the remaining `KK…` names to `CYLJSBridge` on every platform: `window.CYLJSBridge`, `window.CYLJSBridgeConfig`,
  `window._CYLJSBridgeXHR`, the handler `CYLJSBridgeMessage`, the prompt key, `CYLJSBridge-RequestId` and the event `CYLJSBridgeReady`.
  A page that talks to the bridge through its own handler name or URL key must change.
- **[CN]** 各平台剩余的 `KK…` 名称统一改为 `CYLJSBridge`：`window.CYLJSBridge`、`window.CYLJSBridgeConfig`、`window._CYLJSBridgeXHR`、
  消息处理器 `CYLJSBridgeMessage`、prompt 键、`CYLJSBridge-RequestId` 与事件 `CYLJSBridgeReady`。
  自行使用处理器名或 URL 键的页面需要修改。

- **[EN]** CYLWebViewController is now based on the upstream project 1.3.9 (karosLi, MIT): JSBridge, Ajax / Fetch / form body
  hooks, offline resources, Cookie sync and a web view pool. The 2015 demo moved to `CYLWebViewControllerExample/`.
  Details: `docs/CYLWebViewController-Port.md`.
- **[CN]** CYLWebViewController 改为基于上游项目 1.3.9（karosLi，MIT）：JSBridge、Ajax / Fetch / 表单 body hook、
  离线资源、Cookie 同步与 WebView 复用池。2015 年的示例移到 `CYLWebViewControllerExample/`。详见
  `docs/CYLWebViewController-Port.md`。
- **[EN]** The whole project is Swift now (core, tests, demo; the 2015 example is `CYLBrowserViewController` in the
  demo). Installation is Swift Package Manager only; the podspec and CocoaPods support are removed. The two Ajax
  variants are chosen with `CYLJSBridgeEngine.ajaxHookMode`. Objective-C class names and selectors are unchanged.
- **[CN]** 整个项目改为 Swift（核心、测试、示例；2015 年的示例成为示例 App 中的 `CYLBrowserViewController`）。仅支持
  Swift Package Manager 安装；podspec 与 CocoaPods 支持已移除。两种 Ajax 方案通过 `CYLJSBridgeEngine.ajaxHookMode`
  选择。Objective-C 类名与 selector 保持不变。
- **[EN]** Fix (the upstream project #82): a typed array or `DataView` request body (`XMLHttpRequest.send`, `sendBeacon`) was
  sent as text; it is sent as bytes now, in both hook modes. Google reCAPTCHA works with the hook on.
- **[CN]** 修复（上游项目 #82）：类型化数组或 `DataView` 的请求 body（`XMLHttpRequest.send`、`sendBeacon`）曾被当作
  文本发送；现在两种 hook 模式下都按字节发送。开启 hook 时 Google reCAPTCHA 可正常使用。
- **[EN]** Tests: an Objective-C caller test and a weak proxy test; GitHub workflow `ios.yml` (package tests, demo
  build). The demo gif files moved to the image repository. Demo launch argument `-CYLDemoOpenBrowser <url>`.
- **[CN]** 测试：新增 Objective-C 调用方测试与弱引用代理测试；新增 GitHub workflow `ios.yml`（包测试、示例构建）。
  示例 gif 文件移到图片仓库。示例启动参数 `-CYLDemoOpenBrowser <url>`。
- **[EN]** Fix (the upstream project #66): a 301 / 302 / 303 redirect of a hooked request could be dropped, ending the
  XMLHttpRequest with status 0; the protocol no longer reports a failure after reporting the redirect.
- **[CN]** 修复（上游项目 #66）：被 hook 的请求遇到 301 / 302 / 303 重定向时可能被丢弃，XMLHttpRequest 以 status 0
  结束；协议在报告重定向之后不再报告失败。
