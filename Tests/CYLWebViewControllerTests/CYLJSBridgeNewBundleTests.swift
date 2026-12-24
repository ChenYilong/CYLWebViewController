import XCTest
import WebKit
@testable import CYLWebViewController

/// [EN] The page half of the Ajax hook in the script bundle that the other platform worker delivers: a page that returns from the page cache gets an end for the request that
///      was cancelled when it was left, `fetch` with `keepalive` sent in `pagehide` outlives its page, an empty referrer policy sends no `Referer`, and the page sees `responseURL`
///      from state 2. These tests need that bundle (they fail with the bundle that came before it).
/// [CN] 脚本包中 Ajax hook 的页面一侧（由另一平台的 worker 交付）：从页面缓存返回的页面，对离开时被取消的请求得到结束；在 `pagehide` 中发送的带 `keepalive` 的 `fetch`
///      比页面活得更久；空的 referrer 策略不发送 `Referer`；页面从状态 2 起就能看到 `responseURL`。这些测试需要该脚本包（用此前的脚本包会失败）。
final class CYLJSBridgeNewBundleTests: XCTestCase {
    private let waiter = CYLNavigationWaiter()
    private var server = CYLLocalHTTPServer()
    private var window: UIWindow?
    private var engine: CYLJSBridgeEngine?

    override func setUp() {
        super.setUp()
        server = CYLLocalHTTPServer()
        XCTAssertTrue(server.start())
    }

    override func tearDown() {
        server.releaseGate(4)
        engine?.config.enableAjaxHook = false
        engine = nil
        window?.isHidden = true
        window = nil
        server.stop()
        super.tearDown()
    }

    private func hookedView() -> CYLWebView {
        let webView = makeWebView()
        window = UIWindow(frame: CGRect(x: 0, y: 0, width: 320, height: 480))
        window?.addSubview(webView)
        window?.isHidden = false
        engine = CYLJSBridgeEngine.injectAjaxHook(into: webView)
        webView.navigationDelegate = waiter
        return webView
    }

    private func waitUntil(seconds: TimeInterval = 30, _ condition: () -> Bool) {
        let deadline = Date(timeIntervalSinceNow: seconds)
        while !condition(), deadline.timeIntervalSinceNow > 0 {
            RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.1))
        }
    }

    // [EN] A request in flight, a second page, Back: the request that was cancelled when the first page was left ends with an `error` event.
    // [CN] 请求在途、加载第二个页面、后退：离开第一个页面时被取消的请求以 `error` 事件结束。
    func testARequestCancelledWhenThePageWasLeftEndsWithAnErrorAfterBack() {
        let webView = hookedView()
        loadPage(URL(string: "http://127.0.0.1:\(server.port)/page")!, in: webView, waiter: waiter)
        evaluate("window.cylDone = ''; var x = new XMLHttpRequest(); x.open('GET', '/gate'); x.addEventListener('error', function () { window.cylDone = 'error:' + x.status; }); x.send(); 1", in: webView)
        waitUntil { (self.engine?.ajaxDispatcher?.pendingRequestCount ?? 0) == 1 }
        loadPage(URL(string: "http://127.0.0.1:\(server.port)/page?second")!, in: webView, waiter: waiter)
        webView.goBack()
        waitUntil(seconds: 60) { webView.url?.query == nil && !webView.isLoading }
        waitUntil { (evaluate("window.cylDone", in: webView) as? String ?? "") != "" }
        XCTAssertEqual(evaluate("window.cylDone", in: webView) as? String, "error:0", "the restored page got the end of its cancelled request")
    }

    // [EN] `fetch` with `keepalive`, sent while the page is being left (`pagehide`), reaches the server after the next page is shown.
    // [CN] 在离开页面时（`pagehide`）发送的带 `keepalive` 的 `fetch`，在下一个页面显示之后到达服务器。
    func testAKeepaliveFetchSentInPagehideReachesTheServer() {
        let webView = hookedView()
        loadPage(URL(string: "http://127.0.0.1:\(server.port)/page")!, in: webView, waiter: waiter)
        evaluate("window.addEventListener('pagehide', function () { fetch('/echo', { method: 'POST', body: 'a=kept', keepalive: true }); }); 1", in: webView)
        loadPage(URL(string: "http://127.0.0.1:\(server.port)/page?second")!, in: webView, waiter: waiter)
        waitUntil { self.server.requests.contains("POST /echo|a=kept") }
        XCTAssertTrue(server.requests.contains("POST /echo|a=kept"), "the request outlived its page: \(server.requests)")
    }

    // [EN] A page whose referrer policy is `no-referrer` sends no `Referer`, also after a redirect; without the policy the header is there.
    // [CN] referrer 策略为 `no-referrer` 的页面不发送 `Referer`，重定向之后也不发送；没有该策略时有这个头。
    func testAnEmptyReferrerPolicySendsNoReferer() {
        for (policy, expectsReferer) in [("no-referrer", false), ("", true)] {
            server.redirectTarget = "http://127.0.0.1:\(server.port)/echo?policy=\(policy.isEmpty ? "none" : policy)"
            let webView = hookedView()
            let meta = policy.isEmpty ? "" : "<meta name='referrer' content='\(policy)'>"
            loadHTML("<html><head>\(meta)</head><body>x</body></html>", baseURL: "http://127.0.0.1:\(server.port)/dir/page", in: webView, waiter: waiter)
            evaluate("window.cylDone = ''; var x = new XMLHttpRequest(); x.open('GET', '/togo'); x.onloadend = function () { window.cylDone = x.status + ':' + x.responseText; }; x.send(); 1", in: webView)
            waitUntil { (evaluate("window.cylDone", in: webView) as? String ?? "") != "" }
            let head = server.heads.last { $0.hasPrefix("GET /echo?policy=") } ?? ""
            XCTAssertFalse(head.isEmpty, "the request reached the server (policy '\(policy)')")
            XCTAssertEqual(head.lowercased().contains("\r\nreferer:"), expectsReferer, "policy '\(policy)': \(head)")
            window?.isHidden = true
        }
    }

    // [EN] The page reads `responseURL` from state 2 on: the address after the redirect, without fragment.
    // [CN] 页面从状态 2 起就能读到 `responseURL`：重定向之后的地址，不含 fragment。
    func testThePageSeesTheResponseURLFromState2() {
        server.redirectTarget = "http://127.0.0.1:\(server.port)/big?a=1#frag"
        let webView = hookedView()
        loadPage(URL(string: "http://127.0.0.1:\(server.port)/page")!, in: webView, waiter: waiter)
        evaluate("window.cylSeen = []; var x = new XMLHttpRequest(); x.open('GET', '/togo'); x.onreadystatechange = function () { window.cylSeen.push(x.readyState + ':' + x.responseURL); }; x.send(); 1", in: webView)
        waitUntil { (evaluate("window.cylSeen.join('|')", in: webView) as? String ?? "").contains("4:") }
        let seen = (evaluate("window.cylSeen.join('|')", in: webView) as? String ?? "").split(separator: "|").map(String.init)
        let expected = "http://127.0.0.1:\(server.port)/big?a=1"
        XCTAssertTrue(seen.contains("2:" + expected), "state 2: \(seen)")
        XCTAssertTrue(seen.contains("4:" + expected), "state 4: \(seen)")
    }
}
