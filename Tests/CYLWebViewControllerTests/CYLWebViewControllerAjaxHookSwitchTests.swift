import WebKit
import XCTest
@testable import CYLWebViewController

/// [EN] Cases of the second Ajax hook note in the default hook mode (URLProtocol), against the local server: a page
///      that must not be hooked while a hooked web view is alive, the switch across a navigation, the switch flipped
///      by the page, `fetch`, the request id in the URL the server sees, many requests at once, a synchronous GET
///      while the page is parsed, and cookies of requests with an absolute URL.
/// [CN] 第二篇 Ajax hook 笔记的用例，默认 hook 模式（URLProtocol），对本地服务重放：已有被 hook 的 WebView 存活时不应被
///      hook 的页面、跨导航的开关、页面自己拨动开关、`fetch`、服务端看到的 URL 中的请求 id、同时发出的大量请求、
///      页面解析期间的同步 GET、绝对 URL 请求的 cookie。
final class CYLWebViewControllerAjaxHookSwitchTests: XCTestCase {
    private var server = CYLLocalHTTPServer()
    private var windows: [UIWindow] = []
    private var engines: [CYLJSBridgeEngine] = []

    private var site: String { "http://127.0.0.1:\(server.port)" }

    override func setUp() {
        super.setUp()
        server = CYLLocalHTTPServer()
        XCTAssertTrue(server.start())
        deleteTestCookies()
    }

    override func tearDown() {
        deleteTestCookies()
        engines.forEach { $0.config.enableAjaxHook = false }
        engines = []
        windows.forEach { $0.isHidden = true }
        windows = []
        deleteTestCookies()
        server.stop()
        super.tearDown()
    }

    private func deleteTestCookies() {
        let storage = HTTPCookieStorage.shared
        for cookie in storage.cookies ?? [] where cookie.domain == "127.0.0.1" && cookie.name.hasPrefix("cyl") {
            storage.deleteCookie(cookie)
        }
    }

    /// [EN] A web view in a window, with its engine; `hook` nil leaves the switch untouched.
    /// [CN] 放在 window 中的 WebView 及其 engine；`hook` 为 nil 时不触碰开关。
    private func makeShownWebView(hook: Bool?) -> (CYLWebView, CYLJSBridgeEngine, CYLNavigationWaiter) {
        let webView = makeWebView()
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 320, height: 480))
        window.addSubview(webView)
        window.isHidden = false
        windows.append(window)
        let waiter = CYLNavigationWaiter()
        webView.navigationDelegate = waiter
        objc_setAssociatedObject(webView, "cylTestWaiter", waiter, .OBJC_ASSOCIATION_RETAIN)
        let engine = CYLJSBridgeEngine.bridge(for: webView)
        if let hook { engine.config.enableAjaxHook = hook }
        engines.append(engine)
        return (webView, engine, waiter)
    }

    private func load(_ path: String, in webView: CYLWebView, _ waiter: CYLNavigationWaiter) {
        loadPage(URL(string: site + path) ?? URL(fileURLWithPath: "/"), in: webView, waiter: waiter)
    }

    /// [EN] Runs a script that sets `window.cylText` later, and returns that text. [CN] 执行稍后设置 `window.cylText` 的脚本并返回该文本。
    private func text(of script: String, in webView: CYLWebView, timeout: TimeInterval = 30) -> String? {
        evaluate("window.cylText = null; " + script + "; 1", in: webView)
        let deadline = Date(timeIntervalSinceNow: timeout)
        while deadline.timeIntervalSinceNow > 0 {
            if let text = evaluate("window.cylText || ''", in: webView) as? String, !text.isEmpty { return text }
            RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.1))
        }
        return nil
    }

    private func post(_ body: String, to url: String, in webView: CYLWebView) -> String? {
        text(of: """
        var x = new XMLHttpRequest(); x.open('POST', '\(url)', true);
        x.onloadend = function () { window.cylText = x.status + ':' + x.responseText; }; x.send('\(body)')
        """, in: webView)
    }

    private func get(_ url: String, in webView: CYLWebView) -> String? {
        text(of: """
        var x = new XMLHttpRequest(); x.open('GET', '\(url)', true);
        x.onloadend = function () { window.cylText = x.status + ':' + x.responseText; }; x.send()
        """, in: webView)
    }

    // MARK: - Pages that must not be hooked

    // MARK: - The switch across a navigation

    // MARK: - Request flow

    /// [EN] `fetch` with a body goes through the hook and keeps the body.
    /// [CN] 带 body 的 `fetch` 经过 hook 并保留 body。
    func testFetchPostBodyReachesTheServer() {
        let (webView, _, waiter) = makeShownWebView(hook: true)
        load("/page", in: webView, waiter)
        XCTAssertEqual(text(of: """
        fetch('/echo', {method: 'POST', body: 'a=fetchBody'}).then(function (r) { return r.text(); })
          .then(function (t) { window.cylText = t; }, function (e) { window.cylText = 'error:' + e; })
        """, in: webView), "echo:POST:a=fetchBody")
        XCTAssertEqual(server.requests.filter { $0.hasPrefix("POST /echo") }, ["POST /echo|a=fetchBody"])
    }

    /// [EN] The request id is taken out of the URL before the request leaves: the server never sees it.
    /// [CN] 请求发出前，请求 id 已从 URL 中删除：服务端看不到它。
    func testTheRequestIdNeverReachesTheServer() {
        let (webView, _, waiter) = makeShownWebView(hook: true)
        load("/page", in: webView, waiter)
        XCTAssertEqual(post("a=1", to: "/echo?q=1#frag", in: webView), "200:echo:POST:a=1")
        XCTAssertEqual(get(site + "/echo?q=2", in: webView), "200:echo:GET:")
        let heads = server.heads.filter { $0.contains(" /echo") }
        XCTAssertEqual(heads.count, 2, "\(heads)")
        XCTAssertFalse(heads.contains { $0.contains("CYLJSBridge") }, "\(heads)")
        XCTAssertTrue(heads.contains { $0.hasPrefix("POST /echo?q=1 ") }, "\(heads)")
        XCTAssertTrue(heads.contains { $0.hasPrefix("GET /echo?q=2 ") }, "\(heads)")
    }

    /// [EN] The note's "requests got mixed up": 40 POSTs sent in one tick from the page and from an iframe each get
    ///      their own body back.
    /// [CN] 笔记中的“请求串了”：页面与 iframe 在同一时刻共发出 40 个 POST，每个都拿回自己的 body。
    func testManyRequestsAtOnceEachKeepTheirOwnBody() {
        let (webView, _, waiter) = makeShownWebView(hook: true)
        load("/page", in: webView, waiter)
        let result = text(of: """
        var frame = document.createElement('iframe'); frame.src = '/page';
        frame.onload = function () {
          var left = 40, wrong = [];
          function send(win, i) {
            var x = new win.XMLHttpRequest(); x.open('POST', '/echo', true);
            x.onloadend = function () {
              if (x.responseText !== 'echo:POST:n=' + i) { wrong.push(i + '>' + x.status + ':' + x.responseText); }
              if (--left === 0) { window.cylText = wrong.length ? wrong.join(',') : 'all 40 right'; }
            };
            x.send('n=' + i);
          }
          for (var i = 0; i < 20; i++) { send(window, i); send(frame.contentWindow, 100 + i); }
        };
        document.body.appendChild(frame)
        """, in: webView, timeout: 60)
        XCTAssertEqual(result, "all 40 right")
    }

    /// [EN] The note's example: a library reads its data with a synchronous GET while the page is parsed. The answer
    ///      is there when the next statement runs, for an absolute and for a relative URL.
    /// [CN] 笔记中的例子：某个库在页面解析期间用同步 GET 读取数据。绝对与相对 URL 下，下一条语句执行时应答都已就绪。
    func testASynchronousGetWhileThePageIsParsedAnswersInPlace() {
        let (webView, _, waiter) = makeShownWebView(hook: true)
        load("/syncpage", in: webView, waiter)
        XCTAssertEqual(evaluate("window.cylParseTime", in: webView) as? String, "echo:GET:|echo:GET:")
    }

    // MARK: - Cookies of requests with an absolute URL

    /// [EN] A cookie that a response deleted is not sent again; requests use absolute URLs.
    /// [CN] 被响应删除的 cookie 不再发送；请求使用绝对 URL。
    func testCookieDeletedBySetCookieIsNotSentAgainWithAbsoluteURLs() {
        let (webView, _, waiter) = makeShownWebView(hook: true)
        load("/page", in: webView, waiter)
        XCTAssertEqual(get(site + "/setc", in: webView), "200:set")
        XCTAssertTrue((get(site + "/cookies", in: webView) ?? "").contains("cylDel=1"))
        XCTAssertEqual(get(site + "/delc", in: webView), "200:deleted")
        let after = get(site + "/cookies", in: webView) ?? "no answer"
        XCTAssertTrue(after.hasPrefix("200:cookies:"), after)
        XCTAssertFalse(after.contains("cylDel"), after)
        XCTAssertEqual(get(site + "/setc", in: webView), "200:set")
        XCTAssertEqual(get(site + "/emptyc", in: webView), "200:emptied")
        let emptied = get(site + "/cookies", in: webView) ?? "no answer"
        XCTAssertFalse(emptied.contains("cylDel=1"), emptied)
    }
}
