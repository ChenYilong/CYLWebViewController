# The Ajax hook engine: cyl-ajax-hook merged / Ajax hook 引擎：合并 cyl-ajax-hook

Task 12 of [CYLWebViewController-Port.md](CYLWebViewController-Port.md) (2026-12-13): the owner prompt, its English
text and the rubric are there. This document holds what was merged, the case table and what it means per platform.

## What was merged / 合并了什么

- **[EN]** The repository had two Ajax hook engines: the 2019 copy of ajax-hook inside
  `TS/src/hook/CYLJSBridgeAjaxHook.ts` (about 90 lines, with one local change), and the folder `cyl-ajax-hook`:
  ajax-hook 3.1.0 with its open issues and pull requests applied (`cyl-ajax-hook/change-list.md`).
  Now `CYLJSBridgeAjaxHook.ts` has two parts:
  1. **The engine**: `cyl-ajax-hook/src/version.js`, `xhr-hook.js` and `xhr-proxy.js`, as the folder has them (the only
     differences: three `: any` annotations the TypeScript build needs). No bridge code inside.
  2. **The bridge hook**, written on the engine's `proxy()`: `onRequest` hands the request to the native `ajax` module
     and the answer of native code ends in `handler.resolve` or `handler.reject`.
  The folder `cyl-ajax-hook` is not changed (`git diff master -- cyl-ajax-hook` is empty). When the folder changes,
  bring its `src` over into part 1; `node TS/test/ajax-hook-engine.test.js` then says whether the merged file still
  passes the folder's own tests.
- **[CN]** 仓库里原有两个 Ajax hook 引擎：`TS/src/hook/CYLJSBridgeAjaxHook.ts` 内 2019 年的 ajax-hook 拷贝（约 90 行，
  带一处本地修改），以及 `cyl-ajax-hook` 文件夹：应用了未关闭 issue 与 PR 的 ajax-hook 3.1.0。现在
  `CYLJSBridgeAjaxHook.ts` 分为两部分：（1）**引擎**，即文件夹的 `src/version.js`、`xhr-hook.js`、`xhr-proxy.js`，
  与文件夹保持一致（唯一差异是 TypeScript 构建需要的三处 `: any`），内部不含桥接代码；（2）**桥接 hook**，基于引擎的
  `proxy()` 编写：`onRequest` 把请求交给原生 `ajax` 模块，原生的结果通过 `handler.resolve` / `handler.reject` 结束。
  `cyl-ajax-hook` 文件夹未改动。文件夹有更新时，把其 `src` 同步到第一部分，再运行
  `node TS/test/ajax-hook-engine.test.js` 检查合并后的文件是否仍通过文件夹自带的测试。

## Which bundle, which platform / 哪个包、哪个平台

| Bundle | Built from | Who loads it | What sends the request |
|:---|:---|:---|:---|
| `CYLJSBridgeAJAXHook.js` | `src/indexold.ts` → `hook/CYLJSBridgeAjaxHook.ts` (this merge) | iOS (the only iOS mode since iOS 17; `ajaxHookMode` is gone); Android, `CYLJSBridgeConfig(enableAjaxHook = true)` (task 13, see below) | native code (iOS: `CYLJSBridgeXMLHttpRequest`, `URLSession`; Android: `CYLJSBridgeXMLHttpRequest`, `HttpURLConnection`) |
| `CYLJSBridgeAJAXProtocolHook.js` | `src/index.ts` → `hook/CYLJSBridgeAjaxProtocolHook.ts` (not changed) | not loaded on iOS any more (the NSURLProtocol road was removed in the iOS 17 change); Android, HarmonyOS, Flutter, React Native, Mini Program through `scripts/sync-bridge-js.js` | the web view's own `XMLHttpRequest` |

- **[EN]** The merge changes what a page sees where native code sends the request: iOS in `.ajaxHook` mode, and
  Android with `enableAjaxHook = true` (added by task 13). In the protocol hook bundle the page keeps the browser's own
  `XMLHttpRequest`: only `open` and `send` of its prototype are patched (to cache the body), there is no proxy object,
  and the browser fires every event; the cases of the table below cannot happen there. On Android, HarmonyOS,
  Flutter and React Native the native module is opt-in; while it is off, and always in the Mini Program,
  `enableAjaxHook` of the page does nothing ([CrossPlatform.md](CrossPlatform.md), row "Ajax / Fetch / form body hook"). The generated copies of the protocol
  hook script changed only in the comment and the console text of `CYLJSBridgeTail.js`.
- **[CN]** 本次合并改变的是“由原生发送请求”时页面看到的行为：iOS 的 `.ajaxHook` 模式，以及 Android 的
  `enableAjaxHook = true`（任务 13 新增）。protocol hook 包中页面仍使用浏览器自己的 `XMLHttpRequest`：只修改了原型上的
  `open` 与 `send`（用于缓存 body），没有代理对象，事件全部由浏览器触发，下表的场景在那里不会出现。Android、HarmonyOS、
  Flutter、React Native 上原生模块需主动开启；未开启时（小程序上则始终），页面的 `enableAjaxHook` 不做任何事（见 [CrossPlatform.md](CrossPlatform.md)）。
  protocol hook 脚本的生成拷贝只有 `CYLJSBridgeTail.js` 的注释与控制台文字发生变化。

## Case table / 场景表

"Before" is the hook before this merge. Engine tests: `cyl-ajax-hook/test/unit.js` run on the merged file by
`TS/test/ajax-hook-engine.test.js` (18 tests). Bridge tests: `TS/test/ajax-hook-bridge.test.js` (22 tests, a fake
page). iOS tests: `CYLWebViewControllerAjaxHookModeTests` and `CYLWebViewControllerAjaxHookSwitchTests` (the simulator, a local HTTP server).

| # | Case | Before | Now (`.ajaxHook` bundle) | Protocol hook bundle | Test |
|:--|:---|:---|:---|:---|:---|
| 1 | `load` through `addEventListener` and `onload` | fired | fired, event target is the proxy xhr | browser | bridge; iOS `testAjaxHookLoadAndLoadendReachListeners` |
| 2 | `loadend` | never fired | fired after load, error, timeout and abort | browser | bridge; iOS (all six) |
| 3 | `addEventListener('readystatechange')` | never fired | fired | browser | bridge |
| 4 | Network error (#33 #88 #112 #134) | only `onreadystatechange`; no `error` event | readystatechange (4), `error`, `loadend`, status 0 | browser | engine; bridge; iOS `testAjaxHookNetworkErrorReachesThePage` |
| 5 | Timeout, `xhr.timeout` | `timeout` not sent to native code (30 s fixed), no `timeout` event | the value goes to native code; `timeout`, `loadend` after it. Without `xhr.timeout`, native code giving up after its 30 s is an `error` | browser | engine; bridge; iOS `testAjaxHookTimeoutReachesThePage` |
| 6 | `abort()` | native request cancelled, the page got no event | `abort`, `loadend`, state UNSENT; nothing before `send` or after the end | browser | bridge; iOS `testAjaxHookAbortReachesThePage` |
| 7 | An xhr used again (#97) | results of two requests could mix (same id until DONE) | a new id per `send`, the old result is cleared at `open` | browser | engine; bridge; iOS `testAjaxHookXHRIsUsedAgain` |
| 8 | `open(method, url)` without `async` | sent to native code as synchronous | asynchronous | browser | bridge; iOS `testAjaxHookLoadAndLoadendReachListeners` |
| 9 | `removeEventListener`, the same listener twice, `{once: true}` | not handled | handled | browser | engine; bridge |
| 10 | A callback set to `null` (jQuery, #29 #40) | threw when the event fired | no error | n/a | engine |
| 11 | The page already wraps `XMLHttpRequest` (#98 #105) | attributes not hooked | hooked by name | n/a (no proxy) | engine |
| 12 | `Illegal invocation` (#130); a request ending after unhook (#132) | threw | no error | n/a | engine |
| 13 | `XMLHttpRequest.prototype.open / send` applied to a proxy xhr, patches by monitoring libraries (#133) | shadowed; native `prototype.constructor` changed | work; the native prototype is left alone | n/a (the real prototype) | engine |
| 14 | `JSON.stringify` of the proxy xhr or `config` (#95 #116) | circular reference | works | n/a | engine |
| 15 | `onFilter` (#118) | no such hook | used: a `blob:` or `data:` URL stays with the page's own xhr | n/a | engine; bridge |
| 16 | `handler.next()` without argument (#53), two `proxy()` calls (#91), `version` (#137) | n/a | in the engine, on the page as `window._CYLJSBridgeAjaxProxy` | n/a | engine; bridge |
| 17 | Response header lookup | case-insensitive | case-insensitive (names stored in lower case) | browser | bridge; iOS `testAjaxHookLoadAndLoadendReachListeners` |
| 18 | `responseType = 'json'` | `response` was the text | `response` is the parsed object, `null` for bad JSON | browser | bridge; iOS same test |
| 19 | `onprogress` at LOADING | `onprogress` only | `onprogress` and `addEventListener('progress')` | browser | bridge |
| 20 | `overrideMimeType` | sent at once | sent with the request | browser | bridge |
| 21 | Bodies: typed array (#82), `ArrayBuffer`, `Blob`, `FormData`, text | handled | handled, plus `URLSearchParams` and `Document` | handled | bridge (bodies); iOS `testIssue82TypedArrayBodyIsSentByNativeCode`, `testAjaxHookFormDataBodyIsSentAsMultipart`, `testAjaxHookBlobBodyIsSentAsBytes` |
| 22 | Synchronous request | worked | works: done when `send` returns | browser | bridge; iOS `testAjaxHookSynchronousRequest` |
| 23 | `enableAjaxHook(true)` twice, `false` | second call hooked again | hooks once; `false` gives the page its `XMLHttpRequest` back | flag only | bridge |

## Native adaptation (iOS) / 原生适配（iOS）

- **[EN]** The messages between the hook and the native `ajax` module changed on both sides in one commit:
  - `send` carries `timeout` (milliseconds, 0 when not set). `CYLJSBridgeXMLHttpRequest` uses it as the request's
    timeout interval instead of the fixed 30 seconds. The `timeout` event itself is fired by the hook, because
    `xhr.timeout` counts the whole request and `URLSession`'s interval counts idle time.
  - `setProperties` of a failed request carries `errorType`: `timeout` (`NSURLErrorTimedOut`), `abort`
    (`NSURLErrorCancelled`) or `error`. The hook fires that event. Without the field (older native code) status 0 at
    DONE counts as `error`. The message also carries `ajaxType`, so the page passes it on to its iframes (before, a
    failed request inside an iframe never ended).
  - `open`, `setRequestHeader` and `overrideMimeType` are sent when the page calls `send`, in that order, no longer one
    by one as the page calls them; `async` is always a boolean. Header names arrive in lower case.
  - The request id is new for every `send`.
- **[CN]** hook 与原生 `ajax` 模块之间的消息在同一次提交中两端同时修改：`send` 携带 `timeout`（毫秒，未设置为 0），
  `CYLJSBridgeXMLHttpRequest` 用它代替固定的 30 秒；`timeout` 事件由 hook 自己触发（`xhr.timeout` 计的是整个请求时间，
  `URLSession` 的间隔计的是空闲时间）。失败请求的 `setProperties` 携带 `errorType`：`timeout`、`abort` 或 `error`，
  hook 触发对应事件；没有该字段时（旧原生代码），DONE 时 status 0 视为 `error`。`open`、`setRequestHeader`、
  `overrideMimeType` 在页面调用 `send` 时按顺序发送；`async` 始终是布尔值；头名为小写。每次 `send` 使用新的请求 id。

### Origin rules on iOS and Android (task 25) / iOS 与 Android 的源规则（任务 25）

- **[EN]** `CYLJSBridgeXMLHttpRequest` (Swift and Kotlin) follows the browser's origin rules. The page's origin comes from
  the web view, never from the page: on iOS the security origin WebKit reports for the calling frame (`WKFrameInfo`; an
  `about:blank` or `srcdoc` frame of a web page has that page's origin). A frame without a host (`data:`, sandboxed, HTML
  loaded without a base address) is opaque, so every request of it is cross-origin; a `file:` page stays same-origin with
  every address, and so do its `about:blank` and `srcdoc` iframes. For Android and HarmonyOS see "Where the page origin comes from" below. Swift has the new `open(_:url:userAgent:referer:async:pageUrl:withCredentials:)` (the
  five-argument `open` keeps the request same-origin, as before).
  - **Cookies** go with a same-origin request, and with another origin only when the page set `withCredentials`; a
    `Set-Cookie` of another origin is saved under the same rule. On iOS `httpShouldHandleCookies` is turned off as
    well, so URLSession adds none by itself. The rule is decided again at every redirect hop. The one exception is a request handed to
    the app's own `ajaxDelegateManager`: its library follows redirects itself, so the flag stays on unless the bridge held back a cookie
    (SameSite or Secure over http); the hops the library follows are then outside the rule (a limit).
  - **`Origin`** is sent with a request to another origin.
  - **Preflight:** a request to another origin that is not simple (a method other than GET / HEAD / POST, a header
    outside the CORS safelist, or a `Content-Type` other than `application/x-www-form-urlencoded`,
    `multipart/form-data`, `text/plain`) first sends `OPTIONS` with `Origin`, `Access-Control-Request-Method` and
    `Access-Control-Request-Headers`, without cookies. The request itself is sent only when the answer is 2xx,
    allows the origin, the method (`Access-Control-Allow-Methods`) and every header (`Access-Control-Allow-Headers`;
    `*` only without credentials and never for `Authorization`); otherwise the page gets `error`. The preflight
    follows no redirect. `User-Agent` and `Referer` are set by the bridge, not by the page, so they never ask for a
    preflight.
  - **CORS of the answer:** the answer of another origin reaches the page only when `Access-Control-Allow-Origin`
    allows the page (`*` not with credentials, which also need `Access-Control-Allow-Credentials: true`); otherwise
    the page gets `error` and none of the answer, not even its headers.
  - **`Authorization`** is dropped on a redirect to another origin.
  - **Binary answers:** with `responseType` `arraybuffer` or `blob`, the answer carries `responseBase64` and an empty
    `responseText`; the page gets an `ArrayBuffer` or a `Blob`.
  - **Redirects (iOS):** the bridge follows them itself, with the built-in session and with
    `CYLJSBridgeNetworkEngine`. At every hop it checks CORS of the 3xx answer, follows only `http` and `https`, applies
    the method rule (a POST answered 307 or 308 keeps method and body), decides cookies and `Authorization` again, sends
    a new preflight where the next request needs one, and stops after 20 hops.
  - On iOS a request handed to `CYLJSBridgeConfig.ajaxDelegateManager`, or to a transport that follows redirects itself
    (`CYLJSBridgeCronet`), is outside these per-hop rules: only the first hop's cookies, the preflight and the CORS check
    of the answer apply there.
- **[CN]** `CYLJSBridgeXMLHttpRequest`（Swift 与 Kotlin）遵循浏览器的源规则。页面的源取自 WebView，绝不取页面传来的值：iOS 上是 WebKit 为调用方 frame 报告的安全源（`WKFrameInfo`；网页中的 `about:blank` 或 `srcdoc` frame 取该页面的源）。没有主机的 frame（`data:`、沙箱、不带基准地址加载的 HTML）为不透明源，其请求全部按跨源处理；`file:` 页面及其 `about:blank`、`srcdoc` iframe 与所有地址同源。Android 与 HarmonyOS 见下文“页面源的来源”。Swift 新增
  `open(_:url:userAgent:referer:async:pageUrl:withCredentials:)`（五个参数的 `open` 仍按同源处理，与之前一致）。
  **Cookie**：同源请求携带；发往其他源的请求只有页面设置了 `withCredentials` 才携带；其他源的 `Set-Cookie` 按同一规则保存。
  iOS 上同时关闭 `httpShouldHandleCookies`，URLSession 不会自行添加。每一跳重定向重新判断。唯一的例外是交给 App 自己的
  `ajaxDelegateManager` 的请求：其网络库自行跟随重定向，因此除非桥扣留了某个 cookie（SameSite 或 http 上的 Secure），该标志保持开启；
  网络库自己跟随的那些跳不适用该规则（已知限制）。**重定向（iOS）**：使用内置会话或 `CYLJSBridgeNetworkEngine` 时由桥自己跟随：每一跳检查 3xx 应答的 CORS、只跟随 `http` 与 `https`、应用方法规则（应答为 307、308 的 POST 保留方法与请求体）、重新决定 cookie 与 `Authorization`、下一个请求需要时重新预检、最多 20 跳。自行跟随重定向的传输层（`CYLJSBridgeCronet`）与 `ajaxDelegateManager` 一样，不适用这些逐跳规则。**`Origin`**：发往其他源的请求
  带上 `Origin`。**预检**：发往其他源的非简单请求（GET / HEAD / POST 以外的方法、CORS 安全名单之外的请求头，或
  `Content-Type` 不是 `application/x-www-form-urlencoded`、`multipart/form-data`、`text/plain`）先发送不带 Cookie 的
  `OPTIONS`，带 `Origin`、`Access-Control-Request-Method` 与 `Access-Control-Request-Headers`。只有应答为 2xx，且允许该源、
  该方法（`Access-Control-Allow-Methods`）和每个请求头（`Access-Control-Allow-Headers`；`*` 只在不带凭据时有效，且不包括
  `Authorization`）时才发送请求本身，否则页面收到 `error`。预检不跟随重定向。`User-Agent` 与 `Referer` 由桥设置而非页面设置，
  不会触发预检。**应答的 CORS**：其他源的应答只有在 `Access-Control-Allow-Origin` 允许本页面时才交给页面（带凭据时不接受
  `*`，且需要 `Access-Control-Allow-Credentials: true`），否则页面收到 `error`，拿不到应答的任何内容（包括响应头）。
  **`Authorization`**：重定向到其他源时去掉。**二进制应答**：`responseType` 为 `arraybuffer` 或 `blob` 时应答带
  `responseBase64` 与空的 `responseText`，页面得到 `ArrayBuffer` 或 `Blob`。iOS 上交给 `CYLJSBridgeConfig.ajaxDelegateManager`
  的请求由该库处理重定向：那里只适用第一跳的 Cookie、预检与应答的 CORS 检查。

iOS tests / iOS 测试: `CYLJSBridgeXMLHttpRequestOriginTests` (the rules) and four cases of
`CYLWebViewControllerAjaxHookModeTests` (the page on one local server, another origin on a second one at another
port: cookies and CORS, a credentialed request that the server allows, preflight allowed and refused,
`Authorization` kept for the same origin and dropped on a redirect to another, `arraybuffer` / `blob`). Written in a
Linux session without Swift; all pass on CI (iOS unit tests, SwiftPM build and demo build green at `10d7769`, 2026-12-12).

## Android: the native `ajax` module / Android：原生 `ajax` 模块

Task 13 (2026-12-13, owner: "Android 也实现原生 ajax 模块").

- **[EN]** `CYLJSBridgeConfig(enableAjaxHook = true)` (default false). The engine then injects
  `assets/cylwebview/CYLJSBridgeAjaxHook.js` (generated by `scripts/sync-bridge-js.js`: the shim,
  `CYLJSBridgeAJAXHook.js`, `CrossPlatform/bridge-js/CYLJSBridgeAjaxHookTail.js`, which turns the hook on) and
  registers `CYLJSBridgeModuleXMLHttpRequestDispatcher` as the module `ajax`. The page's `XMLHttpRequest`, and
  `fetch`, which the hook builds on it, are sent by `CYLJSBridgeXMLHttpRequest` (Kotlin, `HttpURLConnection`).
  The messages are those of iOS, listed above.
  - **Origins (PR 4 review):** as a browser, a request to another origin than the page (the origin the web view reports for the calling frame) carries
    no cookies and saves none unless the page set `withCredentials`; its answer reaches the page only when
    `Access-Control-Allow-Origin` allows the page (`*` not with credentials, which also need
    `Access-Control-Allow-Credentials: true`), else the page gets `error`. `Authorization` is dropped on a redirect
    to another origin. A non-simple request to another origin is first allowed by an `OPTIONS` preflight (task 25,
    see "Origin rules" above). Turn the flag on only for pages the app trusts ([FAQ.md](FAQ.md)).
  - **Cookies:** read from and saved to `android.webkit.CookieManager`, at every redirect hop
    (`CYLJSBridgeWebKitCookieStore`); `Set-Cookie` does not reach the page as a header.
  - **Binary answers:** with `responseType` `arraybuffer` or `blob` (sent with `send`), the answer carries
    `responseBase64` and the page gets an `ArrayBuffer` or a `Blob` (iOS too since task 25).
  - **Redirects** are followed by the module, as a browser does: 301 / 302 turn a POST into a GET, 303 everything but
    HEAD, 307 / 308 keep the method and the body; 20 at most.
  - **Bodies:** text, typed array / `ArrayBuffer` / `Blob` (base64), `FormData` as multipart with its files, or
    urlencoded / text.
  - **Synchronous requests** (`open(…, false)`): the page waits inside `window.prompt`; the module's
    `syncCallExecutor` runs the call off the main thread and the engine confirms the prompt afterwards, so the app
    stays responsive (60 seconds at most).
  - **A new page** (`onPageStarted`) cancels the requests of the old one; no message of them reaches the new page. A
    `keepalive` request that was already sent goes on.
  - **Request ids** start at a random value in a wide range in every frame, so the ids of two frames do not overlap in
    practice (native code keys requests by id).
  - **Wrappers:** Flutter `CYLWebView(enableAjaxHook: true)`; React Native
    `CYLWebViewHost.config = CYLJSBridgeConfig(enableAjaxHook = true)`. Both only pass the flag to this core.
- **[CN]** `CYLJSBridgeConfig(enableAjaxHook = true)`（默认 false）。开启后引擎注入 `assets/cylwebview/CYLJSBridgeAjaxHook.js`
  （由 `scripts/sync-bridge-js.js` 生成：垫片、`CYLJSBridgeAJAXHook.js`、开启 hook 的 `CYLJSBridgeAjaxHookTail.js`），并把
  `CYLJSBridgeModuleXMLHttpRequestDispatcher` 注册为 `ajax` 模块。页面的 `XMLHttpRequest` 以及 hook 基于它实现的 `fetch`
  由 `CYLJSBridgeXMLHttpRequest`（Kotlin，`HttpURLConnection`）发送，消息与 iOS 相同。**源（PR 4 评审）**：与浏览器一致，
  发往与页面（WebView 为调用方 frame 报告的源）不同源的请求，只有页面设置了 `withCredentials` 才携带和保存 Cookie；其应答只有在
  `Access-Control-Allow-Origin` 允许本页面时才交给页面（带凭据时不接受 `*`，且需要 `Access-Control-Allow-Credentials: true`），
  否则页面收到 `error`；重定向到其他源时去掉 `Authorization`。发往其他源的非简单请求先由 `OPTIONS` 预检允许（任务 25，
  见上文"源规则"）。只应对 App 信任的页面开启。**二进制应答**：`responseType` 为 `arraybuffer` 或 `blob`（随 `send` 发送）时应答带
  `responseBase64`，页面得到 `ArrayBuffer` 或 `Blob`（自任务 25 起 iOS 也是如此）。**Cookie**：每一跳重定向都从
  `android.webkit.CookieManager` 读取并保存；`Set-Cookie` 不会作为响应头到达页面。**重定向**由模块按浏览器规则处理：
  301 / 302 把 POST 变为 GET，303 把 HEAD 以外的方法变为 GET，307 / 308 保留方法与 body，最多 20 次。**Body**：文本、
  类型化数组 / `ArrayBuffer` / `Blob`（base64）、`FormData`（带文件的 multipart，或 urlencoded / text）。**同步请求**：页面在
  `window.prompt` 中等待，模块的 `syncCallExecutor` 在主线程之外执行，引擎随后确认 prompt，App 保持可响应，最长 60 秒。
  **新页面**（`onPageStarted`）会取消旧页面的请求，且它们的消息不会到达新页面；已经发出的 `keepalive` 请求继续执行。
  **请求 id** 在每个 frame 中从很大范围内的
  随机值开始，两个 frame 的 id 实际上不会重叠（原生按 id 存放请求）。
  **封装**：Flutter `CYLWebView(enableAjaxHook: true)`；React Native `CYLWebViewHost.config = CYLJSBridgeConfig(enableAjaxHook = true)`，
  两者都只是把开关传给本核心。

Tests / 测试:

| Where | What | Result |
|:---|:---|:---|
| JVM, `CYLJSBridgeAjaxModuleTest` (28 tests, a local HTTP server) | POST body and headers, every state, relative URL, typed array, `Blob`, `FormData` (multipart, urlencoded), GET without body, 404, network error, timeout, abort, a new page (no late message), 302, 307, cookies, another origin (cookies, CORS, `Authorization` on redirect), preflight (allowed, refused, not sent for simple or same-origin requests, the rules), binary answer, sync calls off the calling thread, charset of `overrideMimeType`, synchronous request and failure, unknown method, messages without a request | `gradle :cylwebview:testDebugUnitTest`: 45 tests, 0 failures (2026-12-13, before the PR 4 review fixes); after them, the 28 tests of this class pass in a plain JVM Gradle project (2026-12-12, Linux); the full Android run is CI's |
| Node, `CrossPlatform/bridge-js/test/ajax-hook-script.test.js` (4 tests) | the generated script in a fake page: hook on, messages through `CYLJSBridgeNative`, sync through `window.prompt`, the answer ends the request | pass |
| Emulator (Android 15, API 35, WebView 124.0.6367.219), the demo with `--ez ajaxHook true`, page `/ajax.html` of `scripts/origin-test-server.js` | 18 checks in a real WebView | all true (2026-12-13, before the PR 4 review fixes; not run again: its requests are same-origin, the network error excepted): `report {"hooked":true,"sync":true,"responseHeader":true,"json":true,"typedArray":true,"sentByNative":true,"post":true,"patch":true,"redirect302":true,"networkError":true,"blob":true,"fetch":true,"redirect307":true,"cookie":true,"formData":true,"reuse":true,"abort":true,"timeout":true}` |
| The same page with the hook off (control) | the WebView itself sends the requests | `"hooked":false,"sentByNative":false`, the request checks still true |

How to run the emulator pass / 模拟器测试的运行方式:

```sh
node scripts/origin-test-server.js 8765 &
adb reverse tcp:8765 tcp:8765
adb shell am start -n com.cyl.webview.example/.MainActivity --es url http://localhost:8765/ajax.html --ez ajaxHook true
adb logcat -d -s CYLWebViewDemo        # report {…}
```

### Where the page origin comes from / 页面源的来源

- **[EN]** Android: the origin is the one the web view reports for the calling frame, never a value from the page. An address without an origin is opaque and needs CORS; a `file:` main page keeps same-origin access. A WebView without `DOCUMENT_START_SCRIPT` and `WEB_MESSAGE_LISTENER` gets no Ajax hook at all: its pages use the WebView's own `XMLHttpRequest`. A custom `WebViewClient` calls `onPageStarted(url)`; with `onPageStarted()` a `file:` page whose origin the WebView does not report counts as opaque. A synchronous call reports the frame's address, so a sandboxed frame counts there as the origin of its address.
- **[CN]** Android：源是 WebView 为调用方 frame 报告的源，绝不取页面传来的值。没有源的地址为不透明源，需要 CORS；`file:` 主页面保持同源访问。不支持 `DOCUMENT_START_SCRIPT` 与 `WEB_MESSAGE_LISTENER` 的 WebView 完全不启用 Ajax hook：页面使用 WebView 自身的 `XMLHttpRequest`。自定义 `WebViewClient` 应调用 `onPageStarted(url)`；调用 `onPageStarted()` 时，WebView 未报告源的 `file:` 页面按不透明源处理。同步调用报告的是 frame 的地址，因此沙箱 frame 在此按其地址的源计算。
- **[EN]** HarmonyOS: the address of the calling frame. A sandboxed frame counts as its address; `data:` frames are opaque (`about:` and `srcdoc` frames: see below); `file:` pages keep same-origin access.
- **[CN]** HarmonyOS：取调用方 frame 的地址。沙箱 frame 按其地址计算；`data:` frame 为不透明源（`about:` 与 `srcdoc` frame 见下文）；`file:` 页面保持同源访问。
- **[EN]** Android and HarmonyOS: an initial `about:blank` iframe has no `window.CYLJSBridge`; its requests are the browser's own.
- **[CN]** Android 与 HarmonyOS：初始的 `about:blank` iframe 没有 `window.CYLJSBridge`，其请求是浏览器自身的请求。
- **[EN]** HarmonyOS: an `about:` frame (`srcdoc` too) uses the browser's `XMLHttpRequest` on every API version, so its requests do not go through native code. The system does not say which page such a frame belongs to.
- **[CN]** HarmonyOS：`about:` frame（含 `srcdoc`）在所有 API 版本上都使用浏览器自带的 `XMLHttpRequest`，因此其请求不经过原生代码。系统不告知这类 frame 属于哪个页面。
- **[EN]** Android: a relative address in a `srcdoc` iframe is resolved against the parent page's base address.
- **[CN]** Android：`srcdoc` iframe 中的相对地址按父页面的基准地址（base）解析。
- **[EN]** iOS: a page of a custom scheme without a host (`myapp:///...`) needs CORS for a request to another origin, like a page with a host.
- **[CN]** iOS：没有主机的自定义 scheme 页面（`myapp:///...`）请求其他源时需要 CORS，与有主机的页面相同。
- **[EN]** iOS, Android and HarmonyOS: once a redirect chain has left the page's origin, the request stays cross-origin, also when it comes back: every answer needs CORS and cookies need `withCredentials`. Once another origin has redirected to a different one (the page's own included), `Origin` is `null`, in the preflight too, and every later answer must allow `null` (or `*` without credentials).
- **[CN]** iOS、Android 与 HarmonyOS：重定向链一旦离开页面的源，请求即保持跨源，回到页面的源也一样：之后每个应答都需要 CORS，cookie 需要 `withCredentials`。一旦其他源重定向到另一个源（包括页面自己的源），`Origin` 为 `null`（预检中也是），之后每个应答都必须允许 `null`（不带凭据时也可为 `*`）。
- **[EN]** iOS, Android and HarmonyOS: of an answer from another origin, the page gets only the safelisted response headers and those named in `Access-Control-Expose-Headers` (`*` counts only without credentials). On Android and HarmonyOS `responseURL` is the final address after redirects, without a default port.
- **[CN]** iOS、Android 与 HarmonyOS：对于来自其他源的应答，页面只能得到安全名单内的响应头以及 `Access-Control-Expose-Headers` 列出的响应头（`*` 仅在不带凭据时有效）。在 Android 与 HarmonyOS 上 `responseURL` 是重定向之后的最终地址，不含默认端口。
- **[EN]** HarmonyOS: an https page can request only https addresses, redirect targets included; `localhost`, `127.0.0.0/8` and `[::1]` stay allowed over http.
- **[CN]** HarmonyOS：https 页面只能请求 https 地址，重定向目标也一样；`localhost`、`127.0.0.0/8` 与 `[::1]` 仍可用 http。
- **[EN]** iOS: an https page gets only https addresses, redirect targets included; `localhost`, `127.0.0.0/8` and `[::1]` stay allowed over http. With `CYLJSBridgeCronet` and with `ajaxDelegateManager` only the first address is checked. A page with the policy `upgrade-insecure-requests` has to write `https` itself, because the hook sees the address before the browser changes it.
- **[CN]** iOS：https 页面只能得到 https 地址，重定向目标也一样；`localhost`、`127.0.0.0/8` 与 `[::1]` 仍可用 http。使用 `CYLJSBridgeCronet` 或 `ajaxDelegateManager` 时只检查第一个地址。带 `upgrade-insecure-requests` 策略的页面需要自己写 `https`，因为 hook 在浏览器改写地址之前就拿到了它。

### Addresses, headers, cookies and size / 地址、请求头、Cookie 与大小

- **[EN]** Android and HarmonyOS: native code parses the address once and uses only the rebuilt one for the origin check, cookies and the connection. Only http and https. A host with characters other than letters, digits, dot, minus and underscore, and not an IPv6 literal, ends with status 0. The bridge script turns a non-ASCII address into the web view's form, so this affects only direct module calls, native callers and redirects. HarmonyOS does not follow a redirect whose `Location` has a non-ASCII host; a punycode host works.
- **[CN]** Android 与 HarmonyOS：原生代码只解析一次地址，源检查、Cookie 与连接都只用重建后的地址。仅支持 http 与 https。主机含字母、数字、点、减号、下划线以外的字符且不是 IPv6 字面量时，以状态 0 结束。桥接脚本会把非 ASCII 地址转成 WebView 的形式，因此只影响直接的模块调用、原生调用方与重定向。HarmonyOS 不跟随 `Location` 主机为非 ASCII 的重定向；punycode 主机可以。
- **[EN]** A header name from a page must be an HTTP token and its value must hold no line break; others are ignored.
- **[CN]** 页面给出的请求头名称必须是 HTTP token，值不得含换行；否则忽略。
- **[EN]** SameSite, Android and HarmonyOS: a `withCredentials` request to another site carries no cookie marked Strict or Lax, unless its `Domain` covers the page's host. Same site: an equal host, a subdomain, or two hosts both in `ajaxSameSiteHosts` (ASCII form). Android without `GET_COOKIE_INFO`, an app cookie store without `crossSiteCookieHeader`, and HarmonyOS always, send no cookie at all to another site. Limit: unmarked cookies are sent as before, although a browser would hold them back for a truly foreign site.
- **[CN]** SameSite（Android、HarmonyOS）：发往其他站点的 `withCredentials` 请求不携带标记为 Strict 或 Lax 的 Cookie，除非其 `Domain` 覆盖页面的主机。同站指：主机相同、子域名，或两个主机都在 `ajaxSameSiteHosts` 中（ASCII 形式）。不支持 `GET_COOKIE_INFO` 的 Android、没有 `crossSiteCookieHeader` 的 App Cookie 存储，以及 HarmonyOS（总是），向其他站点不发送任何 Cookie。限制：未标记的 Cookie 照旧发送，而浏览器对真正的外站不会发送。
- **[EN]** iOS: the origin check, cookies and the connection use one `URL`. An answer that is not HTTP is refused and a redirect goes only to http or https. The host character rule above is not applied.
- **[CN]** iOS：源检查、Cookie 与连接使用同一个 `URL`。非 HTTP 的应答被拒绝，重定向只跟随 http 与 https。上面的主机字符规则不适用。
- **[EN]** iOS headers: a name from a page must be an HTTP token; its value is stripped of spaces, tabs and line breaks at both ends and ignored when a line break or NUL is left inside. A native `setRequestHeader` call only checks the forbidden list.
- **[CN]** iOS 请求头：页面给出的名称必须是 HTTP token；值去掉两端的空格、制表符与换行，中间仍有换行或 NUL 则忽略。原生调用 `setRequestHeader` 只检查禁用列表。
- **[EN]** SameSite, iOS: a `withCredentials` request to another site carries no cookie marked Strict or Lax, unless one host is a subdomain of the other, the cookie's `Domain` covers the page's host, or both hosts are in `CYLJSBridgeConfig.ajaxSameSiteHosts`. A frame without a host is cross-site to every target. Unmarked cookies are sent as before.
- **[CN]** SameSite（iOS）：发往其他站点的 `withCredentials` 请求不携带标记为 Strict 或 Lax 的 Cookie，除非两个主机互为子域、Cookie 的 `Domain` 覆盖页面主机，或两者都在 `CYLJSBridgeConfig.ajaxSameSiteHosts` 中。没有主机的 frame 对任何目标都是跨站。未标记的 Cookie 照旧发送。
- **[EN]** iOS 27: the system itself sends Secure cookies over http to loopback addresses (`localhost`, `127.0.0.1`) and to no other host. The bridge never does.
- **[CN]** iOS 27：系统自身会经 http 向回环地址（`localhost`、`127.0.0.1`）发送 Secure cookie，对其他主机不会。桥从不这样做。
- **[EN]** Android: an answer over `ajaxMaxResponseBytes` ends with status 0 and an error. The default is a sixteenth of the app's largest heap; this value was chosen, not measured.
- **[CN]** Android：超过 `ajaxMaxResponseBytes` 的应答以状态 0 和错误结束。默认值为应用最大堆内存的十六分之一；该值是选定的，未经测量。
- **[EN]** iOS: a hooked answer over `CYLJSBridgeConfig.ajaxMaxResponseBytes` (counted after decompression) ends with status 0 and an error. The default (0) is a sixteenth of the memory the app can still use (`os_proc_available_memory()`), or a sixteenth of a quarter of the physical memory where that is unknown; it was chosen, not measured. With Cronet the answer is received whole first and then refused. `engine.config.ajaxMaxResponseBytes` and `engine.config.ajaxSameSiteHosts` set both values for one web view; unset, the static ones apply.
- **[CN]** iOS：超过 `CYLJSBridgeConfig.ajaxMaxResponseBytes`（解压之后计数）的 hook 应答以状态 0 和错误结束。默认值（0）为 App 仍可使用内存（`os_proc_available_memory()`）的十六分之一，未知时为物理内存四分之一的十六分之一；该值是选定的，未经测量。使用 Cronet 时应答先被完整接收，然后才被拒绝。`engine.config.ajaxMaxResponseBytes` 与 `engine.config.ajaxSameSiteHosts` 为单个 WebView 设置这两项；未设置时使用静态值。
- **[EN]** HarmonyOS: an answer over `ajaxMaxResponseBytes` ends with status 0 and an error event. The default is a sixteenth of the memory the app can still use. Measured on an API 21 emulator with the earlier transport, which received the body as one piece: answers of 50 MiB or more failed in the system network kit (error 1007900023).
- **[CN]** HarmonyOS：超过 `ajaxMaxResponseBytes` 的应答以状态 0 和 error 事件结束。默认值为应用还可使用内存的十六分之一。此前整体接收 body 的传输层在 API 21 模拟器上实测：50 MiB 及以上的应答在系统网络套件中失败（错误 1007900023）。
- **[EN]** Android: a `dispatchCall` `send` of a request opened with `async=false` answers its callback later, from a network thread.
- **[CN]** Android：以 `async=false` 打开的请求经 `dispatchCall` 发送 `send` 时，稍后在网络线程回调。

## Differences between the platforms / 各平台差异

- **[EN]** `Referer`: the hook passes the page's own address without the fragment, and native code decides what is sent. The page's own origin gets the full address, another origin only the origin, and nothing is sent from https to http. The meta values `no-referrer`, `origin`, `strict-origin` and `same-origin` and the `fetch` options `referrerPolicy` and `referrer: ''` are followed. Two values are still different from a browser: with `unsafe-url` and `no-referrer-when-downgrade` a browser sends the full address to another origin (with `unsafe-url` also from https to http), while iOS, Android and HarmonyOS send another origin only the origin. They also send nothing from https to http, where a browser with `origin` or `origin-when-cross-origin` still sends the origin. An address over 4096 characters is cut to the origin. A `<base href>` changes how a relative request address is resolved, not the claimed address. In a `srcdoc` document the claim is `document.referrer`, and the policies and the 4096 cut apply to it too; other `about:` documents send none. Limits: a `fetch` `referrer` of the page's own origin is sent as the claim; one of another origin is not (the page's own address is claimed), a `Referrer-Policy` response header is not seen, and with `same-origin` a redirect to another origin still gets the origin.
- **[CN]** `Referer`：hook 传递页面自身的地址（不含 fragment），由原生代码决定实际发送值。页面自己的源得到完整地址，其他源只得到源，https 到 http 不发送。遵循 meta 值 `no-referrer`、`origin`、`strict-origin`、`same-origin`，以及 `fetch` 选项 `referrerPolicy` 与 `referrer: ''`。有两个值仍与浏览器不同：`unsafe-url` 与 `no-referrer-when-downgrade` 下浏览器向其他源发送完整地址（`unsafe-url` 从 https 到 http 也发送），而 iOS、Android 与 HarmonyOS 向其他源只发送源。它们从 https 到 http 也不发送任何值，而浏览器在 `origin` 与 `origin-when-cross-origin` 下仍发送源。超过 4096 个字符的地址截为源。`<base href>` 改变请求相对地址的解析，不改变声明的页面地址。`srcdoc` 文档声明 `document.referrer`，各策略与 4096 字符的截断对它同样适用；其他 `about:` 文档不发送。限制：`fetch` 的 `referrer` 为页面自身源的地址时按它声明；指向其他源时不按它发送（仍声明页面自身地址）；看不到 `Referrer-Policy` 响应头；`same-origin` 下重定向到其他源仍会得到源。
- **[EN]** Page rules (`ajaxHookIncludedPageRules` / `ajaxHookExcludedPageRules` of `CYLJSBridgeConfig`): iOS decides once, by the main page, and switches the page on screen when a page commits (an app with its own web view calls `applyPageRules(forPageURL:)` from `decidePolicyFor navigationAction` and `pageCommitted(forPageURL:)` from `didCommit`). Android and HarmonyOS decide for each frame by its own origin; a frame outside keeps its own `XMLHttpRequest` and `fetch`, and native code refuses its hooked requests. On Android a change holds from the next page and the page that is shown goes on as before; on HarmonyOS the rules are read when a web view is created. Flutter: `CYLJSBridgeConfig.setAjaxHookIncludedPageRules`; React Native: `CYLWebViewHostControl.setAjaxHookIncludedPageRules` (and `...Excluded...`).
- **[CN]** 页面规则（`CYLJSBridgeConfig` 的 `ajaxHookIncludedPageRules` / `ajaxHookExcludedPageRules`）：iOS 按主页面决定一次，并在页面提交时切换屏幕上的页面（使用自己 web view 的 App 在 `decidePolicyFor navigationAction` 中调用 `applyPageRules(forPageURL:)`，在 `didCommit` 中调用 `pageCommitted(forPageURL:)`）；Android 与 HarmonyOS 按每个 frame 自身的源决定，规则之外的 frame 保留自身的 `XMLHttpRequest` 与 `fetch`，原生拒绝其经 hook 发出的请求。Android 上修改自下一个页面起生效，正在显示的页面保持原样；HarmonyOS 上在创建 WebView 时读取规则。Flutter 用 `CYLJSBridgeConfig.setAjaxHookIncludedPageRules`，React Native 用 `CYLWebViewHostControl.setAjaxHookIncludedPageRules`（以及 `...Excluded...`）。
- **[EN]** A page restored from the back/forward cache gets an `error` event for every request still open, and tells native code to abort it (`keepalive` requests are not aborted). After an xhr is opened again the earlier answer is ignored, and the next `send` aborts the earlier request. On HarmonyOS `keepalive` requests have slots of their own (2, chosen, not measured), so they do not hold those of other requests.
- **[CN]** 从后退/前进缓存恢复的页面，对仍未结束的每个请求收到 `error` 事件，并通知原生中止（`keepalive` 请求除外）。xhr 被重新 `open` 后，之前的应答被忽略，下一次 `send` 中止之前的请求。HarmonyOS 上 `keepalive` 请求使用单独的并发名额（2 个，选定值，未经测量），不占用其他请求的名额。
- **[EN]** Limits of the hooked `XMLHttpRequest` and `fetch`: a native `Request` object given to the hooked `fetch` (made before the hook was switched on, or in a frame without it) is not read as a request; an xhr opened before the hook is switched off and sent after it fails; when a page puts its own proxy on top of the hook, `fetch` loses `referrerPolicy` and `keepalive` there.
- **[CN]** 挂钩后的 `XMLHttpRequest` 与 `fetch` 的限制：传给挂钩后 `fetch` 的原生 `Request` 对象（在开启 hook 之前创建，或来自没有 hook 的 frame）不会按请求读取；在关闭 hook 之前 `open`、之后 `send` 的 xhr 会失败；页面在 hook 之上再套自己的代理时，该处的 `fetch` 丢失 `referrerPolicy` 与 `keepalive`。
- **[EN]** A method override header (`X-HTTP-Method`, `X-HTTP-Method-Override`, `X-Method-Override`) with `CONNECT`,
  `TRACE` or `TRACK` is dropped on iOS, Android and HarmonyOS.
- **[CN]** 值为 `CONNECT`、`TRACE`、`TRACK` 的方法覆盖头（`X-HTTP-Method`、`X-HTTP-Method-Override`、`X-Method-Override`）
  在 iOS、Android 与 HarmonyOS 上被丢弃。
- **[EN]** `statusText` is a translated system text on iOS, the server's text on Android, and by default a built-in English phrase for the status code on HarmonyOS (empty for a code without one).
- **[CN]** `statusText` 在 iOS 上是系统的本地化文字，在 Android 上是服务器返回的文字，在 HarmonyOS 上默认是状态码对应的内置英文短语（没有对应短语的状态码为空）。
- **[EN]** `PROPFIND`, `PROPPATCH`, `LOCK` and `SEARCH` are sent on iOS and refused on HarmonyOS: the page's `XMLHttpRequest` gets an `error` event and status 0, not 405. On Android it depends on the connection: the default `HttpURLConnection` refuses them in the same way.
- **[CN]** `PROPFIND`、`PROPPATCH`、`LOCK`、`SEARCH` 在 iOS 上会发送，在 HarmonyOS 上被拒绝：页面的 `XMLHttpRequest` 收到 `error` 事件，状态为 0，而不是 405。Android 上取决于连接：默认的 `HttpURLConnection` 以同样方式拒绝。
- **[EN]** `ajaxSameSiteHosts` is one value per process on iOS and per engine elsewhere.
- **[CN]** `ajaxSameSiteHosts` 在 iOS 上每个进程一个值，其他平台每个引擎一个值。
- **[EN]** The property for the hook state has two names: `isAjaxHookActive` (iOS, HarmonyOS) and `isAjaxHookEnabled` (Android,
  which can also be set while the app runs).
- **[CN]** 表示 hook 状态的属性有两个名字：`isAjaxHookActive`（iOS、HarmonyOS）与 `isAjaxHookEnabled`（Android，运行期间还可以设置）。
- **[EN]** A sandboxed HarmonyOS frame without an origin uses the browser's own `XMLHttpRequest`.
- **[CN]** HarmonyOS 上没有源的沙箱 frame 使用浏览器自己的 `XMLHttpRequest`。

## Limits / 限制

- **[EN]** Still as before in `.ajaxHook` mode: `xhr.upload` events come in one step (below); setting one
  request header twice keeps the last value (the engine does the same). On iOS the origin rules (task 25) differ from a
  browser in these points: a preflight is not cached; a `file:` page is same-origin with every address; a redirect chain
  that crosses sites does not yet follow the Fetch standard in every detail; redirects that an app's own network library
  or `CYLJSBridgeCronet` follows are outside the per-hop rules.
  Native code still sends the request, so treat the mode as trusted pages only ([FAQ.md](FAQ.md)).
- **[CN]** `.ajaxHook` 模式下仍与之前相同：`xhr.upload` 事件只有一步（见下）；同一个请求头设置两次时
  保留最后一次的值（引擎本身如此）。iOS 上的源规则（任务 25）与浏览器的不同之处：预检不缓存；`file:` 页面与所有地址同源；
  跨站的重定向链尚未在所有细节上遵循 Fetch 标准；App 自己的网络库或 `CYLJSBridgeCronet` 跟随的重定向不适用逐跳规则。
  请求仍由原生代码发送，因此该模式只用于受信任的页面（[FAQ.md](FAQ.md)）。
- **[EN]** `xhr.upload` and `responseType` `document` with the hook:
  - All progress is reported at once, when the answer arrives.
  - No upload events for a `FormData` body, a synchronous request, or a number, boolean, plain object, array or `String` object.
  - Listeners added after `send()` get no `loadstart`. A request opened again in `readystatechange` of a failed request: the first upload gets no end event.
  - An empty body raises four events with 0 / 0; Chrome and WebKit raise only `loadstart`.
  - On a page with a Trusted Types list that lacks the policy `cylwebview`, the document is null. A synchronous request with `responseType` `document` gets a Document (text before).
- **[CN]** hook 下的 `xhr.upload` 与 `responseType` `document`：
  - 应答到达时一次报告全部进度。
  - `FormData` body、同步请求，以及数字、布尔、普通对象、数组或 `String` 对象不触发上传事件。
  - `send()` 之后添加的监听器收不到 `loadstart`。在失败请求的 `readystatechange` 中重新 `open` 时，第一次上传没有结束事件。
  - 空 body 触发四个 0 / 0 的事件；Chrome 与 WebKit 只触发 `loadstart`。
  - 页面的 Trusted Types 列表没有 `cylwebview` 策略时，document 为 null。`responseType` 为 `document` 的同步请求得到 Document（以前是文本）。
- **[EN]** `window.CYLJSBridgeConfig.enableAjaxHook(0 / 1)` called by a page (reported as `pageSwitchedHook`) holds for that document only; on iOS it holds for the whole web view.
- **[CN]** 页面调用 `window.CYLJSBridgeConfig.enableAjaxHook(0 / 1)`（以 `pageSwitchedHook` 上报）只对该文档生效；iOS 上对整个 WebView 生效。

- **[EN]** An iframe inside a shadow root gets no forwarded answers or events on HarmonyOS and through the relay (as before). HarmonyOS: an `about:` frame inside an iframe of another origin gets no answer. The rule for HarmonyOS below 6.0 has not been run on a 5.x system. An address with an odd number of slashes after the scheme (`https:///host`) is refused.
- **[CN]** HarmonyOS 与经中继时，shadow root 内的 iframe 收不到转发的应答与事件（与之前一样）。HarmonyOS：位于其他源 iframe 内的 `about:` frame 收不到应答。HarmonyOS 6.0 以下的规则未在 5.x 系统上运行过。协议后斜杠数为奇数的地址（`https:///host`）会被拒绝。

- **[EN]** An ES6 `Proxy` based hook (ajax-proxy) was compared with this engine: not integrated; see
  [AjaxHook-Proxy-Research.md](AjaxHook-Proxy-Research.md). **[CN]** 基于 ES6 `Proxy` 的 hook（ajax-proxy）已与本引擎对比：不集成，见
  [AjaxHook-Proxy-Research.md](AjaxHook-Proxy-Research.md)。

- **[EN]** Size: a body crosses the bridge as text (base64 for binary data), and the bridge answers no other call
  meanwhile. The owner's notes measured about 30 ms for 1 MB of base64 on an old phone; keep request bodies near 1 MB.
- **[CN]** 大小：body 以文本形式通过 bridge（二进制为 base64），其间 bridge 不响应其他调用。负责人的笔记在旧机型上测得 1 MB
  base64 约 30 ms；请求 body 建议控制在 1 MB 左右。

### Switch names in the owner's notes / 笔记中的开关名称

- **[EN]** The design notes use other names than the code. **[CN]** 设计笔记中的名称与代码不同。

| In the notes / 笔记 | In the core / 内核 |
|:---|:---|
| cookie hook on / off (`enableCookieHook`) | `CYLJSBridgeConfig.enableCookieSetHook`, `enableCookieGetHook` |
| synchronous `document.cookie` get from the app's store | `enableCookieGetHook` with the Ajax hook on (a sync call) |
| synchronous `document.cookie` set | not a separate switch: `enableCookieSetHook` sends the value asynchronously |
| black list of pages, hook off by notification (`ForceUnregisterNSURLProtocol` / `ForceRegisterNSURLProtocol`) | no notification: the list `ajaxHookExcludedPageRules`, or `enableAjaxHook = false` on that web view's engine (nothing is process-wide any more) |
| synchronous request white list | no list: a synchronous request with a text body is handled when the hook is on |

### Network stack under the built-in session (task, 2026-12-14) / 内置 session 下换用其他网络栈（任务，2026-12-14）

- **Owner prompt (verbatim) / 负责人原话:** "给 CYLWebViewController 提 PR，让内置 session 可换 Cronet 配置"
- **[EN]** Open a pull request on CYLWebViewController so that the built-in session can take a Cronet configuration.
  Context: the validation in CYLCURLNetworking
  ([cronet-ios-cylwebviewcontroller-validation.md](https://github.com/ChenYilong/CYLCURLNetworking/blob/claude/focused-hypatia-nx219r/docs/cronet-ios-cylwebviewcontroller-validation.md),
  risk 1) found that sending intercepted requests through `ajaxDelegateManager` loses the fix of issue #66 (301 / 302 /
  303 handed back to the web view), because the external library follows redirects itself.
- **[CN]** 在 CYLWebViewController 提 PR，让内置 session 可以使用 Cronet 的配置。背景：CYLCURLNetworking 的验证文档（风险 1）发现，
  经 `ajaxDelegateManager` 发送被拦截的请求时，重定向由外部库自己跟随，issue #66 的修复（301 / 302 / 303 交还 WebView）失效。
- **[EN]** Change: `CYLJSBridgeConfig.sessionConfigurationHandler`, called with the `URLSessionConfiguration` of the
  shared session (`CYLJSBridgeAjaxSessionRouter`) before that session is made, after `maximumConnectionsPerHost` is set.
  The app installs its network stack there, for example
  `CYLJSBridgeConfig.sessionConfigurationHandler = ^(NSURLSessionConfiguration *c) { [Cronet installIntoSessionConfiguration:c]; };`.
  Requests stay on the built-in path, so its redirect handling (issue #66), cookie sync and connection limit hold.
  Called each time that session is made: at the first intercepted request, and again after the host mapping starts,
  stops or changes port. Not used for requests handed to `ajaxDelegateManager`.
- **[CN]** 改动：新增 `CYLJSBridgeConfig.sessionConfigurationHandler`，在共享 session（`CYLJSBridgeAjaxSessionRouter`）创建前、
  设置 `maximumConnectionsPerHost` 之后，以该 session 的 `URLSessionConfiguration` 调用。App 在这里装入自己的网络栈（如 Cronet，
  写法见上）。请求仍走内置路径，重定向处理（issue #66）、Cookie 同步与连接数上限都保留。每次创建该 session 时调用：拦截第一个请求时，以及主机映射启动、停止或换端口之后；
  交给 `ajaxDelegateManager` 的请求不使用它。
- **Rubric (100; never stop below 60) / 评分（100 分；低于 60 不停止）:**

| Item | Points | Got | Evidence |
|:---|---:|---:|:---|
| The option exists, Objective-C name kept, documented in `[EN]` / `[CN]` | 25 | 25 | `CYLJSBridgeConfig.swift` |
| The shared session is built through one function that applies it (after the connection limit) | 20 | 20 | `CYLJSBridgeAjaxSessionRouter.makeConfiguration()` |
| A test: the handler gets the configuration, the limit is already set, its change stays | 20 | 10 | `testTheSessionConfigurationHandlerCustomizesTheSharedSession` written; not run here (no Xcode in the Linux session): -10 until CI or a Mac runs it |
| Package builds and all tests pass (CI `ios.yml` or a Mac) | 20 | 0 | not run yet |
| Docs: README, FAQ (HTTPDNS), Issues.md row 66, CHANGELOG, this entry | 15 | 15 | this change |
| **Total** | **100** | **70** | |

- **[EN]** Not checked, and out of this change: that Cronet's URL protocol, installed this way, keeps the behaviour of the
  built-in path (redirect callbacks, `httpShouldHandleCookies = false`, streamed data); that needs a device test with
  Cronet ([CYLCURLNetworking](https://github.com/ChenYilong/CYLCURLNetworking) ships an iOS Cronet package).
- **[CN]** 未检查，也不在本次改动范围内：以这种方式装入的 Cronet URL protocol 能否保持内置路径的行为（重定向回调、
  `httpShouldHandleCookies = false`、分块数据），需要接入 Cronet 后在真机上测试（CYLCURLNetworking 提供 iOS Cronet 包）。

## TODO

- [ ] **[EN]** Network stack under the built-in session (task above, 2026-12-14): 90 / 100 (2026-12-15). Run on macOS (iOS 26.5 simulator, merge of `master` into this branch, `CYLWebViewControllerSecondPassTests`: 32 tests, 0 failures, `testTheSessionConfigurationHandlerCustomizesTheSharedSession` among them) and the package compiles; the CI of `390a695` passed 11 of 11. Missing: the Cronet behaviour on a device (a 302 handed back, cookies from `HTTPCookieStorage`, streamed data), 10 points; it is out of this change. **[CN]** 内置 session 下换用其他网络栈（上方任务，2026-12-14）：90 / 100（2026-12-15）。已在 macOS 模拟器运行包测试（`SecondPassTests` 32 个，0 失败，含新增测试），编译通过；`390a695` 的 CI 11/11 通过。缺：Cronet 在真机上的行为，10 分，不在本次改动范围内。
- [ ] **[EN]** Android limits of the native module, not built: `HttpURLConnection` has no
  HTTP/2. An iframe's answer goes to the calling frame
  on iOS (`WKFrameInfo`) and Android (the frame's reply proxy); the forwarding through the top page (`ajaxType`) has
  tests in `TS/test/iframe-forwarding.test.js`.
  **[CN]** Android 原生模块的限制（未实现）：`HttpURLConnection` 不支持
  HTTP/2。iframe 的应答在 iOS（`WKFrameInfo`）与 Android（该 frame 的 reply proxy）上直接发给调用方 frame；经顶层页面的转发（`ajaxType`）在 `TS/test/iframe-forwarding.test.js` 中有测试。
- [x] **[EN]** iOS `.ajaxHook` mode follows the PR 4 review fixes (origins, `withCredentials`, binary answers) and
  both platforms send a CORS preflight (task 25, "Origin rules" above). iOS and Android CI green at `10d7769`.
  **[CN]** iOS `.ajaxHook` 模式已跟进 PR 4 评审修复（源规则、`withCredentials`、二进制应答），两个平台都发送 CORS 预检
  （任务 25，见上文"源规则"）。iOS 与 Android 的 CI 在 `10d7769` 上均已通过。
- [x] **[EN]** HarmonyOS: the native `ajax` module is written and opt-in (`CYLJSBridgeAjaxModule.ts`,
  `CYLJSBridgeConfig.enableAjaxHook`).
  Mini Program: n/a, a `web-view` component runs no injected script. Flutter and React Native on iOS: their iOS sides
  are not written yet ([CrossPlatform.md](CrossPlatform.md), decision 4).
  **[CN]** HarmonyOS：原生 `ajax` 模块已编写，需主动开启（`CYLJSBridgeAjaxModule.ts`、`CYLJSBridgeConfig.enableAjaxHook`）。
  小程序：不适用，`web-view` 组件不能注入脚本。Flutter 与 React Native 的 iOS 侧尚未编写。

### Behaviours of the old protocol road, on the native road (2026-12-15) / 旧协议方案的行为在原生方案上的对应（2026-12-15）

| Behaviour | How it is covered now | Test |
|:---|:---|:---|
| `navigator.sendBeacon` | not hooked: the body was lost only on the NSURLProtocol road; WebKit sends it itself (a hook through `fetch` would add a CORS check to a fire-and-forget request) | `testSendBeaconReachesTheServerWithItsBody` |
| submit-button forms | not hooked: with no NSURLProtocol WebKit sends the body itself | `testSubmitButtonFormKeepsItsBody`, `testSubmitButtonFormBodyReachesTheServer` |
| app-to-page `document.cookie` | `CYLJSBridgeConfig.ajaxHook` is set by `enableAjaxHook`, so the cookie getter reads the app's store | `testCookieSetByTheAppIsReadByThePageThroughTheHook` |
| `responseURL` after a redirect | native state carries the final URL (`responseURL`), set on the proxy xhr | `testIssue66Redirect302IsFollowedByTheWebView` |
| `requestFinished` / `requestFailed` events | the native request reports exactly one for each request; a request the page aborts reports neither, but one that `xhr.timeout` ends reports `requestFailed` ("The request timed out."), also before `send` | `CYLJSBridgeRequestFinishedTests`, `testTheHookReportsItsEvents` |
| `readystatechange` 1 of a synchronous XHR | raised by the proxy in `open` | `testSynchronousRequestEventsArriveOnceBeforeSendReturns` |
| page switch `enableAjaxHook(0 / 1)` | the page call goes to the app (`setAjaxHookEnabled`) once the app has called with the second argument (iOS); other platforms switch directly | `CYLWebViewControllerAjaxHookSwitchTests` |
