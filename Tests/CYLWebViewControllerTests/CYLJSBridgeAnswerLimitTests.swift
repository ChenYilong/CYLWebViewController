import XCTest
import WebKit
@testable import CYLWebViewController
@testable import CYLWebViewControllerNetworkEngine

/// [EN] FIX: [19] `CYLJSBridgeConfig.ajaxMaxResponseBytes`: an answer body over the limit ends the request with status 0 and an error, on every transport and for synchronous requests.
/// [CN] FIX: [19] `CYLJSBridgeConfig.ajaxMaxResponseBytes`：超过上限的应答体以状态 0 和错误结束请求，对所有传输层和同步请求都有效。
final class CYLJSBridgeAnswerLimitTests: XCTestCase {
    private var server = CYLLocalHTTPServer()
    private var window: UIWindow?
    private var engine: CYLJSBridgeEngine?

    override func setUp() {
        super.setUp()
        server = CYLLocalHTTPServer()
        XCTAssertTrue(server.start())
    }

    override func tearDown() {
        CYLJSBridgeConfig.ajaxMaxResponseBytes = 0
        CYLJSBridgeNetworkEngine.uninstall()
        CYLJSBridgeConfig.ajaxTransport = nil
        engine?.config.enableAjaxHook = false
        engine = nil
        window?.isHidden = true
        window = nil
        server.stop()
        super.tearDown()
    }

    private func showPage() -> CYLWebView {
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

    /// [EN] "status:length" of a GET, asynchronous or synchronous. [CN] GET 的 "状态码:长度"，异步或同步。
    private func get(_ path: String, async: Bool = true, in webView: CYLWebView) -> String? {
        evaluate("""
        window.cylText = null; var x = new XMLHttpRequest(); x.open('GET', 'http://127.0.0.1:\(server.port)\(path)', \(async));
        function done() { window.cylText = x.status + ':' + (x.responseText || '').length; }
        x.onloadend = done;
        try { x.send(); \(async ? "" : "done();") } catch (e) { window.cylText = 'threw:' + (x.status || 0); } 1
        """, in: webView)
        let deadline = Date(timeIntervalSinceNow: 40)
        while deadline.timeIntervalSinceNow > 0 {
            if let text = evaluate("window.cylText || ''", in: webView) as? String, !text.isEmpty { return text }
            RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.1))
        }
        return nil
    }

    func testTheDefaultLimitIsPositiveAndASetValueWins() {
        XCTAssertGreaterThan(CYLJSBridgeConfig.effectiveAjaxMaxResponseBytes, 0)
        CYLJSBridgeConfig.ajaxMaxResponseBytes = 1234
        XCTAssertEqual(CYLJSBridgeConfig.effectiveAjaxMaxResponseBytes, 1234)
    }

    func testAnAnswerOverTheLimitEndsWithStatusZero() {
        let webView = showPage()
        XCTAssertEqual(get("/big", in: webView), "200:300000", "without a limit the 300 000 bytes come through")
        CYLJSBridgeConfig.ajaxMaxResponseBytes = 100_000
        XCTAssertEqual(get("/big", in: webView), "0:0", "over the limit: status 0, no body")
        XCTAssertEqual(get("/landing", in: webView), "200:\("landing:GET:".count)", "a small answer is not affected")
    }

    func testASynchronousRequestIsLimitedToo() {
        let webView = showPage()
        XCTAssertEqual(get("/big", async: false, in: webView), "200:300000", "without a limit the synchronous request gets the 300 000 bytes")
        CYLJSBridgeConfig.ajaxMaxResponseBytes = 100_000
        let result = get("/big", async: false, in: webView)
        XCTAssertTrue(result == "0:0" || result?.hasPrefix("threw:") == true, "the synchronous request ends as a network error: \(String(describing: result))")
    }

    func testTheLibcurlEngineIsLimitedToo() throws {
        try CYLJSBridgeNetworkEngine.install(hostMappings: [:])
        let webView = showPage()
        XCTAssertEqual(get("/big", in: webView), "200:300000", "without a limit the 300 000 bytes come through the engine")
        CYLJSBridgeConfig.ajaxMaxResponseBytes = 100_000
        XCTAssertEqual(get("/big", in: webView), "0:0", "over the limit: status 0, no body")
    }
}
