import XCTest
import WebKit
@testable import CYLWebViewController
@testable import CYLWebViewControllerNetworkEngine

/// [EN] FIX: [mixed content] An https page does not get an http address, as in a browser (loopback is exempt). The name `cyl-mixed.invalid` is not in DNS and is
///      mapped to 127.0.0.1 only in the engine's answers: it is a non-loopback http host that the transport can reach, so without the rule the request goes out.
///      The page is https (`loadHTMLString` with an https base URL).
/// [CN] FIX: [混合内容] https 页面请求不到 http 地址，与浏览器一致（回环地址例外）。`cyl-mixed.invalid` 不在 DNS 中，只在引擎的答案里映射到 127.0.0.1：
///      它是传输层能到达的非回环 http 主机，因此没有这条规则时请求会发出。页面是 https（`loadHTMLString` 加 https 的 base URL）。
final class CYLJSBridgeMixedContentTests: XCTestCase {
    private var server = CYLLocalHTTPServer()
    private var window: UIWindow?
    private var engine: CYLJSBridgeEngine?
    private let host = "cyl-mixed.invalid"
    private let waiter = CYLNavigationWaiter()

    override func setUp() {
        super.setUp()
        server = CYLLocalHTTPServer()
        XCTAssertTrue(server.start())
        XCTAssertNoThrow(try CYLJSBridgeNetworkEngine.install(hostMappings: [host: "127.0.0.1"]))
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

    private func showPage(scheme: String) -> CYLWebView {
        let webView = makeWebView()
        window = UIWindow(frame: CGRect(x: 0, y: 0, width: 320, height: 480))
        window?.addSubview(webView)
        window?.isHidden = false
        engine = CYLJSBridgeEngine.injectAjaxHook(into: webView)
        loadHTML("<html><body>mixed</body></html>", baseURL: "\(scheme)://cyl-page.test/", in: webView, waiter: waiter)
        return webView
    }

    private func send(_ method: String, _ body: String, to url: String, in webView: CYLWebView) -> String? {
        evaluate("""
        window.cylText = null; var x = new XMLHttpRequest(); x.open('\(method)', '\(url)', true);
        x.onloadend = function () { window.cylText = x.status + ':' + x.responseText; };
        x.send(\(body.isEmpty ? "null" : "'\(body)'")); 1
        """, in: webView)
        let deadline = Date(timeIntervalSinceNow: 40)
        while deadline.timeIntervalSinceNow > 0 {
            if let text = evaluate("window.cylText || ''", in: webView) as? String, !text.isEmpty { return text }
            RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.1))
        }
        return nil
    }

    func testAnHttpsPageDoesNotGetAnHttpAddress() {
        let webView = showPage(scheme: "https")
        let result = send("POST", "a=direct", to: "http://\(host):\(server.port)/echo", in: webView)
        XCTAssertTrue(result?.hasPrefix("0:") == true, "an https page cannot request an http address: \(String(describing: result))")
        XCTAssertFalse(server.requests.contains { $0.contains("a=direct") }, "the request never went out")
    }

    func testAnHttpsPageGetsAnHttpLoopbackAddress() {
        let webView = showPage(scheme: "https")
        let result = send("POST", "a=loop", to: "http://127.0.0.1:\(server.port)/echo", in: webView)
        XCTAssertTrue(result?.hasPrefix("200:echo:POST:a=loop") == true, "loopback is exempt: \(String(describing: result))")
    }

    func testAnHttpPageStillGetsAnHttpAddress() {
        let webView = showPage(scheme: "http")
        let result = send("POST", "a=http", to: "http://\(host):\(server.port)/echo", in: webView)
        XCTAssertTrue(result?.hasPrefix("200:echo:POST:a=http") == true, "control: an http page is not affected: \(String(describing: result))")
    }

    // [EN] The first hop is loopback (allowed); the 307 that carries the body goes to an http address that is not loopback: the hop is refused and the body is never sent.
    // [CN] 第一跳是回环地址（允许）；带请求体的 307 指向非回环的 http 地址：该跳被拒绝，请求体不会发出。
    func testAnHttpsPageIsNotRedirectedToAnHttpAddress() {
        server.redirectTarget = "http://\(host):\(server.port)/echo"
        let webView = showPage(scheme: "https")
        let result = send("POST", "a=hop", to: "http://127.0.0.1:\(server.port)/togo307", in: webView)
        XCTAssertTrue(result?.hasPrefix("0:") == true, "the redirect to an http address ends as a network error: \(String(describing: result))")
        XCTAssertFalse(server.requests.contains("POST /echo|a=hop"), "the body never reached the http target")
    }
}
