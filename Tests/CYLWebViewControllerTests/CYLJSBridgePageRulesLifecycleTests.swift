import XCTest
import WebKit
@testable import CYLWebViewController

/// [EN] The hook state of the page on screen while another address is asked for: the rules of the new address apply only when that load really starts, and the page on screen gets its own rules back when the load ends
///      without a commit.
/// [CN] 屏幕上页面的 hook 状态，在请求另一个地址期间：新地址的规则只在那次加载真正开始时才应用，加载没有提交就结束时，屏幕上的页面取回它自己的规则。
final class CYLJSBridgePageRulesLifecycleTests: XCTestCase {
    private var server = CYLLocalHTTPServer()
    private var engine: CYLJSBridgeEngine?
    private let waiter = CYLNavigationWaiter()

    /// [EN] The app's delegate: cancels `weixin://` and reports a failed load. [CN] App 的 delegate：取消 `weixin://`，并报告加载失败。
    private final class AppDelegate: NSObject, WKNavigationDelegate {
        var failed: XCTestExpectation?
        var decided = 0
        func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction, decisionHandler: @escaping @MainActor (WKNavigationActionPolicy) -> Void) {
            decided += 1
            decisionHandler(navigationAction.request.url?.scheme == "weixin" ? .cancel : .allow)
        }
        func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
            failed?.fulfill(); failed = nil
        }
    }

    override func setUp() {
        super.setUp()
        server = CYLLocalHTTPServer()
        XCTAssertTrue(server.start())
    }

    override func tearDown() {
        CYLJSBridgeConfig.ajaxHookIncludedPageRules = ["*"]
        CYLJSBridgeConfig.ajaxHookExcludedPageRules = []
        engine?.config.enableAjaxHook = false
        engine = nil
        server.stop()
        super.tearDown()
    }

    private func showHookedPage() -> CYLWebView {
        let webView = makeWebView()
        showInWindow(webView)
        engine = CYLJSBridgeEngine.injectAjaxHook(into: webView)
        webView.navigationDelegate = waiter
        loadPage(URL(string: "http://127.0.0.1:\(server.port)/page")!, in: webView, waiter: waiter)
        return webView
    }

    private func settle(_ seconds: TimeInterval = 1.5) {
        let done = expectation(description: "settle")
        DispatchQueue.main.asyncAfter(deadline: .now() + seconds) { done.fulfill() }
        wait(for: [done], timeout: seconds + 30)
    }

    // [EN] A white list holds the page; a link to `weixin://` that the app's delegate cancels does not change the hook state of the page on screen. Before, the rules of the `weixin://` address were applied first
    //      and the page was left with the hook off.
    // [CN] 白名单包含该页面；App 的 delegate 取消 `weixin://` 链接，屏幕上页面的 hook 状态不变。此前先应用了 `weixin://` 地址的规则，页面被留在 hook 关闭的状态。
    func testACancelledLinkLeavesTheHookStateOfThePageOnScreen() {
        CYLJSBridgeConfig.ajaxHookIncludedPageRules = ["http://127.0.0.1:\(server.port)"]
        let webView = showHookedPage()
        XCTAssertEqual(engine?.config.isAjaxHookActive, true, "the page is on the white list")
        let app = AppDelegate()
        webView.navigationDelegate = app
        webView.load(URLRequest(url: URL(string: "weixin://dl/business")!))
        settle()
        XCTAssertEqual(app.decided, 1, "the app's delegate decided")
        XCTAssertEqual(engine?.config.isAjaxHookActive, true, "a cancelled link does not switch the hook")
    }

    // [EN] The black list names the address of a load that fails (a closed port); the page on screen gets the hook back when the load has failed. Before, the hook stayed off.
    // [CN] 黑名单包含一次失败加载（关闭的端口）的地址；加载失败后，屏幕上的页面恢复 hook。此前 hook 一直关闭。
    func testAFailedLoadGivesThePageOnScreenItsOwnRulesBack() {
        let dead = CYLLocalHTTPServer()
        XCTAssertTrue(dead.start())
        let closedPort = dead.port
        dead.stop()
        CYLJSBridgeConfig.ajaxHookExcludedPageRules = ["http://127.0.0.1:\(closedPort)"]
        let webView = showHookedPage()
        XCTAssertEqual(engine?.config.isAjaxHookActive, true)
        let app = AppDelegate()
        app.failed = expectation(description: "load failed")
        webView.navigationDelegate = app
        webView.load(URLRequest(url: URL(string: "http://127.0.0.1:\(closedPort)/")!))
        wait(for: [app.failed!], timeout: 60)
        settle(0.5)
        XCTAssertEqual(engine?.config.isAjaxHookActive, true, "the load failed: the page on screen has its own rules again")
    }
}
