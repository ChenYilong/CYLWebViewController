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
        func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation?, withError error: Error) {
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
        loadPage(cylTestURL("http://127.0.0.1:\(server.port)/page"), in: webView, waiter: waiter)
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
        let failed = expectation(description: "load failed")
        app.failed = failed
        webView.navigationDelegate = app
        webView.load(URLRequest(url: cylTestURL("http://127.0.0.1:\(closedPort)/")))
        wait(for: [failed], timeout: 60)
        settle(0.5)
        XCTAssertEqual(engine?.config.isAjaxHookActive, true, "the load failed: the page on screen has its own rules again")
        XCTAssertEqual(scriptForTheNextDocument(of: webView), "window.CYLJSBridgeConfig.enableAjaxHook(1, 1)", "the script for the next document is the rules of the page on screen again (a frame added later gets them)")
    }

    // [EN] The same when the address that fails is reached through a redirect (the redirect asks the app's delegate again, so the count of allowed actions has moved by the time the load fails): the script for the next
    //      document is the rules of the page on screen again. Before, it stayed the rules of the closed port (hook off) for the iframes that the page adds later.
    // [CN] 失败的地址经由重定向到达时同样如此（重定向会再次询问 App 的 delegate，所以加载失败时允许动作的计数已经移动）：给下一个文档的脚本重新是屏幕上页面的规则。此前它一直是关闭端口的规则（hook 关闭），
    //      页面之后添加的 iframe 会得到它。
    func testAFailedLoadAfterARedirectGivesTheNextDocumentTheRulesOfThePageOnScreen() {
        let dead = CYLLocalHTTPServer()
        XCTAssertTrue(dead.start())
        let closedPort = dead.port
        dead.stop()
        CYLJSBridgeConfig.ajaxHookExcludedPageRules = ["http://127.0.0.1:\(closedPort)"]
        let webView = showHookedPage()
        XCTAssertEqual(engine?.config.isAjaxHookActive, true)
        server.redirectOrigin = "http://127.0.0.1:\(closedPort)"
        let app = AppDelegate()
        let failed = expectation(description: "load failed")
        app.failed = failed
        webView.navigationDelegate = app
        webView.load(URLRequest(url: cylTestURL("http://127.0.0.1:\(server.port)/rauth")))
        wait(for: [failed], timeout: 60)
        settle(0.5)
        XCTAssertEqual(engine?.config.isAjaxHookActive, true, "the page on screen is untouched")
        XCTAssertEqual(scriptForTheNextDocument(of: webView), "window.CYLJSBridgeConfig.enableAjaxHook(1, 1)")
    }
    // MARK: - [EN] the page on screen is switched when a page commits, not when a navigation starts [CN] 页面提交时才切换屏幕上的页面，而不是导航开始时

    /// [EN] The page records every live switch of the Ajax hook that reaches it (`enableAjaxHook(...)` called by the app's script). [CN] 页面记录到达它的每一次 Ajax hook 即时切换（App 的脚本调用 `enableAjaxHook(...)`）。
    private func recordSwitches(in webView: WKWebView) {
        evaluate("""
        window.cylCalls = [];
        (function () { var c = window.CYLJSBridgeConfig, o = c.enableAjaxHook; c.enableAjaxHook = function () { window.cylCalls.push([].slice.call(arguments).join(',')); return o.apply(this, arguments); }; })(); 1
        """, in: webView)
    }

    private func switches(in webView: WKWebView) -> [String]? {
        (evaluate("window.cylCalls ? JSON.stringify(window.cylCalls) : ''", in: webView) as? String).flatMap { $0.isEmpty ? nil : (try? JSONSerialization.jsonObject(with: Data($0.utf8))) as? [String] }
    }

    /// [EN] The script that the next document runs at its start (the last `enableAjaxHook` script of the user content controller). [CN] 下一个文档开始时运行的脚本（用户内容控制器中的 `enableAjaxHook` 脚本）。
    private func scriptForTheNextDocument(of webView: WKWebView) -> String? {
        webView.configuration.userContentController.userScripts.map { $0.source }.last { $0.hasPrefix("window.CYLJSBridgeConfig.enableAjaxHook(") }
    }

    // [EN] A `tel:` link on a page the hook works for: the app's delegate allows it, the web view cannot open it, no page commits. The page on screen gets no switch at all, and the script for the next
    //      document is the rules of the page on screen again when the load has ended. Before, the rules of `tel:` (outside the white list) were applied to the page on screen first.
    // [CN] 在 hook 生效的页面上点击 `tel:` 链接：App 的 delegate 允许，web view 打不开，没有页面提交。屏幕上的页面完全没有收到切换，加载结束时给下一个文档的脚本重新是屏幕上页面的规则。
    //      此前先把 `tel:`（不在白名单内）的规则应用到了屏幕上的页面。
    func testATelLinkOnAnIncludedPageDoesNotSwitchThePageOnScreen() {
        CYLJSBridgeConfig.ajaxHookIncludedPageRules = ["http://127.0.0.1:\(server.port)"]
        let webView = showHookedPage()
        XCTAssertEqual(engine?.config.isAjaxHookActive, true)
        recordSwitches(in: webView)
        let app = AppDelegate()
        webView.navigationDelegate = app
        webView.load(URLRequest(url: URL(string: "tel:+15551234567")!))
        settle(3)
        XCTAssertEqual(switches(in: webView), [], "the page on screen was not told anything")
        XCTAssertEqual(engine?.config.isAjaxHookActive, true)
        XCTAssertEqual(scriptForTheNextDocument(of: webView), "window.CYLJSBridgeConfig.enableAjaxHook(1, 1)", "the next document gets the rules of the page on screen again")
    }

    // [EN] The same on a page the hook is off for: a `tel:` link must not turn the hook on in it.
    // [CN] hook 对其关闭的页面同样如此：`tel:` 链接不能在其中把 hook 打开。
    func testATelLinkOnAnExcludedPageDoesNotSwitchThePageOnScreen() {
        CYLJSBridgeConfig.ajaxHookExcludedPageRules = ["http://127.0.0.1:\(server.port)"]
        let webView = showHookedPage()
        XCTAssertEqual(engine?.config.isAjaxHookActive, false, "the page is excluded")
        recordSwitches(in: webView)
        let app = AppDelegate()
        webView.navigationDelegate = app
        webView.load(URLRequest(url: URL(string: "tel:+15551234567")!))
        settle(3)
        XCTAssertEqual(switches(in: webView), [], "the page on screen was not told anything")
        XCTAssertEqual(engine?.config.isAjaxHookActive, false)
        XCTAssertEqual(scriptForTheNextDocument(of: webView), "window.CYLJSBridgeConfig.enableAjaxHook(0, 1)")
    }

    // [EN] A link that the app's delegate cancels: the page on screen is not told anything either.
    // [CN] App 的 delegate 取消的链接：屏幕上的页面同样没有收到任何通知。
    func testACancelledLinkTellsThePageOnScreenNothing() {
        CYLJSBridgeConfig.ajaxHookIncludedPageRules = ["http://127.0.0.1:\(server.port)"]
        let webView = showHookedPage()
        recordSwitches(in: webView)
        let app = AppDelegate()
        webView.navigationDelegate = app
        webView.load(URLRequest(url: URL(string: "weixin://dl/business")!))
        settle(2)
        XCTAssertEqual(app.decided, 1)
        XCTAssertEqual(switches(in: webView), [])
        XCTAssertEqual(scriptForTheNextDocument(of: webView), "window.CYLJSBridgeConfig.enableAjaxHook(1, 1)")
    }

    // [EN] Back to a page of the other kind: the page that is restored is switched by its own address when it commits (a page from the page cache runs no start-of-document script). Before, the switch went to
    //      the page that was still on screen when Back was decided.
    // [CN] 后退到另一种页面：被恢复的页面在提交时按它自己的地址切换（来自页面缓存的页面不会运行文档开始脚本）。此前切换发给了决定后退时仍在屏幕上的页面。
    func testBackSwitchesTheRestoredPageByItsOwnAddress() {
        CYLJSBridgeConfig.ajaxHookExcludedPageRules = ["http://localhost:\(server.port)"]
        let webView = makeWebView()
        showInWindow(webView)
        engine = CYLJSBridgeEngine.injectAjaxHook(into: webView)
        webView.navigationDelegate = waiter
        loadPage(cylTestURL("http://localhost:\(server.port)/page"), in: webView, waiter: waiter)
        XCTAssertEqual(engine?.config.isAjaxHookActive, false, "localhost is excluded")
        loadPage(cylTestURL("http://127.0.0.1:\(server.port)/page"), in: webView, waiter: waiter)
        XCTAssertEqual(engine?.config.isAjaxHookActive, true)
        recordSwitches(in: webView)
        webView.goBack()
        let deadline = Date(timeIntervalSinceNow: 40)
        while webView.url?.host != "localhost", deadline.timeIntervalSinceNow > 0 { RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.1)) }
        settle(2)
        XCTAssertEqual(engine?.config.isAjaxHookActive, false, "the restored page is excluded")
        XCTAssertEqual(scriptForTheNextDocument(of: webView), "window.CYLJSBridgeConfig.enableAjaxHook(0, 1)")
        // [EN] The page that was left must not have been switched when Back was decided: go Forward to it and read what it recorded (a page that was not kept in the page cache has no record: nothing to compare). [CN] 被离开的页面在决定后退时不能被切换：前进回到它，读取它的记录（没有留在页面缓存中的页面没有记录：无可比较）。
        webView.goForward()
        let forwardDeadline = Date(timeIntervalSinceNow: 40)
        while webView.url?.host != "127.0.0.1", forwardDeadline.timeIntervalSinceNow > 0 { RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.1)) }
        settle(1.5)
        // [EN] Its own commit (Forward) switches it to "1,1" (included); what it must not have is the "0,1" of the address that Back asked for. [CN] 它自己的提交（前进）把它切换为 "1,1"（包含）；它不能有的是后退所请求地址的 "0,1"。
        XCTAssertFalse((switches(in: webView) ?? []).contains("0,1"), "the page that was left got no switch of the address that was asked for: \(String(describing: switches(in: webView)))")
    }
}
