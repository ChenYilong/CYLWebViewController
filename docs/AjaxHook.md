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
| `CYLJSBridgeAJAXHook.js` | `src/indexold.ts` → `hook/CYLJSBridgeAjaxHook.ts` (this merge) | iOS, `CYLJSBridgeEngine.ajaxHookMode = .ajaxHook` | native code (`CYLJSBridgeXMLHttpRequest`, `URLSession`) |
| `CYLJSBridgeAJAXProtocolHook.js` | `src/index.ts` → `hook/CYLJSBridgeAjaxProtocolHook.ts` (not changed) | iOS default mode (`.protocolHook`); Android, HarmonyOS, Flutter, React Native, Mini Program through `scripts/sync-bridge-js.js` | the web view's own `XMLHttpRequest` |

- **[EN]** So the merge changes what a page sees on iOS in `.ajaxHook` mode, and nothing else. In the protocol hook
  bundle the page keeps the browser's own `XMLHttpRequest`: only `open` and `send` of its prototype are patched (to
  cache the body), there is no proxy object, and the browser fires every event. The cases of the table below cannot
  happen there. On Android, HarmonyOS, Flutter, React Native and the Mini Program `enableAjaxHook` does nothing at all
  ([CrossPlatform.md](CrossPlatform.md), row "Ajax / Fetch / form body hook"): no native `ajax` module exists on those
  platforms, so there was no native code to adapt for this change. The generated copies are byte-identical before and
  after (`node scripts/sync-bridge-js.js --check`).
- **[CN]** 因此本次合并只改变 iOS `.ajaxHook` 模式下页面看到的行为。protocol hook 包中页面仍使用浏览器自己的
  `XMLHttpRequest`：只修改了原型上的 `open` 与 `send`（用于缓存 body），没有代理对象，事件全部由浏览器触发，下表的场景
  在那里不会出现。Android、HarmonyOS、Flutter、React Native 与小程序上 `enableAjaxHook` 不做任何事
  （见 [CrossPlatform.md](CrossPlatform.md)）：这些平台没有原生 `ajax` 模块，所以本次改动在那里没有需要适配的原生代码。
  生成的拷贝在改动前后逐字节相同。

## Case table / 场景表

"Before" is the hook before this merge. Engine tests: `cyl-ajax-hook/test/unit.js` run on the merged file by
`TS/test/ajax-hook-engine.test.js` (18 tests). Bridge tests: `TS/test/ajax-hook-bridge.test.js` (22 tests, a fake
page). iOS tests: `CYLWebViewControllerAjaxHookModeTests` (the simulator, a local HTTP server).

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

## Limits / 限制

- **[EN]** Still as before in `.ajaxHook` mode: the response reaches the page as text, so `responseType`
  `arraybuffer` / `blob` do not give binary data; `withCredentials` is not used (cookies come from
  `HTTPCookieStorage`); no upload progress; no same-origin / CORS check ([FAQ.md](FAQ.md)). Setting one request header
  twice keeps the last value (the engine does the same).
- **[CN]** `.ajaxHook` 模式下仍与之前相同：响应以文本到达页面，`responseType` 为 `arraybuffer` / `blob` 时拿不到二进制
  数据；不使用 `withCredentials`（Cookie 来自 `HTTPCookieStorage`）；没有上传进度；不做同源 / CORS 检查。同一个请求头
  设置两次时保留最后一次的值（引擎本身如此）。

## TODO

- [ ] **[EN]** Android, HarmonyOS, Flutter, React Native, Mini Program: no native `ajax` module, `enableAjaxHook` does
  nothing ([CrossPlatform.md](CrossPlatform.md)). Making the merged hook run there means writing that module first
  (Android: Kotlin, the port of `CYLJSBridgeXMLHttpRequest` and its body helpers; Flutter and React Native then wrap
  the two native cores). It is a new feature of its own size and was not started in this task; the owner decides
  whether it is wanted. **[CN]** Android、HarmonyOS、Flutter、React Native、小程序没有原生 `ajax` 模块，`enableAjaxHook`
  不做任何事。要让合并后的 hook 在这些平台运行，需先实现该模块（Android 用 Kotlin 移植 `CYLJSBridgeXMLHttpRequest`
  及其 body 工具，Flutter 与 React Native 再封装两个原生核心）。这是一个独立规模的新功能，本任务未开始；是否需要由负责人决定。
