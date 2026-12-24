import XCTest
import WebKit
@testable import CYLWebViewController

/// [EN] An address that WebKit refuses to open (a restricted port; `127.0.0.1:9` is one on every system measured, no network needed) gives no failure call: WebKit starts the navigation with that
///      address and then commits and finishes `about:blank`. `CYLWebBrowserViewController` shows the error page with the typed address, Retry loads that address again, and Back reaches the page before it.
/// [CN] WebKit 拒绝打开的地址（受限端口；`127.0.0.1:9` 在所有测过的系统上都是，不需要网络）不会有失败回调：WebKit 以该地址开始导航，随后提交并完成 `about:blank`。
///      `CYLWebBrowserViewController` 显示带用户输入地址的错误页，重试再次加载该地址，后退可以回到之前的页面。
final class CYLWebBrowserRefusedAddressTests: XCTestCase {
    private var server = CYLLocalHTTPServer()
    private var browser = CYLWebBrowserViewController()
    private var window: UIWindow?
    private var web: CYLWebView!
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
        XCTAssertEqual(web.url?.absoluteString, "about:blank")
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
        _ = web.load(URLRequest(url: URL(string: "http://127.0.0.1:\(server.port)/page")!))
        waitFor { self.web.url?.path == "/page" && !self.web.isLoading }
        _ = web.load(URLRequest(url: refused))
        waitFor { self.browser.pageLoadState.showsFailure && !self.web.isLoading }
        assertErrorPage("after a loaded page")
        XCTAssertEqual(web.backForwardList.backItem?.url.path, "/page", "the page before it is in the history")
        _ = web.goBack()
        waitFor { self.web.url?.path == "/page" && !self.web.isLoading && !self.browser.pageLoadState.showsFailure }
        XCTAssertFalse(browser.pageLoadState.showsFailure, "Back leaves the error page")
        XCTAssertEqual(browser.addressBar.text, web.url?.absoluteString)
    }

    // [EN] A load of `about:blank` that the app or a page asks for is no failure. [CN] App 或页面请求的 `about:blank` 不是失败。
    func testALoadOfAboutBlankThatWasAskedForShowsNoErrorPage() {
        _ = web.load(URLRequest(url: URL(string: "http://127.0.0.1:\(server.port)/page")!))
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
}
