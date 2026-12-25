# HarmonyOS parity: the Ajax hook (compiled, run on the emulator) / 鸿蒙对齐：Ajax hook（已编译，已在模拟器上运行）

## Task record / 任务记录 (Task 32, 2026-12-18)

**Prompt (verbatim) / 原始提示：** "go ahead and open the HarmonyOS parity PR. 静态编写代码，等符合测试条件时一次性测试。一次性交付合适session进行测试任务。无须等待ci结果，无须等待其他session处理。代码编写优先，测试 CI放最后统一 … 请advisor制定测试条件满足的标准，并请sonnet执行代码编写与测试任务。继续:能做的是把这些平台的代码也静态写出来,但全是标记未验证 静态编写代码完成我手动验证"

**[EN]** Write the HarmonyOS code statically, mark all of it unverified, hand the test run over once, wait for neither CI nor
other sessions. **[CN]** 静态编写鸿蒙代码，全部标记未验证，一次性交付测试，不等 CI 也不等其他会话。

### Scope / 范围

| Item | State |
|:---|:---|
| `ajaxHook`: page XMLHttpRequest and fetch sent by native code (`CYLJSBridgeConfig.enableAjaxHook`, `CYLJSBridgeEngine.isAjaxHookActive`) | **written**, node-tested, **compiled** (`hvigorw assembleHap`), **run on the emulator** (see Evidence) |
| Transport interface for HTTPDNS / own network library (`CYLJSBridgeConfig.ajaxTransport`) | written; default `CYLNetHttpAjaxTransport`, over Remote Communication Kit since `e36cbe6` (the class name is from the `net.http` version) |
| `eventLog`: the Ajax hook's event handler (`requestFinished`, `requestFailed`, `pageSwitchedHook`, as on Android and iOS) | written (callback only) |
| Example: `ajaxHook` tag live in the Test panel (rebuilds the browser) | written, **compiled and seen on the emulator**: the tag flips, the page is loaded again |
| Page rules of the hook (`ajaxHookIncludedPageRules`, `ajaxHookExcludedPageRules`) | written, node-tested; decided for each frame by its address, read when a web view is created |
| Hook without bridge | TODO |
| Synchronous XMLHttpRequest | **limit**: `onPrompt` cannot wait for the network; ends with an error |
| `webViewPool` | written and merged, compiled, **not run**: `CYLWebViewPreloader` (preloading only), see [HarmonyOS-Pool-HostMapping.md](HarmonyOS-Pool-HostMapping.md) |
| `hostMapping` (own CONNECT proxy on `TCPSocketServer` + `ProxyController.applyProxyOverride`, #58) | written and merged, compiled, run on the emulator (2026-12-19): `CYLWebHostMapping`, see [HarmonyOS-Pool-HostMapping.md](HarmonyOS-Pool-HostMapping.md) |
| Cookie hooks, `removeCookiesMissingInWebView` | n/a: one cookie store |
| `offlinePackage` | n/a: `onInterceptRequest` is the app's |
| `remoteBridgeScript` | no platform has it |

### Files / 文件

- `cylwebview/src/main/ets/CYLJSBridgeAjaxModule.ts`: the `ajax` module (pure TypeScript; network, cookies and codecs are interfaces): methods create / open / setRequestHeader / overrideMimeType / send / abort, redirect loop (301/302 POST and 303 become GET, 307/308 keep body, cookies per hop, `Authorization` dropped across origins), CORS, preflight and redirect chains: see docs/AjaxHook.md, body building (String, Blob, ArrayBuffer, FormData: urlencoded, text/plain, multipart).
- `cylwebview/src/main/ets/CYLJSBridgeAjaxNative.ets`: `CYLNetHttpAjaxTransport` (Remote Communication Kit), `CYLWebCookieStore` (`WebCookieManager`), `CYLAjaxNativeCodec` (`util`).
- `CYLJSBridgeEngine.ets`: `enableAjaxHook`, `ajaxTransport`, `isAjaxHookActive`, `ajax`; the hook script `rawfile/cylwebview/CYLJSBridgeAjaxHook.js` (written by `scripts/sync-bridge-js.js`, `--check` guards it).
- Tests: `cylwebview/test/CYLJSBridgeAjaxModule.test.mjs` (9), `scripts/shared-scenarios.test.js` now checks the HarmonyOS identifiers.

## Test conditions / 测试条件 (set by the advisor)

| Gate | Condition | State |
|:---|:---|:---|
| G1 code complete | each in-scope item has core code, example wiring, JSON `api`, docs, CHANGELOG, an UNVERIFIED mark | met for `ajaxHook` and `eventLog` |
| G2 Linux checks | HarmonyOS core node tests, panel logic, shared scenarios and checks, bridge-js tests, `sync-bridge-js.js --check` | see the PR |
| G3 toolchain | a machine with `hvigorw` and an emulator | **not available in this session** |
| G4 pass criteria | `hvigorw assembleHap` has no CompileArkTS error; the tag `ajaxHook` flips and the page loads again; `githubLogin` runs with the hook ON and OFF; a POST body reaches the server with the hook ON | open |

## Evidence / 证据 (2026-12-18, review of PR 59)

**[EN]** Machine: Windows, DevEco Studio SDK 6.0.1 (API 21), `hvigorw assembleHap`, Mate 70 Pro x86_64 emulator (`127.0.0.1:5555`, started and stopped by this session), `scripts/origin-test-server.js 8765` through `hdc rport tcp:8765 tcp:8765`; start `aa start -a EntryAbility -b com.cyl.webview.harmony --ps url http://localhost:8765/ajax.html --ps origins http://localhost:8765 [--pb ajaxHook true]`.

- Compile: the static code had **4 CompileArkTS errors**: no global `URL` in ArkTS (`CYLJSBridgeAjaxModule.ts`, now a hand-written RFC 3986 resolver `cylAjaxResolve`), and `util.Base64Helper` is an instance class (`decodeSync`, `encodeToStringSync`). Fixed; `BUILD SUCCESSFUL`. `WebCookieManager.fetchCookieSync/configCookieSync`, `http.HttpRequestOptions` and the tag list delegate `menuDidChangeSelectedItems` compiled as written.
- `/ajax.html`, hook ON: 18 of 20 checks true (`hooked`, `sentByNative`, `post`, `responseHeader`, `json`, `typedArray`, `blob`, `formData`, `fetch`, `redirect307`, `cookie`, `redirectCookie`, `twoCookies`, `reuse`, `abort`, `timeout`, `networkError`, and `sync:false` which is the documented limit). Failing: `patch` and `redirect302`, both limits of `@ohos.net.http` (below). Hook OFF: `hooked:false`, `sentByNative:false`, the rest true.
- Test panel on the emulator: the `Ajax hook` tag flips (status "Ajax hook ON: the page is loaded again"), `githubLogin` ("GitHub login page", `https://github.com/login`) **8 of 8 passed with the hook ON and with it OFF** (screenshots `C:/w/hm-parity.png`, `C:/w/hm-parity-off.png`).
- Open questions answered: (1) **`net.http` follows redirects itself** and has no option to stop it (`HttpRequestOptions` of API 21 has none; the server saw `POST /ajax/r302` answered with a POST with an empty body: curl keeps the method). So the module's own redirect loop is not reached with the default transport; 307 is right, **302 after POST stays POST** (limit; a transport on another stack, set with `ajaxTransport`, gives the browser rule). The cookie of a 302 reached the page (`redirectCookie` true: `net.http` shares the system cookie store). (2) Two `Set-Cookie` headers of one answer both arrive (`twoCookies` true).
- Bugs found by reading and fixed: `Base64Helper` instance, no `URL`, `PATCH` sent as GET (API 21 `RequestMethod` has no PATCH and the native layer refuses the string: now an explicit error), `abort` ended every running request (now by request id), `body.buffer` ignoring the view range, empty `statusText` (standard phrases), an opened-then-aborted request staying in memory, and `net.http` adding `Content-Type: application/json` to bodies without a type (seen on the server; now `text/plain;charset=UTF-8` / `application/octet-stream`).
- Node tests: `node --test --experimental-strip-types` on the HarmonyOS suite 67 of 67 (14 for the Ajax module, 6 new); `scripts/shared-scenarios.test.js` and `scripts/shared-checks.test.js` 12 of 12; `node scripts/sync-bridge-js.js --check` exit 0.
- Debug start parameter added: `--pb ajaxHook true` (EntryAbility), like Android's `--ez ajaxHook true`; two checks added to `scripts/origin-test-server.js` (`redirectCookie`, `twoCookies`).

**[CN]** 环境：Windows，DevEco Studio SDK 6.0.1（API 21），`hvigorw assembleHap`，Mate 70 Pro x86_64 模拟器（本会话启动并关闭），`scripts/origin-test-server.js 8765` 经 `hdc rport`。静态代码有 4 个编译错误（ArkTS 无全局 `URL`；`util.Base64Helper` 是实例类），已修复并 `BUILD SUCCESSFUL`。`/ajax.html` 开启 hook：20 项中 18 项为真（`sync:false` 为文档所述限制）；失败的 `patch`、`redirect302` 是 `@ohos.net.http` 的限制。关闭 hook：`hooked:false`，其余为真。测试面板：`Ajax hook` 标签可切换，`githubLogin` 开与关均 8/8 通过。开放问题：（1）`net.http` 自行跟随重定向且无关闭选项，POST 经 302 仍为 POST（限制，可用 `ajaxTransport` 接入其他网络栈）；302 设置的 Cookie 页面可见；（2）同一应答的两个 `Set-Cookie` 都会到达。已修复的缺陷见上。

## Transport since `e36cbe6` (2026-12-23) / `e36cbe6` 起的传输层

**[EN]** The default transport is Remote Communication Kit (`rcp`) with `autoRedirect: false`, no longer `@ohos.net.http`. The
module's own redirect loop therefore runs: cookies are read and saved at every hop, the method changes as in a browser, and CORS
is checked against the URL that answered. Everything below that names `net.http`, including the emulator run and its two limits
(`PATCH`, POST after 302), was measured with the **old** transport. With the new one, emulator runs at `78552ca` are recorded
(Test panel Run all, a redirect to another origin without CORS headers) and the size limit in [AjaxHook.md](AjaxHook.md)
(API 21). TODO: repeat the `PATCH` and POST after 302 checks with it; no real device.
**[CN]** 默认传输层改为 Remote Communication Kit（`rcp`，`autoRedirect: false`），不再是 `@ohos.net.http`。因此模块自己的重定向循环会执行：
每一跳读写 Cookie，方法按浏览器规则改变，CORS 按实际应答的 URL 检查。下文提到 `net.http` 的内容（包括模拟器运行及其两个限制：
`PATCH`、302 后的 POST）都是用**旧**传输层测得的。新传输层已有 `78552ca` 上的模拟器运行记录（测试面板全部运行、无 CORS 头的跨源重定向）以及 [AjaxHook.md](AjaxHook.md) 中的大小上限测量（API 21）。TODO：用它重做 `PATCH` 与 302 后 POST 的检查；未在真机上运行。

- **[EN]** A custom transport (`ajaxTransport`) must return in `url` the address that really answered: an answer without it is refused as blocked by CORS.
- **[CN]** 自定义传输层（`ajaxTransport`）必须在 `url` 中返回实际应答的地址：缺少它的应答按 CORS 拦截处理。
- **[EN]** `PATCH` is sent with `rcp` (node test: it reaches the transport as `PATCH`); not run on a device or emulator. The limit below is the old transport's.
- **[CN]** `rcp` 会发送 `PATCH`（node 测试：以 `PATCH` 到达传输层）；未在设备或模拟器上运行。下面的限制属于旧传输层。
- **[EN]** The request cap is in `CYLAjaxSlots.ts` since `e0a6764` and has node tests (`cylwebview/test/CYLAjaxSlots.test.mjs`): an abort ends a queued request at once.
- **[CN]** 自 `e0a6764` 起请求上限位于 `CYLAjaxSlots.ts`，有 node 测试（`cylwebview/test/CYLAjaxSlots.test.mjs`）：中止会立即结束排队中的请求。

## Limits found on the device / 在设备上发现的限制

- `PATCH`: not supported by `@ohos.net.http` (API 21): the request ends with an error. / 不支持 PATCH，请求以错误结束。
- POST then 302/301/303: `net.http` keeps POST (browser: GET). / POST 遇 302/301/303 仍为 POST（浏览器为 GET）。
- Not run: a physical device (the emulator is x86_64, `entry-emulator-unsigned.hap`), the arm64 `default` HAP, HTTPDNS transport. / 未运行：真机、arm64 `default` HAP、HTTPDNS 传输层。

### Added after the second review / 第二次评审后补充

- **[EN]** `enableAjaxHook` is read when the engine is created (the script is chosen then); changing it afterwards does nothing. The example rebuilds the browser when the tag changes.
- **[EN]** **Not checked, on purpose listed:** whether `net.http` forwards the `Cookie` and `Authorization` headers of the first request to a redirect target on **another origin**. A browser does not. Check on the emulator with a second origin that logs its request headers; if they arrive, send the first hop of a cross-origin request without them, or name the risk here.
- **[CN]** `enableAjaxHook` 在创建 engine 时读取（此时选择脚本），之后修改无效；示例在标签变化时重建浏览器。
- **[EN]** The default transport runs at most 6 sessions (`http` clients before `e36cbe6`) at once for usual requests (`CYLNetHttpAjaxTransport.maxConcurrent`) and 2 more for `keepalive` ones (`maxKeepalive`); the rest wait in order, and a request aborted while waiting ends with an error. Tested with node since `e0a6764`; compiled and checked (old transport) on the emulator on 2026-12-19: 100 parallel requests, at most 6 at once on the server (OFF: 12). The caps are global, not the browser's 6 per host.
- **[CN]** 默认传输层对普通请求最多同时开 6 个会话（`e36cbe6` 之前为 `http` 客户端）（`CYLNetHttpAjaxTransport.maxConcurrent`），`keepalive` 请求另有 2 个（`maxKeepalive`），其余请求按顺序等待，等待中被中止的请求直接以错误结束。自 `e0a6764` 起有 node 测试；旧传输层已编译并在模拟器上验证（2026-12-19）：100 个并发请求，服务端同时最多 6 个（关闭时 12 个）；两个上限（6 个与 2 个）都是全局的，不是浏览器的“每个主机 6 个”。
- **[CN]** **未检查（特意列出）：** `net.http` 是否把首个请求的 `Cookie` 与 `Authorization` 头转发给**另一个来源**的重定向目标。浏览器不会。请在模拟器上用会记录请求头的第二个来源检查；若到达，则跨源请求的第一跳不带它们，或在此写明风险。

## Score / 评分 (own estimate)

Compiled and run on the emulator (hook ON and OFF, 18 of 20 Ajax checks, `githubLogin` 8 of 8 both ways), 67 node tests. **Estimate 92/100** (rubric comment on PR 59): the missing points are a physical device run and the two `net.http` limits (`PATCH`, POST after 302) remain. The iOS CI jobs passed on 2026-12-19 (head `e371b92`). The 6-client cap of `e371b92` came after the first emulator run: the head `cf8a9f2` **compiles** (`hvigorw assembleHap`, BUILD SUCCESSFUL, 2026-12-19, JDK 17, default and emulator HAP), and it was **run on the emulator** (Mate 70 Pro, API 21, 2026-12-19; a page with 100 parallel `fetch` calls, half to `localhost:8771`, half to `127.0.0.1:8771`, 150 ms server delay): hook ON 100 of 100 ok, the server saw at most **6** requests at once; hook OFF 100 of 100 ok, at most 12 (the browser's 6 per host). So the cap works and is global. A cross-origin redirect (302 from `localhost` to `127.0.0.1`) with a cookie and an `Authorization` header: the first hop carried both, the second hop (other origin) carried **neither**, hook ON and OFF alike: no credential leak was seen. `/ajax.html` ON and OFF was not run again after the cap. `DONE` only at 100.
**[CN]** 估计 92/100（见 PR 59 的评分评论）：缺的分是真机运行，`net.http` 的两个限制（`PATCH`、302 后的 POST）仍在。iOS CI 任务已于 2026-12-19 通过（`e371b92`）。`e371b92` 的 6 个客户端上限写于第一次模拟器运行之后：头提交 `cf8a9f2` **已编译通过**（`hvigorw assembleHap`，BUILD SUCCESSFUL，2026-12-19，JDK 17，default 与 emulator 两个 HAP），并**已在模拟器上运行**（Mate 70 Pro，API 21，2026-12-19；页面并发 100 个 `fetch`，一半发往 `localhost:8771`，一半发往 `127.0.0.1:8771`，服务端延迟 150 毫秒）：hook 开：100 个全部成功，服务端同时最多看到 **6** 个请求；hook 关：100 个全部成功，同时最多 12 个（浏览器每主机 6 个）。因此上限有效且为全局。跨源重定向（`localhost` 302 到 `127.0.0.1`）带 Cookie 与 `Authorization` 头：第一跳两者都带，第二跳（另一来源）**都没有**，hook 开与关一致：未发现凭据泄漏。加入上限之后没有再次运行 `/ajax.html` 开 / 关。100 分才算 `DONE`。

TODO: a device run; run `webViewPool`; repeat the `PATCH` and POST after 302 checks with Remote Communication Kit.
待办：真机运行；运行 `webViewPool`；用 Remote Communication Kit 重做 `PATCH` 与 302 后 POST 的检查。
