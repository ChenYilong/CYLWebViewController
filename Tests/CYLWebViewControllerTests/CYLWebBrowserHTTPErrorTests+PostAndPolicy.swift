import XCTest
import WebKit
@testable import CYLWebViewController

/// [EN] The load-with-GET rule, the page that changes its own address, and the variants of the action policy. [CN] “以 GET 加载”规则、改变自身地址的页面与导航动作策略的两个变体。
extension CYLWebBrowserHTTPErrorTests {
    // [EN] The "load with GET" rule belongs to the page of the POST: another tab, Back and a page without an HTTP answer end it.
    // [CN] "以 GET 加载"的规则属于 POST 的页面：另一个标签页、后退、没有 HTTP 应答的页面都会结束它。
    private func showAPostFailure() {
        loadAndSettle("/formpage")
        _ = evaluate("document.getElementById('f').submit(); 1", in: web)
        waitFor { self.browser.pageLoadState.failureDescription == "HTTP 500" }
        waitFor { !self.web.isLoading }
        XCTAssertTrue(browser.retryLoadsWithGET, "after the POST 500")
    }

    // [EN] The rule belongs to the page: another tab has none, and the page has it again when it is shown again; a refresh then sends one GET and no second POST.
    // [CN] 该规则属于页面：另一个标签页没有它，页面再次显示时它又在；此时刷新发送一次 GET，不会再次发送 POST。
    func testTheLoadWithGetRuleBelongsToThePageAcrossTabs() {
        showAPostFailure()
        _ = browser.openPage(nil)
        XCTAssertFalse(browser.retryLoadsWithGET, "the new tab has no such rule")
        browser.showPage(at: 0)
        XCTAssertTrue(browser.retryLoadsWithGET, "the page has it again")
        browser.refresh(web)
        waitFor(10) { self.getCount("/postform") == 1 }
        RunLoop.main.run(until: Date(timeIntervalSinceNow: 1))
        XCTAssertEqual(getCount("/postform"), 1, "the refresh loaded the address with GET")
        XCTAssertEqual(postCount("/postform"), 1, "the form was not sent again")
    }

    func testBackEndsTheLoadWithGetRule() {
        showAPostFailure()
        _ = web.goBack()
        waitFor { self.web.url?.path == "/formpage" && !self.web.isLoading }
        XCTAssertFalse(browser.retryLoadsWithGET)
    }

    func testAPageWithoutAnHTTPAnswerEndsTheLoadWithGetRule() throws {
        showAPostFailure()
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("cyl-get-rule-\(UUID().uuidString).html")
        try "<html><body>file</body></html>".write(to: file, atomically: true, encoding: .utf8)
        defer { try? FileManager.default.removeItem(at: file) }
        _ = web.load(URLRequest(url: file))
        waitFor { self.web.url?.isFileURL == true && !self.web.isLoading }
        XCTAssertFalse(browser.retryLoadsWithGET)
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

    // [EN] The 503 page that still loads goes to a `#fragment` of its own address (the web view shows it already when the action is decided): nothing loads, the error page stays.
    // [CN] 仍在加载的 503 页面前往自己地址的 `#fragment`（决定该动作时 web view 已经显示它）：没有加载任何页面，错误页保持。
    func testAFragmentChangeOfThe503PageThatStillLoadsKeepsTheErrorPage() {
        server.flakyStatus = 503
        _ = web.load(URLRequest(url: url("/flakyimg")))
        waitFor { self.browser.pageLoadState.failureDescription == "HTTP 503" && self.web.url?.path == "/flakyimg" }
        XCTAssertTrue(web.isLoading)
        _ = web.load(URLRequest(url: url("/flakyimg#sec")))
        waitFor { self.web.url?.fragment == "sec" }
        RunLoop.main.run(until: Date(timeIntervalSinceNow: 1.5))
        XCTAssertTrue(browser.pageLoadState.showsFailure, "no page was loaded, the error page stays")
    }

    // [EN] A status error page whose page changes its own address (`replaceState`): the field shows the address of the page.
    // [CN] 状态码错误页的页面改了自己的地址（`replaceState`）：地址栏显示页面的地址。
    func testTheFieldFollowsTheAddressThatThePageBehindAStatusErrorSetsItself() {
        _ = web.load(URLRequest(url: url("/replace500")))
        waitFor { self.browser.pageLoadState.showsFailure }
        waitFor { self.web.url?.path == "/replaced" }
        RunLoop.main.run(until: Date(timeIntervalSinceNow: 1))
        XCTAssertTrue(browser.pageLoadState.showsFailure)
        XCTAssertEqual(URL(string: browser.addressBar.text ?? "")?.path, "/replaced")
    }

    // [EN] The same address answered well this time, while the first load of it still runs (an image waits): the error page leaves. This shows the visible result only: the
    //      branch of `responseReceived` that ends the error page is a safety net (the load of the new answer also ends it).
    // [CN] 同一地址这次应答正常，而它的第一次加载仍在进行（一张图片在等待）：错误页退出。这里只展示可见结果：`responseReceived` 中结束错误页的分支是保险措施
    //      （新应答的加载本身也会结束它）。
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

    // MARK: - The two variants of the action policy / 导航动作策略的两个变体

    private final class PlainPolicyDelegate: NSObject, WKNavigationDelegate {
        var calls = 0
        var answer: WKNavigationActionPolicy = .allow
        func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction, decisionHandler: @escaping @MainActor (WKNavigationActionPolicy) -> Void) {
            calls += 1
            decisionHandler(answer)
        }
    }

    private final class PreferencesPolicyDelegate: NSObject, WKNavigationDelegate {
        var calls = 0
        var answer: WKNavigationActionPolicy = .allow
        var scriptsOff = false
        func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction, preferences: WKWebpagePreferences,
                     decisionHandler: @escaping @MainActor (WKNavigationActionPolicy, WKWebpagePreferences) -> Void) {
            calls += 1
            if scriptsOff { preferences.allowsContentJavaScript = false }
            decisionHandler(answer, preferences)
        }
    }

    func testADelegateWithThePlainVariantGetsOneCallPerActionAndItsCancelIsRespected() {
        let delegate = PlainPolicyDelegate()
        web.navigationDelegate = delegate
        loadAndSettle("/page")
        XCTAssertEqual(delegate.calls, 1)
        delegate.answer = .cancel
        _ = web.load(URLRequest(url: url("/other")))
        waitFor { delegate.calls == 2 }
        RunLoop.main.run(until: Date(timeIntervalSinceNow: 1))
        XCTAssertEqual(delegate.calls, 2)
        XCTAssertEqual(web.url?.path, "/page", "the cancel was respected")
        withExtendedLifetime(delegate) {}
    }

    func testADelegateWithThePreferencesVariantGetsOneCallPerActionAndItsAnswerIsRespected() {
        let delegate = PreferencesPolicyDelegate()
        web.navigationDelegate = delegate
        loadAndSettle("/scriptpage")
        XCTAssertEqual(delegate.calls, 1)
        XCTAssertEqual(evaluate("document.title", in: web) as? String, "yes", "control: the page script runs")
        delegate.scriptsOff = true
        _ = web.load(URLRequest(url: url("/scriptpage?off")))
        waitFor { delegate.calls == 2 && self.web.url?.query == "off" && !self.web.isLoading }
        XCTAssertEqual(delegate.calls, 2)
        XCTAssertEqual(evaluate("document.title", in: web) as? String, "no", "the app's preferences (no page script) were respected")
        delegate.answer = .cancel
        _ = web.load(URLRequest(url: url("/other")))
        waitFor { delegate.calls == 3 }
        RunLoop.main.run(until: Date(timeIntervalSinceNow: 1))
        XCTAssertEqual(delegate.calls, 3)
        XCTAssertEqual(web.url?.path, "/scriptpage", "the cancel was respected")
        withExtendedLifetime(delegate) {}
    }

    // [EN] The method is recorded for the preferences variant too (a Retry after a POST must not send the form again), and the action handler hears the action.
    // [CN] 带 preferences 的变体同样记录 HTTP 方法（POST 之后的重试不能再次发送表单），动作回调也能收到该动作。
    func testThePreferencesVariantRecordsThePostAndRetryDoesNotSendItAgain() {
        let delegate = PreferencesPolicyDelegate()
        web.navigationDelegate = delegate
        loadAndSettle("/formpage")
        _ = evaluate("document.getElementById('f').submit(); 1", in: web)
        waitFor { self.browser.pageLoadState.failureDescription == "HTTP 500" }
        waitFor { !self.web.isLoading }
        XCTAssertEqual(web.lastMainFrameMethod, "POST")
        browser.retry()
        waitFor { !self.browser.pageLoadState.showsFailure && !self.web.isLoading }
        XCTAssertEqual(postCount("/postform"), 1, "the form was not sent again")
        withExtendedLifetime(delegate) {}
    }
}
