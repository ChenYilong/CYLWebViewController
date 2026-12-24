import XCTest
import WebKit
@testable import CYLWebViewController

/// [EN] An answer of the main frame with a status of 400 or more is a failed load in `CYLWebBrowserViewController`, as on Android and HarmonyOS: CYLSearch's error page
///      (the scenario depends on the status; the address and "HTTP <status>" are in `pageLoadState`, the error page has no text for them) covers the page, which stays behind it
///      and in the history. `CYLWebView` only reports the answers and the allowed actions.
/// [CN] `CYLWebBrowserViewController` 中，主框架状态码不小于 400 的应答是加载失败，与 Android 和 HarmonyOS 一致：CYLSearch 的错误页（场景取决于状态码；地址与
///      "HTTP <状态码>" 在 `pageLoadState` 中，错误页没有显示它们的文字位置）盖住页面，页面留在其后和历史中。`CYLWebView` 只报告应答与被允许的动作。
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
        server.releaseGate(4)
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
        browser.loadErrorPage?.retryHandler?()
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
            var calls = 0
            func webView(_ webView: WKWebView, decidePolicyFor navigationResponse: WKNavigationResponse, decisionHandler: @escaping @MainActor (WKNavigationResponsePolicy) -> Void) {
                calls += 1
                decisionHandler(.cancel)
            }
        }
        let canceller = Canceller()
        web.navigationDelegate = canceller
        _ = web.load(URLRequest(url: url("/status/500")))
        // [EN] The answer reached the delegate (no fixed wait): then the load is over and nothing was shown. [CN] 应答到达了 delegate（不靠固定等待）：此时加载已结束，没有显示任何错误页。
        waitFor { canceller.calls == 1 && !self.web.isLoading }
        XCTAssertEqual(canceller.calls, 1)
        XCTAssertFalse(browser.pageLoadState.showsFailure, "an answer that is not shown is no failure")
        withExtendedLifetime(canceller) {}
    }

    // [EN] The scenario of the error page follows the failure: a load that failed, a status of 500 or more, a status of 400 to 499.
    // [CN] 错误页的场景跟随失败原因：加载失败、状态码不小于 500、状态码 400 至 499。
    func testTheErrorPageHasAScenarioForTheKindOfFailure() {
        _ = web.load(URLRequest(url: url("/status/503")))
        waitFor { self.browser.pageLoadState.failureDescription == "HTTP 503" }
        XCTAssertEqual(browser.loadErrorPage?.scenario, .serverError)
        _ = web.load(URLRequest(url: url("/status/404")))
        waitFor { self.browser.pageLoadState.failureDescription == "HTTP 404" }
        XCTAssertEqual(browser.loadErrorPage?.scenario, .retryOutlinedButton)
        // [EN] A load that failed (as `didFailProvisionalNavigation` reports it; the simulator does not deliver a refused connection to a port as a failure). [CN] 加载失败（与 `didFailProvisionalNavigation` 的报告方式相同；模拟器不会把被拒绝的端口连接作为失败交付）。
        browser.navigationFailed(of: web, error: NSError(domain: NSURLErrorDomain, code: NSURLErrorCannotConnectToHost, userInfo: [NSURLErrorFailingURLErrorKey: url("/other")]))
        XCTAssertTrue(browser.pageLoadState.showsFailure)
        XCTAssertEqual(browser.pageLoadState.failureDescription?.hasPrefix("HTTP"), false)
        XCTAssertEqual(browser.loadErrorPage?.scenario, .retryButton)
    }

    // [EN] Retry on the error page of a form POST loads the address with GET: the server sees one POST only.
    // [CN] 表单 POST 的错误页上的"重试"以 GET 加载该地址：服务器只看到一次 POST。
    func testRetryAfterAFormPostDoesNotSendThePostAgain() {
        loadAndSettle("/formpage")
        _ = evaluate("document.getElementById('f').submit(); 1", in: web)
        waitFor { self.browser.pageLoadState.failureDescription == "HTTP 500" }
        waitFor { !self.web.isLoading }
        XCTAssertEqual(server.requests.filter { $0.hasPrefix("POST /postform") }.count, 1)
        browser.retry()
        waitFor { !self.browser.pageLoadState.showsFailure && !self.web.isLoading }
        XCTAssertEqual(evaluate("document.body.innerText", in: web) as? String, "get ok", "Retry loaded the address with GET")
        XCTAssertEqual(server.requests.filter { $0.hasPrefix("POST /postform") }.count, 1, "the form was not sent again")
        XCTAssertTrue(server.requests.contains { $0.hasPrefix("GET /postform") })
    }

    // [EN] A Retry between the answer's headers and its first body byte loads the failing address, not the page before it.
    // [CN] 在应答头与第一个正文字节之间点"重试"，加载的是出错的地址，而不是它之前的页面。
    func testRetryBeforeTheFailingPageCommitsLoadsTheFailingAddress() throws {
        loadAndSettle("/page")
        server.flakyStatus = 500
        _ = web.load(URLRequest(url: url("/flakyslow")))
        waitFor { self.browser.pageLoadState.showsFailure }
        try XCTSkipIf(web.backForwardList.currentItem?.url.path == "/flakyslow", "the failing page was committed already (the Mac is too fast or too slow for this window)")
        XCTAssertEqual(web.backForwardList.currentItem?.url.path, "/page", "the failing page is not committed yet")
        server.flakyStatus = 200
        browser.retry()
        waitFor { !self.browser.pageLoadState.showsFailure && !self.web.isLoading && self.web.url?.path == "/flakyslow" }
        XCTAssertEqual(web.url?.path, "/flakyslow", "Retry loaded the failing address")
        XCTAssertEqual(evaluate("document.body.innerText", in: web) as? String, "flaky 200")
    }

    // [EN] The page behind the error page changes its own address while it still loads: that is no new page, the error page stays.
    // [CN] 错误页后面的页面在仍在加载时改了自己的地址：这不是新页面，错误页保持。
    func testTheErrorPageStaysWhenThePageBehindItReplacesItsOwnAddress() {
        _ = web.load(URLRequest(url: url("/replace500")))
        waitFor { self.browser.pageLoadState.showsFailure }
        waitFor { self.web.url?.path == "/replaced" }
        RunLoop.main.run(until: Date(timeIntervalSinceNow: 1.5))
        XCTAssertTrue(browser.pageLoadState.showsFailure, "replaceState does not remove the error page")
        server.releaseGate()
        waitFor { !self.web.isLoading }
        XCTAssertTrue(browser.pageLoadState.showsFailure)
    }

    // [EN] The same address answered well this time, while the first load of it still runs (an image waits): the error page leaves.
    // [CN] 同一地址这次应答正常，而它的第一次加载仍在进行（一张图片在等待）：错误页退出。
    func testTheSameAddressAnsweredWellThisTimeRemovesTheErrorPage() {
        server.flakyStatus = 500
        _ = web.load(URLRequest(url: url("/flakyimg")))
        waitFor { self.browser.pageLoadState.showsFailure }
        server.flakyStatus = 200
        _ = web.load(URLRequest(url: url("/flakyimg")))
        waitFor { !self.browser.pageLoadState.showsFailure }
        XCTAssertFalse(browser.pageLoadState.showsFailure)
        server.releaseGate(2)
        waitFor { !self.web.isLoading }
    }
}
