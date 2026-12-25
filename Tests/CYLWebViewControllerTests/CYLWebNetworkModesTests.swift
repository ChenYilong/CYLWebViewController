import XCTest
import WebKit
@testable import CYLWebViewController

/// [EN] The three web modes of docs/Dual-Platform-Network.md: LocalProxy only, Ajax hook only, both. The mapped host
///      does not exist in DNS, so a request to it succeeds only through the local proxy.
/// [CN] docs/Dual-Platform-Network.md 的三种用法：仅 LocalProxy、仅 Ajax hook、两者同时。映射的域名在 DNS 中不存在，
///      因此只有经过本地代理的请求才能成功。
final class CYLWebNetworkModesTests: XCTestCase {
    private var server = CYLLocalHTTPServer()
    private var window: UIWindow?
    private var engine: CYLJSBridgeEngine?
    private let host = "cyl-mode.invalid"

    override func setUp() {
        super.setUp()
        server = CYLLocalHTTPServer()
        XCTAssertTrue(server.start())
    }

    override func tearDown() {
        engine?.config.enableAjaxHook = false
        engine = nil
        window?.isHidden = true
        window = nil
        CYLWebHostMapping.stop()
        server.stop()
        super.tearDown()
    }

    private func mapHost() {
        let active = expectation(description: "proxy")
        CYLWebHostMapping.setHostMappings([host: "127.0.0.1"]) { ok in
            XCTAssertTrue(ok)
            active.fulfill()
        }
        wait(for: [active], timeout: 20)
    }

    private func show(_ url: String, hook: Bool) -> CYLWebView {
        let webView = makeWebView()
        window = UIWindow(frame: CGRect(x: 0, y: 0, width: 320, height: 480))
        window?.addSubview(webView)
        window?.isHidden = false
        if hook { engine = CYLJSBridgeEngine.injectAjaxHook(into: webView) }
        let waiter = CYLNavigationWaiter()
        webView.navigationDelegate = waiter
        loadPage(URL(string: url) ?? URL(fileURLWithPath: "/"), in: webView, waiter: waiter)
        return webView
    }

    private func post(_ body: String, to url: String, in webView: CYLWebView) -> String? {
        evaluate("""
        window.cylText = null; var x = new XMLHttpRequest(); x.open('POST', '\(url)', true);
        x.onloadend = function () { window.cylText = x.status + ':' + x.responseText; }; x.send('\(body)'); 1
        """, in: webView)
        let deadline = Date(timeIntervalSinceNow: 30)
        while deadline.timeIntervalSinceNow > 0 {
            if let text = evaluate("window.cylText || ''", in: webView) as? String, !text.isEmpty { return text }
            RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.1))
        }
        return nil
    }

    func testLocalProxyOnly() throws {
        // [EN] Plain http to a mapped name does not go through the proxy before iOS 18: measured on 17.5, the page itself ends with -1003 (also on 2a9712a), so no mapped plain http page can load there. The mapped-name part
        //      is skipped by version (17.5 and 26.5 are the only versions measured); `testTheHookTakesTheRequestWhileTheProxyIsOn` covers the hook with the proxy on, on every version.
        // [CN] iOS 18 之前，发往映射域名的普通 http 不经过代理：17.5 实测页面本身以 -1003 结束（2a9712a 上同样如此），所以那里加载不了映射域名的普通 http 页面。涉及映射域名的部分按版本跳过
        //      （只测过 17.5 与 26.5）；`testTheHookTakesTheRequestWhileTheProxyIsOn` 在所有版本上覆盖代理开启时的 hook。
        if #unavailable(iOS 18) { throw XCTSkip("iOS 17: plain http to a mapped name does not go through the proxy (measured on 17.5)") }
        mapHost()
        let webView = show("http://\(host):\(server.port)/page", hook: false)
        XCTAssertEqual(post("a=proxy", to: "/echo", in: webView), "200:echo:POST:a=proxy")
        XCTAssertTrue(server.requests.contains("GET /page|"))
    }

    func testAjaxHookOnly() {
        let spy = CYLForwardingAjaxManager()
        CYLJSBridgeConfig.ajaxDelegateManager = spy
        defer { CYLJSBridgeConfig.ajaxDelegateManager = nil; spy.invalidate() }
        let webView = show("http://127.0.0.1:\(server.port)/page", hook: true)
        XCTAssertFalse(CYLWebHostMapping.isActive)
        XCTAssertEqual(post("a=hook", to: "/echo", in: webView), "200:echo:POST:a=hook")
        XCTAssertTrue(spy.sawPath("/echo"), "the app sends the request")
    }

    func testBoth() throws {
        // [EN] Plain http to a mapped name does not go through the proxy before iOS 18: measured on 17.5, the page itself ends with -1003 (also on 2a9712a), so no mapped plain http page can load there. The mapped-name part
        //      is skipped by version (17.5 and 26.5 are the only versions measured); `testTheHookTakesTheRequestWhileTheProxyIsOn` covers the hook with the proxy on, on every version.
        // [CN] iOS 18 之前，发往映射域名的普通 http 不经过代理：17.5 实测页面本身以 -1003 结束（2a9712a 上同样如此），所以那里加载不了映射域名的普通 http 页面。涉及映射域名的部分按版本跳过
        //      （只测过 17.5 与 26.5）；`testTheHookTakesTheRequestWhileTheProxyIsOn` 在所有版本上覆盖代理开启时的 hook。
        if #unavailable(iOS 18) { throw XCTSkip("iOS 17: plain http to a mapped name does not go through the proxy (measured on 17.5)") }
        mapHost()
        let webView = show("http://\(host):\(server.port)/page", hook: true)
        let spy = CYLForwardingAjaxManager()
        CYLJSBridgeConfig.ajaxDelegateManager = spy
        // [EN] The spy sends with its own session, without the proxy, so this request goes to 127.0.0.1.
        // [CN] spy 用自己的 session 发送（不经代理），因此本次请求发往 127.0.0.1。
        XCTAssertEqual(post("a=taken", to: "http://127.0.0.1:\(server.port)/echo", in: webView), "200:echo:POST:a=taken")
        XCTAssertTrue(spy.sawPath("/echo"), "the hook takes the request while the proxy is on")
        CYLJSBridgeConfig.ajaxDelegateManager = nil
        spy.invalidate()
        // [EN] The bridge's own session sends this one: the name resolves only if that session uses the proxy.
        // [CN] 这一次由桥接自己的 session 发送：只有该 session 使用代理时该域名才能解析。
        XCTAssertEqual(post("a=both", to: "/echo", in: webView), "200:echo:POST:a=both")
    }

    // [EN] The hook takes a request while the proxy is on, with the page from 127.0.0.1 (no mapped plain http page needed): runs on every version.
    // [CN] 代理开启时 hook 接管请求，页面来自 127.0.0.1（不需要映射域名的普通 http 页面）：在所有版本上运行。
    func testTheHookTakesTheRequestWhileTheProxyIsOn() {
        mapHost()
        let webView = show("http://127.0.0.1:\(server.port)/page", hook: true)
        let spy = CYLForwardingAjaxManager()
        CYLJSBridgeConfig.ajaxDelegateManager = spy
        defer { CYLJSBridgeConfig.ajaxDelegateManager = nil; spy.invalidate() }
        XCTAssertTrue(CYLWebHostMapping.isActive)
        XCTAssertEqual(post("a=taken", to: "/echo", in: webView), "200:echo:POST:a=taken")
        XCTAssertTrue(spy.sawPath("/echo"), "the hook takes the request while the proxy is on")
    }
}
