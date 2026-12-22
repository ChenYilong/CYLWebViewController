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
    private var window: UIWindow?
    private var engine: CYLJSBridgeEngine?
    private let host = "cyl-engine.invalid"

    override func setUp() {
        super.setUp()
        server = CYLLocalHTTPServer()
        XCTAssertTrue(server.start())
    }

    override func tearDown() {
        CYLJSBridgeNetworkEngine.uninstall()
        CYLJSBridgeConfig.ajaxTransport = nil
        // [EN] The engine's session uses the shared cookie storage: leave nothing for the next test. [CN] 引擎的 session 使用共享 cookie 存储：不给下一个测试留下 cookie。
        HTTPCookieStorage.shared.cookies?.filter { $0.domain.contains("cyl-engine") }.forEach { HTTPCookieStorage.shared.deleteCookie($0) }
        engine?.config.enableAjaxHook = false
        engine = nil
        window?.isHidden = true
        window = nil
        server.stop()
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
    private func send(_ method: String, _ body: String, to url: String, in webView: CYLWebView) -> String? {
        evaluate("""
        window.cylText = null; var x = new XMLHttpRequest(); x.open('\(method)', '\(url)', true);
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

    // [EN] Review of #67 (redirects): the engine follows them itself, and the page sees the final answer only, never the 3xx. A GET through a
    //      301/302/307 ends on the target; a 302 of a POST ends as a GET (the browser rule). KNOWN GAP, found by this test on 2026-12-22 and
    //      expected to fail until the engine is fixed: a POST that is answered 307 ends with status 0 (the body is not sent again), with or
    //      without a host mapping; the browser and URLSession send it again. It belongs to CYLCURLNetworking (another repository).
    // [CN] #67 评审（重定向）：引擎自己跟随重定向，页面只看到最终应答，看不到 3xx。GET 经 301/302/307 到达目标；POST 的 302 以 GET 结束（浏览器规则）。
    //      已知缺口，本测试于 2026-12-22 发现，修复引擎前预期失败：被 307 应答的 POST 以状态码 0 结束（请求体没有再次发送），有无域名映射都一样；
    //      浏览器与 URLSession 会再次发送。属于 CYLCURLNetworking（另一个仓库）。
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
        XCTExpectFailure("KNOWN GAP (CYLCURLNetworking): a POST answered 307 ends with status 0, the browser sends it again")
        let post307 = post("a=307", to: origin + "/r307", in: webView)
        XCTAssertTrue(post307?.hasPrefix("200:echo:POST:a=307|") == true, "a POST answered 307 keeps method and body: \(String(describing: post307))")
    }

    // [EN] Review of #67 (cookies): a Set-Cookie of one engine answer is sent with the next request to the same host.
    // [CN] #67 评审（cookie）：引擎某次应答的 Set-Cookie 会随下一个对同一主机的请求发出。
    func testSetCookieRoundTripsThroughTheEngine() throws {
        try CYLJSBridgeNetworkEngine.install(hostMappings: [host: "127.0.0.1"])
        let webView = showHookedPage()
        _ = send("GET", "", to: "http://\(host):\(server.port)/setc", in: webView)
        let echoed = send("GET", "", to: "http://\(host):\(server.port)/cookies", in: webView)
        XCTAssertTrue(echoed?.contains("cookies:cylDel=1") == true, "the cookie came back: \(String(describing: echoed))")
    }

    // [EN] Review of #67 (errors): a refused connection ends the request like a network error in the browser: status 0, no body.
    // [CN] #67 评审（错误）：连接被拒绝时请求像浏览器的网络错误一样结束：状态码 0、没有响应体。
    func testAConnectionErrorEndsWithStatusZero() throws {
        try CYLJSBridgeNetworkEngine.install(hostMappings: [host: "127.0.0.1"])
        let webView = showHookedPage()
        // [EN] An IP literal: no name lookup, so the refusal is immediate (a name would also go through the DNS fallback, which is slow). [CN] 用 IP 字面量：不做域名解析，拒绝立即发生（域名还会走 DNS 回退，很慢）。
        let result = post("a=refused", to: "http://127.0.0.1:1/echo", in: webView)
        XCTAssertTrue(result?.hasPrefix("0:") == true, "port 1 refuses: \(String(describing: result))")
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
        defer { CYLJSBridgeConfig.ajaxTransport = nil }
        XCTAssertThrowsError(try CYLJSBridgeNetworkEngine.install(hostMappings: [host: "127.0.0.1"])) { error in
            XCTAssertEqual(error as? CYLJSBridgeNetworkEngineError, .anotherTransportInstalled)
        }
        XCTAssertTrue(CYLJSBridgeConfig.ajaxTransport === foreign)
        XCTAssertNil(CYLJSBridgeNetworkEngineResolver.shared.resolve(domain: host), "no mapping was taken over")
        CYLJSBridgeConfig.ajaxTransport = nil
        XCTAssertNoThrow(try CYLJSBridgeNetworkEngine.install(hostMappings: [host: "127.0.0.1"]), "free again after the other one left")
        XCTAssertNoThrow(try CYLJSBridgeNetworkEngine.install(hostMappings: [host: "127.0.0.2"]), "a second install of its own is a replace")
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
