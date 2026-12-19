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

    /// [EN] `injectAjaxHook(into:)` bridges once and turns the hook on. [CN] `injectAjaxHook(into:)` 只桥接一次并开启 hook。
    func testInjectAjaxHookBridgesOnceAndTurnsTheHookOn() {
        let webView = makeWebView()
        let engine = CYLJSBridgeEngine.injectAjaxHook(into: webView)
        engines.append(engine)
        XCTAssertTrue(engine.config.enableAjaxHook)
        XCTAssertTrue(engine.config.isAjaxHookActive)
        let scripts = webView.configuration.userContentController.userScripts.count
        XCTAssertTrue(CYLJSBridgeEngine.injectAjaxHook(into: webView) === engine)
        XCTAssertEqual(webView.configuration.userContentController.userScripts.count, scripts)
    }

    /// [EN] The result of `injectAjaxHook(into:)` may be ignored: the web view keeps the engine, and frees it with itself.
    /// [CN] `injectAjaxHook(into:)` 的返回值可以忽略：webView 持有 engine，并随 webView 一起释放。
    func testInjectAjaxHookKeepsTheEngineWhenTheResultIsIgnored() {
        weak var engine: CYLJSBridgeEngine?
        autoreleasepool {
            let webView = makeWebView()
            autoreleasepool { _ = CYLJSBridgeEngine.injectAjaxHook(into: webView) }
            engine = webView.cylEngine
            XCTAssertNotNil(engine)
            XCTAssertEqual(engine?.config.enableAjaxHook, true)
        }
        let deadline = Date(timeIntervalSinceNow: 10)
        while engine != nil, deadline.timeIntervalSinceNow > 0 {
            RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.1))
        }
        XCTAssertNil(engine, "the engine goes with its web view")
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

    // MARK: - Pages that must not be hooked

    /// [EN] The note's picture: hooked web views stay in the stack and a page that is not hooked is opened on top.
    ///      The body of that page's POST reaches the server.
    /// [CN] 笔记中的图：被 hook 的 WebView 留在栈中，其上打开一个不被 hook 的页面。该页面 POST 的 body 到达服务端。
    func testAPageThatIsNotHookedKeepsItsBodyWhileAHookedWebViewIsAlive() {
        let (hooked, _, hookedWaiter) = makeShownWebView(hook: true)
        load("/page", in: hooked, hookedWaiter)
        XCTAssertEqual(post("a=hooked", to: "/echo", in: hooked), "200:echo:POST:a=hooked")
        // [EN] The page that is not hooked comes to the front: the hooked one leaves its window, as a pushed screen does.
        // [CN] 不被 hook 的页面来到前台：被 hook 的页面离开 window，如同被 push 的界面盖住。
        let hookedWindow = hooked.window
        hooked.removeFromSuperview()

        let (plain, _, plainWaiter) = makeShownWebView(hook: nil)
        load("/page", in: plain, plainWaiter)
        XCTAssertEqual(evaluate("window.CYLJSBridgeConfig.ajaxHook", in: plain) as? Bool, false)
        XCTAssertEqual(post("a=plain", to: "/echo", in: plain), "200:echo:POST:a=plain")
        XCTAssertEqual(text(of: """
        fetch('/echo', {method: 'POST', body: 'a=plainFetch'}).then(function (r) { return r.text(); })
          .then(function (t) { window.cylText = t; }, function (e) { window.cylText = 'error:' + e; })
        """, in: plain), "echo:POST:a=plainFetch")

        // [EN] It leaves, the hooked page is shown again and keeps its bodies. [CN] 它离开后，被 hook 的页面重新显示，body 仍然保留。
        plain.removeFromSuperview()
        hookedWindow?.addSubview(hooked)
        XCTAssertEqual(post("a=hookedAgain", to: "/echo", in: hooked), "200:echo:POST:a=hookedAgain")
    }

    /// [EN] Switched off after it was on: the next page is not hooked and its POST keeps the body.
    /// [CN] 开启后再关闭：下一个页面不被 hook，其 POST 保留 body。
    func testTheSwitchTurnedOffHoldsOnTheNextPage() {
        let (webView, engine, waiter) = makeShownWebView(hook: true)
        load("/page", in: webView, waiter)
        XCTAssertEqual(evaluate("window.CYLJSBridgeConfig.ajaxHook", in: webView) as? Bool, true)
        engine.config.enableAjaxHook = false
        load("/landing", in: webView, waiter)
        XCTAssertEqual(evaluate("window.CYLJSBridgeConfig.ajaxHook", in: webView) as? Bool, false)
        XCTAssertEqual(post("a=off", to: "/echo", in: webView), "200:echo:POST:a=off")
        XCTAssertFalse(server.heads.contains { $0.hasPrefix("POST /echo") && $0.contains("CYLJSBridge-RequestId") }, "\(server.heads)")
    }

    /// [EN] Switched on after the first page was ready: the next page is hooked and its POST keeps the body.
    /// [CN] 第一个页面就绪后才开启：下一个页面被 hook，其 POST 保留 body。
    func testTheSwitchTurnedOnAfterAPageHoldsOnTheNextPage() {
        let (webView, engine, waiter) = makeShownWebView(hook: nil)
        load("/page", in: webView, waiter)
        XCTAssertEqual(post("a=before", to: "/echo", in: webView), "200:echo:POST:a=before")
        engine.config.enableAjaxHook = true
        XCTAssertEqual(post("a=same", to: "/echo", in: webView), "200:echo:POST:a=same")
        load("/landing", in: webView, waiter)
        XCTAssertEqual(evaluate("window.CYLJSBridgeConfig.ajaxHook", in: webView) as? Bool, true)
        XCTAssertEqual(post("a=next", to: "/echo", in: webView), "200:echo:POST:a=next")
    }

    /// [EN] The note's fallback plan 1: the page itself turns the hook off. Its next POST keeps the body, the app no
    ///      longer intercepts this web view, and the page can turn the hook on again.
    /// [CN] 笔记的兜底方案一：页面自己关闭 hook。之后的 POST 保留 body，App 不再拦截该 WebView，页面还可以重新开启。
    func testThePageTurnsTheHookOffAndKeepsItsBody() {
        let (webView, engine, waiter) = makeShownWebView(hook: true)
        load("/page", in: webView, waiter)
        // [EN] A request sent right after the call, before the app has answered, still goes through the hook.
        // [CN] 调用之后、App 应答之前立即发出的请求仍然经过 hook。
        XCTAssertEqual(text(of: """
        window.CYLJSBridgeConfig.enableAjaxHook(0);
        var x = new XMLHttpRequest(); x.open('POST', '/echo', true);
        x.onloadend = function () { window.cylText = x.status + ':' + x.responseText; }; x.send('a=between')
        """, in: webView), "200:echo:POST:a=between")
        waitForPageFlag(false, in: webView)
        let deadline = Date(timeIntervalSinceNow: 10)
        while deadline.timeIntervalSinceNow > 0, engine.config.isAjaxHookActive {
            RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.1))
        }
        XCTAssertFalse(engine.config.isAjaxHookActive)
        XCTAssertTrue(engine.config.enableAjaxHook, "the app's own value is kept")
        XCTAssertFalse(server.heads.contains { $0.contains("CYLJSBridge-RequestId") }, "a request id reached the server")
        let spy = CYLForwardingAjaxManager()
        CYLJSBridgeConfig.ajaxDelegateManager = spy
        defer { CYLJSBridgeConfig.ajaxDelegateManager = nil; spy.invalidate() }
        XCTAssertEqual(post("a=pageOff", to: "/echo", in: webView), "200:echo:POST:a=pageOff")
        XCTAssertFalse(spy.sawPath("/echo"), "the app still intercepts the web view")
        // [EN] The switch holds on the next page. [CN] 该开关在下一个页面仍然有效。
        load("/landing", in: webView, waiter)
        XCTAssertEqual(evaluate("window.CYLJSBridgeConfig.ajaxHook", in: webView) as? Bool, false)
        XCTAssertEqual(post("a=nextPage", to: "/echo", in: webView), "200:echo:POST:a=nextPage")
        // [EN] The page turns it on again. [CN] 页面重新开启。
        evaluate("window.CYLJSBridgeConfig.enableAjaxHook(1); 1", in: webView)
        waitForPageFlag(true, in: webView)
        XCTAssertTrue(engine.config.isAjaxHookActive)
        XCTAssertEqual(post("a=pageOn", to: "/echo", in: webView), "200:echo:POST:a=pageOn")
        XCTAssertTrue(spy.sawPath("/echo"), "the request passes the app again")
    }

    /// [EN] A page cannot turn on a hook that the app has off. [CN] App 关闭的 hook，页面无法开启。
    func testAPageCannotTurnOnAHookTheAppHasOff() {
        let (webView, engine, waiter) = makeShownWebView(hook: false)
        load("/page", in: webView, waiter)
        evaluate("window.CYLJSBridgeConfig.enableAjaxHook(1); 1", in: webView)
        RunLoop.current.run(until: Date(timeIntervalSinceNow: 1))
        XCTAssertFalse(engine.config.isAjaxHookActive)
        XCTAssertEqual(evaluate("window.CYLJSBridgeConfig.ajaxHook", in: webView) as? Bool, false)
        XCTAssertEqual(post("a=stillOff", to: "/echo", in: webView), "200:echo:POST:a=stillOff")
    }

    private func waitForPageFlag(_ value: Bool, in webView: CYLWebView) {
        let deadline = Date(timeIntervalSinceNow: 10)
        while deadline.timeIntervalSinceNow > 0 {
            if evaluate("window.CYLJSBridgeConfig.ajaxHook", in: webView) as? Bool == value { return }
            RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.1))
        }
        XCTFail("the page flag did not become \(value)")
    }

    // MARK: - Functions of the old protocol road, on the native road

    /// [EN] `navigator.sendBeacon` reaches the server with its body: WebKit sends it itself (no hook, so no CORS check
    ///      on a fire-and-forget request).
    /// [CN] `navigator.sendBeacon` 带着 body 到达服务端：由 WebKit 自己发送（不 hook，因此不会对“发出即忘”的请求做 CORS 检查）。
    func testSendBeaconReachesTheServerWithItsBody() {
        let (webView, _, waiter) = makeShownWebView(hook: true)
        load("/page", in: webView, waiter)
        XCTAssertEqual(evaluate("String(navigator.sendBeacon('/echo', 'a=beacon'))", in: webView) as? String, "true")
        let deadline = Date(timeIntervalSinceNow: 20)
        while !server.requests.contains("POST /echo|a=beacon"), deadline.timeIntervalSinceNow > 0 {
            RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.1))
        }
        XCTAssertTrue(server.requests.contains("POST /echo|a=beacon"), "\(server.requests)")
    }

    /// [EN] A form sent by a submit button keeps its body, the name and value of the button included: WebKit sends it
    ///      itself, so nothing is lost without a hook.
    /// [CN] 由提交按钮发送的表单保留 body（包括按钮的 name 与 value）：由 WebKit 自己发送，无需 hook 也不丢失。
    func testSubmitButtonFormKeepsItsBody() {
        let (webView, _, waiter) = makeShownWebView(hook: true)
        load("/page", in: webView, waiter)
        evaluate("""
        var f = document.createElement('form'); f.method = 'post'; f.action = '/echo'; f.target = 'cylFrame';
        f.innerHTML = "<input name='a' value='1'><input id='cylGo' type='submit' name='go' value='yes'>";
        var fr = document.createElement('iframe'); fr.name = 'cylFrame';
        document.body.appendChild(fr); document.body.appendChild(f); document.getElementById('cylGo').click(); 1
        """, in: webView)
        let deadline = Date(timeIntervalSinceNow: 20)
        while !server.requests.contains("POST /echo|a=1&go=yes"), deadline.timeIntervalSinceNow > 0 {
            RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.1))
        }
        XCTAssertTrue(server.requests.contains("POST /echo|a=1&go=yes"), "\(server.requests)")
    }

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
