import XCTest
import WebKit
@testable import CYLWebViewController

/// [EN] `CYLWebBrowserViewController.keepsServerErrorPage`: with true, an answer of 401, 403 or 404 keeps the page the server sent, as a page that loaded (finished, no failure, no error page, the address field shows
///      its address, Back and Forward treat it as an ordinary page). Every other status of 400 or more, and an answer without a body, still show the error page. False (the default) shows the error page for all.
/// [CN] `CYLWebBrowserViewController.keepsServerErrorPage`：为 true 时，401、403、404 的应答保留服务器发来的页面，按已加载的页面处理（完成、没有失败、没有错误页、地址栏显示其地址，后退与前进把它当作普通页面）。
///      其他不小于 400 的状态码与没有正文的应答仍显示错误页。false（默认）对所有这些状态码都显示错误页。
final class CYLWebBrowserKeepsServerErrorPageTests: XCTestCase {
    private var server = CYLLocalHTTPServer()
    private var browser = CYLWebBrowserViewController()
    private var window: UIWindow?
    private lazy var web = CYLWebView(frame: .zero)
    private var sawFailure = false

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
        sawFailure = false
        // [EN] Every state change is looked at, so a failure that comes and goes between two polls is seen too. [CN] 每次状态变化都被检查，所以两次轮询之间出现又消失的失败也能看到。
        _ = browser.pageLoadState.addChangeObserver { [weak self] state in if state.showsFailure { self?.sawFailure = true } }
    }

    override func tearDown() {
        window?.isHidden = true
        window = nil
        server.stop()
        super.tearDown()
    }

    private func url(_ path: String) -> URL { cylTestURL("http://127.0.0.1:\(server.port)\(path)") }

    private func waitFor(_ timeout: TimeInterval = 40, _ condition: @escaping () -> Bool) {
        wait(for: [XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in condition() }, object: nil)], timeout: timeout)
    }

    private func loadAndSettle(_ path: String) {
        _ = web.load(URLRequest(url: url(path)))
        waitFor { self.web.url?.path == path && !self.web.isLoading }
        RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.3))
    }

    private func assertKept(_ path: String, _ message: String, noFailEvent: Bool = true) {
        XCTAssertEqual(web.url?.path, path, message)
        XCTAssertFalse(browser.pageLoadState.showsFailure, "no error page: \(message)")
        if noFailEvent { XCTAssertFalse(sawFailure, "no fail event at all: \(message)") }
        XCTAssertEqual(browser.pageLoadState.phase, .finished, "finished: \(message)")
        XCTAssertEqual(browser.addressBar.text, url(path).absoluteString, "the field shows its address: \(message)")
        XCTAssertNil(browser.failedURL, message)
    }

    func testWithTheSwitchOffA404ShowsTheErrorPage() {
        XCTAssertFalse(browser.keepsServerErrorPage, "the default")
        loadAndSettle("/status/404")
        XCTAssertTrue(browser.pageLoadState.showsFailure)
        XCTAssertEqual(browser.pageLoadState.failureDescription, "HTTP 404")
    }

    func testWithTheSwitchOnA401A403AndA404KeepTheServersPage() {
        browser.keepsServerErrorPage = true
        for status in [401, 403, 404] {
            sawFailure = false
            loadAndSettle("/status/\(status)")
            assertKept("/status/\(status)", "status \(status)")
            XCTAssertTrue((evaluate("document.body.innerText", in: web) as? String ?? "").contains(status == 401 ? "login" : "status page \(status)"), "the server's page is on screen")
        }
    }

    func testWithTheSwitchOnAnyOtherStatusShowsTheErrorPage() {
        browser.keepsServerErrorPage = true
        for status in [500, 410] {
            loadAndSettle("/status/\(status)")
            XCTAssertTrue(browser.pageLoadState.showsFailure, "status \(status)")
            XCTAssertEqual(browser.pageLoadState.failureDescription, "HTTP \(status)")
        }
    }

    func testWithTheSwitchOnAnEmpty404ShowsTheErrorPage() {
        browser.keepsServerErrorPage = true
        loadAndSettle("/empty/404")
        XCTAssertTrue(browser.pageLoadState.showsFailure, "no body, no page to keep")
        XCTAssertEqual(browser.pageLoadState.failureDescription, "HTTP 404")
    }

    // [EN] The value counts for the next answer: the error page on screen stays when the switch turns on, a reload then keeps the page.
    // [CN] 该值对下一个应答生效：开关打开时屏幕上的错误页保持，之后重新加载则保留该页面。
    func testTheValueCountsForTheNextAnswerNotForThePageOnScreen() {
        loadAndSettle("/status/404")
        XCTAssertTrue(browser.pageLoadState.showsFailure)
        browser.keepsServerErrorPage = true
        XCTAssertTrue(browser.pageLoadState.showsFailure, "the page on screen keeps its error page")
        _ = web.reload()
        waitFor { !self.browser.pageLoadState.showsFailure && !self.web.isLoading }
        // [EN] The old error page was on screen when the reload began, so fail events before its end do not count here. [CN] 重新加载开始时旧错误页还在屏幕上，所以它结束之前的失败事件在这里不算。
        assertKept("/status/404", "the next answer", noFailEvent: false)
    }

    // [EN] Back and Forward over a kept 404 treat it as an ordinary page, also when the switch is off by then.
    // [CN] 后退与前进经过保留的 404 时把它当作普通页面，即使那时开关已关闭。
    func testBackAndForwardOverAKept404() {
        browser.keepsServerErrorPage = true
        loadAndSettle("/page")
        loadAndSettle("/status/404")
        assertKept("/status/404", "kept")
        browser.keepsServerErrorPage = false
        browser.tabBar(browser.tabBar, didSelect: browser.backItem)
        waitFor { self.web.url?.path == "/page" && !self.web.isLoading }
        XCTAssertFalse(browser.pageLoadState.showsFailure)
        XCTAssertTrue(browser.forwardItem.isEnabled)
        browser.tabBar(browser.tabBar, didSelect: browser.forwardItem)
        waitFor { self.web.url?.path == "/status/404" && !self.web.isLoading }
        RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.5))
        assertKept("/status/404", "after Forward")
    }

    // [EN] A kept 404 that commits while another tab is on screen is stored as a page without a status error, so Back to it in that tab shows it. Before, the mark was written only for the tab on screen and
    //      the entry kept 404.
    // [CN] 在另一个标签页位于屏幕上时提交的保留 404 被记为没有状态码错误的页面，因此在该标签页后退到它会显示它。此前只给屏幕上的标签页写标记，该条目保留 404。
    func testAKept404ThatCommitsInABackgroundTabIsStoredAsAPage() {
        browser.keepsServerErrorPage = true
        loadAndSettle("/page")
        let second = browser.openPage(nil)
        browser.showPage(at: 0)
        XCTAssertTrue(browser.currentWebView === web)
        _ = web.load(URLRequest(url: url("/status/404")))
        browser.showPage(at: 1)
        XCTAssertFalse(browser.currentWebView === web, "another tab is on screen")
        waitFor { self.web.url?.path == "/status/404" && !self.web.isLoading }
        RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.3))
        XCTAssertEqual(web.currentEntryStatus, 0, "stored as a page that loaded")
        _ = second
    }

    // [EN] The status of an answer that never committed does not stay for a later navigation that gets no answer (a page from the page cache): a start and a failure of a navigation clear it.
    // [CN] 从未提交的应答的状态码不会留给之后没有应答的导航（来自页面缓存的页面）：导航开始与导航失败都会清除它。
    func testAStatusThatNeverCommittedIsClearedByTheNextStartAndByAFailure() {
        web.pendingEntryStatus = 500
        web.webView(web, didStartProvisionalNavigation: nil)
        XCTAssertNil(web.pendingEntryStatus, "a new navigation starts without the old status")
        web.pendingEntryStatus = 500
        web.webView(web, didFailProvisionalNavigation: nil, withError: NSError(domain: NSURLErrorDomain, code: NSURLErrorCancelled))
        XCTAssertNil(web.pendingEntryStatus)
        web.pendingEntryStatus = 500
        web.webView(web, didFail: nil, withError: NSError(domain: NSURLErrorDomain, code: NSURLErrorCancelled))
        XCTAssertNil(web.pendingEntryStatus)
    }
}
