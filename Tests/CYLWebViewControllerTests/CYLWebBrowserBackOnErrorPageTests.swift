import XCTest
import WebKit
@testable import CYLWebViewController

/// [EN] Back on the error page of a load that was never committed (here: a closed port, `NSURLErrorCannotConnectToHost`): page A is the current item of the web view, the error page for B is on top.
///      The Back button must take the error page away and show A, and it is enabled for that even when A is the first page; with an older page Z behind A, Back goes to A first, not to Z.
/// [CN] 从一个从未提交的加载（这里是关闭的端口，`NSURLErrorCannotConnectToHost`）的错误页后退：页面 A 是 web view 的当前条目，B 的错误页盖在上面。后退按钮必须撤掉错误页并显示 A，
///      即使 A 是第一个页面，按钮也是可用的；A 之前还有更早的页面 Z 时，后退先到 A，而不是 Z。
final class CYLWebBrowserBackOnErrorPageTests: XCTestCase {
    private var server = CYLLocalHTTPServer()
    private var browser = CYLWebBrowserViewController()
    private var window: UIWindow?
    private var web: CYLWebView!
    private var closed: URL!

    override func setUpWithError() throws {
        try super.setUpWithError()
        server = CYLLocalHTTPServer()
        XCTAssertTrue(server.start())
        let other = CYLLocalHTTPServer()
        XCTAssertTrue(other.start())
        closed = URL(string: "http://127.0.0.1:\(other.port)/closed")
        other.stop()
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

    private func url(_ path: String) -> URL { URL(string: "http://127.0.0.1:\(server.port)\(path)")! }

    private func load(_ address: URL, path: String? = nil) {
        _ = web.load(URLRequest(url: address))
        waitFor { self.web.url?.path == (path ?? address.path) && !self.web.isLoading }
    }

    private func pressBack() { browser.tabBar(browser.tabBar, didSelect: browser.backItem) }

    private func showErrorPageForTheClosedPort() {
        _ = web.load(URLRequest(url: closed))
        waitFor { self.browser.pageLoadState.showsFailure && !self.web.isLoading }
        XCTAssertTrue(browser.pageLoadState.showsFailure)
        XCTAssertEqual(web.url?.path, "/page", "the web view is still on the page before the failed load (it never committed)")
    }

    func testBackOnTheErrorPageOfAnUncommittedLoadShowsTheFirstPage() {
        load(url("/page"))
        showErrorPageForTheClosedPort()
        XCTAssertFalse(web.canGoBack, "A is the first page: the web view has nothing to go back to")
        XCTAssertTrue(browser.backItem.isEnabled, "but the Back button takes the error page away")
        XCTAssertTrue(browser.addressBar.canGoBack)
        pressBack()
        waitFor { !self.browser.pageLoadState.showsFailure }
        XCTAssertEqual(web.url?.path, "/page")
        XCTAssertEqual(browser.addressBar.text, url("/page").absoluteString)
        XCTAssertNil(browser.failedURL)
        XCTAssertFalse(browser.backItem.isEnabled, "no page before A")
    }

    func testBackOnTheErrorPageGoesToTheCurrentPageBeforeAnOlderOne() {
        load(url("/dir/page"))
        load(url("/page"))
        showErrorPageForTheClosedPort()
        XCTAssertTrue(web.canGoBack)
        pressBack()
        waitFor { !self.browser.pageLoadState.showsFailure }
        XCTAssertEqual(web.url?.path, "/page", "A first, not Z")
        XCTAssertEqual(browser.addressBar.text, url("/page").absoluteString)
        pressBack()
        waitFor { self.web.url?.path == "/dir/page" && !self.web.isLoading }
        XCTAssertEqual(web.url?.path, "/dir/page", "then Z")
    }

    // [EN] The error page of a status (here 503) keeps its behaviour: its page is committed, so Back goes to the page before it.
    // [CN] 状态码（这里是 503）的错误页保持原有行为：它的页面已提交，后退回到它之前的页面。
    func testBackOnTheErrorPageOfAStatusGoesToThePageBeforeIt() {
        load(url("/page"))
        server.flakyStatus = 503
        _ = web.load(URLRequest(url: url("/flaky")))
        waitFor { self.browser.pageLoadState.failureDescription == "HTTP 503" && !self.web.isLoading }
        XCTAssertEqual(web.url?.path, "/flaky", "the 503 page is committed")
        pressBack()
        waitFor { self.web.url?.path == "/page" && !self.web.isLoading && !self.browser.pageLoadState.showsFailure }
        XCTAssertEqual(web.url?.path, "/page")
    }
}
