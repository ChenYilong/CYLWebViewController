import WebKit
import XCTest
@testable import CYLWebViewController

private final class CYLTerminationRecorder: NSObject, WKNavigationDelegate {
    var terminations = 0
    var finished: XCTestExpectation?

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        finished?.fulfill()
        finished = nil
    }

    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        terminations += 1
    }
}

/// [EN] Cases found when every note was checked again (task 21): the `document.cookie` hook driven from a page, the
///      path of a cookie set in a subdirectory, a web view that comes back out of the pool, a navigation delegate
///      that handles the end of the web content process, and the release of a web view with its engine.
/// [CN] 逐篇复核笔记（任务 21）时补充的用例：由页面驱动的 `document.cookie` hook、子目录中设置的 cookie 的 path、
///      从复用池再次取出的 WebView、自行处理 WebContent 进程结束的 navigation delegate、WebView 与 engine 的释放。
final class CYLWebViewControllerNoteReviewTests: XCTestCase {
    private var server = CYLLocalHTTPServer()
    private let waiter = CYLNavigationWaiter()
    private var window: UIWindow?
    private var engine: CYLJSBridgeEngine?

    private var site: String { "http://127.0.0.1:\(server.port)" }

    override func setUp() {
        super.setUp()
        server = CYLLocalHTTPServer()
        XCTAssertTrue(server.start())
        deleteTestCookies()
    }

    override func tearDown() {
        deleteTestCookies()
        engine?.config.enableAjaxHook = false
        engine = nil
        URLProtocol.cylUnregisterScheme("http")
        URLProtocol.cylUnregisterScheme("https")
        window?.isHidden = true
        window = nil
        server.stop()
        super.tearDown()
    }

    private func deleteTestCookies() {
        let storage = HTTPCookieStorage.shared
        for cookie in storage.cookies ?? [] where cookie.domain == "127.0.0.1" && cookie.name.hasPrefix("cyl") {
            storage.deleteCookie(cookie)
        }
    }

    private func show(_ webView: WKWebView) {
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 320, height: 480))
        window.addSubview(webView)
        window.isHidden = false
        self.window = window
    }

    private func makeHookedWebView(at path: String) -> CYLWebView {
        let webView = makeWebView()
        show(webView)
        webView.navigationDelegate = waiter
        let engine = CYLJSBridgeEngine.bridge(for: webView)
        engine.config.enableAjaxHook = true
        self.engine = engine
        loadPage(URL(string: site + path) ?? URL(fileURLWithPath: "/"), in: webView, waiter: waiter)
        return webView
    }

    private func appCookie(_ name: String, timeout: TimeInterval = 10) -> HTTPCookie? {
        let deadline = Date(timeIntervalSinceNow: timeout)
        while deadline.timeIntervalSinceNow > 0 {
            if let cookie = (HTTPCookieStorage.shared.cookies ?? []).first(where: { $0.name == name && $0.domain == "127.0.0.1" }) {
                return cookie
            }
            RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.1))
        }
        return nil
    }

    // MARK: - The document.cookie hook, driven from a page

    /// [EN] `document.cookie = …` in a hooked page reaches the app's store, without any copy of the stores.
    /// [CN] 被 hook 的页面中执行 `document.cookie = …`，无需复制存储即可到达 App 的存储。
    func testCookieSetByThePageReachesTheAppStoreThroughTheHook() throws {
        let webView = makeHookedWebView(at: "/page")
        evaluate("document.cookie = 'cylPage=1'; 1", in: webView)
        let cookie = try XCTUnwrap(appCookie("cylPage"), "the cookie did not reach the app's store")
        XCTAssertEqual(cookie.value, "1")
        XCTAssertEqual(cookie.path, "/")
        XCTAssertTrue(cookie.isSessionOnly)
        XCTAssertTrue((evaluate("document.cookie", in: webView) as? String ?? "").contains("cylPage=1"))
    }

    /// [EN] `document.cookie` read in a hooked page is answered from the app's store: a cookie the app set is there,
    ///      an HttpOnly one is not.
    /// [CN] 被 hook 的页面读取 `document.cookie` 时由 App 的存储作答：App 设置的 cookie 可见，HttpOnly 的不可见。
    func testCookieSetByTheAppIsReadByThePageThroughTheHook() throws {
        let webView = makeHookedWebView(at: "/page")
        let url = try XCTUnwrap(URL(string: site + "/page"))
        for header in ["cylNative=1; Path=/", "cylHidden=1; Path=/; HttpOnly"] {
            let cookies = HTTPCookie.cookies(withResponseHeaderFields: ["Set-Cookie": header], for: url)
            cookies.forEach { HTTPCookieStorage.shared.setCookie($0) }
        }
        let visible = evaluate("document.cookie", in: webView) as? String ?? "no answer"
        XCTAssertTrue(visible.contains("cylNative=1"), visible)
        XCTAssertFalse(visible.contains("cylHidden"), visible)
    }

    /// [EN] A cookie set without a path in a page of a subdirectory gets that directory as its path, as in a browser
    ///      (with "/" the app would hold a second cookie of the same name after the next copy of the stores).
    /// [CN] 在子目录页面中未指定 path 设置的 cookie，其 path 为该目录，与浏览器一致
    ///      （若为 "/"，下一次复制存储后 App 中会出现同名的第二个 cookie）。
    func testCookieSetInASubdirectoryGetsThatDirectoryAsItsPath() throws {
        let webView = makeHookedWebView(at: "/dir/page")
        evaluate("document.cookie = 'cylDir=1'; 1", in: webView)
        let cookie = try XCTUnwrap(appCookie("cylDir"), "the cookie did not reach the app's store")
        XCTAssertEqual(cookie.path, "/dir")
        let copied = expectation(description: "copy")
        CYLWebViewCookieManager.copyWKHTTPCookieStoreToNSHTTPCookieStorage(forWebViewOniOS11: webView) { copied.fulfill() }
        wait(for: [copied], timeout: 20)
        let all = (HTTPCookieStorage.shared.cookies ?? []).filter { $0.name == "cylDir" && $0.domain == "127.0.0.1" }
        XCTAssertEqual(all.map(\.path), ["/dir"], "one cookie, not one per store")
    }

    /// [EN] With the hook off, every `load` replaces the cookie script. The bridge script must stay: the list of user
    ///      scripts that WebKit hands out is its own live array, and removing all scripts emptied the "copy" too.
    /// [CN] hook 关闭时，每次 `load` 都会替换 cookie 脚本。bridge 脚本必须保留：WebKit 返回的用户脚本列表是它自己的
    ///      活动数组，移除全部脚本时“副本”也被清空。
    func testTheBridgeSurvivesRepeatedLoadsWithTheHookOff() throws {
        let webView = makeWebView()
        show(webView)
        webView.navigationDelegate = waiter
        _ = CYLJSBridgeEngine.bridge(for: webView)
        let cookie = try XCTUnwrap(HTTPCookie(properties: [.name: "cylKeep", .value: "1", .domain: "127.0.0.1", .path: "/"]))
        HTTPCookieStorage.shared.setCookie(cookie)
        for path in ["/page", "/landing", "/page"] {
            loadPage(try XCTUnwrap(URL(string: site + path)), in: webView, waiter: waiter)
            XCTAssertEqual(evaluate("!!window.CYLJSBridge && !!window.CYLJSBridgeConfig", in: webView) as? Bool, true, "after loading \(path)")
        }
        let cookieScripts = webView.configuration.userContentController.userScripts.filter { $0.source.contains("cylKeep") }.count
        XCTAssertEqual(cookieScripts, 1)
    }

    // MARK: - A web view that comes back out of the pool

    /// [EN] The list-cell question of the Q&A note: what the last user left (page, history, sessionStorage, engine)
    ///      is gone when the web view is taken again.
    /// [CN] Q&A 笔记中的列表复用问题：再次取出 WebView 时，上一个使用者留下的内容（页面、历史、sessionStorage、engine）已清除。
    func testAWebViewTakenAgainFromThePoolIsClean() throws {
        // [EN] A web view that has shown a page is reused only with the private API allowed (see the test below).
        // [CN] 展示过页面的 WebView 只有在允许私有 API 时才会被复用（见下一个测试）。
        WKWebView.cylAllowsPrivateWebKitAPI = true
        defer { WKWebView.cylAllowsPrivateWebKitAPI = false }
        let pool = CYLWebViewPool.sharedInstance()
        pool.clearAllReusableWebViews()
        defer { pool.clearAllReusableWebViews() }
        let holder = NSObject()
        let first = try XCTUnwrap(pool.dequeueWebView(with: CYLWebView.self, webViewHolder: holder) as? CYLWebView)
        show(first)
        first.navigationDelegate = waiter
        _ = CYLJSBridgeEngine.bridge(for: first)
        loadPage(try XCTUnwrap(URL(string: site + "/page")), in: first, waiter: waiter)
        loadPage(try XCTUnwrap(URL(string: site + "/landing")), in: first, waiter: waiter)
        evaluate("sessionStorage.setItem('k', 'old'); 1", in: first)
        XCTAssertTrue(first.canGoBack, "back list: \(first.backForwardList.backList.map { $0.url.path }), now \(first.url?.path ?? "nil")")
        XCTAssertEqual(first.backForwardList.backList.map { $0.url.path }, ["/page"], "the first page after the pool stays in the back list")
        pool.enqueueWebView(first)

        // [EN] The pool also holds the web view that was made ahead when the page finished; take until the used one
        //      comes out again.
        // [CN] 池中还有页面加载完成时提前创建的 webView；一直取，直到用过的那个再次被取出。
        var taken: [CYLWebView] = []
        for _ in 0..<4 {
            guard let webView = pool.dequeueWebView(with: CYLWebView.self, webViewHolder: holder) as? CYLWebView else { break }
            taken.append(webView)
            if webView === first { break }
        }
        let second = try XCTUnwrap(taken.last)
        XCTAssertTrue(second === first, "the web view is used again")
        XCTAssertNil(second.cylEngine)
        show(second)
        second.navigationDelegate = waiter
        // [EN] The old page is replaced by an empty one. [CN] 旧页面被空页面取代。
        var text = "?"
        let deadline = Date(timeIntervalSinceNow: 20)
        while deadline.timeIntervalSinceNow > 0 {
            text = evaluate("document.body ? document.body.innerText : ''", in: second) as? String ?? "?"
            if text.isEmpty { break }
            RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.2))
        }
        XCTAssertEqual(text, "", "the page of the last user is still shown")
        loadPage(try XCTUnwrap(URL(string: site + "/page")), in: second, waiter: waiter)
        XCTAssertTrue(evaluate("sessionStorage.getItem('k')", in: second) is NSNull)
        XCTAssertFalse(second.canGoBack, "the history of the last user is still there")
    }

    // MARK: - White screen

    /// [EN] A navigation delegate that implements `webViewWebContentProcessDidTerminate` gets the callback through
    ///      `CYLWebView`, once; WebKit then leaves the reload to it.
    /// [CN] 实现了 `webViewWebContentProcessDidTerminate` 的 navigation delegate 经由 `CYLWebView` 收到一次回调；
    ///      此时 WebKit 把刷新交给它。
    func testADelegateThatHandlesTheEndOfTheProcessIsCalledOnce() throws {
        let webView = makeWebView()
        show(webView)
        let recorder = CYLTerminationRecorder()
        webView.navigationDelegate = recorder
        let loaded = expectation(description: "page")
        recorder.finished = loaded
        webView.load(URLRequest(url: try XCTUnwrap(URL(string: site + "/page"))))
        wait(for: [loaded], timeout: 60)
        let pageRequests = { self.server.requests.filter { $0.contains("/page") }.count }
        let before = pageRequests()
        let pid = try XCTUnwrap((webView.value(forKey: "_webProcessIdentifier") as? NSNumber)?.int32Value)
        XCTAssertEqual(kill(pid, SIGKILL), 0)
        let deadline = Date(timeIntervalSinceNow: 30)
        while deadline.timeIntervalSinceNow > 0, recorder.terminations == 0 {
            RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.2))
        }
        RunLoop.current.run(until: Date(timeIntervalSinceNow: 2))
        XCTAssertEqual(recorder.terminations, 1)
        XCTAssertEqual(pageRequests(), before, "WebKit does not reload when the delegate takes the callback")
        // [EN] The delegate's reload brings the page back. [CN] delegate 调用 reload 后页面恢复。
        let reloaded = expectation(description: "reload")
        recorder.finished = reloaded
        webView.reload()
        wait(for: [reloaded], timeout: 60)
        XCTAssertEqual(evaluate("document.body.innerText", in: webView) as? String, "page")
    }

    // MARK: - Release

    /// [EN] A web view with an engine, a module call and the hook on is released with its engine: no retain cycle
    ///      through the message handler, the config or a session.
    /// [CN] 带有 engine、发生过模块调用且开启 hook 的 WebView 能与其 engine 一起释放：message handler、config、
    ///      session 都没有造成循环引用。
    func testAWebViewAndItsEngineAreReleased() {
        weak var weakWebView: CYLWebView?
        weak var weakEngine: CYLJSBridgeEngine?
        autoreleasepool {
            let webView = makeHookedWebView(at: "/page")
            weakWebView = webView
            weakEngine = engine
            evaluate("var x = new XMLHttpRequest(); x.open('POST', '/echo', false); x.send('a=1'); 1", in: webView)
            engine?.config.enableAjaxHook = false
            engine = nil
            webView.navigationDelegate = nil
            webView.removeFromSuperview()
            window?.isHidden = true
            window = nil
        }
        let deadline = Date(timeIntervalSinceNow: 20)
        while deadline.timeIntervalSinceNow > 0, weakWebView != nil || weakEngine != nil {
            autoreleasepool { RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.2)) }
        }
        XCTAssertNil(weakWebView, "the web view is still alive")
        XCTAssertNil(weakEngine, "the engine is still alive")
    }
}
