import WebKit
import XCTest
@testable import CYLWebViewController

/// [EN] Hands out the frame of the message a page posts. [CN] 交出页面所发消息的 frame。
final class CYLFrameCatcher: NSObject, WKScriptMessageHandler {
    var frame: WKFrameInfo?
    func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage) {
        frame = message.frameInfo
    }
}

/// [EN] The frame's address is read on the main thread, also when an answer is sent from another thread (a network callback).
/// [CN] frame 的地址在主线程读取，即使应答是从其他线程（网络回调）发出的。
final class CYLJSBridgeJSExecutorThreadTests: XCTestCase {
    private let waiter = CYLNavigationWaiter()

    override func tearDown() {
        CYLJSBridgeJSExecutor.onFrameAddressRead = nil
        super.tearDown()
    }

    func testTheFramesAddressIsReadOnTheMainThreadWhenAnAnswerComesFromAnotherThread() throws {
        let catcher = CYLFrameCatcher()
        let configuration = cylTestConfiguration()
        configuration.userContentController.add(catcher, name: "catch")
        let webView = WKWebView(frame: CGRect(x: 0, y: 0, width: 320, height: 480), configuration: configuration)
        showInWindow(webView)
        loadHTML("<html><body><script>window.webkit.messageHandlers.catch.postMessage(1)</script></body></html>", baseURL: "http://cyl-thread.test/", in: webView, waiter: waiter)
        wait(for: [XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in catcher.frame != nil }, object: nil)], timeout: 30)
        let frame = try XCTUnwrap(catcher.frame)

        let readOnMain = LockedFlags()
        CYLJSBridgeJSExecutor.onFrameAddressRead = { readOnMain.add($0) }
        let done = expectation(description: "evaluated")
        DispatchQueue.global().async {
            CYLJSBridgeJSExecutor.evaluateJavaScript("1", in: webView, frame: frame, origin: "http://cyl-thread.test") { value, error in
                XCTAssertNil(error, "\(String(describing: error))")
                XCTAssertEqual(value as? Int, 1)
                done.fulfill()
            }
        }
        wait(for: [done], timeout: 30)
        XCTAssertEqual(readOnMain.values, [true], "the address was read once, on the main thread")
    }
}

extension CYLJSBridgeJSExecutorThreadTests {
    // [EN] FIX: [162] An answer for a frame without an origin runs only while the frame still shows the address it had at the call: a frame that
    //      went to another site meanwhile gets nothing.
    // [CN] FIX: [162] 给没有源的 frame 的应答，只在该 frame 仍显示调用时的地址时才执行：期间跳转到其他站点的 frame 什么也得不到。
    func testAnAnswerForAFrameWithoutAnOriginDoesNotRunInAFrameThatMovedOn() throws {
        let catcher = CYLFrameCatcher()
        let configuration = cylTestConfiguration()
        configuration.userContentController.add(catcher, name: "catch")
        let webView = WKWebView(frame: CGRect(x: 0, y: 0, width: 320, height: 480), configuration: configuration)
        showInWindow(webView)
        let html = """
        <html><body><script>window.cylLoads = 0;</script>
        <iframe id='f' sandbox='allow-scripts' onload='window.cylLoads++' srcdoc="<script>window.webkit.messageHandlers.catch.postMessage(1)</script>"></iframe>
        </body></html>
        """
        loadHTML(html, baseURL: "http://cyl-null.test/", in: webView, waiter: waiter)
        wait(for: [XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in catcher.frame != nil }, object: nil)], timeout: 30)
        let frame = try XCTUnwrap(catcher.frame)

        func run() -> Any? {
            let done = expectation(description: "evaluated")
            var result: Any?
            CYLJSBridgeJSExecutor.evaluateJavaScript("1", in: webView, frame: frame, origin: "null") { value, _ in result = value; done.fulfill() }
            wait(for: [done], timeout: 30)
            return result
        }
        XCTAssertEqual(run() as? Int, 1, "the frame still shows what it showed at the call")

        // [EN] The frame goes to another document (a `data:` address, no network needed; `srcdoc` goes first, it wins over `src`). [CN] frame 跳转到另一个文档（`data:` 地址，不需要网络）。
        webView.evaluateJavaScript("var f = document.getElementById('f'); f.removeAttribute('srcdoc'); f.src = 'data:text/html,<p>other</p>'; 1", completionHandler: nil)
        let deadline = Date(timeIntervalSinceNow: 30)
        while Date() < deadline, (evaluate("window.cylLoads", in: webView) as? Int ?? 0) < 2 {
            RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.2))
        }
        XCTAssertNil(run() as? Int, "the answer does not run in a frame that moved on")
    }
}

private final class LockedFlags: @unchecked Sendable {
    private let lock = NSLock()
    private var stored = [Bool]()
    func add(_ value: Bool) { lock.lock(); stored.append(value); lock.unlock() }
    var values: [Bool] { lock.lock(); defer { lock.unlock() }; return stored }
}
