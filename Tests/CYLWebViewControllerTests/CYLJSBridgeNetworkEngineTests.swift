import XCTest
import WebKit
@testable import CYLWebViewController
@testable import CYLWebViewControllerNetworkEngine

/// [EN] Hooked Ajax through `CYLNetworkEngine` (libcurl). The page comes from 127.0.0.1; the request goes to
///      `cyl-engine.invalid`, a name that is not in DNS and is mapped to 127.0.0.1 only in the engine's HTTPDNS answers, so it
///      reaches the server only when the engine sends it. The default path (no install) must not reach it.
/// [CN] 经 `CYLNetworkEngine`（libcurl）发送被 hook 的 Ajax。页面来自 127.0.0.1；请求发往 `cyl-engine.invalid`，该域名不在
///      DNS 中，只在引擎的 HTTPDNS 答案里映射到 127.0.0.1，因此只有引擎发送时才到达服务器；默认路径（不安装）不应到达。
final class CYLJSBridgeNetworkEngineTests: XCTestCase {
    private var server = CYLLocalHTTPServer()
    private var otherServer = CYLLocalHTTPServer()
    private var window: UIWindow?
    private var engine: CYLJSBridgeEngine?
    private let host = "cyl-engine.invalid"

    override func setUp() {
        super.setUp()
        server = CYLLocalHTTPServer()
        XCTAssertTrue(server.start())
        // [EN] Another origin (its port differs), answering CORS per route only. [CN] 另一个源（端口不同），只按路由应答 CORS。
        otherServer = CYLLocalHTTPServer()
        otherServer.answersCORSForEveryRoute = false
        XCTAssertTrue(otherServer.start())
    }

    override func tearDown() {
        CYLJSBridgeNetworkEngine.uninstall()
        CYLJSBridgeConfig.ajaxTransport = nil
        // [EN] The engine's session uses the shared cookie storage: leave nothing for the next test. [CN] 引擎的 session 使用共享 cookie 存储：不给下一个测试留下 cookie。
        removeCookies(hostPart: "cyl-engine.invalid")
        engine?.config.enableAjaxHook = false
        engine = nil
        window?.isHidden = true
        window = nil
        server.stop()
        otherServer.stop()
        super.tearDown()
    }

    private func showHookedPage() -> CYLWebView {
        let webView = makeWebView()
        window = UIWindow(frame: CGRect(x: 0, y: 0, width: 320, height: 480))
        window?.addSubview(webView)
        window?.isHidden = false
        engine = CYLJSBridgeEngine.injectAjaxHook(into: webView)
        let waiter = CYLNavigationWaiter()
        webView.navigationDelegate = waiter
        loadPage(URL(string: "http://127.0.0.1:\(server.port)/page")!, in: webView, waiter: waiter)
        return webView
    }

    /// [EN] "status:body|content-type" of a hooked POST, or nil on a timeout. [CN] 被 hook 的 POST 的 "状态码:响应体|content-type"，超时为 nil。
    private func post(_ body: String, to url: String, in webView: CYLWebView) -> String? {
        send("POST", body, to: url, in: webView)
    }

    /// [EN] Same for any method; an empty body sends none. [CN] 任意方法同理；空请求体表示不发送请求体。
    private func send(_ method: String, _ body: String, to url: String, in webView: CYLWebView, credentials: Bool = false) -> String? {
        evaluate("""
        window.cylText = null; var x = new XMLHttpRequest(); x.open('\(method)', '\(url)', true); x.withCredentials = \(credentials);
        x.onloadend = function () { window.cylText = x.status + ':' + x.responseText + '|' + (x.getResponseHeader('Content-Type') || ''); };
        x.send(\(body.isEmpty ? "null" : "'\(body)'")); 1
        """, in: webView)
        let deadline = Date(timeIntervalSinceNow: 40)
        while deadline.timeIntervalSinceNow > 0 {
            if let text = evaluate("window.cylText || ''", in: webView) as? String, !text.isEmpty { return text }
            RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.1))
        }
        return nil
    }

    func testAHookedPostWithABodyReachesTheServerThroughTheEngine() throws {
        try CYLJSBridgeNetworkEngine.install(hostMappings: [host: "127.0.0.1"])
        XCTAssertNotNil(CYLJSBridgeConfig.ajaxTransport)
        XCTAssertTrue(["libcurl", "Cronet"].contains(CYLJSBridgeNetworkEngine.engineName)) // [EN] whichever engine the trait built in [CN] trait 编入的任何引擎
        let webView = showHookedPage()
        let result = post("a=engine", to: "http://\(host):\(server.port)/echo", in: webView)
        XCTAssertNotNil(result, "the page got no answer")
        XCTAssertTrue(result?.hasPrefix("200:echo:POST:a=engine|") == true, "status and body of the response: \(String(describing: result))")
        XCTAssertTrue(result?.lowercased().contains("text/") == true, "the real response headers reach the page: \(String(describing: result))")
        XCTAssertTrue(server.requests.contains("POST /echo|a=engine"), "the body arrived at the server: \(server.requests)")
        XCTAssertTrue(server.heads.contains { $0.hasPrefix("POST /echo") && $0.contains("Host: \(host):\(server.port)") },
                      "the connection went to the mapped IP and kept the host name: \(server.heads)")
    }

    // [EN] The engine is installed after `CYLWebHostMapping.setHostMappings`: it gets the table in force at once (`mappingsHandler` hands it over), so the hooked request to the mapped name reaches the server.
    //      Before, only a later `setHostMappings` reached the engine: the page used the mapping, the hooked request did not.
    // [CN] 引擎在 `CYLWebHostMapping.setHostMappings` 之后安装：它立即得到生效的表（`mappingsHandler` 交给它），因此被 hook 的、发往映射域名的请求能到达服务器。
    //      此前只有之后的 `setHostMappings` 才会到达引擎：页面用了映射，被 hook 的请求却没有。
    func testAnEngineInstalledAfterTheHostMappingGetsTheTableInForce() throws {
        let active = expectation(description: "mapping")
        CYLWebHostMapping.setHostMappings([host: "127.0.0.1"]) { _ in active.fulfill() }
        wait(for: [active], timeout: 30)
        defer { CYLWebHostMapping.stop() }
        try CYLJSBridgeNetworkEngine.install()
        let webView = showHookedPage()
        let result = post("a=late", to: "http://\(host):\(server.port)/echo", in: webView)
        XCTAssertTrue(result?.hasPrefix("200:echo:POST:a=late|") == true, "\(String(describing: result))")
        XCTAssertTrue(server.heads.contains { $0.hasPrefix("POST /echo") && $0.contains("Host: \(host):\(server.port)") }, "\(server.heads)")
    }

    // [EN] `install(hostMappings:)` after `setHostMappings`: the table in force and the mappings passed to `install` both count, the passed ones winning for a name that is in both, with or without an active proxy.
    //      Before, the table replaced the passed mappings (they were set again only while the proxy was active).
    // [CN] 在 `setHostMappings` 之后调用 `install(hostMappings:)`：生效的表与传给 `install` 的映射都有效，同名时传入的优先，不论代理是否已生效。此前表会替换传入的映射（仅在代理已生效时才再次设置）。
    func testInstallMergesItsOwnMappingsOverTheTableInForce() throws {
        let done = expectation(description: "table")
        CYLWebHostMapping.setHostMappings(["a.cyl-merge.invalid": "10.0.0.1", "c.cyl-merge.invalid": "10.0.0.4"]) { _ in done.fulfill() }
        wait(for: [done], timeout: 30)
        defer { CYLWebHostMapping.stop() }
        try CYLJSBridgeNetworkEngine.install(hostMappings: ["a.cyl-merge.invalid": "10.0.0.2", "b.cyl-merge.invalid": "10.0.0.3"])
        let resolver = CYLJSBridgeNetworkEngineResolver.shared
        XCTAssertEqual(resolver.resolve(domain: "a.cyl-merge.invalid"), ["10.0.0.2"], "the passed mapping wins")
        XCTAssertEqual(resolver.resolve(domain: "b.cyl-merge.invalid"), ["10.0.0.3"], "the passed mapping is not dropped")
        XCTAssertEqual(resolver.resolve(domain: "c.cyl-merge.invalid"), ["10.0.0.4"], "the table in force stays")
    }

    // [EN] The CORS preflight (OPTIONS) of a cross-origin JSON request goes through the engine too, so the mapping given to the engine applies to it: the request itself is sent after an allowed preflight.
    //      Before, the preflight used a session of its own and the system DNS did not know the mapped name.
    // [CN] 跨源 JSON 请求的 CORS 预检（OPTIONS）同样经过引擎，因此给引擎的映射也适用于它：预检被允许后才发送请求本身。此前预检用它自己的 session，系统 DNS 不认识映射的域名。
    func testTheCorsPreflightOfACrossOriginRequestGoesThroughTheEngine() throws {
        try CYLJSBridgeNetworkEngine.install(hostMappings: [host: "127.0.0.1"])
        let webView = showHookedPage()
        evaluate("""
        window.cylText = null; var x = new XMLHttpRequest(); x.open('POST', 'http://\(host):\(server.port)/echo', true);
        x.setRequestHeader('Content-Type', 'application/json');
        x.onloadend = function () { window.cylText = x.status + ':' + x.responseText; }; x.send('{"a":1}'); 1
        """, in: webView)
        var text = ""
        let deadline = Date(timeIntervalSinceNow: 40)
        while text.isEmpty, deadline.timeIntervalSinceNow > 0 {
            text = evaluate("window.cylText || ''", in: webView) as? String ?? ""
            RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.1))
        }
        XCTAssertEqual(text, "200:echo:POST:{\"a\":1}")
        XCTAssertTrue(server.heads.contains { $0.hasPrefix("OPTIONS /echo") && $0.contains("Host: \(host):\(server.port)") }, "the preflight reached the mapped address with the host name: \(server.heads)")
    }

    // [EN] Review of #67 (redirects): the engine follows them through the bridge (`isBuiltInRedirectionEnabled` is off, the transport answers
    //      each hop), and the page sees the final answer only, never the 3xx. A GET through a 301/302/307 ends on the target; a 302 of a POST
    //      ends as a GET (the browser rule); a POST answered 307 keeps method and body (the browser sends it again). Before 2026-12-23 the
    //      engine followed redirects itself: a POST 307 ended with status 0.
    // [CN] #67 评审（重定向）：引擎经桥跟随重定向（`isBuiltInRedirectionEnabled` 已关闭，由传输层处理每一跳），页面只看到最终应答，看不到 3xx。
    //      GET 经 301/302/307 到达目标；POST 的 302 以 GET 结束（浏览器规则）；被 307 应答的 POST 保留方法与请求体（浏览器会再次发送）。
    //      2026-12-23 之前引擎自己跟随重定向：POST 307 以状态码 0 结束。
    func testRedirectsAreFollowedByTheEngine() throws {
        try CYLJSBridgeNetworkEngine.install(hostMappings: [host: "127.0.0.1"])
        let webView = showHookedPage()
        let origin = "http://\(host):\(server.port)"
        let get302 = send("GET", "", to: origin + "/r302", in: webView)
        XCTAssertTrue(get302?.hasPrefix("200:landing:GET:") == true, "GET through a 302: \(String(describing: get302))")
        let get307 = send("GET", "", to: origin + "/r307", in: webView)
        XCTAssertTrue(get307?.hasPrefix("200:echo:GET:") == true, "GET through a 307: \(String(describing: get307))")
        let post302 = post("a=302", to: origin + "/r302", in: webView)
        XCTAssertTrue(post302?.hasPrefix("200:landing:GET:") == true, "a POST answered 302 ends as a GET: \(String(describing: post302))")
        let post307 = post("a=307", to: origin + "/r307", in: webView)
        XCTAssertTrue(post307?.hasPrefix("200:echo:POST:a=307|") == true, "a POST answered 307 keeps method and body: \(String(describing: post307))")
    }

    // [EN] Review of #67 (cookies): with credentials a Set-Cookie of one engine answer is sent with the next request to the same host.
    //      The page is 127.0.0.1 and the request goes to another host, so without `withCredentials` the browser rule is: send none, store none.
    // [CN] #67 评审（cookie）：带凭据时，引擎某次应答的 Set-Cookie 会随下一个对同一主机的请求发出。页面是 127.0.0.1，请求发往另一个主机，
    //      因此不带 `withCredentials` 时按浏览器规则：不发送、不保存。
    func testSetCookieRoundTripsThroughTheEngineWithCredentials() throws {
        try CYLJSBridgeNetworkEngine.install(hostMappings: [host: "127.0.0.1"])
        let webView = showHookedPage()
        let url = "http://\(host):\(server.port)"
        let set = send("GET", "", to: url + "/setc", in: webView, credentials: true)
        XCTAssertTrue(set?.hasPrefix("200:set") == true, "the answer of /setc reaches the page: \(String(describing: set))")
        let echoed = send("GET", "", to: url + "/cookies", in: webView, credentials: true)
        XCTAssertTrue(echoed?.contains("cookies:cylDel=1") == true, "the cookie came back: \(String(describing: echoed))")
    }

    // [EN] Without credentials nothing is stored and nothing stored is sent, although the engine's own cookie storage would do both.
    // [CN] 不带凭据时不保存、也不发送已保存的 cookie，而引擎自带的 cookie 存储会两者都做。
    func testNoCookiesAreSentOrStoredWithoutCredentialsThroughTheEngine() throws {
        try CYLJSBridgeNetworkEngine.install(hostMappings: [host: "127.0.0.1"])
        let webView = showHookedPage()
        let url = "http://\(host):\(server.port)"
        let stored = HTTPCookie(properties: [.domain: host, .path: "/", .name: "sid", .value: "secret"])!
        HTTPCookieStorage.shared.setCookie(stored)
        let sent = send("GET", "", to: url + "/cookies", in: webView)
        XCTAssertTrue(sent?.hasPrefix("200:cookies:|") == true, "a stored cookie is not sent without credentials: \(String(describing: sent))")
        HTTPCookieStorage.shared.deleteCookie(stored)
        let setResult = send("GET", "", to: url + "/setc", in: webView)
        XCTAssertTrue(setResult?.hasPrefix("200:set") == true, "the request itself worked, so nothing stored means not stored: \(String(describing: setResult))")
        XCTAssertNil(HTTPCookieStorage.shared.cookies?.first { $0.name == "cylDel" }, "a cookie of an answer without credentials is not stored")
        let echoed = send("GET", "", to: url + "/cookies", in: webView, credentials: true)
        XCTAssertTrue(echoed?.hasPrefix("200:cookies:|") == true, "and so none comes back: \(String(describing: echoed))")
    }

    // [EN] The engine switch is global and `uninstall` puts the old value back.
    // [CN] 引擎的开关是全局的，`uninstall` 会恢复旧值。
    func testInstallSwitchesTheEnginesCookieStorageOffAndUninstallRestoresIt() throws {
        let before = CYLJSBridgeNetworkEngine.engineCookieStorageEnabled
        XCTAssertTrue(before, "the switch starts on, so turning it off is the change under test")
        try CYLJSBridgeNetworkEngine.install(hostMappings: [host: "127.0.0.1"])
        XCTAssertFalse(CYLJSBridgeNetworkEngine.engineCookieStorageEnabled)
        CYLJSBridgeNetworkEngine.uninstall()
        XCTAssertEqual(CYLJSBridgeNetworkEngine.engineCookieStorageEnabled, before)
    }

    // [EN] A redirect to another origin gets the CORS check of the final answer: a target without `Access-Control-Allow-Origin` is blocked
    //      (status 0), an allowing one is read. The built-in path does the same.
    // [CN] 重定向到另一个源时，要对最终应答做 CORS 检查：目标没有 `Access-Control-Allow-Origin` 则被拦截（状态码 0），允许的目标可读。
    //      内置路径同样如此。
    func testARedirectToAnotherOriginIsCheckedForCors() throws {
        try CYLJSBridgeNetworkEngine.install(hostMappings: [host: "127.0.0.1"])
        let webView = showHookedPage()
        // [EN] The first URL is of the page's own origin: only the final answer is of another origin. [CN] 第一个 URL 与页面同源：只有最终应答来自另一个源。
        let url = "http://127.0.0.1:\(server.port)"
        server.redirectTarget = "http://127.0.0.1:\(otherServer.port)/echo"
        let blocked = send("GET", "", to: url + "/togo", in: webView)
        XCTAssertTrue(blocked?.hasPrefix("0:") == true, "a redirect target without CORS headers is not readable: \(String(describing: blocked))")
        XCTAssertTrue(otherServer.requests.contains { $0.hasPrefix("GET /echo|") }, "the request did reach the other server, the answer was held back: \(otherServer.requests)")
        server.redirectTarget = "http://127.0.0.1:\(otherServer.port)/cors"
        let allowed = send("GET", "", to: url + "/togo", in: webView)
        XCTAssertTrue(allowed?.hasPrefix("200:cors:cookie=|") == true, "a redirect target that allows the origin is read: \(String(describing: allowed))")
        let finalURL = evaluate("window.cylFinal = null; var y = new XMLHttpRequest(); y.open('GET', '\(url)/togo', true); y.onloadend = function () { window.cylFinal = y.responseURL; }; y.send(null); 1", in: webView)
        _ = finalURL
        var reported = ""
        let waitUntil = Date(timeIntervalSinceNow: 40)
        while reported.isEmpty, waitUntil.timeIntervalSinceNow > 0 {
            reported = evaluate("window.cylFinal || ''", in: webView) as? String ?? ""
            RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.1))
        }
        XCTAssertEqual(reported, "http://127.0.0.1:\(otherServer.port)/cors", "responseURL is the final address, not the first")
    }

    // [EN] Review of #67 (errors): a refused connection ends the request like a network error in the browser: status 0, no body.
    // [CN] #67 评审（错误）：连接被拒绝时请求像浏览器的网络错误一样结束：状态码 0、没有响应体。
    func testAConnectionErrorEndsWithStatusZero() throws {
        try CYLJSBridgeNetworkEngine.install(hostMappings: [host: "127.0.0.1"])
        let webView = showHookedPage()
        // [EN] First a request that only the libcurl engine can answer: the name exists only in the engine's host mapping, the built-in path cannot resolve it. So the refusal below
        //      comes from the engine, not from a request that never reached it. [CN] 先发一个只有 libcurl 引擎能应答的请求：该域名只存在于引擎的域名映射中，内置路径无法解析。
        //      所以下面的拒绝来自引擎，而不是来自一个根本没到达引擎的请求。
        let mapped = post("a=mapped", to: "http://\(host):\(server.port)/echo", in: webView)
        XCTAssertTrue(mapped?.hasPrefix("200:echo:POST:a=mapped|") == true, "the engine answers through its host mapping: \(String(describing: mapped))")
        // [EN] An IP literal: no name lookup, so the refusal is immediate (a name would also go through the DNS fallback, which is slow). [CN] 用 IP 字面量：不做域名解析，拒绝立即发生（域名还会走 DNS 回退，很慢）。
        let result = post("a=refused", to: "http://127.0.0.1:1/echo", in: webView)
        XCTAssertTrue(result?.hasPrefix("0:") == true, "port 1 refuses: \(String(describing: result))")
    }

    // [EN] engine-stop-race (merge review round 3): a 302 whose body follows its headers 50 ms later, 20 times in a row. Every request must end on the
    //      target; before the fix of the redirect loop the old task could end the request with -999 (status 0, "abort").
    // [CN] engine-stop-race（合并评审第 3 轮）：响应体比响应头晚 50 ms 的 302，连续 20 次。每个请求都必须到达目标；重定向循环修复之前，
    //      旧任务可能以 -999 结束请求（状态码 0、"abort"）。
    func testARedirectWhoseBodyArrivesLateEndsOnTheTarget() throws {
        try CYLJSBridgeNetworkEngine.install(hostMappings: [host: "127.0.0.1"])
        let webView = showHookedPage()
        var failures: [String] = []
        for run in 1...20 {
            let result = send("GET", "", to: "http://127.0.0.1:\(server.port)/slow302", in: webView)
            if result?.hasPrefix("200:landing:GET:") != true { failures.append("run \(run): \(String(describing: result))") }
        }
        XCTAssertTrue(failures.isEmpty, "late-body 302s that did not end on the target: \(failures)")
    }

    // [EN] engine-file-redirect: a redirect to a `file:` URL is not followed; the page gets status 0 and never the file's text.
    // [CN] engine-file-redirect：不跟随到 `file:` URL 的重定向；页面得到状态码 0，永远得不到文件内容。
    func testARedirectToAFileIsRefused() throws {
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("cyl-redirect-\(UUID().uuidString).txt")
        try "LOCAL-FILE-TEXT".write(to: file, atomically: true, encoding: .utf8)
        defer { try? FileManager.default.removeItem(at: file) }
        server.redirectTarget = file.absoluteString
        try CYLJSBridgeNetworkEngine.install(hostMappings: [host: "127.0.0.1"])
        let webView = showHookedPage()
        let result = send("GET", "", to: "http://127.0.0.1:\(server.port)/togo", in: webView)
        XCTAssertTrue(result?.hasPrefix("0:") == true, "a redirect to file: ends as a network error: \(String(describing: result))")
        XCTAssertFalse(result?.contains("LOCAL-FILE-TEXT") == true, "and the file's text never reaches the page")
    }

    // [EN] The same on the default path (no engine installed): the check is in the request object, not in the transport.
    // [CN] 默认路径（未安装引擎）同样如此：检查在请求对象里，不在传输层。
    func testARedirectToAFileIsRefusedOnTheDefaultPath() throws {
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("cyl-redirect-\(UUID().uuidString).txt")
        try "LOCAL-FILE-TEXT".write(to: file, atomically: true, encoding: .utf8)
        defer { try? FileManager.default.removeItem(at: file) }
        server.redirectTarget = file.absoluteString
        let webView = showHookedPage()
        let result = send("GET", "", to: "http://127.0.0.1:\(server.port)/togo", in: webView)
        XCTAssertTrue(result?.hasPrefix("0:") == true, "\(String(describing: result))")
        XCTAssertFalse(result?.contains("LOCAL-FILE-TEXT") == true)
    }

    // [EN] engine-hop-cors: a cross-origin 3xx without `Access-Control-Allow-Origin` ends the request at that hop, and the target is never asked.
    // [CN] engine-hop-cors：没有 `Access-Control-Allow-Origin` 的跨源 3xx 在该跳结束请求，目标地址不会被访问。
    func testACrossOriginRedirectWithoutCorsHeadersEndsTheRequestAtTheHop() throws {
        try CYLJSBridgeNetworkEngine.install(hostMappings: [host: "127.0.0.1"])
        let webView = showHookedPage()
        otherServer.redirectTarget = "http://127.0.0.1:\(server.port)/echo"
        let before = server.requests.count
        let result = send("GET", "", to: "http://127.0.0.1:\(otherServer.port)/togo", in: webView)
        XCTAssertTrue(result?.hasPrefix("0:") == true, "the 3xx of another origin without CORS headers ends the request: \(String(describing: result))")
        XCTAssertFalse(server.requests.dropFirst(before).contains { $0.hasPrefix("GET /echo") }, "the redirect target was not requested")
    }

    // [EN] engine-empty-200: a 3xx without `Location` is not a redirect: the page gets its real status and body, as in a browser; never "200" with an empty body.
    //      CYLCURLNetworking 1.101.2 delivers that answer (before it the request ended without any answer, status 0).
    // [CN] engine-empty-200：没有 `Location` 的 3xx 不是重定向：页面像在浏览器中一样得到它真实的状态码和响应体；绝不是带空响应体的 "200"。
    //      CYLCURLNetworking 1.101.2 会交付该应答（此前请求没有任何应答就结束，状态码 0）。
    func testAThreeXXWithoutLocationIsNotAnEmpty200() throws {
        try CYLJSBridgeNetworkEngine.install(hostMappings: [host: "127.0.0.1"])
        let webView = showHookedPage()
        let result = send("GET", "", to: "http://127.0.0.1:\(server.port)/nolocation", in: webView)
        XCTAssertTrue(result?.hasPrefix("302:no location|") == true, "a 302 without Location is the page's 302 with its body: \(String(describing: result))")
    }

    func testTheDefaultPathIsUnchangedWithoutInstall() {
        XCTAssertNil(CYLJSBridgeConfig.ajaxTransport)
        XCTAssertNil(CYLWebHostMapping.mappingsHandler)
        let webView = showHookedPage()
        // [EN] The built-in path does not know the mapped name. [CN] 内置路径不认识该映射域名。
        let unknown = post("a=none", to: "http://\(host):\(server.port)/echo", in: webView)
        XCTAssertTrue(unknown?.hasPrefix("0:") == true, "the name is not in DNS: \(String(describing: unknown))")
        XCTAssertFalse(server.requests.contains("POST /echo|a=none"))
        let direct = post("a=direct", to: "http://127.0.0.1:\(server.port)/echo", in: webView)
        XCTAssertTrue(direct?.hasPrefix("200:echo:POST:a=direct|") == true, "\(String(describing: direct))")
        XCTAssertTrue(server.requests.contains("POST /echo|a=direct"))
    }

    // [EN] FIX (review of #67): uninstall leaves a transport that another module installed afterwards. [CN] 评审 #67：uninstall 不动之后由其他模块装入的传输层。
    func testUninstallLeavesAForeignTransport() throws {
        final class Foreign: CYLJSBridgeAjaxTransport {
            func task(with request: URLRequest, callbackDelegate: NSObject & CYLJSBridgeAjaxDelegate) -> CYLJSBridgeAjaxTask { fatalError("never asked") }
        }
        try CYLJSBridgeNetworkEngine.install(hostMappings: [host: "127.0.0.1"])
        let foreign = Foreign()
        CYLJSBridgeConfig.ajaxTransport = foreign
        defer { CYLJSBridgeConfig.ajaxTransport = nil }
        CYLJSBridgeNetworkEngine.uninstall()
        XCTAssertTrue(CYLJSBridgeConfig.ajaxTransport === foreign)
    }

    // [EN] Review of #67 (exclusion): `install` refuses while another module's transport is set, and changes nothing then. [CN] #67 评审（互斥）：其他模块的传输层已设置时 `install` 拒绝，且不改变任何东西。
    func testInstallRefusesWhileAnotherTransportIsSet() throws {
        final class Foreign: CYLJSBridgeAjaxTransport {
            func task(with request: URLRequest, callbackDelegate: NSObject & CYLJSBridgeAjaxDelegate) -> CYLJSBridgeAjaxTask { fatalError("never asked") }
        }
        let foreign = Foreign()
        CYLJSBridgeConfig.ajaxTransport = foreign
        // [EN] The engine is uninstalled while it is still the transport (that also clears the host-mapping handler), then the transport is
        //      cleared; also when an assertion fails. Cleared the other way round, `tearDown` finds a foreign transport and leaves the handler set.
        // [CN] 引擎在仍是传输层时卸载（同时清除域名映射的 handler），然后再清除传输层；断言失败时同样如此。反过来清除的话，`tearDown` 看到的是
        //      别人的传输层，handler 会留下。
        defer {
            CYLJSBridgeNetworkEngine.uninstall()
            CYLJSBridgeConfig.ajaxTransport = nil
        }
        XCTAssertThrowsError(try CYLJSBridgeNetworkEngine.install(hostMappings: [host: "127.0.0.1"])) { error in
            XCTAssertEqual(error as? CYLJSBridgeNetworkEngineError, .anotherTransportInstalled)
        }
        XCTAssertTrue(CYLJSBridgeConfig.ajaxTransport === foreign)
        XCTAssertNil(CYLJSBridgeNetworkEngineResolver.shared.resolve(domain: host), "no mapping was taken over")
        CYLJSBridgeConfig.ajaxTransport = nil
        XCTAssertNoThrow(try CYLJSBridgeNetworkEngine.install(hostMappings: [host: "127.0.0.1"]), "free again after the other one left")
        XCTAssertNoThrow(try CYLJSBridgeNetworkEngine.install(hostMappings: [host: "127.0.0.2"]), "a second install of its own is a replace")
    }

    // [EN] FIX: [139] `CYLWebHostMapping.stop()` clears the mapping of the libcurl engine. [CN] FIX: [139] `CYLWebHostMapping.stop()` 清除 libcurl 引擎的映射。
    func testStopOfTheHostMappingClearsTheMappingOfTheEngine() throws {
        try CYLJSBridgeNetworkEngine.install(hostMappings: [host: "127.0.0.1"])
        defer { CYLJSBridgeNetworkEngine.uninstall() }
        XCTAssertEqual(CYLJSBridgeNetworkEngineResolver.shared.resolve(domain: host), ["127.0.0.1"])
        CYLWebHostMapping.stop()
        XCTAssertNil(CYLJSBridgeNetworkEngineResolver.shared.resolve(domain: host), "the engine no longer maps the host")
    }

    // [EN] Measured with CYLCURLNetworking 1.101.2: after `CYLWebHostMapping.stop()` a request to the mapped name ends as a network error; the old address is not reached
    //      from a DNS cache. Whether an open connection is reused is not measured here (the test server closes each connection); by the design of `CURLOPT_CONNECT_TO` it is not.
    // [CN] 用 CYLCURLNetworking 1.101.2 测得：`CYLWebHostMapping.stop()` 之后，向映射域名发出的请求以网络错误结束；不会通过 DNS 缓存到达旧地址。
    //      已打开的连接是否被复用在这里没有测量（测试服务器会关闭每个连接）；按 `CURLOPT_CONNECT_TO` 的设计不会复用。
    func testARequestAfterStopDoesNotReachTheOldAddress() throws {
        try CYLJSBridgeNetworkEngine.install(hostMappings: [host: "127.0.0.1"])
        defer { CYLJSBridgeNetworkEngine.uninstall() }
        let webView = showHookedPage()
        let url = "http://\(host):\(server.port)/echo"
        let before = post("a=before", to: url, in: webView)
        XCTAssertTrue(before?.hasPrefix("200:echo:POST:a=before|") == true, "the mapped name is reached before stop(): \(String(describing: before))")
        CYLWebHostMapping.stop()
        let reached = server.requests.count
        let after = post("a=after", to: url, in: webView)
        NSLog("CYLMEASURE after stop(): \(String(describing: after)) reachedServer=\(server.requests.count > reached)")
        XCTAssertTrue(after?.hasPrefix("0:") == true, "after stop() the old address is not reached: \(String(describing: after))")
        XCTAssertFalse(server.requests.contains("POST /echo|a=after"), "the old address received the request")
        // [EN] Clean-up check: nothing of the mapping is left for the next test class. [CN] 清理检查：不给下一个测试类留下任何映射。
        CYLJSBridgeNetworkEngine.uninstall()
        XCTAssertNil(CYLJSBridgeNetworkEngineResolver.shared.resolve(domain: host), "no mapping is left in the engine")
        XCTAssertNil(CYLWebHostMapping.mappingsHandler, "no handler is left in the host mapping")
        XCTAssertNil(CYLJSBridgeConfig.ajaxTransport, "no transport is left")
    }

    func testUninstallRestoresTheDefaultPath() throws {
        try CYLJSBridgeNetworkEngine.install(hostMappings: [host: "127.0.0.1"])
        XCTAssertNotNil(CYLWebHostMapping.mappingsHandler)
        CYLWebHostMapping.mappingsHandler?([host: "127.0.0.1", "other.invalid": "127.0.0.2"])
        XCTAssertEqual(CYLJSBridgeNetworkEngineResolver.shared.resolve(domain: "other.invalid"), ["127.0.0.2"],
                       "CYLWebHostMapping.setHostMappings feeds the engine")
        CYLJSBridgeNetworkEngine.uninstall()
        XCTAssertNil(CYLJSBridgeConfig.ajaxTransport)
        XCTAssertNil(CYLWebHostMapping.mappingsHandler)
        XCTAssertNil(CYLJSBridgeNetworkEngineResolver.shared.resolve(domain: host))
    }
}
