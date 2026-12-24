import WebKit
import XCTest
@testable import CYLWebViewController

/// [EN] Hands out the frame of the message a page posts. [CN] 交出页面所发消息的 frame。
private final class CYLFrameCatcher: NSObject, WKScriptMessageHandler {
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

private final class LockedFlags: @unchecked Sendable {
    private let lock = NSLock()
    private var stored = [Bool]()
    func add(_ value: Bool) { lock.lock(); stored.append(value); lock.unlock() }
    var values: [Bool] { lock.lock(); defer { lock.unlock() }; return stored }
}
