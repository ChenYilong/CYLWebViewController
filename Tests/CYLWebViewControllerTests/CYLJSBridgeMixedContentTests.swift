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

    // [EN] A `data:` frame of an https page counts as https (the page decides). A sandboxed `srcdoc` frame does not: WebKit lets it send to http, and it is not refused here. A frame
    //      with its own https address is refused by the same branch as the page itself (`frameBelongsToHTTPSPage`: scheme `https`); there is no local https server to load one into a frame.
    // [CN] https 页面中的 `data:` frame 按 https 处理（由页面决定）。带 sandbox 的 `srcdoc` frame 不是：WebKit 允许它向 http 发送，这里也不拒绝。自己有 https 地址的 frame 与页面本身走同一分支
    //      （`frameBelongsToHTTPSPage`：scheme 为 `https`）；本地没有 https 服务器，无法把这样的 frame 加载进来。
    private func frameResult(html frameHTML: String, attributes: String, srcdoc: Bool, in webView: CYLWebView) -> String? {
        let target = "http://\(host):\(server.port)/echo"
        let inner = "<script>var x = new XMLHttpRequest(); x.open('POST', '\(target)', true); x.onloadend = function () { parent.postMessage(x.status + ':' + x.responseText, '*'); }; x.send('a=frame');</script>"
        let encoded = Data(inner.utf8).base64EncodedString()
        let setup = srcdoc ? "f.srcdoc = atob('\(encoded)');" : "f.src = 'data:text/html;base64,\(encoded)';"
        let sandbox = attributes.isEmpty ? "" : "f.setAttribute('sandbox', 'allow-scripts');"
        evaluate("window.cylText = null; window.addEventListener('message', function (e) { window.cylText = String(e.data); }); var f = document.createElement('iframe'); \(sandbox) \(setup) document.body.appendChild(f); 1", in: webView)
        let deadline = Date(timeIntervalSinceNow: 40)
        while deadline.timeIntervalSinceNow > 0 {
            if let text = evaluate("window.cylText || ''", in: webView) as? String, !text.isEmpty { return text }
            RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.1))
        }
        return nil
    }

    func testASandboxedSrcdocFrameOfAnHttpsPageIsNotJudgedByItsPage() {
        let webView = showPage(scheme: "https")
        let result = frameResult(html: "", attributes: "sandbox", srcdoc: true, in: webView)
        XCTAssertTrue(result?.hasPrefix("200:echo:POST:a=frame") == true, "WebKit lets a sandboxed srcdoc frame send, the bridge does not refuse it: \(String(describing: result))")
    }

    func testADataFrameOfAnHttpsPageDoesNotGetAnHttpAddress() {
        let webView = showPage(scheme: "https")
        let result = frameResult(html: "", attributes: "", srcdoc: false, in: webView)
        XCTAssertTrue(result?.hasPrefix("0:") == true, "a data: frame of an https page is https too: \(String(describing: result))")
        XCTAssertFalse(server.requests.contains { $0.contains("a=frame") }, "the request never went out")
    }

    func testControlASandboxedFrameOfAnHttpPageStillGetsAnHttpAddress() {
        let webView = showPage(scheme: "http")
        let result = frameResult(html: "", attributes: "sandbox", srcdoc: true, in: webView)
        XCTAssertTrue(result?.hasPrefix("200:echo:POST:a=frame") == true, "a frame of an http page is not affected: \(String(describing: result))")
    }

    // [EN] An address in which Foundation sees no host is refused too (URLSession would still connect to the host).
    // [CN] Foundation 看不到主机的地址同样被拒绝（URLSession 仍会连接该主机）。
    func testAnAddressWithoutAHostThatFoundationSeesIsInsecureToo() {
        XCTAssertTrue(CYLJSBridgeXMLHttpRequest.isInsecureHTTP(URL(string: "http:/example.test/x")))
        XCTAssertTrue(CYLJSBridgeXMLHttpRequest.isInsecureHTTP(URL(string: "http:example.test/x")))
        XCTAssertTrue(CYLJSBridgeXMLHttpRequest.isInsecureHTTP(URL(string: "http://example.test/x")))
        XCTAssertFalse(CYLJSBridgeXMLHttpRequest.isInsecureHTTP(URL(string: "http://127.0.0.1/x")))
        XCTAssertFalse(CYLJSBridgeXMLHttpRequest.isInsecureHTTP(URL(string: "https://example.test/x")))
    }

    // [EN] Both refusals (the first request and a redirect hop) tell the app: `.requestFailed` with the address and the reason.
    // [CN] 两种拒绝（第一个请求与重定向的一跳）都会告知 App：带地址与原因的 `.requestFailed`。
    func testBothRefusalsReachTheAppsEventHandlerWithTheAddress() {
        let lock = NSLock()
        var events = [[String: Any]]()
        CYLJSBridgeConfig.ajaxHookEventHandler = { event, info in
            guard event == .requestFailed else { return }
            lock.lock(); events.append(info); lock.unlock()
        }
        defer { CYLJSBridgeConfig.ajaxHookEventHandler = nil }
        let webView = showPage(scheme: "https")
        _ = send("GET", "", to: "http://\(host):\(server.port)/echo", in: webView)
        server.redirectTarget = "http://\(host):\(server.port)/echo?hop"
        _ = send("POST", "a=hop", to: "http://127.0.0.1:\(server.port)/togo307", in: webView)
        lock.lock(); let urls = events.compactMap { $0["url"] as? String }; let reasons = events.compactMap { $0["error"] as? String }; lock.unlock()
        XCTAssertTrue(urls.contains { $0.hasSuffix("/echo") }, "the first request: \(urls)")
        XCTAssertTrue(urls.contains { $0.hasSuffix("/echo?hop") }, "the redirect hop: \(urls)")
        XCTAssertTrue(reasons.allSatisfy { $0.hasPrefix("blocked:") }, "\(reasons)")
    }
}
