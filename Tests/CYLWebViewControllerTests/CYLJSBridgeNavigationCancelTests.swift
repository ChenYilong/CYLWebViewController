import XCTest
import WebKit
@testable import CYLWebViewController

/// [EN] FIX: [18] When another document replaces a page, the native requests of the old page are cancelled; a `#fragment` change or `pushState` keeps the document and its requests.
/// [CN] FIX: [18] 另一个文档取代页面时，旧页面的原生请求被取消；`#fragment` 变化或 `pushState` 保持原文档及其请求。
final class CYLJSBridgeNavigationCancelTests: XCTestCase {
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
        engine?.config.enableAjaxHook = false
        engine = nil
        window?.isHidden = true
        window = nil
        server.stop()
        super.tearDown()
    }

    /// [EN] A page with one request in flight (the server answers /slow after 3 s). [CN] 有一个请求在途的页面（服务器 3 秒后应答 /slow）。
    private func pageWithARequestInFlight() -> CYLWebView {
        let webView = makeWebView()
        window = UIWindow(frame: CGRect(x: 0, y: 0, width: 320, height: 480))
        window?.addSubview(webView)
        window?.isHidden = false
        engine = CYLJSBridgeEngine.injectAjaxHook(into: webView)
        webView.navigationDelegate = waiter
        loadPage(URL(string: "http://127.0.0.1:\(server.port)/page")!, in: webView, waiter: waiter)
        evaluate("window.cylDone = ''; var x = new XMLHttpRequest(); x.open('GET', '/slow'); x.onloadend = function () { window.cylDone = x.status + ':' + x.responseText; }; x.send(); 1", in: webView)
        waitUntil { (self.engine?.ajaxDispatcher?.pendingRequestCount ?? 0) == 1 }
        XCTAssertEqual(engine?.ajaxDispatcher?.pendingRequestCount, 1, "the request is in flight")
        return webView
    }

    private func waitUntil(seconds: TimeInterval = 20, _ condition: () -> Bool) {
        let deadline = Date(timeIntervalSinceNow: seconds)
        while !condition(), deadline.timeIntervalSinceNow > 0 {
            RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.1))
        }
    }

    func testAnotherDocumentCancelsTheRequestsOfTheOldPage() {
        let webView = pageWithARequestInFlight()
        loadPage(URL(string: "http://127.0.0.1:\(server.port)/page?second")!, in: webView, waiter: waiter)
        XCTAssertEqual(engine?.ajaxDispatcher?.pendingRequestCount, 0, "the new document cancelled the request of the old page (it would run for 3 s)")
    }

    func testAFragmentChangeKeepsTheRequests() {
        let webView = pageWithARequestInFlight()
        evaluate("location.hash = '#next'; 1", in: webView)
        RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.8))
        XCTAssertEqual(engine?.ajaxDispatcher?.pendingRequestCount, 1, "the same document keeps its request")
        waitUntil { (evaluate("window.cylDone", in: webView) as? String ?? "") != "" }
        XCTAssertEqual(evaluate("window.cylDone", in: webView) as? String, "200:slow", "and the page gets its answer")
    }

    func testPushStateKeepsTheRequests() {
        let webView = pageWithARequestInFlight()
        evaluate("history.pushState({}, '', '/pushed'); 1", in: webView)
        RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.8))
        XCTAssertEqual(engine?.ajaxDispatcher?.pendingRequestCount, 1, "the same document keeps its request")
        waitUntil { (evaluate("window.cylDone", in: webView) as? String ?? "") != "" }
        XCTAssertEqual(evaluate("window.cylDone", in: webView) as? String, "200:slow", "and the page gets its answer")
    }
}
