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
        server.releaseGate(4)
        window?.isHidden = true
        window = nil
        server.stop()
        super.tearDown()
    }

    /// [EN] A page with one request in flight (the server answers /gate when the test releases it). [CN] 有一个请求在途的页面（服务器在测试放行 /gate 时才应答）。
    private func pageWithARequestInFlight() -> CYLWebView {
        let webView = makeWebView()
        window = UIWindow(frame: CGRect(x: 0, y: 0, width: 320, height: 480))
        window?.addSubview(webView)
        window?.isHidden = false
        engine = CYLJSBridgeEngine.injectAjaxHook(into: webView)
        webView.navigationDelegate = waiter
        loadPage(URL(string: "http://127.0.0.1:\(server.port)/page")!, in: webView, waiter: waiter)
        evaluate("window.cylDone = ''; var x = new XMLHttpRequest(); x.open('GET', '/gate'); x.onloadend = function () { window.cylDone = x.status + ':' + x.responseText; }; x.send(); 1", in: webView)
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
        XCTAssertEqual(engine?.ajaxDispatcher?.pendingRequestCount, 0, "the new document cancelled the request of the old page (the gate is still closed)")
    }

    func testAFragmentChangeKeepsTheRequests() {
        let webView = pageWithARequestInFlight()
        evaluate("location.hash = '#next'; 1", in: webView)
        RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.8))
        XCTAssertEqual(engine?.ajaxDispatcher?.pendingRequestCount, 1, "the same document keeps its request")
        server.releaseGate()
        waitUntil { (evaluate("window.cylDone", in: webView) as? String ?? "") != "" }
        XCTAssertEqual(evaluate("window.cylDone", in: webView) as? String, "200:gate", "and the page gets its answer")
    }

    func testPushStateKeepsTheRequests() {
        let webView = pageWithARequestInFlight()
        evaluate("history.pushState({}, '', '/pushed'); 1", in: webView)
        RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.8))
        XCTAssertEqual(engine?.ajaxDispatcher?.pendingRequestCount, 1, "the same document keeps its request")
        server.releaseGate()
        waitUntil { (evaluate("window.cylDone", in: webView) as? String ?? "") != "" }
        XCTAssertEqual(evaluate("window.cylDone", in: webView) as? String, "200:gate", "and the page gets its answer")
    }

    // [EN] A `keepalive` request (the page script sends `keepalive` with `open`) outlives its page; any other request does not. Sent as direct messages.
    // [CN] `keepalive` 请求（页面脚本随 `open` 发送 `keepalive`）比页面活得更久；其他请求不会。以直接消息发送。
    func testAKeepaliveRequestIsNotCancelledWhenANewDocumentCommits() throws {
        let webView = pageWithARequestInFlight()
        let dispatcher = try XCTUnwrap(engine?.ajaxDispatcher)
        let url = "http://127.0.0.1:\(server.port)/gate"
        for (id, keepalive) in [(901, true), (902, false)] {
            let params: [String: Any] = ["id": NSNumber(value: id), "method": "GET", "url": url, "async": true, "keepalive": keepalive]
            dispatcher.open(try XCTUnwrap(engine), params: params, responseCallback: nil)
            dispatcher.send(try XCTUnwrap(engine), params: ["id": NSNumber(value: id)], responseCallback: nil)
        }
        XCTAssertEqual(dispatcher.pendingRequestCount, 3)
        loadPage(URL(string: "http://127.0.0.1:\(server.port)/page?second")!, in: webView, waiter: waiter)
        XCTAssertEqual(dispatcher.pendingRequestCount, 1, "only the keepalive request is left (the page's own request and the other direct one are cancelled)")
    }

    // [EN] The page script sends `abort` on `pageshow` for every open request; an id that this side does not know (it was cancelled and forgotten) does nothing, and the
    //      requests that it does know go on and are answered normally. [CN] 页面脚本在 `pageshow` 时对每个未结束的请求发送 `abort`；本侧不认识的 id（已被取消并忘记）什么也不做，认识的请求照常继续并得到应答。
    func testAbortForAnIdThatIsNotKnownDoesNothing() throws {
        let webView = pageWithARequestInFlight()
        let dispatcher = try XCTUnwrap(engine?.ajaxDispatcher)
        let engine = try XCTUnwrap(self.engine)
        dispatcher.abort(engine, params: ["id": NSNumber(value: 987_654_321)], responseCallback: nil)
        dispatcher.abort(engine, params: ["id": NSNumber(value: 987_654_321), CYLJSBridgeEngine.frameOriginKey: "null"], responseCallback: nil)
        dispatcher.abort(engine, params: nil, responseCallback: nil)
        XCTAssertEqual(dispatcher.pendingRequestCount, 1, "the known request is untouched")
        server.releaseGate()
        waitUntil { (evaluate("window.cylDone", in: webView) as? String ?? "") != "" }
        XCTAssertEqual(evaluate("window.cylDone", in: webView) as? String, "200:gate", "and it is answered normally")
    }
}
