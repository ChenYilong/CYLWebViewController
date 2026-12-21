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
        evaluate("""
        window.cylText = null; var x = new XMLHttpRequest(); x.open('POST', '\(url)', true);
        x.onloadend = function () { window.cylText = x.status + ':' + x.responseText + '|' + (x.getResponseHeader('Content-Type') || ''); };
        x.send('\(body)'); 1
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
