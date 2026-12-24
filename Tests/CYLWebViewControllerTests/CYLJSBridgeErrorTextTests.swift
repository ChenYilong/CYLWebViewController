import XCTest
import WebKit
@testable import CYLWebViewController

/// [EN] FIX: [173] The page gets a fixed text for a network error; the full error goes to the app's own log (`ajaxHookEventHandler`).
/// [CN] FIX: [173] 页面得到固定的网络错误文本；完整错误交给 App 自己的日志（`ajaxHookEventHandler`）。
final class CYLJSBridgeErrorTextTests: XCTestCase {
    private var server = CYLLocalHTTPServer()
    private var window: UIWindow?
    private var engine: CYLJSBridgeEngine?
    private let lock = NSLock()
    private var errors = [String]()

    override func setUp() {
        super.setUp()
        server = CYLLocalHTTPServer()
        XCTAssertTrue(server.start())
        errors = []
        CYLJSBridgeConfig.ajaxHookEventHandler = { [weak self] event, info in
            guard event == .requestFailed, let self else { return }
            self.lock.lock(); self.errors.append(info["error"] as? String ?? ""); self.lock.unlock()
        }
    }

    override func tearDown() {
        CYLJSBridgeConfig.ajaxHookEventHandler = nil
        engine?.config.enableAjaxHook = false
        engine = nil
        window?.isHidden = true
        window = nil
        server.stop()
        super.tearDown()
    }

    /// [EN] The `statusText` that native code hands to the page for a request to a port nobody listens on (another origin than the page): a page script can
    ///      wrap `setProperties` and read it. [CN] 原生交给页面的 `statusText`（请求发往无人监听的端口，与页面不同源）：页面脚本可以包装 `setProperties` 读取它。
    private func statusText(header: Bool, in webView: CYLWebView) -> String? {
        evaluate("""
        window.cylText = null; var original = window._CYLJSBridgeXHR.setProperties;
        window._CYLJSBridgeXHR.setProperties = function (arg, direct) { var state = typeof arg === 'string' ? JSON.parse(arg) : arg; if (state && state.readyState === 4) { window.cylText = state.status + ':' + state.statusText; } return original.apply(this, arguments); };
        var x = new XMLHttpRequest(); x.open('GET', 'http://127.0.0.1:1/x', true);
        \(header ? "x.setRequestHeader('X-Cyl-Test', '1');" : "")
        x.send(); 1
        """, in: webView)
        let deadline = Date(timeIntervalSinceNow: 40)
        while deadline.timeIntervalSinceNow > 0 {
            if let text = evaluate("window.cylText || ''", in: webView) as? String, !text.isEmpty { return text }
            RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.1))
        }
        return nil
    }

    func testThePageGetsAFixedTextAndTheAppGetsTheFullError() {
        let webView = makeWebView()
        window = UIWindow(frame: CGRect(x: 0, y: 0, width: 320, height: 480))
        window?.addSubview(webView)
        window?.isHidden = false
        engine = CYLJSBridgeEngine.injectAjaxHook(into: webView)
        let waiter = CYLNavigationWaiter()
        webView.navigationDelegate = waiter
        loadPage(URL(string: "http://127.0.0.1:\(server.port)/page")!, in: webView, waiter: waiter)
        // [EN] A simple request (the error of the request itself) and one with a header (the error of the preflight). [CN] 简单请求（请求本身的错误）与带请求头的请求（预检的错误）。
        XCTAssertEqual(statusText(header: false, in: webView), "0:network error")
        XCTAssertEqual(statusText(header: true, in: webView), "0:network error")
        lock.lock(); let logged = errors; lock.unlock()
        XCTAssertEqual(logged.count, 2, "the app's log got both errors: \(logged)")
        XCTAssertTrue(logged.allSatisfy { !$0.isEmpty && $0 != "network error" }, "with the full system message: \(logged)")
    }
}
