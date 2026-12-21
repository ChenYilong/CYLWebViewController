# Local server: a small web server on the phone / 手机端本地服务

Task 33, 2026-12-18. Research: CYLCURLNetworking `docs/webview-local-server-research.md` (2026-12-14). Android is done; the other platforms are listed below.
任务 33，2026-12-18。调研：CYLCURLNetworking 的 `docs/webview-local-server-research.md`（2026-12-14）。Android 已完成，其他平台见下表。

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

### iOS implementation: compiled and 13 tests passed on CI (macOS simulator); demo NOT run, device NOT run (task 34) / iOS 实现：CI 已编译，13 个测试在 macOS 模拟器上通过；演示应用未运行、真机未运行（任务 34）

**[EN]** Written on a Windows machine without a Swift toolchain. Since then CI (CI run 50181726793 (head 939d385, macos-26 runner)) has compiled it: the job "SwiftPM manifest and library build" and "Demo CYLWebViewControllerDemo" are green (the demo target compiles `CYLLocalServer.swift` and `CYLExampleLocalServer.swift` with no warning from the kit), and the job "Unit tests" ran `CYLLocalServerKitTests.CYLLocalServerTests`: **13 tests, 0 failures** on an iPhone simulator (this includes the listener bind with `requiredLocalEndpoint`, the stop test, the `127.0.0.1` / `localhost` test and the chunked-body 501). **Not run:** the demo app (rows, pages, scenarios A to H below), a real device, going to the background and back, the Test panel group (no iOS panel on this base).

| File | Target | What |
|:---|:---|:---|
| `Sources/CYLLocalServerKit/CYLLocalServer.swift` | new SwiftPM target and product `CYLLocalServerKit` | `CYLLocalServer`, `CYLLocalRequest`, `CYLLocalResponse`, `CYLLocalServerError` (public) |
| `Tests/CYLLocalServerKitTests/CYLLocalServerTests.swift` | new test target `CYLLocalServerKitTests` | 13 `async` XCTest cases on the real server over loopback |
| `CYLWebViewControllerDemo/CYLWebViewControllerDemo/CYLExampleLocalServer.swift` | demo app (a synchronized group: compiled without a project edit) | the demo routes of the Android example |
| `CYLWebViewControllerDemo/CYLWebViewControllerDemo/HomeViewController.swift` | demo app | two rows: "Local server: test pages", "Local server with host mapping" |
| `CYLWebViewControllerDemo/Info.plist`, `project.pbxproj` | demo app | `NSAllowsLocalNetworking`; the `CYLLocalServerKit` product added to the app target (hand edit, 4 lines) |
| `Package.swift` | package | the product, the target, the test target |

*Why a separate target.* The design keeps `CYLWebViewController` server-free, but the tests live in a SwiftPM test target and the demo is an Xcode app: neither can compile a file that sits only in the other. A third target (`CYLLocalServerKit`, its own product, no dependency of the library) lets both use one file and leaves the library, its API and its binary unchanged.

*Choices.*
- **Loopback only:** `parameters.requiredLocalEndpoint = .hostPort(host: .ipv4(.loopback), port: .any)` binds the listener to 127.0.0.1 with a system port. `requiredInterfaceType = .loopback` is only a path constraint (which interface a path may use); it is not used, because a socket bound to 127.0.0.1 cannot be reached from another interface in any case. If `NWListener` refuses this endpoint on a device or simulator, the fallback is `requiredInterfaceType = .loopback` in `beginListening()` (one line); then the loopback test below tells whether it still binds 127.0.0.1.
- **`start` waits:** `start(token:timeout:) throws -> UInt16` blocks the calling thread (normally a few milliseconds, at most `timeout`, default 5 s) on a `DispatchGroup` until the listener is `.ready`, then returns `listener.port`. The state handler runs on the server's own serial queue, so waiting on the main thread cannot deadlock. A second `start` returns the same port.
- **Foreground:** `UIApplication.willEnterForegroundNotification` makes a new listener if the old one is `.failed` / `.cancelled`; the port can change, so read `port` again (pages use `{port}`).
- **HTTP:** request line, headers (names lower case), `Content-Length` body up to 8 MB (413 above; chunked request bodies are a 501), headers up to 64 KB (431), one request per connection, `Connection: close`, a 15 s limit per connection, the connection is cancelled after the response. Response headers are an array of pairs, so `Set-Cookie` can repeat. A handler may throw (a 500) and may block (each connection has its own queue).
- **Routes:** longest path prefix; `assetRoute(prefix, directory:)` serves a folder (MIME by extension, `..` also percent-encoded is a 404, the resolved path must stay below the folder). The demo serves `Example-Shared/web` from the app bundle (the project already bundles `Example-Shared` as a folder reference).
- **Threading:** one serial queue guards all state, one serial queue per connection (children of a concurrent queue); handlers run on the connection queue; `[weak self]` in every stored closure; the demo routes capture the server weakly.
- **Swift mode:** the package and the demo use Swift 5 language mode, so no strict-concurrency errors; `CYLLocalServer` is `@unchecked Sendable` because every mutable property is touched on its queue only.
- **ATS:** the demo already has `NSAllowsArbitraryLoads`; `NSAllowsLocalNetworking` is added for the apps that keep ATS (it allows `127.0.0.1` and `localhost` only). `api.cyl.test` is not local: it needs the host mapping (`CYLWebHostMapping`, iOS 17+, what the second demo row does) or an ATS exception for that name.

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

**[CN]** 在没有 Swift 工具链的 Windows 机器上编写；之后 CI（CI run 50181726793 (head 939d385, macos-26 runner)）已编译：“SwiftPM manifest and library build”与“Demo CYLWebViewControllerDemo”任务通过，“Unit tests”任务在 iPhone 模拟器上运行了 `CYLLocalServerKitTests.CYLLocalServerTests`：**13 个测试，0 失败**（含监听器绑定、stop、`127.0.0.1` 与 `localhost`、chunked 请求体 501）。**未运行：**演示应用（条目、页面、下面的场景 A 到 H）、真机、切到后台再回来、测试面板组（此基线没有 iOS 面板）。文件见上表。

*为什么是独立 target。* 设计要求 `CYLWebViewController` 不含服务器，但测试在 SwiftPM 测试 target，演示应用是 Xcode 应用：双方都无法编译只放在对方里的文件。第三个 target（`CYLLocalServerKit`，独立 product，库不依赖它）让两边共用一个文件，库、其 API 与二进制不变。

*选择。* **仅回环：** `requiredLocalEndpoint = .hostPort(host: .ipv4(.loopback), port: .any)` 把监听器绑定到 127.0.0.1 与系统端口；`requiredInterfaceType = .loopback` 只是路径约束，不使用（绑定到 127.0.0.1 的 socket 本来就无法从其他接口访问）。若 `NWListener` 拒绝该端点，后备方案是在 `beginListening()` 中改用 `requiredInterfaceType = .loopback`（一行）。**`start` 会等待：** `start(token:timeout:)` 在 `DispatchGroup` 上阻塞调用线程（通常几毫秒，最多 `timeout`，默认 5 秒），直到监听器 `.ready`，返回 `listener.port`；状态回调在服务自己的串行队列上，主线程等待不会死锁；再次 `start` 返回同一端口。**前台：** `willEnterForegroundNotification` 时若旧监听器 `.failed` / `.cancelled` 则新建，端口可能变化。**HTTP：** 请求行、头、`Content-Length` 请求体（最大 8 MB，超出 413；chunked 为 501），头最大 64 KB（431），每连接一个请求，`Connection: close`，每连接 15 秒上限，应答后取消连接；响应头是键值对数组，`Set-Cookie` 可重复；处理器可抛错（500）也可阻塞。**路由：** 最长前缀；`assetRoute` 提供文件夹（按扩展名 MIME，含百分号编码的 `..` 返回 404）。**线程：** 一个串行队列保护全部状态，每个连接一个串行队列；存储的闭包都用 `[weak self]`。**ATS：** 演示应用已有 `NSAllowsArbitraryLoads`，另加 `NSAllowsLocalNetworking`（保留 ATS 的 App 需要）；`api.cyl.test` 不是本地地址，需要主机映射（`CYLWebHostMapping`，iOS 17+，第二个演示条目就是这样做的）或 ATS 例外。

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
| Plain http to 127.0.0.1 | Network Security Config (`cleartextTrafficPermitted`, since API 28 cleartext is off by default) | the example's `network_security_config.xml` |
| Serve while the app is in the background | a foreground service (background execution limits since Android 8) | not done: the example serves only while it is on screen |

On iOS an HTTP parser is your code (Network.framework has no HTTP server). On Android it is too in `CYLLocalServer`, but the owner decided on a library there: the Ktor server (CIO engine) in PR #60 (`CYLLocalServer on Ktor server`). Libraries exist (NanoHTTPD, AndroidAsync, Ktor server) but they are third party and the first two are stale; see the table above. Not verified here: a foreground-service run, a real phone, Doze.
**[CN]** **没有官方的 HTTP 服务端。** Android SDK 有 socket 层（对应 `NWListener`），但没有建立在其上的 HTTP 服务，JDK 的 `com.sun.net.httpserver` 也不在 Android 里。平台提供的相关部件见上表：`ServerSocket` / `ServerSocketChannel`（最接近 `NWListener`，`CYLLocalServer` 用的就是它）、`LocalServerSocket`（Unix 域套接字，WebView 无法用 URL 访问）、`NsdManager`（局域网发现，类似 Bonjour，回环用不到）、`WebViewAssetLoader`（不占端口地提供应用文件，离线页面首选）、`ProxyController`（HTTPDNS 用）、Network Security Config（API 28 起默认禁止明文）、前台服务（后台运行限制，示例只在前台提供服务，未做）。
iOS 上 HTTP 解析要自己写（Network.framework 没有 HTTP 服务端）。Android 的 `CYLLocalServer` 原本也自写，但负责人已决定改用库：PR #60 的 Ktor server（CIO 引擎）。第三方库（NanoHTTPD、AndroidAsync、Ktor server）可用，但前两个已停更。未验证：前台服务运行、真机、Doze。

## Per platform / 各平台状态

| Platform | State |
|:---|:---|
| Android | **done**: core class, 8 JVM tests on real loopback sockets, example server, pages, Test panel group, Network Security Config; run on the emulator (see [Examples.md](Examples.md)) |
| iOS | **compiled and 13 XCTest cases passed on CI (macOS simulator); demo NOT run, device NOT run, owner test pending** (task 34): `CYLLocalServer` on `NWListener` in the SwiftPM target `CYLLocalServerKit`, demo routes, 13 XCTest cases, Info.plist; the Test panel group waits for the Mac-side panel. See "iOS implementation" above and its test recipe. |
| Flutter, React Native | the Android core is reused, but a Dart / JS wrapper (`start`, `stop`, `origin`, routes) is not written: TODO |
| HarmonyOS | TODO, planned in [Local-Server-CrossPlatform.md](Local-Server-CrossPlatform.md): `TCPSocketServer` for the server, `WebSchemeHandler` for files, `ProxyController` (API 15+) for HTTPDNS; a spike on the emulator comes first; nothing written, nothing tried |
| Mini Program | impossible: a Mini Program cannot open a listening socket |

## Evidence / 证据

**[EN]** Ran: `:cylwebview:testDebugUnitTest --tests '*LocalServer*'` (8 tests: GET/POST echo, two hosts on one port, longest prefix / 404 / 500, token, repeated `Set-Cookie` and redirect, asset route MIME and `..`,
stop frees the port, loopback only), `:app:testDebugUnitTest`, `node --test scripts/shared-scenarios.test.js` (8), `:app:assembleDebug`; the eight scenarios on emulator-5558 (results in [Examples.md](Examples.md)). Not run:
on a real phone, other platforms, Range, many parallel connections.
**[CN]** 已运行：上述 JVM 测试、`:app:testDebugUnitTest`、`node --test scripts/shared-scenarios.test.js`（8 项）、`:app:assembleDebug`，以及 emulator-5558 上的八个场景（结果见 [Examples.md](Examples.md)）。未运行：真机、其他平台、Range、大量并发连接。
