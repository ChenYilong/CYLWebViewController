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
    private lazy var web = CYLWebView(frame: .zero)
    private var closed = cylTestURL("about:blank")

    override func setUpWithError() throws {
        try super.setUpWithError()
        server = CYLLocalHTTPServer()
        XCTAssertTrue(server.start())
        let other = CYLLocalHTTPServer()
        XCTAssertTrue(other.start())
        closed = try XCTUnwrap(URL(string: "http://127.0.0.1:\(other.port)/closed"))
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

    private func url(_ path: String) -> URL { cylTestURL("http://127.0.0.1:\(server.port)\(path)") }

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
    private func requestCount(_ path: String) -> Int { server.requests.filter { $0.contains(" \(path)") }.count }

    // [EN] D0: an app link (`weixin://`) that no web view can load is no address to retry: the page before it comes back with Back, and Retry has no address to load.
    // [CN] D0：没有 web view 能加载的 App 链接（`weixin://`）不是可重试的地址：后退回到它之前的页面，重试没有地址可加载。
    func testAnAppLinkThatNoWebViewCanLoadLeavesNoRetryAddressAndBackShowsThePage() {
        load(url("/page"))
        _ = web.load(URLRequest(url: URL(string: "weixin://dl/business")!))
        waitFor { self.browser.pageLoadState.showsFailure && !self.web.isLoading }
        XCTAssertNil(browser.failedURL, "Retry would fail every time")
        pressBack()
        waitFor { !self.browser.pageLoadState.showsFailure }
        XCTAssertEqual(web.url?.path, "/page")
        XCTAssertEqual(browser.addressBar.text, url("/page").absoluteString)
    }

    // [EN] D0: a form POST to the address of the shown page that is answered with 500 has no other address to retry; Back from there is the history's.
    // [CN] D0：向屏幕上页面自己的地址提交表单（POST）且应答 500 时，没有别的地址可重试；从那里后退是历史的后退。
    func testAFormPostToTheShownAddressAnswered500HasNoOtherRetryAddress() {
        load(url("/page"))
        load(url("/postform"))
        var post = URLRequest(url: url("/postform"))
        post.httpMethod = "POST"
        post.httpBody = Data("a=1".utf8)
        _ = web.load(post)
        waitFor { self.browser.pageLoadState.failureDescription == "HTTP 500" && !self.web.isLoading }
        XCTAssertNil(browser.failedURL, "the failing page is the one shown")
        pressBack()
        waitFor { self.web.url?.path == "/page" && !self.web.isLoading && !self.browser.pageLoadState.showsFailure }
        XCTAssertEqual(web.url?.path, "/page")
    }

    // [EN] D1: a page from `loadHTMLString` (with and without a base address) has no history entry: the error page of a failed load covers it and Back shows it again.
    // [CN] D1：来自 `loadHTMLString` 的页面（有无基准地址）没有历史条目：失败加载的错误页盖在它上面，后退再次显示它。
    func testAPageFromLoadHTMLStringIsCoveredAndBackShowsItAgain() {
        for base in [nil, url("/")] as [URL?] {
            _ = web.loadHTMLString("<html><body>mine</body></html>", baseURL: base)
            waitFor { !self.web.isLoading && (self.evaluate("document.body.innerText", in: self.web) as? String) == "mine" }
            showFailureOfTheClosedPort()
            XCTAssertTrue(browser.backItem.isEnabled, "base \(String(describing: base))")
            pressBack()
            waitFor { !self.browser.pageLoadState.showsFailure }
            XCTAssertEqual(evaluate("document.body.innerText", in: web) as? String, "mine", "base \(String(describing: base))")
        }
    }

    private func showFailureOfTheClosedPort() {
        _ = web.load(URLRequest(url: closed))
        waitFor { self.browser.pageLoadState.showsFailure && !self.web.isLoading }
        XCTAssertTrue(browser.pageLoadState.showsFailure)
    }

    // [EN] D2: a second failed load while the first one's error page is up: the second address is the one named and retried, and Back still reaches the page before both.
    // [CN] D2：第一个错误页显示期间第二次加载失败：显示并重试的是第二个地址，后退仍能回到两者之前的页面。
    func testASecondFailureUnderTheFirstErrorPageNamesTheSecondAddress() {
        load(url("/page"))
        _ = web.load(URLRequest(url: URL(string: "http://127.0.0.1:9/")!))
        waitFor { self.browser.pageLoadState.showsFailure && !self.web.isLoading }
        showFailureOfTheClosedPort()
        XCTAssertEqual(browser.pageLoadState.url, closed.absoluteString)
        XCTAssertEqual(browser.failedURL, closed)
        pressBack()
        waitFor { !self.browser.pageLoadState.showsFailure }
        XCTAssertEqual(web.url?.path, "/page")
    }

    // [EN] D4: Back to a page that was answered with 503 shows its error page again (the answer is not sent again); the next Back is the history's.
    // [CN] D4：后退到曾以 503 应答的页面时再次显示其错误页（不会再次发送请求）；再下一次后退是历史的后退。
    func testBackToAPageAnsweredWith503ShowsItsErrorPageAgainThenTheHistoryGoesOn() {
        load(url("/page"))
        server.flakyStatus = 503
        _ = web.load(URLRequest(url: url("/flaky")))
        waitFor { self.browser.pageLoadState.failureDescription == "HTTP 503" && !self.web.isLoading }
        load(url("/dir/page"))
        XCTAssertFalse(browser.pageLoadState.showsFailure)
        let before = requestCount("/flaky")
        pressBack()
        waitFor { self.web.url?.path == "/flaky" && self.browser.pageLoadState.failureDescription == "HTTP 503" && !self.web.isLoading }
        XCTAssertTrue(browser.pageLoadState.showsFailure, "its error page again")
        XCTAssertEqual(requestCount("/flaky"), before, "no new request (the page comes from the history)")
        XCTAssertTrue(browser.backItem.isEnabled)
        pressBack()
        waitFor { self.web.url?.path == "/page" && !self.web.isLoading && !self.browser.pageLoadState.showsFailure }
        XCTAssertEqual(web.url?.path, "/page", "the next Back is the history's")
    }

    // [EN] D5: while an error page covers a page the web view's own swipe is off (it would skip the covered page) and the left edge swipe of the browser is on; both turn back with Back.
    // [CN] D5：错误页盖住页面期间，web view 自己的滑动关闭（它会跳过被盖住的页面），浏览器的左边缘滑动开启；后退之后两者恢复。
    func testTheEdgeSwipeIsOnOnlyWhileTheErrorPageCoversAPage() {
        browser.allowsBackForwardNavigationGestures = true
        func edge() -> UIGestureRecognizer? { browser.view.gestureRecognizers?.first { $0 is UIScreenEdgePanGestureRecognizer && $0.isEnabled } }
        load(url("/page"))
        XCTAssertNil(edge())
        XCTAssertTrue(web.allowsBackForwardNavigationGestures)
        showErrorPageForTheClosedPort()
        XCTAssertNotNil(edge(), "the edge swipe is on")
        XCTAssertFalse(web.allowsBackForwardNavigationGestures)
        pressBack()
        waitFor { !self.browser.pageLoadState.showsFailure }
        XCTAssertNil(edge())
        XCTAssertTrue(web.allowsBackForwardNavigationGestures)
    }

    // [EN] D6: Back on the error page of an uncommitted load starts no load: the server sees no new request for the page that comes back.
    // [CN] D6：未提交加载的错误页上的后退不会开始任何加载：服务器看不到该页面的新请求。
    func testBackOnTheErrorPageSendsNoRequest() {
        load(url("/page"))
        showErrorPageForTheClosedPort()
        let before = requestCount("/page")
        pressBack()
        waitFor { !self.browser.pageLoadState.showsFailure }
        RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.8))
        XCTAssertEqual(requestCount("/page"), before)
    }
}
