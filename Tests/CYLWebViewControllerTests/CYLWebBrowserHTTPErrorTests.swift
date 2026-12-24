import XCTest
import WebKit
@testable import CYLWebViewController

/// [EN] An answer of the main frame with a status of 400 or more is a failed load in `CYLWebBrowserViewController`, as on Android and HarmonyOS: the error page with the
///      address and "HTTP <status>" covers the page, which stays behind it and in the history. Nothing changes in `CYLWebView` itself.
/// [CN] `CYLWebBrowserViewController` 中，主框架状态码不小于 400 的应答是加载失败，与 Android 和 HarmonyOS 一致：带地址与 "HTTP <状态码>" 的错误页盖住页面，
///      页面留在其后和历史中。`CYLWebView` 本身没有任何改变。
final class CYLWebBrowserHTTPErrorTests: XCTestCase {
    private var server = CYLLocalHTTPServer()
    private var browser = CYLWebBrowserViewController()
    private var window: UIWindow?
    private var web: CYLWebView!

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

    private func url(_ path: String) -> URL { URL(string: "http://127.0.0.1:\(server.port)\(path)")! }

    private func waitFor(_ timeout: TimeInterval = 40, _ condition: @escaping () -> Bool) {
        wait(for: [XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in condition() }, object: nil)], timeout: timeout)
    }

    private func loadAndSettle(_ path: String) {
        _ = web.load(URLRequest(url: url(path)))
        waitFor { self.web.url?.path == path && !self.web.isLoading }
    }

    func testAMainFrameStatusOf500And404ShowsTheErrorPageWithTheStatus() {
        for status in [500, 404] {
            _ = web.load(URLRequest(url: url("/status/\(status)")))
            waitFor { self.browser.pageLoadState.showsFailure && self.browser.pageLoadState.failureDescription == "HTTP \(status)" }
            XCTAssertEqual(browser.pageLoadState.failureDescription, "HTTP \(status)")
            XCTAssertEqual(URL(string: browser.pageLoadState.url ?? "")?.path, "/status/\(status)", "the error page shows the address")
            waitFor { !self.web.isLoading }
            XCTAssertTrue(browser.pageLoadState.showsFailure, "it stays when the load of the page behind it ends")
            XCTAssertEqual(web.url?.path, "/status/\(status)", "the server's page stays behind the error page")
        }
    }

    func testAFrameAndAnImageWith500DoNotShowTheErrorPage() {
        loadAndSettle("/subresources500")
        RunLoop.main.run(until: Date(timeIntervalSinceNow: 1.5))
        XCTAssertFalse(browser.pageLoadState.showsFailure)
        XCTAssertTrue(server.requests.contains { $0.hasPrefix("GET /status/500") }, "the frame and the image were asked for")
    }

    func testA200AfterRetryRemovesTheErrorPage() {
        server.flakyStatus = 500
        _ = web.load(URLRequest(url: url("/flaky")))
        waitFor { self.browser.pageLoadState.showsFailure }
        server.flakyStatus = 200
        browser.retry()
        waitFor { !self.browser.pageLoadState.showsFailure && !self.web.isLoading }
        XCTAssertFalse(browser.pageLoadState.showsFailure)
        XCTAssertEqual(evaluate("document.body.innerText", in: web) as? String, "flaky 200", "Retry loaded the address again")
        // [EN] The button of the error page does the same. [CN] 错误页上的按钮做同样的事。
        server.flakyStatus = 500
        _ = web.load(URLRequest(url: url("/flaky?again")))
        waitFor { self.browser.pageLoadState.showsFailure }
        server.flakyStatus = 200
        browser.pageLoadState.retryStarted()
        browser.addressBar.loadRetryHandler?()
        waitFor { !self.browser.pageLoadState.showsFailure && !self.web.isLoading }
        XCTAssertEqual(evaluate("document.body.innerText", in: web) as? String, "flaky 200")
    }

    func testTheHistoryIsKeptAndBackLeavesTheErrorPage() {
        loadAndSettle("/page")
        _ = web.load(URLRequest(url: url("/status/500")))
        waitFor { self.browser.pageLoadState.showsFailure }
        waitFor { !self.web.isLoading }
        XCTAssertEqual(web.backForwardList.backItem?.url.path, "/page", "the history is not cut")
        XCTAssertEqual(web.backForwardList.currentItem?.url.path, "/status/500")
        _ = web.goBack()
        waitFor { self.web.url?.path == "/page" && !self.web.isLoading && !self.browser.pageLoadState.showsFailure }
        XCTAssertFalse(browser.pageLoadState.showsFailure, "Back to a page that loaded leaves the error page")
        XCTAssertEqual(web.backForwardList.forwardItem?.url.path, "/status/500", "and Forward is still there")
    }

    // [EN] A 401 with a login page is an error page "HTTP 401" like any other status of 400 or more (Android: `onReceivedHttpError` for every main frame answer of 400 or more,
    //      no exception for 401). A challenge with `WWW-Authenticate` goes to the authentication delegate before any answer is shown.
    // [CN] 带登录页的 401 与其他不小于 400 的状态码一样是错误页 "HTTP 401"（Android：每个不小于 400 的主框架应答都调用 `onReceivedHttpError`，401 没有例外）。
    //      带 `WWW-Authenticate` 的质询会在任何应答显示之前交给认证 delegate。
    func testA401WithALoginPageGivesTheErrorPageLikeAnyOtherStatus() {
        _ = web.load(URLRequest(url: url("/status/401")))
        waitFor { self.browser.pageLoadState.showsFailure }
        XCTAssertEqual(browser.pageLoadState.failureDescription, "HTTP 401")
    }

    func testAnAppDelegateThatCancelsTheAnswerGetsNoErrorPage() {
        final class Canceller: NSObject, WKNavigationDelegate {
            func webView(_ webView: WKWebView, decidePolicyFor navigationResponse: WKNavigationResponse, decisionHandler: @escaping @MainActor (WKNavigationResponsePolicy) -> Void) {
                decisionHandler(.cancel)
            }
        }
        let canceller = Canceller()
        web.navigationDelegate = canceller
        _ = web.load(URLRequest(url: url("/status/500")))
        RunLoop.main.run(until: Date(timeIntervalSinceNow: 3))
        XCTAssertFalse(browser.pageLoadState.showsFailure, "an answer that is not shown is no failure")
        withExtendedLifetime(canceller) {}
    }
}
