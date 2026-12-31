import XCTest
import WebKit
@testable import CYLWebViewController

/// [EN] An address that WebKit refuses to open (a restricted port; `127.0.0.1:9` is one on the systems measured, no network needed). Measured: on iOS 26.5 WebKit gives no failure call (it
///      starts the navigation with that address, then commits and finishes `about:blank`; `CYLWebView.navigationRefusedHandler` reports it); on iOS 27.2 it ends the navigation with
///      `didFailProvisional` `WebKitErrorDomain` 103 and the web view stays on the page before it. iOS 17.5 and 18.x are not measured. On both systems `CYLWebBrowserViewController`
///      shows the error page with the typed address, Retry loads that address again, and the page before it stays reachable.
/// [CN] WebKit 拒绝打开的地址（受限端口；`127.0.0.1:9` 在测过的系统上都是，不需要网络）。实测：iOS 26.5 上 WebKit 没有失败回调（以该地址开始导航，随后提交并完成
///      `about:blank`；由 `CYLWebView.navigationRefusedHandler` 报告）；iOS 27.2 上以 `didFailProvisional` `WebKitErrorDomain` 103 结束导航，web view 停留在之前的页面。
///      iOS 17.5 与 18.x 未测。两种系统上 `CYLWebBrowserViewController` 都显示带用户输入地址的错误页，重试再次加载该地址，之前的页面仍可到达。
final class CYLWebBrowserRefusedAddressTests: XCTestCase {
    private var server = CYLLocalHTTPServer()
    private var browser = CYLWebBrowserViewController()
    private var window: UIWindow?
    private lazy var web = CYLWebView(frame: .zero)
    private let refused = URL(string: "http://127.0.0.1:9/")!

    override func setUpWithError() throws {
        try super.setUpWithError()
        server = CYLLocalHTTPServer()
        XCTAssertTrue(server.start())
        browser = CYLWebBrowserViewController()
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 402, height: 874))
        window.rootViewController = UINavigationController(rootViewController: browser)
        window.makeKeyAndVisible()
        window.layoutIfNeeded()
        RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.3))
        self.window = window
        browser.loadViewIfNeeded()
        web = try XCTUnwrap(browser.currentWebView)
    }

    override func tearDown() {
        window?.isHidden = true
        window = nil
        server.stop()
        super.tearDown()
    }

    private func waitFor(_ timeout: TimeInterval = 40, _ condition: @escaping () -> Bool) {
        wait(for: [XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in condition() }, object: nil)], timeout: timeout)
    }

    private func assertErrorPage(_ message: String) {
        XCTAssertTrue(browser.pageLoadState.showsFailure, message)
        XCTAssertEqual(browser.pageLoadState.url, refused.absoluteString, "the error page names the typed address: \(message)")
        XCTAssertEqual(browser.addressBar.text, refused.absoluteString, "the address field shows the typed address: \(message)")
    }

    func testTheFirstLoadOfANewBrowserShowsTheErrorPage() {
        _ = web.load(URLRequest(url: refused))
        waitFor { self.browser.pageLoadState.showsFailure && !self.web.isLoading }
        assertErrorPage("first load")
    }

    func testRetryLoadsTheTypedAddressAgainAndTheErrorPageComesBack() {
        _ = web.load(URLRequest(url: refused))
        waitFor { self.browser.pageLoadState.showsFailure && !self.web.isLoading }
        XCTAssertEqual(browser.failedURL, refused, "Retry has the address to load")
        // [EN] The failure state leaves and comes back within the poll interval: count the starts of the page load instead. [CN] 失败状态在轮询间隔内离开又回来：改为统计页面加载的开始次数。
        var starts = 0
        let observer = browser.pageLoadState.addChangeObserver { state in if state.phase == .loading { starts += 1 } }
        browser.retry()
        waitFor { starts >= 1 && self.browser.pageLoadState.showsFailure && !self.web.isLoading }
        XCTAssertGreaterThanOrEqual(starts, 1, "Retry loaded the address again")
        assertErrorPage("after Retry (it is refused again)")
        browser.pageLoadState.removeChangeObserver(observer)
    }

    func testBackStillReachesThePageBeforeTheRefusedAddress() {
        _ = web.load(URLRequest(url: cylTestURL("http://127.0.0.1:\(server.port)/page")))
        waitFor { self.web.url?.path == "/page" && !self.web.isLoading }
        _ = web.load(URLRequest(url: refused))
        waitFor { self.browser.pageLoadState.showsFailure && !self.web.isLoading }
        assertErrorPage("after a loaded page")
        // [EN] iOS 26.5: `about:blank` is the current page and `/page` is the entry before it (Back goes there). iOS 27.2: the web view never left `/page`. [CN] iOS 26.5：`about:blank` 是当前页面，`/page` 是它之前的条目（后退回到那里）。iOS 27.2：web view 一直停留在 `/page`。
        XCTAssertTrue(browser.backItem.isEnabled, "the Back item is on for the error page")
        if web.backForwardList.backItem?.url.path == "/page" {
            browser.tabBar(browser.tabBar, didSelect: browser.backItem)
        } else {
            XCTAssertEqual(web.url?.path, "/page", "the page before it stays on screen")
            _ = web.load(URLRequest(url: cylTestURL("http://127.0.0.1:\(server.port)/page")))
        }
        waitFor { self.web.url?.path == "/page" && !self.web.isLoading && !self.browser.pageLoadState.showsFailure }
        XCTAssertFalse(browser.pageLoadState.showsFailure, "the page before it leaves the error page")
        XCTAssertEqual(browser.addressBar.text, web.url?.absoluteString)
    }

    // [EN] Forward to the refused address (iOS 26.5, where WebKit keeps a history entry for it): the error page shows again with the refused address in the field and Retry, and Back still
    //      reaches the page before it. iOS 27.2 adds no history entry (the web view never left the page before it): there is no Forward, and nothing changes.
    // [CN] 前进到被拒绝的地址（iOS 26.5，WebKit 为它保留了历史条目）：再次显示错误页，地址栏为被拒绝的地址并有重试，后退仍可到达之前的页面。iOS 27.2 不增加历史条目
    //      （web view 一直停留在之前的页面）：没有前进，也没有任何变化。
    func testForwardToTheRefusedAddressShowsTheErrorPageAndBackStillWorks() throws {
        let page = cylTestURL("http://127.0.0.1:\(server.port)/page")
        _ = web.load(URLRequest(url: page))
        waitFor { self.web.url?.path == "/page" && !self.web.isLoading }
        _ = web.load(URLRequest(url: refused))
        waitFor { self.browser.pageLoadState.showsFailure && !self.web.isLoading }
        guard web.backForwardList.backItem?.url.path == "/page" else {
            XCTAssertFalse(web.canGoForward, "this system adds no history entry for the refused address: there is no Forward")
            XCTAssertEqual(web.url?.path, "/page", "and the page before it stays on screen")
            throw XCTSkip("no history entry for the refused address on this system")
        }
        browser.tabBar(browser.tabBar, didSelect: browser.backItem)
        waitFor { self.web.url?.path == "/page" && !self.web.isLoading && !self.browser.pageLoadState.showsFailure }
        XCTAssertTrue(web.canGoForward)
        XCTAssertTrue(browser.forwardItem.isEnabled)
        browser.tabBar(browser.tabBar, didSelect: browser.forwardItem)
        waitFor { self.browser.pageLoadState.showsFailure && !self.web.isLoading }
        assertErrorPage("after Forward")
        XCTAssertEqual(browser.failedURL, refused, "Retry has the address to load")
        browser.tabBar(browser.tabBar, didSelect: browser.backItem)
        waitFor { self.web.url?.path == "/page" && !self.web.isLoading && !self.browser.pageLoadState.showsFailure }
        XCTAssertFalse(browser.pageLoadState.showsFailure, "Back from the error page of Forward reaches the page before it")
        XCTAssertEqual(browser.addressBar.text, page.absoluteString)
    }

    // [EN] Back and Forward to an `about:blank` that the app asked for show no error page.
    // [CN] 后退与前进到 App 请求的 `about:blank` 不显示错误页。
    func testBackAndForwardToAnAboutBlankThatWasAskedForShowNoErrorPage() {
        let page = cylTestURL("http://127.0.0.1:\(server.port)/page")
        _ = web.load(URLRequest(url: page))
        waitFor { self.web.url?.path == "/page" && !self.web.isLoading }
        _ = web.load(URLRequest(url: URL(string: "about:blank")!))
        waitFor { self.web.url?.absoluteString == "about:blank" && !self.web.isLoading }
        _ = web.load(URLRequest(url: page))
        waitFor { self.web.url?.path == "/page" && !self.web.isLoading }
        browser.tabBar(browser.tabBar, didSelect: browser.backItem)
        waitFor { self.web.url?.absoluteString == "about:blank" && !self.web.isLoading }
        RunLoop.main.run(until: Date(timeIntervalSinceNow: 1))
        XCTAssertFalse(browser.pageLoadState.showsFailure, "Back to an asked-for about:blank")
        browser.tabBar(browser.tabBar, didSelect: browser.forwardItem)
        waitFor { self.web.url?.path == "/page" && !self.web.isLoading }
        browser.tabBar(browser.tabBar, didSelect: browser.backItem)
        waitFor { self.web.url?.absoluteString == "about:blank" && !self.web.isLoading }
        RunLoop.main.run(until: Date(timeIntervalSinceNow: 1))
        XCTAssertFalse(browser.pageLoadState.showsFailure, "and Back again")
        // [EN] Forward to the about:blank itself (Back to the page before it, then Forward). [CN] 前进到 about:blank 本身（先后退到它之前的页面，再前进）。
        browser.tabBar(browser.tabBar, didSelect: browser.backItem)
        waitFor { self.web.url?.path == "/page" && !self.web.isLoading }
        browser.tabBar(browser.tabBar, didSelect: browser.forwardItem)
        waitFor { self.web.url?.absoluteString == "about:blank" && !self.web.isLoading }
        RunLoop.main.run(until: Date(timeIntervalSinceNow: 1))
        XCTAssertFalse(browser.pageLoadState.showsFailure, "and Forward to it")
    }

    // [EN] A load of `about:blank` that the app or a page asks for is no failure. [CN] App 或页面请求的 `about:blank` 不是失败。
    func testALoadOfAboutBlankThatWasAskedForShowsNoErrorPage() {
        _ = web.load(URLRequest(url: cylTestURL("http://127.0.0.1:\(server.port)/page")))
        waitFor { self.web.url?.path == "/page" && !self.web.isLoading }
        _ = web.load(URLRequest(url: URL(string: "about:blank")!))
        waitFor { self.web.url?.absoluteString == "about:blank" && !self.web.isLoading }
        RunLoop.main.run(until: Date(timeIntervalSinceNow: 1))
        XCTAssertFalse(browser.pageLoadState.showsFailure)
        _ = web.loadHTMLString("<html><body>x</body></html>", baseURL: nil)
        waitFor { !self.web.isLoading }
        RunLoop.main.run(until: Date(timeIntervalSinceNow: 1))
        XCTAssertFalse(browser.pageLoadState.showsFailure, "a page of HTML text is no failure either")
    }

    // [EN] The refused address is shown only for the failure on screen: a failure of another address in another tab shows its own address, and a tab change clears it.
    // [CN] 被拒绝的地址只在对应的失败页显示：另一个标签页中另一个地址的失败显示它自己的地址，切换标签页会清除它。
    func testAnotherTabsFailureShowsItsOwnAddressNotTheRefusedOne() {
        _ = web.load(URLRequest(url: refused))
        waitFor { self.browser.pageLoadState.showsFailure && !self.web.isLoading }
        let tab2 = browser.openPage(nil)
        XCTAssertFalse(browser.pageLoadState.showsFailure, "a new tab leaves the failure of the first")
        XCTAssertNotEqual(browser.addressBar.text, refused.absoluteString, "the field does not keep the refused address")
        let other = URL(string: "http://127.0.0.1:1/other")!
        browser.navigationFailed(of: tab2, error: NSError(domain: NSURLErrorDomain, code: NSURLErrorCannotConnectToHost, userInfo: [NSURLErrorFailingURLErrorKey: other]))
        XCTAssertEqual(browser.addressBar.text, other.absoluteString, "the field shows the address that failed in this tab")
        browser.showPage(at: 0)
        XCTAssertNotEqual(browser.addressBar.text, other.absoluteString, "and not in the first tab")
    }

    // [EN] A page with a status of 503 still loads (a slow image) when the user enters another address that fails: the end of the 503 page's load must not clear the address that Retry needs.
    // [CN] 状态码 503 的页面仍在加载（慢图片）时用户输入了另一个失败的地址：503 页面加载结束不能清除重试所需的地址。
    private func assertRetryKeepsTheAddress(_ address: URL) {
        server.flakyStatus = 503
        _ = web.load(URLRequest(url: cylTestURL("http://127.0.0.1:\(server.port)/flakyimg")))
        waitFor { self.browser.pageLoadState.failureDescription == "HTTP 503" }
        XCTAssertTrue(web.isLoading, "the 503 page still loads (its image waits at the gate)")
        _ = web.load(URLRequest(url: address))
        waitFor { self.browser.pageLoadState.url == address.absoluteString && self.browser.pageLoadState.showsFailure }
        server.releaseGate(4)
        waitFor { !self.web.isLoading }
        RunLoop.main.run(until: Date(timeIntervalSinceNow: 1))
        XCTAssertTrue(browser.pageLoadState.showsFailure, "the failure of the new address is still on screen")
        XCTAssertEqual(browser.failedURL, address, "Retry still loads the address that failed, not the 503 page")
    }

    func testARefusedAddressAfterAStillLoading503PageKeepsItsRetryAddress() {
        assertRetryKeepsTheAddress(refused)
    }

    // [EN] On iOS 26.5 this one also passes without the three `statusFailureURL = nil` lines (the refused-address test above does not): it shows the visible result only.
    // [CN] 在 iOS 26.5 上，没有那三行 `statusFailureURL = nil` 时这个测试同样通过（上面的被拒绝地址的测试则不会）：它只展示可见结果。
    func testAClosedPortAfterAStillLoading503PageKeepsItsRetryAddress() {
        let closed = CYLLocalHTTPServer()
        XCTAssertTrue(closed.start())
        let port = closed.port
        closed.stop()
        assertRetryKeepsTheAddress(cylTestURL("http://127.0.0.1:\(port)/closed"))
    }
}
