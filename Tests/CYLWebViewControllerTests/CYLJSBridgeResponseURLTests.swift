import XCTest
import WebKit
@testable import CYLWebViewController

/// [EN] The native states 2 and 3 carry `responseURL` like state 4: the address after the redirects, without fragment and user info; "" after an error.
///      The tests read what native code sends (a wrapped `setProperties`), not the page's `responseURL`, because the page script of this commit ignores the field at 2 and 3 (the new script bundle reads it).
/// [CN] 原生的状态 2 与 3 和状态 4 一样带 `responseURL`：重定向之后的地址，不含 fragment 与用户信息；出错后为 ""。
///      测试读取原生发送的内容（包装后的 `setProperties`），而不是页面的 `responseURL`，因为本提交时的页面脚本在状态 2、3 忽略该字段（新的脚本包才会读取）。
final class CYLJSBridgeResponseURLTests: XCTestCase {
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

    /// [EN] Runs one request and returns "state:responseURL" for every native state, in order. [CN] 发出一个请求，按顺序返回每个原生状态的 "state:responseURL"。
    private func states(of path: String, in webView: CYLWebView) -> [String] {
        evaluate("""
        window.cylStates = []; window.cylEnded = false; var original = window._CYLJSBridgeXHR.setProperties;
        window._CYLJSBridgeXHR.setProperties = function (arg, direct) { var s = typeof arg === 'string' ? JSON.parse(arg) : arg; if (s && s.readyState) { window.cylStates.push(s.readyState + ':' + (s.responseURL === undefined ? '-' : s.responseURL)); if (s.readyState === 4) { window.cylEnded = true; } } return original.apply(this, arguments); };
        var x = new XMLHttpRequest(); x.open('GET', '\(path)', true); x.send(); 1
        """, in: webView)
        let deadline = Date(timeIntervalSinceNow: 40)
        while deadline.timeIntervalSinceNow > 0 {
            if evaluate("window.cylEnded", in: webView) as? Bool == true { break }
            RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.1))
        }
        return (evaluate("window.cylStates.join('|')", in: webView) as? String ?? "").split(separator: "|").map(String.init)
    }

    private func loaded() -> CYLWebView {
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

    func testStates2And3CarryTheAddressAfterTheRedirectWithoutFragment() {
        let webView = loaded()
        server.redirectTarget = "http://u:p@127.0.0.1:\(server.port)/big?a=1#frag"
        let list = states(of: "/togo", in: webView)
        let expected = "http://127.0.0.1:\(server.port)/big?a=1"
        XCTAssertTrue(list.contains("2:" + expected), "state 2 has it: \(list)")
        XCTAssertTrue(list.contains("3:" + expected), "state 3 has it: \(list)")
        XCTAssertTrue(list.contains("4:" + expected), "state 4 has it: \(list)")
        XCTAssertTrue(list.filter { $0.first.map { "234".contains($0) } ?? false }.allSatisfy { $0.hasSuffix(expected) }, "every state from 2 on: \(list)")
    }

    func testARequestThatEndsInAnErrorSendsAnEmptyAddress() {
        let webView = loaded()
        let list = states(of: "http://127.0.0.1:1/x", in: webView)
        XCTAssertEqual(list.last, "4:", "the final state of a network error: \(list)")
        XCTAssertFalse(list.contains { $0.hasPrefix("2:") || $0.hasPrefix("3:") }, "no answer, no state 2 or 3: \(list)")
    }
}
