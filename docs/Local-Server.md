# Local server: a small web server on the phone / 手机端本地服务

Task 33, 2026-12-18. Research: CYLCURLNetworking `docs/webview-local-server-research.md` (2026-12-14). Android and HarmonyOS are done; the other platforms are listed below.
任务 33，2026-12-18。调研：CYLCURLNetworking 的 `docs/webview-local-server-research.md`（2026-12-14）。Android 与鸿蒙已完成，其他平台见下表。

## What it is / 是什么

**[EN]** `CYLLocalServer` (Android core, `Example-Android/cylwebview/src/main/kotlin/com/cyl/webview/CYLLocalServer.kt`) is a small HTTP/1.1 server inside the app. It is for
**test pages and test scenarios** (a page that echoes your request body, a redirect chain over two origins, a slow or failing answer, a host name no DNS knows) and for pages
that must run on a `http://localhost` origin. Since task 35 it is built on the Ktor server with the CIO engine (pure Kotlin, no Netty); no Ktor type is in its public API. It binds `127.0.0.1` only,
takes a port from the system, answers one request per connection (`Connection: close`), runs the route handlers on a pool of at most 16 threads (more requests wait), and routes by whole path parts
(`/echo` does not answer `/echoes`; the longest match wins, no route is a 404). Optional token (query `token` or header `x-cyl-token`, else 403, also for a token that cannot be decoded). An asset path is percent-decoded once: a `..` part, a backslash, a NUL or a wrong encoding is a 404, and a name such as `a..b.txt` is served.
`assetRoute(prefix, assets)` serves files from the Android assets with the MIME type by extension (`.html`, `.js`, `.json`, `.wasm` = `application/wasm`, ...). One server gives two origins:
`origin("127.0.0.1")` and `origin("localhost")`.

**[CN]** `CYLLocalServer`（Android 核心）是应用内的小型 HTTP/1.1 服务，用于**测试页面与测试场景**（回显请求体、跨两个来源的重定向链、慢响应或失败响应、没有 DNS 认识的域名），
以及必须运行在 `http://localhost` 来源上的页面。自任务 35 起它建立在 Ktor server 的 CIO 引擎之上（纯 Kotlin，不用 Netty）；公开 API 中没有 Ktor 类型。只绑定 `127.0.0.1`，端口由系统分配，
每个连接一个请求（`Connection: close`），路由处理器运行在最多 16 个线程的线程池上（更多请求排队），按完整路径段路由（`/echo` 不匹配 `/echoes`；最长匹配优先，无匹配为 404）。可选令牌（查询参数 `token` 或请求头 `x-cyl-token`，否则 403，无法解码的令牌同样是 403）。资源路径做一次百分号解码：含 `..` 路径段、反斜杠、NUL 或编码错误返回 404，`a..b.txt` 这样的文件名可以访问。
`assetRoute(prefix, assets)` 从 Android assets 提供文件，按扩展名设置 MIME（`.html`、`.js`、`.json`、`.wasm` = `application/wasm` 等）。一个服务提供两个来源：`origin("127.0.0.1")` 与 `origin("localhost")`。

```kotlin
val server = CYLLocalServer()                       // CYLLocalServer(token = CYLLocalServer.randomToken()) to require a token
server.assetRoute("/web/", context.assets.asLocalAssets(), root = "web")
server.route("/echo") { CYLLocalResponse("${it.method} ${it.bodyText}", contentType = "text/plain") }
val port = server.start()                           // call again after the process was killed
webView.loadUrl(server.origin("localhost") + "/web/index.html")
```

## Three layers, three tools / 三层，三个工具

| Need / 需求 | Tool / 工具 | Where / 位置 |
|:---|:---|:---|
| Offline package, local static files / 离线包、本地静态资源 | Android `WebViewAssetLoader`, iOS `WKURLSchemeHandler` (no port) | the app / 业务侧 (iOS: `CYLOfflinePackage`) |
| Online page with HTTPDNS / IP direct connection / 在线页面的 HTTPDNS 直连 | `CYLLocalProxy` (CONNECT proxy + `ProxyController`) | already integrated: `CYLWebViewHttpDns`, [HTTPDNS-Android.md](HTTPDNS-Android.md); not touched here / 已集成，本次未改动 |
| **Test pages and scenarios, `http://localhost` origin needs / 测试页面与场景、需要 `http://localhost` 来源** | **`CYLLocalServer`** | **this document / 本文** |

**[EN]** A local HTTP server cannot take over traffic to `https://real-host` (that is what the proxy is for); and for offline packages the asset loader is preferred (no port, https secure context).
**[CN]** 本地 HTTP 服务无法接管发往 `https://真实域名` 的流量（那是代理的工作）；离线包优先使用 AssetLoader（无端口、https 安全上下文）。

## Android: why Ktor (owner decision), and what it costs / Android：为什么用 Ktor（负责人决定）及其代价

**[EN]** **Decision, 2026-12-18 (owner):** "iOS uses Network.framework `NWListener`; Android uses a Ktor server integrated into the core as a dependency." This **reverses** the first recommendation of this document (written on 2026-12-18 in task 33: "about 200 lines on JDK sockets, no dependency, nothing to fork"), which was implemented and tested first (8 tests, 8 scenarios). The own-socket version is in the git history (commit `db465a9` and before). Why the owner's choice is reasonable: Ktor is **maintained** (Maven Central lists 3.6.3 as the newest on 2026-12-18; the table below shows the others are not), it has a real HTTP parser (the own one handled only what the scenarios send: no chunked bodies, no pipelining, no `Expect: 100-continue`), the same engine could later give WebSocket or SSE to the scenarios through Ktor plugins (not done; CIO is HTTP/1.1 only). Ktor is a **third-party library** (JetBrains), not part of Android: Android has no official HTTP server (its SDK has the socket layer only); I did not check whether Ktor's documentation names Android as a supported server platform, so the support here is "it ran in our tests", not "it is guaranteed" (see the findings below).

**[CN]** **决定，2026-12-18（负责人）：**“iOS 使用 Network.framework 的 `NWListener`；Android 使用 Ktor server，作为依赖集成进核心。”这**推翻**了本文档最初的建议（任务 33 中写下的“用 JDK socket 约 200 行，无依赖，无需 fork”），那个版本曾先实现并测试过（8 项测试、8 个场景）。自写 socket 版本在 git 历史中（提交 `db465a9` 及之前）。负责人的选择合理之处：Ktor **仍在维护**（2026-12-18 Maven Central 上最新为 3.6.3；下表其余库不是），有真正的 HTTP 解析器（自写版本只处理场景发送的内容：不支持分块请求体、流水线、`Expect: 100-continue`），同一引擎以后可通过 Ktor 插件为场景提供 WebSocket 或 SSE（未做；CIO 只支持 HTTP/1.1）。Ktor 是**第三方库**（JetBrains），不是 Android 的一部分：Android 没有官方 HTTP 服务端（SDK 只有 socket 层）；我没有核对 Ktor 官方文档是否把 Android 列为受支持的服务端平台，所以只能说“在我们的测试中能运行”，而不是“有保证”（见下面的发现）。

| Library | Last release / commit (research, verified 2026-12-14; Ktor checked 2026-12-18) | Verdict |
|:---|:---|:---|
| **Ktor server 3.3.5, CIO** | Maven Central, newest 3.6.3 (2026-12-17); pure Kotlin | **used on Android (owner decision)** / **Android 采用** |
| NanoHTTPD 2.3.1 | Maven release 2016-08; repository last commit 2019-07-03 | stale / 已停更 |
| AndroidAsync 3.1.0 | Maven release 2020-11; repository last commit 2022-11-23 | stale / 已停更 |
| GCDWebServer 3.5.4 (iOS) | last commit 2020-08-17 | stale; iOS uses `NWListener` / iOS 使用 `NWListener` |
| Swifter (iOS) | last commit 2021-11-26 | stale / 已停更 |
| Own socket code (Android, task 33, replaced) | in git history | worked; replaced by decision / 可用，按决定被替换 |

**[EN]** Versions and why 3.3.5, not the newest: the project is on Kotlin 2.2.20 and AGP 9.2.1 (`gradle/libs.versions.toml`). Ktor 3.4.x to 3.6.x are built with Kotlin 2.3 and require `kotlin-stdlib` 2.3.x (the `.module` files of `ktor-server-cio` say 2.3.0 for 3.4.5, 2.3.21 for 3.5.4 and 3.6.3); 3.3.x requires 2.2.21. Ktor **3.3.5 is the newest release built with Kotlin 2.2**, so it is pinned (`ktor = "3.3.5"`), the project's Kotlin was **not** bumped, and Gradle resolves `kotlin-stdlib` to 2.2.21 (a patch step over 2.2.20; the compiler stays 2.2.20). To move to Ktor 3.6.x, move the project to Kotlin 2.3 first. Also pinned: `kotlinx-coroutines` 1.10.2 and `slf4j-api` 2.0.17 (transitive from Ktor), `slf4j-nop` 2.0.17 (ours). `minSdk` is 23: the build assembles with it, and nothing above API 23 is declared by Ktor CIO's `.module` files; the server was **run only on an API 37 emulator** (no device or emulator below that), so behaviour on API 23 to 36 is not verified.

**[CN]** 版本与为什么是 3.3.5 而不是最新版：项目使用 Kotlin 2.2.20 与 AGP 9.2.1（`gradle/libs.versions.toml`）。Ktor 3.4.x 至 3.6.x 用 Kotlin 2.3 构建，需要 `kotlin-stdlib` 2.3.x（`ktor-server-cio` 的 `.module` 文件：3.4.5 为 2.3.0，3.5.4 与 3.6.3 为 2.3.21）；3.3.x 需要 2.2.21。Ktor **3.3.5 是用 Kotlin 2.2 构建的最新版本**，因此固定为它（`ktor = "3.3.5"`），**没有**升级项目的 Kotlin；Gradle 把 `kotlin-stdlib` 解析为 2.2.21（比 2.2.20 高一个补丁版本，编译器仍是 2.2.20）。要用 Ktor 3.6.x，需先把项目升到 Kotlin 2.3。另外固定：`kotlinx-coroutines` 1.10.2 与 `slf4j-api` 2.0.17（来自 Ktor 的传递依赖）、`slf4j-nop` 2.0.17（我们加的）。`minSdk` 23：Ktor CIO 不要求更高，且该版本上 dex 原生支持多 dex。

**[EN]** What it costs (measured 2026-12-18 on this repository, `:app` with the Ktor core against the same commit before; one run each, Windows, AGP 9.2.1):

| Cost | Before (own sockets) | After (Ktor) | Difference |
|:---|---:|---:|---:|
| Release APK, minified with R8 (code only; `shrinkResources` off, debug-signed scratch build type) | 2,129,930 B | 2,859,798 B | **+729,868 B (+0.70 MiB)**; download size (gzip) 1,614,261 -> 2,336,034 B |
| Release APK, not minified (`app-release-unsigned.apk`, the project's default) | 4,825,525 B | 6,871,331 B | +2,045,806 B (+2.0 MiB) |
| Debug APK, download size (`apkanalyzer`) | 5,583,687 B | 8,277,613 B | +2.7 MB; the file size of the debug APK varied between 8.89 and 10.42 MB for the same dex, so it is not a good measure |
| Method references, minified | 13,102 | 21,392 | +8,290 |
| Method references, not minified | 63,231 | 95,827 | +32,596 (the release dex goes from 2 files to 3; fine with native multidex at `minSdk` 23, no multidex library needed) |
| `start()` on the emulator (API 37, x86_64), logged by the core ("started on ... in N ms") | not measured before | 336 to 399 ms (debug, first start of the process, emulator busy), 71 to 100 ms (debug, idle emulator), 9 ms (minified) | one run each; a start blocks the calling thread for this long |
| Transitive dependencies | none | `ktor-*` 3.3.5, `kotlinx-coroutines-core` 1.10.2, `slf4j-api` and `slf4j-nop` 2.0.17 | `implementation`: the app sees no Ktor type, but all of it is in the APK |

**[CN]** 代价（2026-12-18 在本仓库实测，`:app` 在同一提交下使用 Ktor 核心与此前的自写核心对比；各跑一次，Windows，AGP 9.2.1）：见上表。要点：R8 压缩后的 release APK **增加约 0.70 MiB**（未压缩的默认 release 增加 2.0 MiB）；方法引用压缩后增加 8,290 个（未压缩 +32,596，release 的 dex 由 2 个变为 3 个，`minSdk` 23 原生支持多 dex，无需 multidex 库）；`start()` 在模拟器上的耗时：调试版首次启动 336 至 399 ms（模拟器繁忙）、71 至 100 ms（模拟器空闲），压缩版 9 ms，均为单次测量，且启动期间会阻塞调用线程这么久；新增传递依赖（Ktor 3.3.5、kotlinx-coroutines、slf4j）以 `implementation` 方式引入：App 看不到 Ktor 类型，但它们都会进入 APK。调试版 APK 的文件大小在同一份 dex 下出现过 8.89 与 10.42 MB 两个值，因此不作为衡量标准。

**[EN]** Findings of the run (Android specific):
1. **R8**: Ktor names `java.lang.management` (a debugger check; the package does not exist on Android and the check did not run in any scenario). A minified build stops with "Missing class java.lang.management.ManagementFactory". The core now ships `cylwebview/consumer-rules.pro` (`-dontwarn java.lang.management.**`), applied to every app that uses the library; since 2026-12-20 the CI job `android-r8` builds `:app:assembleMinified` (R8 on) so that removing the rule fails a check. With it the minified build runs scenarios A to H as expected. R8 also reported Material's `AppBarLayout` missing from `com.cyl.refresh` (the refresh library of the address field, not Ktor); since 2026-12-23 `consumer-rules.pro` has `-dontwarn com.google.android.material.appbar.**`, and the `minified` build type adds no rule of its own.
2. **slf4j**: Ktor logs through slf4j and Android has no binding: without one, the first server start prints three `SLF4J(W): No SLF4J providers were found` lines to `System.err` (seen in logcat on a build that excluded it), then logging is a no-op anyway. The core adds `slf4j-nop` so the lines do not appear (checked: none with it). An app that wants Ktor's logs excludes `slf4j-nop` and adds its own binding.
3. **Threads and the main thread**: Ktor reports the real port only through a `suspend` call (`resolvedConnectors()`); `start()` wraps it in `runBlocking` with a 3 s timeout (it was 10 s; a hang would be an ANR on the main thread). That blocks the caller (the main thread in the example) for the start time above but cannot deadlock; `startAsync(callback)` does not block at all: the engine runs on its own threads and never needs the caller's. `stop()` blocks briefly too (`stop(0, 1000)`). Handlers still run on a thread pool of `maxConnections` (16), so a blocking handler such as `/slow` is fine.
3a. **Bodies read at once / 同时读取的请求体**: at most `maxConnections` request bodies are read at the same time (a `Semaphore` around the read, test `onlyMaxConnectionsBodiesAreReadAtOnce`), so slow senders cannot make the server buffer 8 MiB each without a bound; the other requests wait. / 同时最多读取 `maxConnections` 个请求体（读取外加 `Semaphore`，测试 `onlyMaxConnectionsBodiesAreReadAtOnce`），慢速发送者无法让服务无限制地各缓存 8 MiB；其余请求等待。
4. **Behaviour compared with the own sockets**: the same 8 JVM tests pass **unchanged** (`Connection: close` is still sent; `stop` frees the port; loopback only; both host names; repeated `Set-Cookie`). Two tests were added (concurrency bound, `HEAD` has no body). No test had to change because none probed socket internals. Differences, each now tested (2026-12-18, review of PR #60): a request body over 8 MiB gets **413** instead of a dropped connection, for a declared `Content-Length: 9000000` (answered at once, no body needed) and for a **chunked** body (counted while it is read; a chunked body under the limit arrives whole); a malformed request line is answered by Ktor's parser with `HTTP/1.0 400 Bad Request`, `Connection: close`, `text/plain`, body `Failed to parse version: GARBAGE` for the request `GARBAGE`, and the server keeps serving; a `Content-Type` in the response `headers` **overrides** `contentType`, a `Content-Length` there is ignored (the length is always the body size); `requests` keeps only the last 200 entries; `start()` waits at most 3 s, and `startAsync(callback)` does not block (the callback runs on a background thread).

**[CN]** 运行中的发现（Android 特有）：
1. **R8**：Ktor 在一处调试器检测中引用了 `java.lang.management`（Android 没有这个包，且该检测在任何场景中都没有执行）。压缩构建会因 "Missing class java.lang.management.ManagementFactory" 中止。核心现在带 `cylwebview/consumer-rules.pro`（`-dontwarn java.lang.management.**`），对所有使用该库的 App 生效；加上后，压缩构建运行场景 A 至 H 与预期一致。R8 还报告 `com.cyl.refresh`（地址栏所用的刷新库，与 Ktor 无关）缺少 Material 的 `AppBarLayout`；自 2026-12-23 起 `consumer-rules.pro` 含 `-dontwarn com.google.android.material.appbar.**`，`minified` 构建类型不再自带规则。
2. **slf4j**：Ktor 通过 slf4j 打日志而 Android 没有绑定：没有绑定时，第一次启动服务会向 `System.err` 输出三行 `SLF4J(W): No SLF4J providers were found`（在排除了它的构建的 logcat 中看到），之后日志本来就是空操作。核心加了 `slf4j-nop`，这些行不再出现（已核对：加上后没有）。想要 Ktor 日志的 App 排除 `slf4j-nop` 并加入自己的绑定。
3. **线程与主线程**：Ktor 只能通过 `suspend` 调用（`resolvedConnectors()`）得到真实端口；`start()` 用 `runBlocking` 包装并带 3 秒超时（原为 10 秒；卡住时在主线程上会 ANR）。它会让调用者（示例中是主线程）阻塞上表所列的启动时间，但不会死锁；`startAsync(callback)` 完全不阻塞：引擎运行在自己的线程上，从不需要调用者的线程。`stop()` 也会短暂阻塞（`stop(0, 1000)`）。处理器仍运行在 `maxConnections`（16）个线程的线程池上，所以像 `/slow` 这样的阻塞处理器没有问题。
4. **与自写 socket 版本的行为对比**：原来的 8 项 JVM 测试**不加修改**全部通过（仍发送 `Connection: close`；`stop` 释放端口；仅回环；两个主机名；重复的 `Set-Cookie`）。新增两项测试（并发上限、`HEAD` 没有响应体）。没有测试因探测 socket 内部而需要修改。差异（均已测试，2026-12-18，PR #60 评审后）：超过 8 MiB 的请求体返回 **413**（此前是断开连接），声明 `Content-Length: 9000000` 时立即应答（无需发送请求体），**分块**请求体则边读边计数（未超限的分块请求体仍完整到达）；格式错误的请求行（请求 `GARBAGE`）由 Ktor 的解析器应答 `HTTP/1.0 400 Bad Request`、`Connection: close`、`text/plain`、正文 `Failed to parse version: GARBAGE`，服务继续可用；响应 `headers` 中的 `Content-Type` **覆盖** `contentType`，其中的 `Content-Length` 被忽略（长度总是响应体大小）；`requests` 只保留最近 200 条；`start()` 最多等 3 秒，`startAsync(callback)` 不阻塞（回调在后台线程上执行）。

## Pitfalls / 注意事项

1. **Cleartext / 明文 http**: targetSdk 28+ forbids it. The app needs a Network Security Config for `127.0.0.1` and `localhost` (and any test host such as `api.cyl.test`). The library cannot set it for the app; the example does: `Example-Android/app/src/debug/res/xml/network_security_config.xml`. / 需要 App 自己的 Network Security Config，库无法代设；示例已配置（自 `812cae2` 起仅调试构建）。 The example has it in debug builds only since `812cae2`.
2. **The server dies with the process / 进程被杀服务消失**: a restored page then shows a blank. Call `start()` again (it gives a new port, so do not hard-code the port in pages). / 恢复页面会白屏，需再次 `start()`（端口会变，页面中不要写死）。
3. **Loopback only / 仅回环**: bound to `127.0.0.1`, never `0.0.0.0` (verified by a test, also with Ktor). **Loopback is not private:** any other app on the same phone can connect to `127.0.0.1:<port>` (ports are easy to scan); only the optional token keeps them out, and the token is off by default. Use `CYLLocalServer(token = CYLLocalServer.randomToken())` whenever the pages can send it (query `token` or header `x-cyl-token`), and never serve anything secret from an open server. **The example runs without a token**: its pages use relative URLs, a redirect chain over two hosts and plain links, and the scenarios come from the shared JSON (`path`), so a token would have to be added to the shared data and the Test panel, which this change must not touch; so the example server is open, by design, and serves only harmless test pages (owner item). / **回环并不私密：**同一手机上的其他 App 都能连接 `127.0.0.1:<端口>`（端口很容易被扫描）；只有可选的令牌能把它们挡在外面，而令牌默认关闭。页面能带令牌时请使用 `CYLLocalServer(token = CYLLocalServer.randomToken())`（查询参数 `token` 或请求头 `x-cyl-token`），不要在没有令牌的服务里提供任何机密内容。**示例没有使用令牌：**它的页面使用相对 URL、跨两个主机的重定向链和普通链接，场景来自共用 JSON（`path`），加令牌需要修改共用数据与测试面板，而本次变更不得改动它们；所以示例服务按设计是开放的，只提供无害的测试页面（待负责人决定）。
4. **Port 0**: the system assigns it; read `port` after `start()`. / 端口由系统分配，`start()` 之后读取。
5. **Cookies are per host, not per port / Cookie 按主机而非端口隔离**: `127.0.0.1:A` and `127.0.0.1:B` share cookies; `127.0.0.1` and `localhost` do not (the SSO scenario uses that). / 同主机不同端口共享 Cookie；`127.0.0.1` 与 `localhost` 不共享。
6. **Service Worker**: `http://localhost` is a secure context, but Android's WebView needs `ServiceWorkerController` to intercept the requests of a worker; `shouldInterceptRequest` does not see them. / `localhost` 是安全上下文，但拦截 Service Worker 的请求需用 `ServiceWorkerController`。
7. **No Range / 不支持 Range**: audio and video seeking is not served (not needed for test pages; Ktor has a `PartialContent` plugin, not installed, not tested). / 不支持 Range，音视频拖动不可用（Ktor 有 `PartialContent` 插件，未安装、未测试）。
8. **Proxy / 代理**: with `CYLWebViewHttpDns` on, a made-up host (`api.cyl.test`) goes through the proxy and its mapping (scenario G, run). Whether requests to `127.0.0.1` / `localhost` bypass the proxy was not checked. / 开启 HTTPDNS 时，自拟域名走代理与映射（场景 G，已运行）；对 `127.0.0.1` / `localhost` 是否绕过代理未核对。

## The example / 示例

**[EN]** `CYLExampleLocalServer` (`Example-Android/app`) starts the server the first time a scenario of the Test panel group **Local server** runs. Pages: `Example-Shared/web/local/` (`index.html`, `echo.html`,
`sso.html`; text in English and Chinese, read the page to see what it tests), served under `/web/`. Endpoints: `/echo` (method, content type, body as JSON), `/sso/start` -> 302 to `http://localhost:<port>/sso/hop`
(sets a cookie) -> 302 back to `127.0.0.1` `/sso/final` -> `sso.html` showing the Cookie header each hop got, `/status/<n>`, `/slow?ms=`, `/cookie`, `/dns` (answers with the Host it was asked for).
The scenarios are data: `localServerScenarios` of `Example-Shared/catalog/cyl_webview_scenarios.json` (id, `title`, `path` or `url` with `{port}`, `switches`, `mapping`, `situation` / `expect` / `proves` in en and cn,
page `probes`); `node --test scripts/shared-scenarios.test.js` validates them. Other platforms read only `toggles` and `scenarios` and ignore the new key.

**[CN]** `CYLExampleLocalServer`（`Example-Android/app`）在测试面板“Local server”组的场景第一次运行时启动服务。页面在 `Example-Shared/web/local/`（`index.html`、`echo.html`、`sso.html`，中英文文字，
读页面即可知道测什么），通过 `/web/` 提供。接口：`/echo`、`/sso/start`（302 到 `http://localhost:<port>/sso/hop` 并设置 Cookie，再 302 回 `127.0.0.1` 的 `/sso/final`，最后显示每一跳收到的 Cookie 头）、
`/status/<n>`、`/slow?ms=`、`/cookie`、`/dns`。场景是数据：`cyl_webview_scenarios.json` 的 `localServerScenarios`（见上），由 `scripts/shared-scenarios.test.js` 校验；其他平台只读 `toggles` 与 `scenarios`，忽略新键。

| Scenario | Switches | Proves / 证明 |
|:---|:---|:---|
| A. Page list | none | the server runs and serves the shared pages / 服务运行并提供共用页面 |
| B. Echo | `ajaxHook` | form, fetch and XHR bodies arrive intact with the hook on; run it with the hook off to compare / 钩子开启时三种请求体完整到达 |
| C. SSO chain | `ajaxHook` | cookies stay per origin over `127.0.0.1` -> `localhost` -> `127.0.0.1` / Cookie 在重定向链中按来源隔离 |
| D. HTTP 503 | none | the container reports an HTTP error as a failed load (pass = failed load) / 容器把 HTTP 错误报告为加载失败 |
| E. Slow 1.5 s | none | delayed answers / 延迟响应 |
| F. Cookie | none | the WebView accepts a local cookie / 接受本地 Cookie |
| G. Offline HTTPDNS | `hostMapping` `api.cyl.test=127.0.0.1` | an unknown host name loads only through the mapping / 未知域名只能经映射加载 |
| H. Same URL, no mapping | none | fails with `ERR_NAME_NOT_RESOLVED` (pass = failed load) / 无映射则失败 |

**[EN]** **The example runs with a token** (task 35). `CYLExampleLocalServer` is `CYLLocalServer(token = CYLLocalServer.randomToken())`, a new random token per process, so another app that finds the port (ports are easy to scan) gets `403` for every path, the pages included. A WebView cannot add a header to the requests a page makes, so the token travels in the address: (1) the Test panel resolves the placeholder `{token}` next to `{port}` of a scenario URL (a `path` scenario gets `?token={token}` appended), (2) every shared page reads `token` from its own `location.search` with one small identical snippet (`withToken`) and appends it to each URL it builds: links, `fetch`, XHR, the form action, the burst requests; with no `token` in its address the page behaves as before, and the iOS and HarmonyOS examples use a token too (HarmonyOS since `1e0265e`), (3) the redirect handlers `/sso/*` copy the `token` query parameter into the `Location` they build, through one helper (`redirectWithToken`), so the chain over `127.0.0.1` and `localhost` keeps it; (4) the four shared pages carry `<meta name="referrer" content="no-referrer">`, so a link to another host does not send the token in `Referer` (checked by `scripts/shared-scenarios.test.js`). No core change: the core already accepts the `token` query parameter or the `x-cyl-token` header (the same rule before and after the Ktor port). **Still open:** the token keeps out an app that only scans the port. An app that can read the WebView address (the token is in it, so the history, the Events tab and screenshots too) or sniff loopback traffic is not stopped; neither does it protect against a page you serve that leaks its own address. Do not serve a secret from this server; for one, use a per-session token that you rotate, or no local server.

**[CN]** **示例使用令牌**（任务 35）。`CYLExampleLocalServer` 是 `CYLLocalServer(token = CYLLocalServer.randomToken())`，每个进程一个新的随机令牌，所以只扫描到端口的其他 App 对任何路径（包括页面）都得到 `403`。WebView 无法给页面发出的请求加头，所以令牌放在地址里：(1) 测试面板解析场景 URL 中与 `{port}` 并列的占位符 `{token}`（`path` 场景会自动加上 `?token={token}`）；(2) 每个共用页面用同一小段代码（`withToken`）从自己的 `location.search` 读取 `token`，并追加到它构造的每个 URL：链接、`fetch`、XHR、表单 action、并发请求；地址里没有 `token` 时页面行为不变，iOS 与鸿蒙示例同样使用令牌（鸿蒙自 `1e0265e` 起）；(3) `/sso/*` 重定向处理器通过同一个辅助函数（`redirectWithToken`）把 `token` 查询参数复制进它构造的 `Location`，所以 `127.0.0.1` 与 `localhost` 之间的链保留令牌；(4) 四个共用页面带有 `<meta name="referrer" content="no-referrer">`，指向其他主机的链接不会在 `Referer` 中带出令牌（由 `scripts/shared-scenarios.test.js` 检查）。核心不变：核心本来就接受 `token` 查询参数或 `x-cyl-token` 头（Ktor 移植前后规则相同）。**仍未解决：**令牌只能挡住只扫描端口的 App。能读取 WebView 地址（令牌就在其中，历史记录、Events 页与截图也是）或嗅探回环流量的恶意 App 挡不住；页面自己泄露地址也无法防止。不要用这个服务提供机密内容；需要时使用会轮换的会话令牌，或不用本地服务。

## iOS: can Network.framework make the phone a web server? / iOS：Network.framework 能让手机当 Web 服务器吗？

**[EN]** **Yes.** `NWListener` (Network.framework, iOS 12+) accepts TCP connections on the device; you read the request bytes from each `NWConnection`, parse
HTTP/1.1 yourself and write the response. It has no HTTP server layer (there is a WebSocket protocol and a framer API, but no HTTP *server*), so the parser and the
routes are your code: about the size of the Android `CYLLocalServer`. It needs no package, and it is the road the research recommends instead of GCDWebServer.
Evidence in this repository and its sibling:
- `CYLLocalProxy` (CYLCURLNetworking, iOS) is a `NWListener` proxy that was built with Xcode 27.2 and carried WKWebView requests on an iOS 27.2 simulator (its own status table); foreground / background rebuild and real devices are not verified there.
- `Tests/CYLWebViewControllerTests/CYLWebViewTestSupport.swift` has `CYLLocalHTTPServer`, a small HTTP/1.1 server on 127.0.0.1 written with **BSD sockets** (`socket`, `bind`, `listen`, `accept`), with the routes the Android example now has too (`/echo`, `/slow`, `/setc`, the `/idp/login` chain, redirects). It lives in the test target, not in the library or the demo. Both servers bind port 0 (the system picks a free one), so the test server and the demo's `CYLLocalServer` never claim the same port, even in one process.
**[CN]** **可以。** `NWListener`（Network.framework，iOS 12+）在设备上接受 TCP 连接；从每个 `NWConnection` 读取请求字节，自己解析 HTTP/1.1 并写响应。它没有现成的 HTTP 服务层
（有 WebSocket 协议与 framer API，但没有 HTTP *服务端*），所以解析与路由要自己写：规模与 Android 的 `CYLLocalServer` 相当。无需第三方包，也是调研推荐的替代 GCDWebServer 的路线。
本仓库及其姊妹仓库中的依据：`CYLLocalProxy`（CYLCURLNetworking 的 iOS 部分）就是 `NWListener` 代理，已用 Xcode 27.2 编译并在 iOS 27.2 模拟器上承载了 WKWebView 请求（见其状态表）；前后台重建与真机尚未验证。
测试目标里的 `CYLLocalHTTPServer` 用 **BSD socket** 写成，路由与 Android 示例现有的一致（`/echo`、`/slow`、`/setc`、`/idp/login` 链、重定向），但它在测试目标中，不在库或演示应用里。两个服务都绑定端口 0（由系统选空闲端口），因此测试服务与演示应用的 `CYLLocalServer` 即使在同一进程中也不会占用同一个端口。

| | BSD sockets (tests today) | `NWListener` (recommended for the demo) | GCDWebServer |
|:---|:---|:---|:---|
| Dependency | none | none (system) | third party, last commit 2020-08-17 |
| Port 0 and read the port | `getsockname` | `listener.port` once `.ready` | `port` after start |
| Loopback only | bind `127.0.0.1` | `requiredInterfaceType = .loopback` or a local endpoint on 127.0.0.1 | `bindToLocalhost` option |
| Background | socket is reclaimed, fix by hand | `stateUpdateHandler` reports `.failed` / `.cancelled`: make a new listener | `automaticallySuspendInBackground` |
| Threading | your threads | a `DispatchQueue` you give it | its own |
| HTTP parsing, Range, MIME | yours | yours | built in |

**[EN]** Sketch of the shape (reasoned sketch; the real code is in "iOS implementation" below):
**[CN]** 形态示意（推断的示意；真正的代码见下面的“iOS 实现”）：

```swift
final class CYLLocalServer {
    private var listener: NWListener?
    var routes: [String: (CYLRequest) -> CYLResponse] = [:]
    func start(token: String? = nil, ready: @escaping (UInt16) -> Void) throws {
        let parameters = NWParameters.tcp
        parameters.requiredInterfaceType = .loopback          // 127.0.0.1 only
        let l = try NWListener(using: parameters, on: .any)   // port 0: the system picks
        l.newConnectionHandler = { [weak self] c in self?.serve(c) }
        l.stateUpdateHandler = { state in if case .ready = state, let p = l.port?.rawValue { ready(p) } }
        l.start(queue: .global())
        listener = l
    }
    func stop() { listener?.cancel(); listener = nil }
    // serve(_:): read until "\r\n\r\n", parse request line + headers + Content-Length body,
    // route by longest path prefix, write "HTTP/1.1 ...\r\nConnection: close\r\n\r\n" + body, then cancel.
}
```

**[EN]** Rules for the iOS version, so the shared scenarios (`localServerScenarios` in `cyl_webview_scenarios.json`) run unchanged on iOS:
1. Same route names and answers as the Android example: `/web/` (files of `Example-Shared/web`), `/echo`, `/sso/start` to `/sso/hop` to `/sso/final`, `/status/<n>`, `/slow?ms=`, `/cookie`, `/dns`. Start from the routes of `CYLLocalHTTPServer`, which already has most.
2. Loopback only, port 0, optional token; both `127.0.0.1` and `localhost` reach it (the SSO chain needs two hosts of one origin).
3. Info.plist `NSAppTransportSecurity` with `NSAllowsLocalNetworking = YES` (iOS 10+, opens only local addresses). A made-up host such as `api.cyl.test` is **not** local: it needs the host mapping (CYLLocalProxy, iOS 17+) or an ATS exception for that name.
4. Loopback does not ask for the Local Network permission; binding a LAN address or using Bonjour does.
5. Backgrounding: watch `.failed` / `.cancelled` in `stateUpdateHandler` and on `willEnterForeground` make a new listener; the port may change, so pages must not hard-code it (the scenarios use `{port}`).
6. Move `CYLLocalHTTPServer` out of the test target only if the demo needs it; do not put a server into the library unless a library feature needs it (the library target stays server-free; the Android core class exists because the example and the panel need it on the phone).
**[CN]** iOS 版的规则，使共用场景（`cyl_webview_scenarios.json` 的 `localServerScenarios`）无需修改即可在 iOS 上运行：
1. 路由名称与响应与 Android 示例一致：`/web/`（`Example-Shared/web` 的文件）、`/echo`、`/sso/start` → `/sso/hop` → `/sso/final`、`/status/<n>`、`/slow?ms=`、`/cookie`、`/dns`。以 `CYLLocalHTTPServer` 的路由为起点，它已有其中大部分。
2. 仅回环、端口 0、可选 token；`127.0.0.1` 与 `localhost` 都能访问（单点登录链需要同一服务的两个主机）。
3. Info.plist 的 `NSAppTransportSecurity` 设 `NSAllowsLocalNetworking = YES`（iOS 10+，只放开本地地址）。`api.cyl.test` 这类虚构域名**不是**本地地址：需要主机映射（CYLLocalProxy，iOS 17+）或为该域名添加 ATS 例外。
4. 回环地址不会弹“本地网络”权限；绑定局域网地址或使用 Bonjour 才会。
5. 后台：在 `stateUpdateHandler` 中监听 `.failed` / `.cancelled`，并在 `willEnterForeground` 时新建 listener；端口可能变化，所以页面不能写死端口（场景使用 `{port}`）。
6. 只有演示应用需要时才把 `CYLLocalHTTPServer` 移出测试目标；除非库的功能需要，不要把服务器放进库（库目标保持无服务器；Android 核心里有该类，是因为示例与面板需要在手机上使用）。

**[EN]** Hand-off for the Mac session (copy as is): "Implement `CYLLocalServer` for the demo on `NWListener` as in docs/Local-Server.md (iOS section); same routes as `localServerScenarios`; make the demo's Test panel list the Local server group; compile and run on a simulator; record evidence in docs/Examples.md. Not GCDWebServer."
**[CN]** 给 Mac 会话的转交提示：“按 docs/Local-Server.md（iOS 一节）用 `NWListener` 为演示应用实现 `CYLLocalServer`；路由与 `localServerScenarios` 一致；演示应用的测试面板列出 Local server 分组；在模拟器上编译并运行；证据写入 docs/Examples.md。不用 GCDWebServer。”

### iOS implementation: compiled and tested on a simulator, demo run on a simulator, device NOT run (task 34) / iOS 实现：已编译并在模拟器上测试，演示应用在模拟器上运行过，真机未运行（任务 34）

**[EN]** Written on a Windows machine without a Swift toolchain. Since then CI (CI run 50181726793 (head 939d385, macos-26 runner)) has compiled it: the job "SwiftPM manifest and library build" and "Demo CYLWebViewControllerDemo" are green (the demo target compiles `CYLLocalServer.swift` and `CYLExampleLocalServer.swift` with no warning from the kit), and the job "Unit tests" ran `CYLLocalServerKitTests.CYLLocalServerTests`: **13 tests, 0 failures** on an iPhone simulator (this includes the listener bind with `requiredLocalEndpoint`, the stop test, the `127.0.0.1` / `localhost` test and the chunked-body 501). Not run at that time: the demo app, a real device, going to the background and back, the Test panel group. **Since 2026-12-23** the tests are 18 of 18 and the demo was run on a simulator (see the run of 2026-12-23 below); a real device and the Test panel group are still open.

| File | Target | What |
|:---|:---|:---|
| `Sources/CYLLocalServerKit/CYLLocalServer.swift` | new SwiftPM target and product `CYLLocalServerKit` | `CYLLocalServer`, `CYLLocalRequest`, `CYLLocalResponse`, `CYLLocalServerError` (public) |
| `Tests/CYLLocalServerKitTests/CYLLocalServerTests.swift` | new test target `CYLLocalServerKitTests` | 13 `async` XCTest cases on the real server over loopback |
| `CYLWebViewControllerDemo/CYLWebViewControllerDemo/CYLExampleLocalServer.swift` | demo app (a synchronized group: compiled without a project edit) | the demo routes of the Android example |
| `CYLWebViewControllerDemo/CYLWebViewControllerDemo/HomeViewController.swift` | demo app | two rows: "Local server: test pages", "Local server with host mapping" |
| `CYLWebViewControllerDemo/Info.plist`, `project.pbxproj` | demo app | `NSAllowsLocalNetworking` (**removed again 2026-12-23**: see ATS below); the `CYLLocalServerKit` product added to the app target (hand edit, 4 lines) |
| `Package.swift` | package | the product, the target, the test target |

*Why a separate target.* The design keeps `CYLWebViewController` server-free, but the tests live in a SwiftPM test target and the demo is an Xcode app: neither can compile a file that sits only in the other. A third target (`CYLLocalServerKit`, its own product, no dependency of the library) lets both use one file and leaves the library, its API and its binary unchanged.

*Choices.*
- **Loopback only:** `parameters.requiredLocalEndpoint = .hostPort(host: .ipv4(.loopback), port: .any)` binds the listener to 127.0.0.1 with a system port. `requiredInterfaceType = .loopback` is only a path constraint (which interface a path may use); it is not used, because a socket bound to 127.0.0.1 cannot be reached from another interface in any case. If `NWListener` refuses this endpoint on a device or simulator, the fallback is `requiredInterfaceType = .loopback` in `beginListening()` (one line); then the loopback test below tells whether it still binds 127.0.0.1.
- **`start` waits:** `start(token:timeout:) throws -> UInt16` blocks the calling thread (normally a few milliseconds, at most `timeout`, default 5 s) on a `DispatchGroup` until the listener is `.ready`, then returns `listener.port`. The state handler runs on the server's own serial queue, so waiting on the main thread cannot deadlock. A second `start` returns the same port.
- **[EN] Two loopback addresses and the token (2026-12-25):** the port is also held on `[::1]` when the system has an IPv6 loopback; when it is in use there the server takes another port (up to five tries, then `start` fails). `start(token:)` throws `CYLLocalServerError.emptyToken` for an empty token; `nil` means no token.
- **[CN] 两个回环地址与令牌（2026-12-25）：** 系统有 IPv6 回环时，同一端口在 `[::1]` 上也被占住；该处已被占用时服务换一个端口（最多五次，之后 `start` 失败）。空令牌时 `start(token:)` 抛出 `CYLLocalServerError.emptyToken`；`nil` 表示不要令牌。
- **Restart:** `UIApplication.willEnterForegroundNotification` makes a new listener if the old one is `.waiting`, `.failed` or `.cancelled`. A listener that fails in the foreground is started again, at most 5 times with a growing pause (the first 3 attempts on the same port). The port can change, so read `port` again (pages use `{port}`).
- **HTTP:** request line, headers (names lower case), `Content-Length` body up to 8 MB (413 above; chunked request bodies are a 501), headers up to 64 KB (431), one request per connection, `Connection: close`, 15 s for the client to send the whole request (the handler has no such limit), 60 s from the start of writing for the client to take the answer, the connection is cancelled after the response. Response headers are an array of pairs, so `Set-Cookie` can repeat. A handler may throw (a 500) and may block (each connection has its own queue).
- **Routes:** longest path prefix; `assetRoute(prefix, directory:)` serves a folder (MIME by extension, a `..` path component, also percent-encoded, is a 404, the resolved path must stay below the folder). The demo serves `Example-Shared/web` from the app bundle (the project already bundles `Example-Shared` as a folder reference).
- **Threading:** one serial queue guards all state, one serial queue per connection (children of a concurrent queue); handlers run on the connection queue; `[weak self]` in every stored closure; the demo routes capture the server weakly.
- **Swift mode:** the package and the demo use Swift 5 language mode, so no strict-concurrency errors; `CYLLocalServer` is `@unchecked Sendable` because every mutable property is touched on its queue only.
- **ATS:** the demo has `NSAllowsArbitraryLoads` and **must not** also have `NSAllowsLocalNetworking`: with both keys, plain http to a mapped, non-local host fails with -1022 (see the run of 2026-12-23 below). An app that keeps ATS uses `NSAllowsLocalNetworking` (it allows `127.0.0.1` and `localhost` only) and no arbitrary loads. `api.cyl.test` is not local: it needs the host mapping (`CYLWebHostMapping`, iOS 17+, what the second demo row does) or an ATS exception for that name.

**TEST RECIPE for the owner (on a Mac with Xcode). Steps 1 and 2 were already run by CI (see above); the points that need the Mac are step 3 (the demo and scenarios A to H) and a device.**

```sh
git fetch origin && git checkout feat/ios-local-server
# 1. Build the package and run only the new tests (13 cases). The destination is any iPhone simulator of the machine, e.g.:
xcodebuild test -scheme CYLWebViewController-Package -only-testing:CYLLocalServerKitTests/CYLLocalServerTests \
  -destination 'platform=iOS Simulator,name=iPhone 17' CODE_SIGNING_ALLOWED=NO
# (scripts/unit-tests.sh runs the whole scheme, including the new target; `xcrun simctl list devices available` lists the names)
# 2. Build the demo (CI does the same):
scripts/ci-build-example.sh CYLWebViewControllerDemo
# 3. Run the demo from Xcode (scheme CYLWebViewControllerDemo, an iPhone simulator), then the rows below.
```

If step 1 does not compile, the error list is the work list (see the residual risks in the pull request); if tests fail, the first suspects are the listener bind (`requiredLocalEndpoint`) and the stop test (the port is polled for 3 s).

Demo steps (home list, the two new rows; the panel group waits for the Mac-side Test panel, so the scenarios are driven from the index page, whose links are the scenarios). Expected, from the Android run:

| Scenario | How | Expected |
|:---|:---|:---|
| A. Page list | row "Local server: test pages" | the page "Local server / 本地服务" with the origin `http://127.0.0.1:<port>` and the six links |
| B. Echo | link `echo.html`, then tap the three buttons (form, fetch, XHR; the panel opens it with `?auto=1`, which presses them) | each box shows the JSON with method `POST`, the content type and the body unchanged; the Ajax hook is on in this demo screen |
| C. SSO chain | link `/sso/start` | ends on `sso.html`: the hop saw no `sid`, the final saw `sid` and no `hop`, back on 127.0.0.1 |
| D. HTTP 503 | link `/status/503` | the text "status 503" (Android reports it as a failed load; here the page just shows it) |
| E. Slow | link `/slow?ms=1500` | about 1.5 s of loading, then "slow done after 1500 ms" |
| F. Cookie | link `/cookie`, then again | first "Cookie header the server got: (none)", the second time `cylLocal=1` |
| G. HTTPDNS offline | row "Local server with host mapping", then the `api.cyl.test` link | "host api.cyl.test:<port>" |
| H. No mapping | restart the app, row "Local server: test pages", the `api.cyl.test` link | fails: host not found (`NSURLErrorCannotFindHost`, -1003) |

(The mapping stays active in the process until `stop()`, so run H first or after a restart.)

**[EN]** **Run on a simulator, 2026-12-23** (iPhone 15, iOS 17.5 runtime, the demo built from this branch, my own simulator, removed afterwards; the demo opened with `-CYLDemoOpenRow 3` / `4`, the page and links tapped with `axe`; the host reached the same loopback port with `curl`). **A** index page: 200, the six links, shown in the WebView. **B** `/echo`: JSON and form bodies come back unchanged (`curl`; the page's three buttons were not pressed). **C** `/sso/start`: ends on `sso.html` with `final=sid=chain` (`curl`, not in the WebView). **D** `/status/503` shows "status 503" in the WebView; `/status/99` and `/status/abc` answer 400. **E** `/slow?ms=1500`: 1.50 s (`curl`). **F** `/cookie`: "(none)", then `cylLocal=1` (`curl` jar). **G** with the mapping row: **did not pass on that first run, cause found and fixed 2026-12-23**: the web view's navigation failed with `NSURLErrorDomain -1022` (App Transport Security requires a secure connection) before any proxy was asked; the demo's `Info.plist` had `NSAllowsLocalNetworking` (added with the local server) next to `NSAllowsArbitraryLoads`, and with both keys ATS stops allowing plain http to hosts that are not local, so every mapped, made-up host failed (on iOS 17.5, 26.5 and 27.2 alike). The key is removed (it is not needed: `NSAllowsArbitraryLoads` already allows `127.0.0.1`). With the fix, the row "iOS 17 checks through the HTTPDNS proxy" shows **23 PASS, 0 FAIL of 23** on the iOS 26.5 and iOS 27.2 simulators; on the iOS 17.5 simulator the navigation now fails with `-1003` (host not found) although the proxy configuration was set on the default data store (`proxyConfigurations.count == 1`), and the package test `CYLWebHostMappingTests` also fails there for loads that do not use the proxy at all (an offline-package page, `localhost`), so the 17.5 simulator could not be used to judge the proxy and the result there is **not verified**. Test: `CYLDemoInfoPlistTests` (fails on the old plist, passes on the new one). **H** (no mapping): the link did not open, as expected (the error code was not read). **Other:** the listener is bound to `127.0.0.1` only (`lsof`); a header of 70 KB in one request answered **200** instead of 431 (**fixed here**: `CYLLocalServerTests.testACompleteRequestWithHeadersOverTheLimitIsAlso431`, 18 of 18 pass on the simulator); a body of 9 MB answers 413; `HEAD` has no body; `..` and `%2e%2e` are 404. Going to the background (home button) and back: the server did not answer while the app was in the background (`curl` got no answer) and answered 200 again on the same port after the foreground; a real suspension on an iPhone is not proven by this. **Also found:** on an **iOS 27.2 simulator** the demo does not start at all: `Application failed to launch: UIScene` (`_UIApplicationEvaluateRuntimeIssueForNoSceneLifecycleAdoption`): the demo had no scene lifecycle (item C13: fixed the same day with a `SceneDelegate` and a scene manifest; launched on iOS 17.5, 26.5 and 27.2 simulators).
**[CN]** **在模拟器上运行，2026-12-23**（iPhone 15，iOS 17.5 运行时，用本分支构建的演示应用，我自己的模拟器，用后删除；用 `-CYLDemoOpenRow 3` / `4` 打开，页面与链接用 `axe` 点击；主机用 `curl` 访问同一个回环端口）。**A** 首页：200，六个链接，在 WebView 中显示。**B** `/echo`：JSON 与表单请求体原样返回（`curl`；页面里的三个按钮没有点）。**C** `/sso/start`：落在 `sso.html`，`final=sid=chain`（`curl`，不在 WebView 中）。**D** `/status/503` 在 WebView 中显示“status 503”；`/status/99`、`/status/abc` 返回 400。**E** `/slow?ms=1500`：1.50 秒（`curl`）。**F** `/cookie`：先“(none)”，再 `cylLocal=1`（`curl` cookie 文件）。**G** 使用映射条目：**首次运行未通过，2026-12-23 已找到原因并修复**：WebView 的导航在询问任何代理之前就以 `NSURLErrorDomain -1022`（App Transport Security 要求安全连接）失败；演示应用的 `Info.plist` 在 `NSAllowsArbitraryLoads` 旁边多了 `NSAllowsLocalNetworking`（随本地服务加入），两个键同时存在时 ATS 不再允许对非本地主机的明文 http，因此所有映射的虚构域名都失败（iOS 17.5、26.5、27.2 都一样）。已删除该键（不需要：`NSAllowsArbitraryLoads` 已允许 `127.0.0.1`）。修复后，“iOS 17 checks through the HTTPDNS proxy”条目在 iOS 26.5 与 iOS 27.2 模拟器上显示 **23 PASS, 0 FAIL of 23**；在 iOS 17.5 模拟器上导航现在以 `-1003`（找不到主机）失败，尽管代理配置已设置到默认数据存储（`proxyConfigurations.count == 1`），而且包测试 `CYLWebHostMappingTests` 在那里连不经代理的加载（离线包页面、`localhost`）也失败，所以 17.5 模拟器无法用来判断代理，那里的结果**未验证**。测试：`CYLDemoInfoPlistTests`（旧 plist 失败，新 plist 通过）。**H**（无映射）：链接没有打开，符合预期（没有读取错误码）。**其他：**监听器只绑定 `127.0.0.1`（`lsof`）；一个请求带 70 KB 的头曾返回 **200** 而不是 431（**已在此修复**：`CYLLocalServerTests.testACompleteRequestWithHeadersOverTheLimitIsAlso431`，模拟器上 18 个测试全部通过）；9 MB 请求体返回 413；`HEAD` 没有响应体；`..` 与 `%2e%2e` 为 404。切到后台（Home 键）再回来：应用在后台时服务没有应答（`curl` 无回应），回到前台后同一端口再次返回 200；这不能证明 iPhone 上的真实挂起。**另外发现：**在 **iOS 27.2 模拟器**上演示应用根本无法启动：`Application failed to launch: UIScene`（`_UIApplicationEvaluateRuntimeIssueForNoSceneLifecycleAdoption`）：演示应用当时没有 Scene 生命周期（C13 项：同日用 `SceneDelegate` 与 scene manifest 修复；已在 iOS 17.5、26.5、27.2 模拟器上启动）。

**[EN]** **Cause on iOS 17.5, measured 2026-12-25** (iPhone 15 simulators made for this test, a small probe app, load average 500 to 1000). On 17.5 a plain WKWebView and URLSession load `https://example.com`, and Safari shows it, so the simulator's network works. With a `proxyConfigurations` CONNECT proxy, WebKit on 17.5 uses it for `https://` only: a plain `http://` request never reaches the proxy, with our `CYLLocalProxy` and with a small proxy written for the probe. A made-up mapped host therefore fails with -1003, and a real host loads through the system DNS, without the mapping. `https://api.cyl.test` does reach `CYLLocalProxy` and is connected to the mapped `127.0.0.1` (the TLS load then failed because the server is plain http). `http://localhost` loads without the proxy being asked. On iOS 26.5 the same probe sends `CONNECT` for plain http (`:80` and the mapped port) and the page loads. So this is the system on 17.5, not the library: there the mapping works for `https://` and not for plain `http://` in WebKit, and not for plain `http://` with the library's own `URLSession` either (its `https://` was not measured; hooked requests to a mapped `http://` host end with -1003; use the libcurl or Cronet engine there); `wss://` was not measured. Other 17.x and 18.x releases were not measured. `CYLWebHostMappingTests` on 17.5: 3 failed assertions, all of them plain-http mapped hosts (-1003); the unmapped `localhost`, offline package and after-`stop()` loads passed.
**[CN]** **iOS 17.5 上的原因，2026-12-25 实测**（为本次测试创建的 iPhone 15 模拟器、一个小型探测应用，系统负载 500 到 1000）。17.5 上纯 WKWebView 与 URLSession 能加载 `https://example.com`，Safari 也能显示，因此模拟器网络正常。设置 `proxyConfigurations` 的 CONNECT 代理后，17.5 的 WebKit 只让 `https://` 走代理：明文 `http://` 请求根本不到代理，我们的 `CYLLocalProxy` 与为探测写的小代理都一样。因此虚构的映射域名以 -1003 失败，真实域名则经系统 DNS 加载、映射不起作用。`https://api.cyl.test` 会到达 `CYLLocalProxy` 并连到映射的 `127.0.0.1`（随后 TLS 加载失败，因为服务是明文 http）。`http://localhost` 加载时不询问代理。iOS 26.5 上同一探测对明文 http 发出 `CONNECT`（`:80` 与映射端口），页面加载成功。所以这是 17.5 系统的行为，不是库的问题：该系统上 WebKit 的映射对 `https://` 生效、对明文 `http://` 不生效；本库自己的 `URLSession` 对明文 `http://` 同样不生效（它的 `https://` 未测；被 hook 的请求发往映射的 `http://` 域名以 -1003 结束；该系统上改用 libcurl 或 Cronet 引擎）；`wss://` 未测。其他 17.x 与 18.x 版本未测。17.5 上的 `CYLWebHostMappingTests`：3 条断言失败，全部是明文 http 的映射域名（-1003）；未映射的 `localhost`、离线包与 `stop()` 之后的加载通过。

**[CN]** 在没有 Swift 工具链的 Windows 机器上编写；之后 CI（CI run 50181726793 (head 939d385, macos-26 runner)）已编译：“SwiftPM manifest and library build”与“Demo CYLWebViewControllerDemo”任务通过，“Unit tests”任务在 iPhone 模拟器上运行了 `CYLLocalServerKitTests.CYLLocalServerTests`：**13 个测试，0 失败**（含监听器绑定、stop、`127.0.0.1` 与 `localhost`、chunked 请求体 501）。**未运行：**演示应用（条目、页面、下面的场景 A 到 H）、真机、切到后台再回来、测试面板组（此基线没有 iOS 面板）。文件见上表。

*为什么是独立 target。* 设计要求 `CYLWebViewController` 不含服务器，但测试在 SwiftPM 测试 target，演示应用是 Xcode 应用：双方都无法编译只放在对方里的文件。第三个 target（`CYLLocalServerKit`，独立 product，库不依赖它）让两边共用一个文件，库、其 API 与二进制不变。

*选择。* **仅回环：** `requiredLocalEndpoint = .hostPort(host: .ipv4(.loopback), port: .any)` 把监听器绑定到 127.0.0.1 与系统端口；`requiredInterfaceType = .loopback` 只是路径约束，不使用（绑定到 127.0.0.1 的 socket 本来就无法从其他接口访问）。若 `NWListener` 拒绝该端点，后备方案是在 `beginListening()` 中改用 `requiredInterfaceType = .loopback`（一行）。**`start` 会等待：** `start(token:timeout:)` 在 `DispatchGroup` 上阻塞调用线程（通常几毫秒，最多 `timeout`，默认 5 秒），直到监听器 `.ready`，返回 `listener.port`；状态回调在服务自己的串行队列上，主线程等待不会死锁；再次 `start` 返回同一端口。**重启：** `willEnterForegroundNotification` 时若旧监听器 `.waiting`、`.failed` 或 `.cancelled` 则新建；前台失败的监听器会重新启动，最多 5 次、停顿逐次加长（前 3 次沿用原端口）。端口可能变化。**HTTP：** 请求行、头、`Content-Length` 请求体（最大 8 MB，超出 413；chunked 为 501），头最大 64 KB（431），每连接一个请求，`Connection: close`，客户端发完整个请求限 15 秒（处理器不受此限），应答自开始写出起限 60 秒被收下，应答后取消连接；响应头是键值对数组，`Set-Cookie` 可重复；处理器可抛错（500）也可阻塞。**路由：** 最长前缀；`assetRoute` 提供文件夹（按扩展名 MIME，含百分号编码的 `..` 返回 404）。**线程：** 一个串行队列保护全部状态，每个连接一个串行队列；存储的闭包都用 `[weak self]`。**ATS：** 演示应用有 `NSAllowsArbitraryLoads`，**不能**再加 `NSAllowsLocalNetworking`（两个键同时存在时，对映射的非本地主机的明文 http 以 -1022 失败；保留 ATS 的 App 才用 `NSAllowsLocalNetworking`，且不设任意加载）；`api.cyl.test` 不是本地地址，需要主机映射（`CYLWebHostMapping`，iOS 17+，第二个演示条目就是这样做的）或 ATS 例外。

**负责人测试步骤（在装有 Xcode 的 Mac 上）：** 命令见上方代码块；第 1、2 步 CI 已运行（见上），需要 Mac 的是第 3 步：在模拟器里依次点两个新条目并按上表核对 A–H，以及真机（期望来自 Android 的运行）。测试面板的“Local server”组等待 Mac 端的测试面板，因此场景通过首页的链接驱动。编译失败时，错误列表就是工作清单；测试失败时首先怀疑监听器绑定与停止测试。

## Android: is there an official counterpart? / Android 有官方对应物吗？

**[EN]** **No official HTTP server.** Android's SDK has the socket layer (the counterpart of `NWListener`), but no HTTP server on top of it, and `com.sun.net.httpserver` of the JDK is not part of Android. What the platform does give you:

| Need | Official piece | Use here |
|:---|:---|:---|
| Accept TCP connections | `java.net.ServerSocket`, `java.nio.channels.ServerSocketChannel` (the closest thing to `NWListener`) | what `CYLLocalServer` uses |
| Unix domain socket, same device only | `android.net.LocalServerSocket` | not for a WebView: it cannot open a URL to such a socket |
| Announce the server on the LAN (like Bonjour) | `android.net.nsd.NsdManager` | not needed for loopback |
| Serve app files to a WebView without a port | `androidx.webkit.WebViewAssetLoader` (`https://appassets.androidplatform.net/...`) | the first choice for offline pages; the server is only for what needs a real port, a second host name or redirects |
| Send a WebView through a proxy | `androidx.webkit.ProxyController` | what `CYLLocalProxy` uses for HTTPDNS |
| Plain http to 127.0.0.1 | Network Security Config (`cleartextTrafficPermitted`, since API 28 cleartext is off by default) | the example's `network_security_config.xml`, debug builds only (`src/debug`) |
| Serve while the app is in the background | a foreground service (background execution limits since Android 8) | not done: the example serves only while it is on screen |

On iOS an HTTP parser is your code (Network.framework has no HTTP server). On Android it is too in `CYLLocalServer`, but the owner decided on a library there: the Ktor server (CIO engine) in PR #60 (`CYLLocalServer on Ktor server`). Libraries exist (NanoHTTPD, AndroidAsync, Ktor server) but they are third party and the first two are stale; see the table above. Not verified here: a foreground-service run, a real phone, Doze.
**[CN]** **没有官方的 HTTP 服务端。** Android SDK 有 socket 层（对应 `NWListener`），但没有建立在其上的 HTTP 服务，JDK 的 `com.sun.net.httpserver` 也不在 Android 里。平台提供的相关部件见上表：`ServerSocket` / `ServerSocketChannel`（最接近 `NWListener`，`CYLLocalServer` 用的就是它）、`LocalServerSocket`（Unix 域套接字，WebView 无法用 URL 访问）、`NsdManager`（局域网发现，类似 Bonjour，回环用不到）、`WebViewAssetLoader`（不占端口地提供应用文件，离线页面首选）、`ProxyController`（HTTPDNS 用）、Network Security Config（API 28 起默认禁止明文）、前台服务（后台运行限制，示例只在前台提供服务，未做）。
iOS 上 HTTP 解析要自己写（Network.framework 没有 HTTP 服务端）。Android 的 `CYLLocalServer` 原本也自写，但负责人已决定改用库：PR #60 的 Ktor server（CIO 引擎）。第三方库（NanoHTTPD、AndroidAsync、Ktor server）可用，但前两个已停更。未验证：前台服务运行、真机、Doze。

## HarmonyOS: `TCPSocketServer` / 鸿蒙：`TCPSocketServer`

**[EN]** Done (task 36, 2026-12-18), in the example (`CrossPlatform/harmonyos-cylwebview/entry/src/main/ets/example/`), as the owner's brief asked; the Android server is in the library core, so moving this one into the `cylwebview` module is an open question (rule 6 of [instructions/examples.md](instructions/examples.md)). Two layers:
- `CYLLocalHttp.ts` and `CYLExampleLocalRoutes.ts`: **pure TypeScript, no ArkTS import** (node tests: `node --test --experimental-strip-types entry/test/CYLLocalHttp.test.mjs`, 15 tests). Incremental parser (request line, headers, `Content-Length` body, any chunking), longest-prefix router on whole path parts, token, `..` refused plain and percent-encoded (400), limits (head 16 KiB: 431; body 1 MiB: 413; `Transfer-Encoding` other than `identity`: 501; malformed: 400), HEAD without a body, repeated `Set-Cookie`, `Content-Length` in bytes. The example routes give the same answers as Android (`/echo`, `/sso/start` -> `/sso/hop` -> `/sso/final`, `/status/<n>`, `/slow?ms=` as a `delayMs` the socket server honours, `/cookie`, `/dns`). Differences from Android: oversize input gets 431, 413 or 501 (Android answers 413 for a body over 8 MiB); a path with `..` is refused for every route, also percent-encoded; `/status/<n>` outside 100 to 599 answers 400.
- `CYLLocalServer.ets` (NetworkKit `TCPSocketServer`, loopback only, port 0 and the real port from `getLocalAddress()` with random-port retries if the system gives none, `start` / `stop` / `port` / `origin`, a new `TCPSocketServer` and `connect` subscribed after `listen` succeeded for a re-listen, one request per connection, at most 16 open connections (the next gets 503), 15 s idle close, handlers run one after another on the UI thread) and `CYLExampleLocalServer.ets` (the example routes plus `/web/` over the app's rawfile: `entry/hvigorfile.ts` copies `Example-Shared/web/local/*.html` there at build time, git-ignored, as it does for the catalog).
The Test panel lists the group **Local server** (cards A to H) from `localServerScenarios`; cards that need the `hostMapping` switch ON (G) read "Not available here" with the switch's reason; D and H pass by a failed load (`expectLoadFail`, from `onPageLoadFailed`); Compare ON vs OFF stays disabled ("this platform cannot flip this switch": no switch is live).
**[CN]** 已完成（任务 36，2026-12-18），位于示例（`CrossPlatform/harmonyos-cylwebview/entry/src/main/ets/example/`），按负责人要求；Android 的服务在库核心里，因此是否把鸿蒙这份移入 `cylwebview` 模块是未决问题（[instructions/examples.md](instructions/examples.md) 规则 6）。两层：
- `CYLLocalHttp.ts` 与 `CYLExampleLocalRoutes.ts`：**纯 TypeScript，不含 ArkTS 导入**（node 测试 15 项）。增量解析器（请求行、请求头、`Content-Length` 请求体、任意分块）、按完整路径段的最长前缀路由、令牌、`..`（明文或百分号编码）被拒绝（400）、限制（请求头 16 KiB：431；请求体 1 MiB：413；`Transfer-Encoding` 非 `identity`：501；格式错误：400）、HEAD 无正文、`Set-Cookie` 可重复、`Content-Length` 按字节。示例路由与 Android 应答相同。与 Android 的差异：超限时回应 431、413、501（Android 对超过 8 MiB 的请求体回应 413）；含 `..` 的路径对所有路由都被拒绝；`/status/<n>` 数字不在 100 到 599 时返回 400。
- `CYLLocalServer.ets`（NetworkKit `TCPSocketServer`，仅回环，端口 0，用 `getLocalAddress()` 读取真实端口，系统没给端口时随机端口重试；`start` / `stop` / `port` / `origin`；重新监听时新建 `TCPSocketServer` 并在 `listen` 成功后才订阅 `connect`；每连接一个请求；最多 16 个连接（再来的得到 503）；空闲 15 秒关闭；处理器在 UI 线程上依次执行）与 `CYLExampleLocalServer.ets`（示例路由加上经应用 rawfile 提供的 `/web/`：`entry/hvigorfile.ts` 在构建时把 `Example-Shared/web/local/*.html` 拷贝过去，已被 git 忽略，与目录文件相同）。
测试面板列出“Local server”组（卡片 A 到 H），数据来自 `localServerScenarios`；需要 `hostMapping` 开启的卡片（G）显示“Not available here”及该开关的原因；D 与 H 以加载失败为通过（`expectLoadFail`，来自 `onPageLoadFailed`）；Compare ON vs OFF 仍禁用（没有可用开关）。

**[EN]** Update 2026-12-25: the HarmonyOS proxy now forwards plain http, so this no longer holds for card G (read in the code, not run).
**[CN]** 2026-12-25 更新：鸿蒙代理现在也转发明文 http，卡片 G 的上述限制不再成立（依据代码，未运行）。

### Spike H0 on the emulator (2026-12-18) / 模拟器探针 H0

Mate 70 Pro emulator, HarmonyOS 6.0.1, `const.ohos.apiversion` 21, unsigned HAP of target `emulator`.

| Check | Result | Evidence |
|:---|:---|:---|
| (a) `TCPSocketServer.listen` on 127.0.0.1 port 0 and read the real port | **works** | the example's first run listened on port 43575 (read with `getLocalAddress()`, API 12); `getState` not used |
| (b) a `Web` component loads `http://127.0.0.1:<port>/...` | **works, no cleartext setting needed** | page list A 3/3 checks; no network configuration, no `onInterceptRequest`, no `WebSchemeHandler`; `localhost` also reaches the server (the SSO chain C 4/4 goes 127.0.0.1 -> localhost -> 127.0.0.1) |
| (c) `ProxyController.applyProxyOverride` to a local CONNECT proxy | **not tried** | no proxy was written; H3 (CONNECT proxy and HTTPDNS) is **not built**, `hostMapping` stays "not ported" |
| (d) API levels (SDK `d.ts`, DevEco 6.0) | see below | |

| API | `@since` |
|:---|:---|
| `constructTCPSocketServerInstance`, `TCPSocketServer.listen`, `getState`, `on('connect')`, `TCPSocketConnection.send` / `close` / `on('message')` | 10 |
| `TCPSocketServer.getLocalAddress()` | 12 |
| `TCPSocketServer.close()` (the only way to free the port) | **20** |
| `WebSchemeHandler`, `WebviewController.setWebSchemeHandler` | 12 |
| `ProxyController.applyProxyOverride`, `insertBypassRule` | 15 |

**[EN]** The project's `compatibleSdkVersion` is 12, so on API 12 to 19 `stop()` cannot close the listener (the call fails, is logged, and the port stays until the process ends); the code compiles against API 21. **[CN]** 项目的 `compatibleSdkVersion` 为 12，因此在 API 12 到 19 上 `stop()` 无法关闭监听（调用失败、写日志，端口保留到进程结束）；代码按 API 21 编译。

## Per platform / 各平台状态

| Platform | State |
|:---|:---|
| Android | **done**: core class on the **Ktor server (CIO)** by owner decision (task 35; the own-socket version of task 33 is replaced), 16 JVM tests on real loopback sockets, example server, pages, Test panel group, Network Security Config; run on the emulator: A to H, also in a minified build (see [Examples.md](Examples.md)) |
| iOS | **compiled, 18 XCTest cases pass on a simulator, demo run on a simulator (2026-12-23); device NOT run, owner test pending** (task 34): `CYLLocalServer` on `NWListener` in the SwiftPM target `CYLLocalServerKit`, demo routes, 18 XCTest cases, Info.plist; the iOS Test panel lists the Local server group. See "iOS implementation" above and its test recipe. Update 2026-12-24: merged (PR #57). |
| Flutter, React Native | the Android core (with Ktor inside) is reused through `CYLLocalServer` of each package (`start`, `stop`, `origin`, `isRunning`); Android only; see the package READMEs |
| HarmonyOS | **done** (task 36): pure parser, router and routes with 15 node tests; `CYLLocalServer` on `TCPSocketServer`; Test panel group; run on the Mate 70 Pro emulator (API 21): A, B, C, E, F pass, D and H pass by a failed load, G was "Not available here" while the platform had no host mapping; since the merge of `feat/panel-v2-harmony` (2026-12-19) `hostMapping` is a live switch (compiled; host mapping was run on the emulator on 2026-12-19, [HarmonyOS-Pool-HostMapping.md](HarmonyOS-Pool-HostMapping.md)), but it proxies only https and card G loads an http address, so card G cannot pass on HarmonyOS (read from the code, not run; since 2026-12-25 the proxy forwards plain http too, and card G was not run again). The CONNECT proxy of step H3 is `CYLWebHostMapping`. See the HarmonyOS section above |
| Mini Program | impossible: a Mini Program cannot open a listening socket |

**[EN]** HarmonyOS, 2026-12-23 (commit `1e0265e`, Windows session): the example local server now checks a random token on every request and a Host allow-list and has one deadline per connection, and its card URLs keep `token={token}`; the HAP builds (`hvigorw assembleHap`), node tests 125 of 125; **not run on a device or emulator** in this pass (see docs/HarmonyOS-Pool-HostMapping.md).
**[CN]** 鸿蒙，2026-12-23（提交 `1e0265e`，Windows 会话）：示例本地服务现在对每个请求校验随机令牌与 Host 白名单，每个连接有一个期限，卡片 URL 保留 `token={token}`；HAP 可构建（`hvigorw assembleHap`），node 测试 125 项全部通过；本轮**没有在设备或模拟器上运行**（见 docs/HarmonyOS-Pool-HostMapping.md）。


### Android and iOS side by side (2026-12-22) / Android 与 iOS 对照

[EN] Read from the code and the tests of both. "Differs" rows are real differences, not yet unified.
[CN] 依据两边的代码与测试整理。“不同”的行是尚未统一的真实差异。

| Rule | Android (`CYLLocalServer.kt`, Ktor CIO) | iOS (`CYLLocalServer.swift`, `NWListener`) |
|:---|:---|:---|
| Bind | 127.0.0.1, port from the system | same |
| Token | `token` query or `x-cyl-token` header, else 403; checked before the body is read | same token and 403, checked before the body is read |
| Route match | longest prefix on whole path parts (`/echo` does not answer `/echoes`) | same |
| Request body | up to 8 MiB, 413 above; a chunked body is counted while read **differs** | up to 8 MiB, 413 above; a chunked body is 501 |
| Header size | Ktor's own limit (no 431 of our own) **differs** | 64 KiB, 431 above |
| Repeated header lines | joined `, `; `Cookie` joined `; ` (since 2026-12-22) | same (since 2026-12-22) |
| Repeated `Set-Cookie` | kept as separate lines | same |
| `HEAD` | no body | no body |
| `stop()` | frees the port; Ktor `stop(0, 1000)` blocks until the engine is down (at most 1 s) | frees the port; returns when the socket is closed (at most 1 s) |
| App to background | not applicable | the listener is made again when the app returns |
| Assets route | `assetRoute(prefix, assets)` from the APK assets; the path is percent-decoded once; a `..` part, a backslash, a NUL or a wrong encoding is a 404; `a..b.txt` is served | `assetRoute(prefix, directory:)` from a folder; the same 404 rules, and `a..b.txt` is served |


## Evidence / 证据

**[EN]** Ran: `:cylwebview:testDebugUnitTest --tests '*LocalServer*'` (8 tests: GET/POST echo, two hosts on one port, longest prefix / 404 / 500, token, repeated `Set-Cookie` and redirect, asset route MIME and `..`,
stop frees the port, loopback only), `:app:testDebugUnitTest`, `node --test scripts/shared-scenarios.test.js` (8), `:app:assembleDebug`; the eight scenarios on emulator-5558 (results in [Examples.md](Examples.md)). Not run:
on a real phone, other platforms, Range, many parallel connections.
**[CN]** 已运行：上述 JVM 测试、`:app:testDebugUnitTest`、`node --test scripts/shared-scenarios.test.js`（8 项）、`:app:assembleDebug`，以及 emulator-5558 上的八个场景（结果见 [Examples.md](Examples.md)）。未运行：真机、其他平台、Range、大量并发连接。

**[EN]** HarmonyOS evidence (task 36): ran `node --test --experimental-strip-types entry/test/CYLLocalHttp.test.mjs` (15) and `entry/test/CYLExampleScenarioLogic.test.mjs` (16), `node --test scripts/shared-scenarios.test.js` (9), `hvigorw assembleHap` (entry default and emulator: CompileArkTS and PackageHap, no ArkTS warning in the new files), and the Local server cards on the Mate 70 Pro emulator: A 3/3, B 6/6, C 4/4, E 1/1, F 1/1 probes pass, D (HTTP 503) and H (`ERR_NAME_NOT_RESOLVED`) pass by a failed load; the panel strip reads Passed 7, Failed 0. Two defects found by the run and fixed: `runJavaScript` returns a string result JSON-encoded (the `fetchBody` check failed until it was decoded), and the checks ran before fetch and XHR had answered (they now wait 1 s, as Android does). Screenshot (not committed): `C:/w/hm-local.png`. Then a **Restart server** button (detail view of a local card: `stop()` then `start()`) on the emulator: the port changed 37457 -> 34541 and card A passed 3/3 again, so the re-listen works on API 21. Not run: a real phone, the connection limit, 10 s `/slow`, the background, API below 20, the Ajax hook comparison, G (needs H3).
**[CN]** 鸿蒙证据（任务 36）：运行了 `CYLLocalHttp.test.mjs`（15 项）、`CYLExampleScenarioLogic.test.mjs`（16 项）、`scripts/shared-scenarios.test.js`（9 项）、`hvigorw assembleHap`（entry 的 default 与 emulator：CompileArkTS 与 PackageHap，新文件无 ArkTS 警告），以及 Mate 70 Pro 模拟器上的 Local server 卡片：A 3/3、B 6/6、C 4/4、E 1/1、F 1/1 探针通过，D（HTTP 503）与 H（`ERR_NAME_NOT_RESOLVED`）以加载失败通过；面板汇总为 Passed 7、Failed 0。运行中发现并修复两个缺陷：`runJavaScript` 以 JSON 编码返回字符串结果（解码前 `fetchBody` 检查失败）；检查在 fetch 与 XHR 返回之前执行（现与 Android 一样等待 1 秒）。截图（未提交）：`C:/w/hm-local.png`。随后在模拟器上用 **Restart server** 按钮（本地卡片详情页：先 `stop()` 再 `start()`）验证：端口由 37457 变为 34541，卡片 A 再次 3/3 通过，因此重新监听在 API 21 上可用。未运行：真机、连接数上限、10 秒 `/slow`、后台、API 20 以下、Ajax 钩子对照、G（需要 H3）。

**[EN]** After merging `feat/panel-v2-harmony` (head `9245539`, 2026-12-19): ran `node --test --experimental-strip-types entry/test/*.mjs cylwebview/test/*.test.mjs` 111 tests, 111 pass (the 7 dispatcher tests that were skipped without `vendor/` run here), `scripts/shared-scenarios.test.js` and `shared-checks.test.js` pass, and `hvigorw assembleHap` (entry default and emulator, JDK 17): BUILD SUCCESSFUL. Three tests of the local server cards assumed that `ajaxHook` and `hostMapping` cannot be switched; they now say what the panel does (switch served: card runs and Compare is enabled) and keep the blocking rule with an explicit map. Run again on the emulator after the merge (Mate 70 Pro, API 21, 2026-12-19, HAP of head `16d8331`): the Test panel opens, the Local server group is listed, and Run all automated ran 14 scenarios: Passed 12, Failed 2, Not run 4; the two failures were not looked at (so the per-card result of A to H on this build is not confirmed), and the disabled switches, `eventLog` included, list their reasons.
**[CN]** 合并 `feat/panel-v2-harmony`（头提交 `9245539`，2026-12-19）之后：运行了 `node --test --experimental-strip-types entry/test/*.mjs cylwebview/test/*.test.mjs` 共 111 项，全部通过（没有 `vendor/` 时被跳过的 7 项分发器测试在此运行），`scripts/shared-scenarios.test.js` 与 `shared-checks.test.js` 通过，`hvigorw assembleHap`（entry 的 default 与 emulator，JDK 17）：BUILD SUCCESSFUL。本地服务卡片的三个测试原先假设 `ajaxHook` 与 `hostMapping` 无法切换，现已改为面板的真实行为（开关可用：卡片可运行，Compare 可用），并用显式映射继续检查阻止规则。合并后已再次在模拟器上运行（Mate 70 Pro，API 21，2026-12-19，头提交 `16d8331` 的 HAP）：测试面板可打开，Local server 组已列出，Run all automated 运行 14 个场景：Passed 12、Failed 2、Not run 4；未查看这两个失败（因此该构建上 A 到 H 各卡片的结果未确认），被禁用的开关（含 `eventLog`）列出了原因。

## Evidence of task 35 (Ktor) / 任务 35（Ktor）的证据

**[EN]** Ran (2026-12-18): `:cylwebview:testDebugUnitTest --tests '*LocalServer*'` (16 tests, 0 failures: the 8 old ones unchanged, 8 new: concurrency bound, HEAD, chunked body over 8 MiB = 413 and under = whole, declared length 9000000 = 413, malformed request line = 400, `Content-Type` override, request log of 200, `startAsync`; the review items of PR #60 were run on the JVM only, not again on the emulator), `:app:testDebugUnitTest` (4 tests, 0 failures), `:app:assembleDebug`, `:app:assembleRelease`, and a minified release (scratch build type from an init script, not committed). On the emulator, scenarios A to H in the Test panel, with the debug build (emulator-5558 and a second emulator-5560, because another session was driving the first at the same time) and with the minified build (emulator-5560): A 3/3, B 6/6, C 4/4, D pass (the 503 is a failed load), E 1/1, F 1/1, G 1/1, H pass (`net::ERR_NAME_NOT_RESOLVED`): **the same as the own-socket version**, no difference. Screenshot (not committed): `C:/w/ktor-android.png` (the Test panel after scenario B). Not run: a real phone, a foreground service, many parallel connections beyond the 6-request test, Range, the old implementation again under the same conditions for the start time (its start was never timed), `shrinkResources` on, iOS.
**[CN]** 已运行（2026-12-18）：`:cylwebview:testDebugUnitTest --tests '*LocalServer*'`（16 项，0 失败：原来的 8 项不改，新增 8 项：并发上限、HEAD、超过 8 MiB 的分块请求体 = 413 与未超限 = 完整到达、声明长度 9000000 = 413、格式错误请求行 = 400、`Content-Type` 覆盖、200 条请求记录、`startAsync`；PR #60 评审的各项只在 JVM 上运行，未在模拟器上重跑）、`:app:testDebugUnitTest`（4 项，0 失败）、`:app:assembleDebug`、`:app:assembleRelease`，以及压缩的 release（由 init 脚本得到的临时构建类型，未提交）。在模拟器上于测试面板运行场景 A 至 H：调试版（emulator-5558 与第二个模拟器 emulator-5560，因为另一个会话同时在操作第一个）与压缩版（emulator-5560）：A 3/3、B 6/6、C 4/4、D 通过（503 即加载失败）、E 1/1、F 1/1、G 1/1、H 通过（`net::ERR_NAME_NOT_RESOLVED`）：**与自写 socket 版本相同**，没有差异。截图（未提交）：`C:/w/ktor-android.png`（场景 B 之后的测试面板）。未运行：真机、前台服务、除 6 个并发请求测试之外的大量并发连接、Range、在同样条件下再次运行旧实现以比较启动时间（旧实现的启动从未计时）、开启 `shrinkResources`、iOS。
**[EN]** Independent review, 2026-12-19 (83/100), fixed in the code: `HEAD` sent the body (Ktor has no automatic HEAD handling and `AutoHeadResponse` is not installed; the old `HttpURLConnection` test could not see it): now the headers and the length only, tested on a raw socket (`headHasNoBody`). The token was checked after the body was read, so a caller without it could make the server buffer up to 8 MiB per connection: it is now checked first (`tokenIsCheckedBeforeTheBodyIsRead`: 1 MB announced, 3 bytes sent, 403 at once). 403 and 413 now carry `Connection: close` and `Cache-Control: no-store` like every other answer, and 413 has its reason phrase. The concurrency test checks its results on the test thread. **Run only by CI** (job "Android unit tests"); the emulator scenarios A to H were not run again.
**[CN]** 独立评审（2026-12-19，83/100）后在代码中修复：`HEAD` 会发送响应体（Ktor 没有自动处理 HEAD，未安装 `AutoHeadResponse`；原来的 `HttpURLConnection` 测试看不到）：现在只发送头与长度，用原始套接字测试（`headHasNoBody`）。令牌在读完请求体之后才检查，没有令牌的调用方每个连接可让服务缓存最多 8 MiB：现在先检查令牌（`tokenIsCheckedBeforeTheBodyIsRead`：声明 1 MB、只发 3 字节，立即 403）。403 与 413 现在与其他应答一样带 `Connection: close` 与 `Cache-Control: no-store`，413 有原因短语。并发测试在测试线程中检查结果。**仅由 CI 运行**（“Android unit tests” 任务）；模拟器场景 A 到 H 未重跑。

## Hand-off for the Mac session (iOS) / 给 Mac 会话的转交（iOS）

**[EN]** Implement `CYLLocalServer` on `NWListener` with the same public shape as the Android one: `start()` returns the port, `stop()`, `port`, `origin(host)` for `127.0.0.1` and `localhost`, `route(prefix, handler)` with the longest prefix winning, an optional `token` (query `token` or header `x-cyl-token`, else 403), `assetRoute(prefix, assets, root)`, `requests` (a log of the requests), `CYLLocalRequest` / `CYLLocalResponse` (including `redirect` and a repeatable `Set-Cookie`), loopback only, port 0, one request per connection (`Connection: close`), at most 16 concurrent handlers, 404 / 403 / 500 as above. Serve the same routes as the Android example, which `localServerScenarios` of `Example-Shared/catalog/cyl_webview_scenarios.json` needs (`/web/` from `Example-Shared/web`, `/echo`, `/sso/start` to `/sso/hop` to `/sso/final`, `/status/<n>`, `/slow?ms=`, `/cookie`, `/dns`), then list the **Local server** group in the iOS Test panel, compile and run on a simulator, and record the evidence in [Examples.md](Examples.md). Do not copy the Ktor details (coroutines, slf4j, R8 rules): they are Android's and stay inside the Android core; iOS adds no dependency. The iOS section of [PR #52](https://github.com/ChenYilong/CYLWebViewController/pull/52) (branch `docs/local-server-ios`) has the `NWListener` notes (ATS `NSAllowsLocalNetworking`, background suspension, loopback needs no Local Network permission); when that branch is merged, its sentence "An HTTP parser is therefore your code on both platforms" no longer holds for Android: Android lets Ktor parse. Not done: any Swift.
**[CN]** 用 `NWListener` 实现 `CYLLocalServer`，公开形态与 Android 一致：`start()` 返回端口、`stop()`、`port`、`origin(host)`（`127.0.0.1` 与 `localhost`）、`route(prefix, handler)`（最长前缀优先）、可选 `token`（查询参数 `token` 或请求头 `x-cyl-token`，否则 403）、`assetRoute(prefix, assets, root)`、`requests`（请求记录）、`CYLLocalRequest` / `CYLLocalResponse`（含 `redirect` 与可重复的 `Set-Cookie`），仅回环、端口 0、每连接一个请求（`Connection: close`）、最多 16 个并发处理器、404 / 403 / 500 同上。提供与 Android 示例相同的路由（`Example-Shared/catalog/cyl_webview_scenarios.json` 的 `localServerScenarios` 需要：来自 `Example-Shared/web` 的 `/web/`、`/echo`、`/sso/start` → `/sso/hop` → `/sso/final`、`/status/<n>`、`/slow?ms=`、`/cookie`、`/dns`），然后在 iOS 测试面板列出 **Local server** 分组，在模拟器上编译并运行，把证据写入 [Examples.md](Examples.md)。不要照搬 Ktor 的细节（协程、slf4j、R8 规则）：它们属于 Android，留在 Android 核心内；iOS 不增加任何依赖。[PR #52](https://github.com/ChenYilong/CYLWebViewController/pull/52)（分支 `docs/local-server-ios`）的 iOS 一节有 `NWListener` 的要点（ATS `NSAllowsLocalNetworking`、后台挂起、回环无需“本地网络”权限）；该分支合并后，其中“因此两个平台上的 HTTP 解析都要自己写”一句对 Android 不再成立：Android 由 Ktor 解析。未做：任何 Swift 代码。
