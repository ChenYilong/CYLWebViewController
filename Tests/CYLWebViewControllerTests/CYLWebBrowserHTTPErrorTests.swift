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
        // [EN] A load that failed (as `didFailProvisionalNavigation` reports it; built by hand here because this test only looks at the scenario). A real closed port does arrive as this failure on the simulator (`CYLWebBrowserBackOnErrorPageTests` loads one: a local server that was started and stopped); a low fixed port such as 1 did not fail within 60 s there. [CN] 加载失败（与 `didFailProvisionalNavigation` 的报告方式相同；这里手工构造，因为这个测试只看场景）。真实的关闭端口在模拟器上确实以这种失败到达（`CYLWebBrowserBackOnErrorPageTests` 加载的就是：先启动再停止的本地服务器）；固定的低端口如 1 在那里 60 秒内没有失败。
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

    // [EN] A Retry between the answer's headers and the commit of its page loads the failing address, not the page before it. The body waits at the gate (`nosniff`, so WebKit does not sniff for the type first).
    //      iOS 18 and later: Retry is made after the error page shows, with the body held. Before iOS 18 (measured on 17.5) WebKit gives no decision on the answer until the first body bytes arrive, so that window does not exist:
    //      there Retry is made inside the answer handler, right after the browser has seen the 500.
    // [CN] 在应答头与其页面提交之间点"重试"，加载的是出错的地址，而不是它之前的页面。正文在 gate 处等待（`nosniff`，WebKit 不会先嗅探类型）。
    //      iOS 18 及以上：正文被扣住时错误页已显示，随后点"重试"。iOS 18 之前（17.5 实测）WebKit 在第一批正文字节到达之前不会对应答作出决定，不存在这个窗口：
    //      因此在应答回调内、浏览器刚得知 500 之后点"重试"。
    func testRetryBeforeTheFailingPageCommitsLoadsTheFailingAddress() {
        loadAndSettle("/page")
        var retried = false
        var behindPage = ""
        if #unavailable(iOS 18) {
            let browserHandler = web.navigationResponseHandler
            web.navigationResponseHandler = { [unowned self] webView, response in
                browserHandler?(webView, response)
                guard !retried, (response.response as? HTTPURLResponse)?.statusCode == 500 else { return }
                retried = true
                behindPage = webView.backForwardList.currentItem?.url.path ?? ""
                server.flakyStatus = 200
                browser.retry()
            }
        }
        server.flakyStatus = 500
        _ = web.load(URLRequest(url: url("/flakyslow")))
        if #available(iOS 18, *) {
            waitFor { self.browser.pageLoadState.showsFailure }
            XCTAssertEqual(web.backForwardList.currentItem?.url.path, "/page", "the failing page is not committed yet (its body waits at the gate)")
            server.flakyStatus = 200
            browser.retry()
            server.releaseGate(2)
        } else {
            server.releaseGate(2)
            waitFor { retried }
            XCTAssertEqual(behindPage, "/page", "the failing page was not committed when Retry was made")
        }
        waitFor { !self.browser.pageLoadState.showsFailure && !self.web.isLoading && self.web.url?.path == "/flakyslow" }
        XCTAssertEqual(web.url?.path, "/flakyslow", "Retry loaded the failing address")
        XCTAssertEqual(evaluate("document.body.innerText", in: web) as? String, "flaky 200")
    }

    private func postCount(_ path: String) -> Int { server.requests.filter { $0.hasPrefix("POST \(path)") }.count }
    private func getCount(_ path: String) -> Int { server.requests.filter { $0.hasPrefix("GET \(path)") }.count }

    // [EN] Back to a page of the page cache while the 503 page behind the error page still loads: the error page leaves.
    // [CN] 错误页后面的 503 页面仍在加载时后退到页面缓存中的页面：错误页退出。
    func testBackToAPageFromTheCacheLeavesTheErrorPageWhileThe503PageStillLoads() {
        _ = web.load(URLRequest(url: url("/page#sec")))
        waitFor { self.web.url?.path == "/page" && !self.web.isLoading }
        server.flakyStatus = 503
        _ = web.load(URLRequest(url: url("/flakyimg")))
        waitFor { self.browser.pageLoadState.failureDescription == "HTTP 503" && self.web.url?.path == "/flakyimg" }
        XCTAssertTrue(web.isLoading, "the 503 page still loads (its image waits at the gate)")
        _ = web.goBack()
        waitFor { self.web.url?.path == "/page" }
        RunLoop.main.run(until: Date(timeIntervalSinceNow: 1.5))
        XCTAssertFalse(browser.pageLoadState.showsFailure, "the page on screen is a healthy one")
    }

    // [EN] The same when the new address carries a `#fragment` (WebKit shows it in `webView.url` while it loads).
    // [CN] 新地址带有 `#fragment` 时同样如此（加载期间 WebKit 在 `webView.url` 中显示它）。
    func testANewAddressWithAFragmentLeavesTheErrorPageWhileThe503PageStillLoads() {
        server.flakyStatus = 503
        _ = web.load(URLRequest(url: url("/flakyimg")))
        waitFor { self.browser.pageLoadState.failureDescription == "HTTP 503" && self.web.url?.path == "/flakyimg" }
        XCTAssertTrue(web.isLoading)
        // [EN] The new address answers at the gate only: the error page must leave before its server answers. [CN] 新地址只在 gate 处应答：错误页必须在它的服务器应答之前退出。
        _ = web.load(URLRequest(url: url("/gate#sec")))
        waitFor { self.web.url?.path == "/gate" }
        RunLoop.main.run(until: Date(timeIntervalSinceNow: 1.5))
        XCTAssertFalse(browser.pageLoadState.showsFailure, "the new address replaced the error page")
    }

    // [EN] Retry while the failing page still loads (an image waits): the page loads again, no stored answer is shown and a form is not sent twice.
    // [CN] 出错的页面仍在加载（一张图片在等待）时点"重试"：页面重新加载，不会再次显示保存的应答，表单也不会被发送两次。
    // [EN] The answer may be kept for ten minutes (`max-age`): without the repair a "go to the current entry" shows the stored 503 and sends nothing.
    // [CN] 应答可被保存十分钟（`max-age`）：没有这个修复时，"前往当前条目"会显示保存的 503，不发任何请求。
    func testRetryWhileTheFailingPageStillLoadsSendsAGetRequest() {
        server.flakyStatus = 503
        _ = web.load(URLRequest(url: url("/flakyimgcached")))
        waitFor { self.browser.pageLoadState.showsFailure && self.web.url?.path == "/flakyimgcached" }
        XCTAssertTrue(web.isLoading)
        XCTAssertEqual(getCount("/flakyimgcached"), 1)
        server.flakyStatus = 200
        browser.retry()
        waitFor(10) { self.getCount("/flakyimgcached") == 2 }
        XCTAssertEqual(getCount("/flakyimgcached"), 2, "Retry sent a request")
    }

    func testRetryWhileTheFailingPostPageStillLoadsSendsOneGetAndNoSecondPost() {
        loadAndSettle("/formpageimg")
        _ = evaluate("document.getElementById('f').submit(); 1", in: web)
        waitFor { self.browser.pageLoadState.failureDescription == "HTTP 500" && self.web.url?.path == "/postformimg" }
        XCTAssertTrue(web.isLoading, "the page of the POST still loads (its image waits at the gate)")
        browser.retry()
        waitFor(10) { self.getCount("/postformimg") == 1 }
        RunLoop.main.run(until: Date(timeIntervalSinceNow: 1))
        XCTAssertEqual(getCount("/postformimg"), 1, "Retry loaded the address with GET")
        XCTAssertEqual(postCount("/postformimg"), 1, "the form was not sent again")
    }

    // [EN] A Retry that fails in the network keeps the rule: the next Retry loads the address with GET, it never sends the form.
    // [CN] 在网络中失败的重试保持规则：下一次重试以 GET 加载该地址，绝不发送表单。
    func testARetryThatFailsInTheNetworkDoesNotMakeTheNextOneSendThePostAgain() {
        loadAndSettle("/formpage")
        _ = evaluate("document.getElementById('f').submit(); 1", in: web)
        waitFor { self.browser.pageLoadState.failureDescription == "HTTP 500" }
        waitFor { !self.web.isLoading }
        server.dropsPostformGet = true
        browser.retry()
        waitFor { self.browser.pageLoadState.showsFailure && self.browser.pageLoadState.failureDescription?.hasPrefix("HTTP") == false }
        server.dropsPostformGet = false
        browser.retry()
        waitFor { !self.browser.pageLoadState.showsFailure && !self.web.isLoading }
        XCTAssertEqual(postCount("/postform"), 1, "the form was sent once only")
        XCTAssertEqual(evaluate("document.body.innerText", in: web) as? String, "get ok")
    }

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
