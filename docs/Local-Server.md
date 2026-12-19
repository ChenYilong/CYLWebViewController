# Local server: a small web server on the phone / 手机端本地服务

Task 33, 2026-12-18. Research: CYLCURLNetworking `docs/webview-local-server-research.md` (2026-12-14). Android and HarmonyOS are done; the other platforms are listed below.
任务 33，2026-12-18。调研：CYLCURLNetworking 的 `docs/webview-local-server-research.md`（2026-12-14）。Android 与鸿蒙已完成，其他平台见下表。

## What it is / 是什么

**[EN]** `CYLLocalServer` (Android core, `Example-Android/cylwebview/src/main/kotlin/com/cyl/webview/CYLLocalServer.kt`) is a small HTTP/1.1 server inside the app. It is for
**test pages and test scenarios** (a page that echoes your request body, a redirect chain over two origins, a slow or failing answer, a host name no DNS knows) and for pages
that must run on a `http://localhost` origin. It needs no dependency (JDK sockets), binds `127.0.0.1` only, takes a port from the system, answers one request per connection
(`Connection: close`) on a pool of at most 16 threads, and routes by path prefix (longest prefix wins, no route is a 404). Optional token (query `token` or header `x-cyl-token`, else 403).
`assetRoute(prefix, assets)` serves files from the Android assets with the MIME type by extension (`.html`, `.js`, `.json`, `.wasm` = `application/wasm`, ...). One server gives two origins:
`origin("127.0.0.1")` and `origin("localhost")`.

**[CN]** `CYLLocalServer`（Android 核心）是应用内的小型 HTTP/1.1 服务，用于**测试页面与测试场景**（回显请求体、跨两个来源的重定向链、慢响应或失败响应、没有 DNS 认识的域名），
以及必须运行在 `http://localhost` 来源上的页面。无依赖（JDK socket），只绑定 `127.0.0.1`，端口由系统分配，每个连接一个请求（`Connection: close`），线程池最多 16 个线程，按路径前缀路由
（最长前缀优先，无匹配为 404）。可选令牌（查询参数 `token` 或请求头 `x-cyl-token`，否则 403）。`assetRoute(prefix, assets)` 从 Android assets 提供文件，按扩展名设置 MIME
（`.html`、`.js`、`.json`、`.wasm` = `application/wasm` 等）。一个服务提供两个来源：`origin("127.0.0.1")` 与 `origin("localhost")`。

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

## Why not NanoHTTPD, AndroidAsync, GCDWebServer / 为什么不用这些库

| Library | Last release / commit (research, verified 2026-12-14) | Verdict |
|:---|:---|:---|
| NanoHTTPD 2.3.1 | Maven release 2016-08; repository last commit 2019-07-03 | stale / 已停更 |
| AndroidAsync 3.1.0 | Maven release 2020-11; repository last commit 2022-11-23 | stale / 已停更 |
| GCDWebServer 3.5.4 (iOS) | last commit 2020-08-17 | stale / 已停更 |
| Swifter (iOS) | last commit 2021-11-26 | stale / 已停更 |

**[EN]** A server that only has to route, echo and serve assets is about 200 lines on JDK sockets, with no dependency and nothing to fork. **[CN]** 只需路由、回显、提供静态文件的服务，用 JDK socket 约 200 行，无依赖，无需 fork。

## Pitfalls / 注意事项

1. **Cleartext / 明文 http**: targetSdk 28+ forbids it. The app needs a Network Security Config for `127.0.0.1` and `localhost` (and any test host such as `api.cyl.test`). The library cannot set it for the app; the example does: `Example-Android/app/src/main/res/xml/network_security_config.xml`. / 需要 App 自己的 Network Security Config，库无法代设；示例已配置。
2. **The server dies with the process / 进程被杀服务消失**: a restored page then shows a blank. Call `start()` again (it gives a new port, so do not hard-code the port in pages). / 恢复页面会白屏，需再次 `start()`（端口会变，页面中不要写死）。
3. **Loopback only / 仅回环**: bound to `127.0.0.1`, never `0.0.0.0` (verified by a test). Other apps on the same phone can still reach a loopback port: use the token when the pages are not harmless. / 其他 App 仍可访问回环端口，页面不安全时使用令牌。
4. **Port 0**: the system assigns it; read `port` after `start()`. / 端口由系统分配，`start()` 之后读取。
5. **Cookies are per host, not per port / Cookie 按主机而非端口隔离**: `127.0.0.1:A` and `127.0.0.1:B` share cookies; `127.0.0.1` and `localhost` do not (the SSO scenario uses that). / 同主机不同端口共享 Cookie；`127.0.0.1` 与 `localhost` 不共享。
6. **Service Worker**: `http://localhost` is a secure context, but Android's WebView needs `ServiceWorkerController` to intercept the requests of a worker; `shouldInterceptRequest` does not see them. / `localhost` 是安全上下文，但拦截 Service Worker 的请求需用 `ServiceWorkerController`。
7. **No Range / 不支持 Range**: audio and video seeking is not served (not needed for test pages). / 不支持 Range，音视频拖动不可用。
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

## iOS: can Network.framework make the phone a web server? / iOS：Network.framework 能让手机当 Web 服务器吗？

**[EN]** **Yes.** `NWListener` (Network.framework, iOS 12+) accepts TCP connections on the device; you read the request bytes from each `NWConnection`, parse
HTTP/1.1 yourself and write the response. It has no HTTP server layer (there is a WebSocket protocol and a framer API, but no HTTP *server*), so the parser and the
routes are your code: about the size of the Android `CYLLocalServer`. It needs no package, and it is the road the research recommends instead of GCDWebServer.
Evidence in this repository and its sibling:
- `CYLLocalProxy` (CYLCURLNetworking, iOS) is a `NWListener` proxy that was built with Xcode 27.2 and carried WKWebView requests on an iOS 27.2 simulator (its own status table); foreground / background rebuild and real devices are not verified there.
- `Tests/CYLWebViewControllerTests/CYLWebViewTestSupport.swift` has `CYLLocalHTTPServer`, a small HTTP/1.1 server on 127.0.0.1 written with **BSD sockets** (`socket`, `bind`, `listen`, `accept`), with the routes the Android example now has too (`/echo`, `/slow`, `/setc`, the `/idp/login` chain, redirects). It lives in the test target, not in the library or the demo.
**[CN]** **可以。** `NWListener`（Network.framework，iOS 12+）在设备上接受 TCP 连接；从每个 `NWConnection` 读取请求字节，自己解析 HTTP/1.1 并写响应。它没有现成的 HTTP 服务层
（有 WebSocket 协议与 framer API，但没有 HTTP *服务端*），所以解析与路由要自己写：规模与 Android 的 `CYLLocalServer` 相当。无需第三方包，也是调研推荐的替代 GCDWebServer 的路线。
本仓库及其姊妹仓库中的依据：`CYLLocalProxy`（CYLCURLNetworking 的 iOS 部分）就是 `NWListener` 代理，已用 Xcode 27.2 编译并在 iOS 27.2 模拟器上承载了 WKWebView 请求（见其状态表）；前后台重建与真机尚未验证。
测试目标里的 `CYLLocalHTTPServer` 用 **BSD socket** 写成，路由与 Android 示例现有的一致（`/echo`、`/slow`、`/setc`、`/idp/login` 链、重定向），但它在测试目标中，不在库或演示应用里。

| | BSD sockets (tests today) | `NWListener` (recommended for the demo) | GCDWebServer |
|:---|:---|:---|:---|
| Dependency | none | none (system) | third party, last commit 2020-08-17 |
| Port 0 and read the port | `getsockname` | `listener.port` once `.ready` | `port` after start |
| Loopback only | bind `127.0.0.1` | `requiredInterfaceType = .loopback` or a local endpoint on 127.0.0.1 | `bindToLocalhost` option |
| Background | socket is reclaimed, fix by hand | `stateUpdateHandler` reports `.failed` / `.cancelled`: make a new listener | `automaticallySuspendInBackground` |
| Threading | your threads | a `DispatchQueue` you give it | its own |
| HTTP parsing, Range, MIME | yours | yours | built in |

**[EN]** Sketch of the shape (reasoned, **not compiled**: there is no Swift toolchain on this Windows machine, so the Mac session must build and run it):
**[CN]** 形态示意（推断，**未编译**：这台 Windows 机器没有 Swift 工具链，需要 Mac 会话编译并运行）：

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

## Android: is there an official counterpart? / Android 有官方对应物吗？

**[EN]** **No official HTTP server.** Android's SDK has the socket layer (the counterpart of `NWListener`), but no HTTP server on top of it, and `com.sun.net.httpserver` of the JDK is not part of Android. What the platform does give you:

| Need | Official piece | Use here |
|:---|:---|:---|
| Accept TCP connections | `java.net.ServerSocket`, `java.nio.channels.ServerSocketChannel` (the closest thing to `NWListener`) | what `CYLLocalServer` uses |
| Unix domain socket, same device only | `android.net.LocalServerSocket` | not for a WebView: it cannot open a URL to such a socket |
| Announce the server on the LAN (like Bonjour) | `android.net.nsd.NsdManager` | not needed for loopback |
| Serve app files to a WebView without a port | `androidx.webkit.WebViewAssetLoader` (`https://appassets.androidplatform.net/...`) | the first choice for offline pages; the server is only for what needs a real port, a second host name or redirects |
| Send a WebView through a proxy | `androidx.webkit.ProxyController` | what `CYLLocalProxy` uses for HTTPDNS |
| Plain http to 127.0.0.1 | Network Security Config (`cleartextTrafficPermitted`, since API 28 cleartext is off by default) | the example's `network_security_config.xml` |
| Serve while the app is in the background | a foreground service (background execution limits since Android 8) | not done: the example serves only while it is on screen |

An HTTP parser is therefore your code on both platforms. Libraries exist (NanoHTTPD, AndroidAsync, Ktor server) but they are third party and the first two are stale; see the table above. Not verified here: a foreground-service run, a real phone, Doze.
**[CN]** **没有官方的 HTTP 服务端。** Android SDK 有 socket 层（对应 `NWListener`），但没有建立在其上的 HTTP 服务，JDK 的 `com.sun.net.httpserver` 也不在 Android 里。平台提供的相关部件见上表：`ServerSocket` / `ServerSocketChannel`（最接近 `NWListener`，`CYLLocalServer` 用的就是它）、`LocalServerSocket`（Unix 域套接字，WebView 无法用 URL 访问）、`NsdManager`（局域网发现，类似 Bonjour，回环用不到）、`WebViewAssetLoader`（不占端口地提供应用文件，离线页面首选）、`ProxyController`（HTTPDNS 用）、Network Security Config（API 28 起默认禁止明文）、前台服务（后台运行限制，示例只在前台提供服务，未做）。
因此两个平台上的 HTTP 解析都要自己写。第三方库（NanoHTTPD、AndroidAsync、Ktor server）可用，但前两个已停更。未验证：前台服务运行、真机、Doze。

## HarmonyOS: `TCPSocketServer` / 鸿蒙：`TCPSocketServer`

**[EN]** Done (task 36, 2026-12-18), in the example (`CrossPlatform/harmonyos-cylwebview/entry/src/main/ets/example/`), as the owner's brief asked; the Android server is in the library core, so moving this one into the `cylwebview` module is an open question (rule 6 of [instructions/examples.md](instructions/examples.md)). Two layers:
- `CYLLocalHttp.ts` and `CYLExampleLocalRoutes.ts`: **pure TypeScript, no ArkTS import** (node tests: `node --test --experimental-strip-types entry/test/CYLLocalHttp.test.mjs`, 15 tests). Incremental parser (request line, headers, `Content-Length` body, any chunking), longest-prefix router, token, `..` refused plain and percent-encoded (400), limits (head 16 KiB: 431; body 1 MiB: 413; `Transfer-Encoding` other than `identity`: 501; malformed: 400), HEAD without a body, repeated `Set-Cookie`, `Content-Length` in bytes. The example routes give the same answers as Android (`/echo`, `/sso/start` -> `/sso/hop` -> `/sso/final`, `/status/<n>`, `/slow?ms=` as a `delayMs` the socket server honours, `/cookie`, `/dns`). Differences from Android: oversize input gets an answer (431, 413, 501) where Android drops the connection; a path with `..` is refused for every route, also percent-encoded; `/status/<n>` outside 100 to 599 answers 400.
- `CYLLocalServer.ets` (NetworkKit `TCPSocketServer`, loopback only, port 0 and the real port from `getLocalAddress()` with random-port retries if the system gives none, `start` / `stop` / `port` / `origin`, a new `TCPSocketServer` and `connect` subscribed after `listen` succeeded for a re-listen, one request per connection, at most 16 open connections (the next gets 503), 15 s idle close, handlers run one after another on the UI thread) and `CYLExampleLocalServer.ets` (the example routes plus `/web/` over the app's rawfile: `entry/hvigorfile.ts` copies `Example-Shared/web/local/*.html` there at build time, git-ignored, as it does for the catalog).
The Test panel lists the group **Local server** (cards A to H) from `localServerScenarios`; cards that need the `hostMapping` switch ON (G) read "Not available here" with the switch's reason; D and H pass by a failed load (`expectLoadFail`, from `onPageLoadFailed`); Compare ON vs OFF stays disabled ("this platform cannot flip this switch": no switch is live).
**[CN]** 已完成（任务 36，2026-12-18），位于示例（`CrossPlatform/harmonyos-cylwebview/entry/src/main/ets/example/`），按负责人要求；Android 的服务在库核心里，因此是否把鸿蒙这份移入 `cylwebview` 模块是未决问题（[instructions/examples.md](instructions/examples.md) 规则 6）。两层：
- `CYLLocalHttp.ts` 与 `CYLExampleLocalRoutes.ts`：**纯 TypeScript，不含 ArkTS 导入**（node 测试 15 项）。增量解析器（请求行、请求头、`Content-Length` 请求体、任意分块）、最长前缀路由、令牌、`..`（明文或百分号编码）被拒绝（400）、限制（请求头 16 KiB：431；请求体 1 MiB：413；`Transfer-Encoding` 非 `identity`：501；格式错误：400）、HEAD 无正文、`Set-Cookie` 可重复、`Content-Length` 按字节。示例路由与 Android 应答相同。与 Android 的差异：超限时回应 431、413、501（Android 直接断开）；含 `..` 的路径对所有路由都被拒绝；`/status/<n>` 数字不在 100 到 599 时返回 400。
- `CYLLocalServer.ets`（NetworkKit `TCPSocketServer`，仅回环，端口 0，用 `getLocalAddress()` 读取真实端口，系统没给端口时随机端口重试；`start` / `stop` / `port` / `origin`；重新监听时新建 `TCPSocketServer` 并在 `listen` 成功后才订阅 `connect`；每连接一个请求；最多 16 个连接（再来的得到 503）；空闲 15 秒关闭；处理器在 UI 线程上依次执行）与 `CYLExampleLocalServer.ets`（示例路由加上经应用 rawfile 提供的 `/web/`：`entry/hvigorfile.ts` 在构建时把 `Example-Shared/web/local/*.html` 拷贝过去，已被 git 忽略，与目录文件相同）。
测试面板列出“Local server”组（卡片 A 到 H），数据来自 `localServerScenarios`；需要 `hostMapping` 开启的卡片（G）显示“Not available here”及该开关的原因；D 与 H 以加载失败为通过（`expectLoadFail`，来自 `onPageLoadFailed`）；Compare ON vs OFF 仍禁用（没有可用开关）。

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
| Android | **done**: core class, 8 JVM tests on real loopback sockets, example server, pages, Test panel group, Network Security Config; run on the emulator (see [Examples.md](Examples.md)) |
| iOS | TODO (Mac session), design written: yes, `NWListener` can do it, see the iOS section above (sketch not compiled). The tests already have a BSD-socket `CYLLocalHTTPServer`. GCDWebServer is stale.
| Flutter, React Native | the Android core is reused, but a Dart / JS wrapper (`start`, `stop`, `origin`, routes) is not written: TODO |
| HarmonyOS | **done** (task 36): pure parser, router and routes with 15 node tests; `CYLLocalServer` on `TCPSocketServer`; Test panel group; run on the Mate 70 Pro emulator (API 21): A, B, C, E, F pass, D and H pass by a failed load, G was "Not available here" while the platform had no host mapping; since the merge of `feat/panel-v2-harmony` (2026-12-19) `hostMapping` is a live switch (static code, compiled, not run), so card G is runnable and **not run**. HTTPDNS for the server itself (H3) is not built. See the HarmonyOS section above |
| Mini Program | impossible: a Mini Program cannot open a listening socket |

## Evidence / 证据

**[EN]** Ran: `:cylwebview:testDebugUnitTest --tests '*LocalServer*'` (8 tests: GET/POST echo, two hosts on one port, longest prefix / 404 / 500, token, repeated `Set-Cookie` and redirect, asset route MIME and `..`,
stop frees the port, loopback only), `:app:testDebugUnitTest`, `node --test scripts/shared-scenarios.test.js` (8), `:app:assembleDebug`; the eight scenarios on emulator-5558 (results in [Examples.md](Examples.md)). Not run:
on a real phone, other platforms, Range, many parallel connections.
**[CN]** 已运行：上述 JVM 测试、`:app:testDebugUnitTest`、`node --test scripts/shared-scenarios.test.js`（8 项）、`:app:assembleDebug`，以及 emulator-5558 上的八个场景（结果见 [Examples.md](Examples.md)）。未运行：真机、其他平台、Range、大量并发连接。

**[EN]** HarmonyOS evidence (task 36): ran `node --test --experimental-strip-types entry/test/CYLLocalHttp.test.mjs` (15) and `entry/test/CYLExampleScenarioLogic.test.mjs` (16), `node --test scripts/shared-scenarios.test.js` (9), `hvigorw assembleHap` (entry default and emulator: CompileArkTS and PackageHap, no ArkTS warning in the new files), and the Local server cards on the Mate 70 Pro emulator: A 3/3, B 6/6, C 4/4, E 1/1, F 1/1 probes pass, D (HTTP 503) and H (`ERR_NAME_NOT_RESOLVED`) pass by a failed load; the panel strip reads Passed 7, Failed 0. Two defects found by the run and fixed: `runJavaScript` returns a string result JSON-encoded (the `fetchBody` check failed until it was decoded), and the checks ran before fetch and XHR had answered (they now wait 1 s, as Android does). Screenshot (not committed): `C:/w/hm-local.png`. Then a **Restart server** button (detail view of a local card: `stop()` then `start()`) on the emulator: the port changed 37457 -> 34541 and card A passed 3/3 again, so the re-listen works on API 21. Not run: a real phone, the connection limit, 10 s `/slow`, the background, API below 20, the Ajax hook comparison, G (needs H3).
**[CN]** 鸿蒙证据（任务 36）：运行了 `CYLLocalHttp.test.mjs`（15 项）、`CYLExampleScenarioLogic.test.mjs`（16 项）、`scripts/shared-scenarios.test.js`（9 项）、`hvigorw assembleHap`（entry 的 default 与 emulator：CompileArkTS 与 PackageHap，新文件无 ArkTS 警告），以及 Mate 70 Pro 模拟器上的 Local server 卡片：A 3/3、B 6/6、C 4/4、E 1/1、F 1/1 探针通过，D（HTTP 503）与 H（`ERR_NAME_NOT_RESOLVED`）以加载失败通过；面板汇总为 Passed 7、Failed 0。运行中发现并修复两个缺陷：`runJavaScript` 以 JSON 编码返回字符串结果（解码前 `fetchBody` 检查失败）；检查在 fetch 与 XHR 返回之前执行（现与 Android 一样等待 1 秒）。截图（未提交）：`C:/w/hm-local.png`。随后在模拟器上用 **Restart server** 按钮（本地卡片详情页：先 `stop()` 再 `start()`）验证：端口由 37457 变为 34541，卡片 A 再次 3/3 通过，因此重新监听在 API 21 上可用。未运行：真机、连接数上限、10 秒 `/slow`、后台、API 20 以下、Ajax 钩子对照、G（需要 H3）。

**[EN]** After merging `feat/panel-v2-harmony` (head `9245539`, 2026-12-19): ran `node --test --experimental-strip-types entry/test/*.mjs cylwebview/test/*.test.mjs` 111 tests, 111 pass (the 7 dispatcher tests that were skipped without `vendor/` run here), `scripts/shared-scenarios.test.js` and `shared-checks.test.js` pass, and `hvigorw assembleHap` (entry default and emulator, JDK 17): BUILD SUCCESSFUL. Three tests of the local server cards assumed that `ajaxHook` and `hostMapping` cannot be switched; they now say what the panel does (switch served: card runs and Compare is enabled) and keep the blocking rule with an explicit map. Run again on the emulator after the merge (Mate 70 Pro, API 21, 2026-12-19, HAP of head `16d8331`): the Test panel opens, the Local server group is listed, and Run all automated ran 14 scenarios: Passed 12, Failed 2, Not run 4; the two failures were not looked at (so the per-card result of A to H on this build is not confirmed), and the disabled switches, `eventLog` included, list their reasons.
**[CN]** 合并 `feat/panel-v2-harmony`（头提交 `9245539`，2026-12-19）之后：运行了 `node --test --experimental-strip-types entry/test/*.mjs cylwebview/test/*.test.mjs` 共 111 项，全部通过（没有 `vendor/` 时被跳过的 7 项分发器测试在此运行），`scripts/shared-scenarios.test.js` 与 `shared-checks.test.js` 通过，`hvigorw assembleHap`（entry 的 default 与 emulator，JDK 17）：BUILD SUCCESSFUL。本地服务卡片的三个测试原先假设 `ajaxHook` 与 `hostMapping` 无法切换，现已改为面板的真实行为（开关可用：卡片可运行，Compare 可用），并用显式映射继续检查阻止规则。合并后已再次在模拟器上运行（Mate 70 Pro，API 21，2026-12-19，头提交 `16d8331` 的 HAP）：测试面板可打开，Local server 组已列出，Run all automated 运行 14 个场景：Passed 12、Failed 2、Not run 4；未查看这两个失败（因此该构建上 A 到 H 各卡片的结果未确认），被禁用的开关（含 `eventLog`）列出了原因。
