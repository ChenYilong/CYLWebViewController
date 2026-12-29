import XCTest
import WebKit
@testable import CYLWebViewController

/// [EN] `CYLJSBridgeAjaxHookEvent.requestFinished`: a hooked request that got an answer reports its method (upper case), final address, status, size of the body given to the page and time, on the main thread; a status of
///      400 or more is an answer. A request ends in exactly one of `requestFinished` and `requestFailed`; one the page aborted reports nothing (its object is freed); a request that ran into `xhr.timeout` reports one `requestFailed`. Both end events reach the handler on the main thread.
/// [CN] `CYLJSBridgeAjaxHookEvent.requestFinished`：得到应答的 hook 请求在主线程上报它的方法（大写）、最终地址、状态码、交给页面的 body 大小与耗时；状态码不小于 400 也是应答。
///      一个请求恰好以 `requestFinished` 与 `requestFailed` 之一结束；被页面中止的请求不上报。
final class CYLJSBridgeRequestFinishedTests: XCTestCase {
    private var server = CYLLocalHTTPServer()
    private var window: UIWindow?
    private var engine: CYLJSBridgeEngine?
    private let lock = NSLock()
    private struct Recorded {
        let event: CYLJSBridgeAjaxHookEvent
        let info: [String: Any]
        let onMain: Bool
    }
    private var events: [Recorded] = []

    override func setUp() {
        super.setUp()
        server = CYLLocalHTTPServer()
        XCTAssertTrue(server.start())
        events = []
        CYLJSBridgeConfig.ajaxHookEventHandler = { [weak self] event, info in
            guard let self, event == .requestFinished || event == .requestFailed else { return }
            // [EN] The handler is global and a failure reaches it through the main queue: a request of an earlier test (another server) can end after this test began. Only requests of this test's server and of the closed port 1 count.
            // [CN] handler 是全局的，失败经主队列到达它：较早测试（另一个服务）的请求可能在本测试开始之后才结束。只计本测试的服务与关闭的 1 号端口的请求。
            let address = info["url"] as? String ?? ""
            guard address.hasPrefix("http://127.0.0.1:\(self.server.port)/") || address.hasPrefix("http://localhost:\(self.server.port)/") || address.hasPrefix("http://127.0.0.1:1/") else { return }
            self.lock.lock(); self.events.append(Recorded(event: event, info: info, onMain: Thread.isMainThread)); self.lock.unlock()
        }
    }

    override func tearDown() {
        CYLJSBridgeConfig.ajaxHookEventHandler = nil
        CYLJSBridgeConfig.ajaxMaxResponseBytes = 0
        server.releaseGate(2)
        engine?.config.enableAjaxHook = false
        engine = nil
        window?.isHidden = true
        window = nil
        server.stop()
        super.tearDown()
    }

    private var recorded: [Recorded] { lock.lock(); defer { lock.unlock() }; return events }

    private func hookedPage() -> CYLWebView {
        let webView = makeWebView()
        window = UIWindow(frame: CGRect(x: 0, y: 0, width: 320, height: 480))
        window?.addSubview(webView)
        window?.isHidden = false
        engine = CYLJSBridgeEngine.injectAjaxHook(into: webView)
        let waiter = CYLNavigationWaiter()
        webView.navigationDelegate = waiter
        loadPage(cylTestURL("http://127.0.0.1:\(server.port)/page"), in: webView, waiter: waiter)
        return webView
    }

    /// [EN] Sends a request from the page and waits until the page's own request ended. [CN] 从页面发送请求，等到页面自己的请求结束。
    private func send(_ method: String, _ path: String, in webView: WKWebView, abortAfterTheServerHasIt: Bool = false) {
        evaluate("""
        window.cylDone = 0; window.cylX = new XMLHttpRequest(); window.cylX.open('\(method)', '\(path)', true);
        window.cylX.onloadend = function () { window.cylDone = 1; };
        window.cylX.send(null); 1
        """, in: webView)
        if abortAfterTheServerHasIt {
            let deadline = Date(timeIntervalSinceNow: 40)
            while !server.requests.contains(where: { $0.contains(" \(path)") }), deadline.timeIntervalSinceNow > 0 { RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.05)) }
            evaluate("window.cylX.abort(); 1", in: webView)
        }
        let deadline = Date(timeIntervalSinceNow: 40)
        while deadline.timeIntervalSinceNow > 0 {
            if (evaluate("window.cylDone", in: webView) as? Int) == 1 { break }
            RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.1))
        }
        // [EN] The event is delivered on the main thread after the page's own end: let the queue run. [CN] 事件在页面自己的结束之后经主线程送达：让队列运行。
        RunLoop.current.run(until: Date(timeIntervalSinceNow: 1.0))
    }

    func testAnAnswerOf200ReportsMethodUrlStatusSizeAndTimeOnTheMainThread() {
        let webView = hookedPage()
        send("get", "/echo", in: webView)
        let all = recorded
        XCTAssertEqual(all.map { $0.event }, [.requestFinished], "exactly one end: \(all)")
        let info = all.first?.info ?? [:]
        XCTAssertEqual(info["method"] as? String, "GET")
        XCTAssertEqual(info["url"] as? String, "http://127.0.0.1:\(server.port)/echo")
        XCTAssertEqual(info["status"] as? Int, 200)
        XCTAssertEqual(info["size"] as? Int, "echo:GET:".utf8.count)
        XCTAssertNotNil(info["time"] as? Int)
        XCTAssertTrue((info["time"] as? Int ?? -1) >= 0)
        XCTAssertEqual(Set(info.keys), ["method", "url", "status", "size", "time"], "no headers, cookies or body")
        XCTAssertEqual(all.first?.onMain, true, "main thread")
    }

    func testAnAnswerOf404IsFinishedWithThatStatus() {
        let webView = hookedPage()
        send("GET", "/status/404", in: webView)
        XCTAssertEqual(recorded.map { $0.event }, [.requestFinished])
        XCTAssertEqual(recorded.first?.info["status"] as? Int, 404)
    }

    func testARedirectReportsTheFinalAddressAndOneEvent() {
        let webView = hookedPage()
        send("GET", "/r302", in: webView)
        XCTAssertEqual(recorded.map { $0.event }, [.requestFinished], "one event for the whole chain")
        XCTAssertEqual(recorded.first?.info["url"] as? String, "http://127.0.0.1:\(server.port)/landing", "the address after the redirect")
        XCTAssertEqual(recorded.first?.info["status"] as? Int, 200)
    }

    private var pending: Int { engine?.ajaxDispatcher?.pendingRequestCount ?? -1 }

    private func waitUntil(_ timeout: TimeInterval = 40, _ condition: () -> Bool) {
        let deadline = Date(timeIntervalSinceNow: timeout)
        while !condition(), deadline.timeIntervalSinceNow > 0 { RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.05)) }
    }

    // [EN] A request the page aborted reports nothing, and its object is freed (the dispatcher keeps it until the request ends: a leak until the page was left, before).
    // [CN] 被页面中止的请求不上报，其对象被释放（调度器在请求结束前一直持有它：此前会一直泄漏到离开页面）。
    func testARequestThePageAbortedReportsNothingAndIsFreed() {
        let webView = hookedPage()
        send("GET", "/gate", in: webView, abortAfterTheServerHasIt: true)
        server.releaseGate(2)
        waitUntil { pending == 0 }
        RunLoop.current.run(until: Date(timeIntervalSinceNow: 1.0))
        XCTAssertEqual(recorded.count, 0, "\(recorded)")
        XCTAssertEqual(pending, 0, "the aborted request is freed")
    }

    // [EN] `xhr.timeout` that runs out (the page's timer fires first: 500 ms, the native limit is at least 1 s) ends in one `requestFailed` and frees the object.
    // [CN] 到期的 `xhr.timeout`（页面计时器先触发：500 毫秒，原生限制至少 1 秒）以一次 `requestFailed` 结束并释放对象。
    func testATimeoutReportsOneFailureAndIsFreed() {
        let webView = hookedPage()
        evaluate("""
        window.cylDone = 0; window.cylX = new XMLHttpRequest(); window.cylX.open('GET', '/gate', true); window.cylX.timeout = 500;
        window.cylX.onloadend = function () { window.cylDone = 1; }; window.cylX.send(null); 1
        """, in: webView)
        waitUntil { (evaluate("window.cylDone", in: webView) as? Int) == 1 }
        waitUntil { pending == 0 && !recorded.isEmpty }
        RunLoop.current.run(until: Date(timeIntervalSinceNow: 1.0))
        XCTAssertEqual(recorded.map { $0.event }, [.requestFailed], "\(recorded)")
        XCTAssertEqual(recorded.first?.onMain, true, "the failure reaches the handler on the main thread, as the finish does")
        XCTAssertEqual(pending, 0)
    }

    // [EN] Aborted during the CORS preflight (cross-origin PUT, the OPTIONS answer is held): nothing is reported, and the object is freed.
    // [CN] 在 CORS 预检期间中止（跨源 PUT，OPTIONS 的应答被扣住）：不上报任何内容，对象被释放。
    func testAnAbortDuringThePreflightReportsNothingAndIsFreed() {
        let webView = hookedPage()
        evaluate("""
        window.cylDone = 0; window.cylX = new XMLHttpRequest(); window.cylX.open('PUT', 'http://localhost:\(server.port)/gatepf', true);
        window.cylX.onloadend = function () { window.cylDone = 1; }; window.cylX.send('x'); 1
        """, in: webView)
        waitUntil { server.requests.contains { $0.hasPrefix("OPTIONS /gatepf") } }
        XCTAssertTrue(server.requests.contains { $0.hasPrefix("OPTIONS /gatepf") }, "the preflight is on the server")
        evaluate("window.cylX.abort(); 1", in: webView)
        server.releaseGate(2)
        waitUntil { pending == 0 }
        RunLoop.current.run(until: Date(timeIntervalSinceNow: 1.0))
        XCTAssertEqual(recorded.count, 0, "\(recorded)")
        XCTAssertEqual(pending, 0)
    }

    func testAFailedRequestIsFailedNotFinished() {
        let webView = hookedPage()
        send("GET", "http://127.0.0.1:1/x", in: webView)
        XCTAssertEqual(recorded.map { $0.event }, [.requestFailed], "\(recorded)")
    }

    func testAnAnswerOverTheLimitIsFailedNotFinished() {
        CYLJSBridgeConfig.ajaxMaxResponseBytes = 100
        let webView = hookedPage()
        send("GET", "/big", in: webView)
        XCTAssertEqual(recorded.map { $0.event }, [.requestFailed], "\(recorded)")
    }
}
