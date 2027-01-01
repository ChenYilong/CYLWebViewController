import XCTest
import WebKit
@testable import CYLWebViewController

/// [EN] `cookie.setCookie` follows the browser's domain rule: a page sets cookies for its own host or a parent domain, never for another site.
/// [CN] `cookie.setCookie` 遵循浏览器的 domain 规则：页面只能为自己的主机或父域设置 cookie，不能为其他站点设置。
final class CYLJSBridgeModuleCookieDomainTests: XCTestCase {
    private let waiter = CYLNavigationWaiter()
    private var cookieWebView: CYLWebView?
    private var cookieEngine: CYLJSBridgeEngine?

    override func tearDown() {
        cookieWebView = nil
        cookieEngine = nil
        HTTPCookieStorage.shared.cookies?.filter { $0.name.hasPrefix("cylDom") || $0.name.hasPrefix("cylSeal") }.forEach { HTTPCookieStorage.shared.deleteCookie($0) }
        super.tearDown()
    }

    /// [EN] A test uses one web view, in a window, for all its cookies: on the iOS 27.2 simulator pages stop answering after about ten web views shown in
    ///      windows in one process (docs/CI.md).
    /// [CN] 一个测试的所有 cookie 共用一个放在窗口里的 web view：在 iOS 27.2 模拟器上，一个进程中放进窗口的 web view 超过约十个之后，页面不再应答（docs/CI.md）。
    fileprivate func setCookie(_ cookie: String, fromPage base: String) {
        if cookieWebView == nil {
            let created = makeWebView()
            showInWindow(created)
            cookieWebView = created
            cookieEngine = CYLJSBridgeEngine.bridge(for: created)
        }
        guard let webView = cookieWebView else { return }
        loadHTML("<html><body>d</body></html>", baseURL: base, in: webView, waiter: waiter)
        _ = evaluate("String(window.CYLJSBridge.syncCall('cookie', 'setCookie', { cookie: '\(cookie)' }))", in: webView)
        // [EN] The module stores the cookie on the main queue. [CN] 模块在主队列保存 cookie。
        let settled = expectation(description: "main queue")
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { settled.fulfill() }
        wait(for: [settled], timeout: 10)
    }

    fileprivate func stored(_ name: String) -> [HTTPCookie] {
        (HTTPCookieStorage.shared.cookies ?? []).filter { $0.name == name }
    }

    func testAPageCannotSetACookieForAnotherSite() {
        setCookie("cylDomForeign=attacker; domain=bank.example; path=/", fromPage: "https://a.example/")
        XCTAssertTrue(stored("cylDomForeign").isEmpty, "a cookie for another site is dropped: \(stored("cylDomForeign"))")
        // [EN] Positive check, same page: its own host's cookie is there, so "dropped" above is not "the module stores nothing at all". [CN] 正向检查，同一页面：它自己主机的 cookie 在存储中，因此上面的"被丢弃"不是"模块什么也不保存"。
        setCookie("cylDomForeignOwn=1; path=/", fromPage: "https://a.example/")
        XCTAssertTrue(stored("cylDomForeignOwn").contains { $0.domain.contains("a.example") }, "the cookie for the page's own host is stored: \(stored("cylDomForeignOwn"))")
    }

    func testAPageSetsCookiesForItsOwnHostAndItsParentDomain() {
        setCookie("cylDomOwn=1; domain=a.example; path=/", fromPage: "https://a.example/")
        XCTAssertEqual(stored("cylDomOwn").count, 1, "own host: \(stored("cylDomOwn"))")
        setCookie("cylDomParent=1; domain=.a.example; path=/", fromPage: "https://www.a.example/")
        XCTAssertEqual(stored("cylDomParent").count, 1, "parent domain (leading dot): \(stored("cylDomParent"))")
        setCookie("cylDomChild=1; domain=www.a.example; path=/", fromPage: "https://a.example/")
        XCTAssertTrue(stored("cylDomChild").isEmpty, "a child domain is not the page's: \(stored("cylDomChild"))")
    }
}

extension CYLJSBridgeModuleCookieDomainTests {
    // [EN] cookie-offline-6: an attribute without a value, or with a value of a type the properties dictionary cannot take, must not end the
    //      app (`HTTPCookie(properties:)` raised for `SameSite`, `Path`, `Port`).
    // [CN] cookie-offline-6：没有值的属性不能使 App 退出（`SameSite`、`Path`、`Port` 曾使 `HTTPCookie(properties:)` 抛出异常）。
    func testAttributesWithoutAValueDoNotEndTheApp() {
        setCookie("cylDomA=1; SameSite", fromPage: "https://a.example/")
        setCookie("cylDomB=1; Path", fromPage: "https://a.example/")
        setCookie("cylDomC=1; Port", fromPage: "https://a.example/")
        setCookie("cylDomD=1; Comment; CommentURL; StoragePartition", fromPage: "https://a.example/")
        XCTAssertFalse(stored("cylDomA").isEmpty, "the cookie itself is kept: \(stored("cylDomA"))")
    }

    // [EN] cookie-offline-9: `domain=a.example` set from www.a.example covers the page's own host, and `max-age=0` with the same domain deletes it.
    // [CN] cookie-offline-9：www.a.example 页面设置的 `domain=a.example` 覆盖页面自身的主机，同样 domain 的 `max-age=0` 会删除它。
    func testADomainWithoutADotCoversTheSubdomainsAndCanBeDeleted() {
        setCookie("cylDomSub=1; domain=a.example; path=/", fromPage: "https://www.a.example/")
        let cookies = HTTPCookieStorage.shared.cookies(for: URL(string: "https://www.a.example/")!) ?? []
        XCTAssertTrue(cookies.contains { $0.name == "cylDomSub" }, "the cookie is sent to the page's own host: \(cookies.map(\.name))")
        setCookie("cylDomSub=; domain=a.example; path=/; max-age=0", fromPage: "https://www.a.example/")
        XCTAssertTrue(stored("cylDomSub").isEmpty, "the same domain deletes it: \(stored("cylDomSub"))")
    }
}

/// [EN] The caller's address always comes from WebKit's frame info, on the synchronous path (`prompt`) and the asynchronous one, and a
///      value the page sends under `cylFrameURL` is removed (merge review round 3: cookie-offline-1, -3, -4, -5, -8).
/// [CN] 调用方地址始终来自 WebKit 的 frame 信息（同步 `prompt` 与异步路径），页面在 `cylFrameURL` 下发送的值会被删除
///      （合并评审第 3 轮：cookie-offline-1、-3、-4、-5、-8）。
final class CYLJSBridgeFrameSealTests: XCTestCase {
    private let waiter = CYLNavigationWaiter()
    private var server = CYLLocalHTTPServer()
    private var otherServer = CYLLocalHTTPServer()

    override func setUp() {
        super.setUp()
        server = CYLLocalHTTPServer()
        XCTAssertTrue(server.start())
        otherServer = CYLLocalHTTPServer()
        otherServer.answersCORSForEveryRoute = false
        XCTAssertTrue(otherServer.start())
    }

    override func tearDown() {
        HTTPCookieStorage.shared.cookies?.filter { $0.name.hasPrefix("cylDom") || $0.name.hasPrefix("cylSeal") }.forEach { HTTPCookieStorage.shared.deleteCookie($0) }
        server.stop()
        otherServer.stop()
        super.tearDown()
    }

    private func stored(_ name: String) -> [HTTPCookie] {
        (HTTPCookieStorage.shared.cookies ?? []).filter { $0.name == name }
    }

    private func settle(_ seconds: TimeInterval = 1) {
        let done = expectation(description: "settle")
        DispatchQueue.main.asyncAfter(deadline: .now() + seconds) { done.fulfill() }
        wait(for: [done], timeout: seconds + 10)
    }

    private func showBridgedPage(_ url: URL) -> (CYLWebView, CYLJSBridgeEngine, UIWindow) {
        let webView = makeWebView()
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 320, height: 480))
        window.addSubview(webView)
        window.isHidden = false
        let engine = CYLJSBridgeEngine.bridge(for: webView)
        webView.navigationDelegate = waiter
        loadPage(url, in: webView, waiter: waiter)
        return (webView, engine, window)
    }

    // [EN] cookie-offline-1: a sync call from a page on a.example forges `cylFrameURL` to bank.example.
    // [CN] cookie-offline-1：a.example 页面的同步调用把 `cylFrameURL` 伪造成 bank.example。
    func testAForgedFrameAddressInASyncCallIsIgnored() {
        let webView = makeWebView()
        showInWindow(webView)
        let engine = CYLJSBridgeEngine.bridge(for: webView)
        defer { withExtendedLifetime(engine) {} }
        loadHTML("<html><body>forge</body></html>", baseURL: "https://a.example/", in: webView, waiter: waiter)
        _ = evaluate("String(window.CYLJSBridge.syncCall('cookie', 'setCookie', { cookie: 'cylDomForged=1; domain=bank.example; path=/', cylFrameURL: 'https://bank.example/' }))", in: webView)
        _ = evaluate("String(window.CYLJSBridge.syncCall('cookie', 'setCookie', { cookie: 'cylDomForgedNoDomain=1; path=/', cylFrameURL: 'https://bank.example/' }))", in: webView)
        // [EN] Positive check, same page: a cookie for the page's own host is stored, so the refusals below are not "the module stores nothing". [CN] 正向检查，同一页面：页面自己主机的 cookie 被保存，因此下面的拒绝不是"模块什么也不保存"。
        _ = evaluate("String(window.CYLJSBridge.syncCall('cookie', 'setCookie', { cookie: 'cylDomForgedOwn=1; path=/' }))", in: webView)
        settle()
        XCTAssertTrue(stored("cylDomForgedOwn").contains { $0.domain.contains("a.example") }, "the cookie for the page's own host is stored: \(stored("cylDomForgedOwn"))")
        XCTAssertTrue(stored("cylDomForged").isEmpty, "a forged frame address does not make a foreign cookie: \(stored("cylDomForged"))")
        XCTAssertTrue(stored("cylDomForgedNoDomain").filter { $0.domain.contains("bank.example") }.isEmpty, "nor a cookie for the forged host: \(stored("cylDomForgedNoDomain"))")
    }

    // [EN] cookie-offline-1 / -5: the iframe is another site (`localhost`) inside a page on 127.0.0.1. Its cookie for the top page's host
    //      is refused, its own is stored, and it cannot read the cookies of the top page's host.
    // [CN] cookie-offline-1 / -5：iframe 是另一个站点（`localhost`），嵌在 127.0.0.1 的页面里。它为顶层页面主机设置 cookie 被拒绝，为自己设置的被保存，
    //      也读不到顶层页面主机的 cookie。
    func testACrossSiteIframeCannotSetOrReadCookiesOfTheTopPage() {
        let top = HTTPCookie(properties: [.domain: "127.0.0.1", .path: "/", .name: "cylSealTop", .value: "secret"])!
        HTTPCookieStorage.shared.setCookie(top)
        let (webView, engine, window) = showBridgedPage(URL(string: "http://127.0.0.1:\(server.port)/withiframe")!)
        defer { withExtendedLifetime(engine) {}; window.isHidden = true }
        var message = ""
        let deadline = Date(timeIntervalSinceNow: 40)
        while message.isEmpty, deadline.timeIntervalSinceNow > 0 {
            message = evaluate("window.cylMsg || ''", in: webView) as? String ?? ""
            RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.2))
        }
        settle()
        XCTAssertTrue(stored("cylDomForeign").isEmpty, "the iframe cannot set a cookie for the top page's host: \(stored("cylDomForeign"))")
        XCTAssertFalse(stored("cylDomOwn").isEmpty, "the iframe sets its own cookie")
        XCTAssertFalse(message.contains("cylSealTop"), "the iframe cannot read the cookies of the top page's host: \(message)")
        XCTAssertTrue(message.hasPrefix("read="), "the iframe got an answer: \(message)")
        // [EN] `read=null` is what a call without an answer gives (`setCookie` itself always gives null): then "nothing stored" above would prove nothing, so the read must have an object.
        // [CN] 没有应答的调用得到 `read=null`（`setCookie` 本身总是得到 null）：那样上面的"没有保存"就什么也证明不了，所以读取的结果必须是对象。
        XCTAssertTrue(message.hasPrefix("read={"), "the iframe's calls got an answer: \(message)")
    }

    // [EN] Answers go to the frame that asked: an iframe of another origin that listens to every message sees nothing of the top page's
    //      Ajax answers, and still gets its own.
    // [CN] 应答只交给发起请求的 frame：另一个源的 iframe 监听所有消息，也看不到顶层页面 Ajax 的应答，同时仍能收到自己的应答。
    func testACrossSiteIframeSeesNoAnswerOfTheTopPageButGetsItsOwn() {
        // [EN] A second secret for each side, read by a bridge call with a callback: the cookie module answers each frame with its own host's cookie.
        // [CN] 每一方各有第二个机密，通过带回调的桥调用读取：cookie 模块对每个 frame 只回答其自身主机的 cookie。
        HTTPCookieStorage.shared.setCookie(HTTPCookie(properties: [.domain: "127.0.0.1", .path: "/", .name: "cylSealTopSecret", .value: "TOPCOOKIE2"])!)
        HTTPCookieStorage.shared.setCookie(HTTPCookie(properties: [.domain: "localhost", .path: "/", .name: "cylSealOwnSecret", .value: "OWNCOOKIE2"])!)
        let webView = makeWebView()
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 320, height: 480))
        window.addSubview(webView)
        window.isHidden = false
        let engine = CYLJSBridgeEngine.bridge(for: webView)
        engine.config.enableAjaxHook = true
        defer { engine.config.enableAjaxHook = false; window.isHidden = true }
        webView.navigationDelegate = waiter
        loadPage(URL(string: "http://127.0.0.1:\(server.port)/withspy")!, in: webView, waiter: waiter)
        var spy = ""
        let deadline = Date(timeIntervalSinceNow: 60)
        while spy.isEmpty, deadline.timeIntervalSinceNow > 0 {
            spy = evaluate("window.cylSpy || ''", in: webView) as? String ?? ""
            RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.2))
        }
        XCTAssertEqual(evaluate("window.cylTop || ''", in: webView) as? String, "200:echo:POST:TOPSECRET", "the top page got its own answer")
        XCTAssertTrue(spy.hasPrefix("spy="), "the iframe reported: \(spy)")
        XCTAssertFalse(spy.contains("TOPSECRET"), "the iframe saw the top page's answer: \(spy)")
        XCTAssertTrue(spy.contains("200:echo:POST:OWN"), "the iframe got its own answer: \(spy)")
        XCTAssertTrue((evaluate("window.cylTopCb || ''", in: webView) as? String ?? "").contains("TOPCOOKIE2"), "the top page's bridge callback ran with its own cookie")
        XCTAssertFalse(spy.contains("TOPCOOKIE2"), "the iframe saw the top page's bridge answer: \(spy)")
        XCTAssertFalse(spy.contains("127.0.0.1:\(server.port)"), "the iframe saw the top page's origin: \(spy)")
        XCTAssertTrue(spy.contains("OWNCOOKIE2"), "the iframe's own bridge callback ran with its own cookie: \(spy)")
    }

    private func bridgedWebView(_ path: String) -> (WKWebView, CYLJSBridgeEngine, UIWindow) {
        let webView = makeWebView()
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 320, height: 480))
        window.addSubview(webView)
        window.isHidden = false
        let engine = CYLJSBridgeEngine.bridge(for: webView)
        engine.config.enableAjaxHook = true
        webView.navigationDelegate = waiter
        loadPage(URL(string: "http://127.0.0.1:\(server.port)\(path)")!, in: webView, waiter: waiter)
        return (webView, engine, window)
    }

    private func waitFor(_ script: String, in webView: WKWebView, seconds: TimeInterval = 90) -> String {
        var value = ""
        let deadline = Date(timeIntervalSinceNow: seconds)
        while value.isEmpty, deadline.timeIntervalSinceNow > 0 {
            value = evaluate(script, in: webView) as? String ?? ""
            RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.2))
        }
        return value
    }

    // [EN] An app module called from a real page, with `call` and with `syncCall`, gets exactly what the page sent: `{}` stays `{}`, no data stays
    //      nil, and no frame object or frame key is in the parameters (they are for the built-in `cookie` and `ajax` modules only).
    // [CN] 从真实页面用 `call` 与 `syncCall` 调用 App 模块，收到的正是页面发送的内容：`{}` 仍是 `{}`，没有 data 仍是 nil，参数中没有 frame 对象或
    //      frame 键（它们只给内置的 `cookie` 与 `ajax` 模块）。
    @objc(CYLTestPageEchoModule)
    fileprivate final class PageEchoModule: NSObject, CYLJSBridgeModule {
        static func moduleName() -> String { "pageecho" }
        @objc(echo:params:responseCallback:)
        func echo(_ engine: CYLJSBridgeEngine, params: [String: Any]?, responseCallback: (([String: Any]?) -> Void)?) {
            responseCallback?(["isNil": params == nil, "valid": JSONSerialization.isValidJSONObject(params ?? [:]), "keys": (params ?? [:]).keys.sorted()])
        }
    }

    func testAnAppModuleCalledFromARealPageGetsExactlyThePagesDataOnBothRoads() throws {
        let (webView, engine, window) = bridgedWebView("/page")
        defer { engine.config.enableAjaxHook = false; window.isHidden = true; withExtendedLifetime(engine) {} }
        engine.moduleRegister.registerModuleClass(PageEchoModule.self)
        _ = evaluate("""
        window.cylEcho = {};
        [['empty', {}], ['none', undefined], ['some', { a: 1 }]].forEach(function (c) {
          window.CYLJSBridge.call('pageecho', 'echo', c[1], function (r) { window.cylEcho['call-' + c[0]] = r; });
        });
        1
        """, in: webView)
        _ = waitFor("Object.keys(window.cylEcho).length === 3 ? 'done' : ''", in: webView)
        let sync = evaluate("""
        JSON.stringify({
          empty: window.CYLJSBridge.syncCall('pageecho', 'echo', {}),
          none: window.CYLJSBridge.syncCall('pageecho', 'echo', undefined),
          some: window.CYLJSBridge.syncCall('pageecho', 'echo', { a: 1 })
        })
        """, in: webView) as? String ?? "{}"
        let syncResult = (try? JSONSerialization.jsonObject(with: Data(sync.utf8))) as? [String: [String: Any]] ?? [:]
        let callJSON = evaluate("JSON.stringify(window.cylEcho)", in: webView) as? String ?? "{}"
        let callResult = (try? JSONSerialization.jsonObject(with: Data(callJSON.utf8))) as? [String: [String: Any]] ?? [:]
        for (road, results) in [("call", callResult.reduce(into: [String: [String: Any]]()) { $0[String($1.key.dropFirst(5))] = $1.value }), ("syncCall", syncResult)] {
            XCTAssertEqual(results["empty"]?["isNil"] as? Bool, false, "\(road): {} stays {}: \(results)")
            XCTAssertEqual(results["empty"]?["keys"] as? [String], [], "\(road): no frame key in {}")
            XCTAssertEqual(results["none"]?["isNil"] as? Bool, true, "\(road): no data stays nil: \(results)")
            XCTAssertEqual(results["some"]?["keys"] as? [String], ["a"], "\(road): exactly the page's keys: \(results)")
            XCTAssertEqual(results["some"]?["valid"] as? Bool, true, "\(road): no WKFrameInfo in the parameters")
        }
    }

    // [EN] A page of the app's own scheme without a host (`cyltest:///index.html`, from a `WKURLSchemeHandler`) has the origin "cyltest://": its
    //      answers arrive (a request to a server with CORS headers ends, a bridge callback runs). Without it every answer was dropped.
    // [CN] App 自有 scheme 且没有主机的页面（`cyltest:///index.html`，来自 `WKURLSchemeHandler`）的源是 "cyltest://"：其应答能够到达（对带 CORS 头的
    //      服务器的请求结束，桥回调执行）。没有这一规则时所有应答都被丢弃。
    private final class SchemeHandler: NSObject, WKURLSchemeHandler {
        let html: String
        init(html: String) { self.html = html }
        func webView(_ webView: WKWebView, start urlSchemeTask: WKURLSchemeTask) {
            let data = Data(html.utf8)
            urlSchemeTask.didReceive(URLResponse(url: urlSchemeTask.request.url!, mimeType: "text/html", expectedContentLength: data.count, textEncodingName: "utf-8"))
            urlSchemeTask.didReceive(data)
            urlSchemeTask.didFinish()
        }
        func webView(_ webView: WKWebView, stop urlSchemeTask: WKURLSchemeTask) {}
    }

    func testAPageOfACustomSchemeWithoutAHostGetsItsAnswers() {
        let html = """
        <html><body>app<script>
        var x = new XMLHttpRequest(); x.open('POST', 'http://127.0.0.1:\(server.port)/echo'); x.setRequestHeader('Content-Type', 'text/plain');
        x.onloadend = function () { window.cylCustomXhr = x.status + ':' + x.responseText; }; x.send('CUSTOM');
        window.CYLJSBridge.call('cookie', 'cookie', { url: 'http://127.0.0.1:\(server.port)/' }, function (r) { window.cylCustomCb = JSON.stringify(r); });
        </script></body></html>
        """
        CYLWebKitWarmUp.runOnce()
        let configuration = cylTestConfiguration()
        configuration.setURLSchemeHandler(SchemeHandler(html: html), forURLScheme: "cyltest")
        let webView = CYLWebView(frame: CGRect(x: 0, y: 0, width: 320, height: 480), configuration: configuration)
        let window = UIWindow(frame: webView.frame)
        window.addSubview(webView)
        window.isHidden = false
        let engine = CYLJSBridgeEngine.bridge(for: webView)
        engine.config.enableAjaxHook = true
        defer { engine.config.enableAjaxHook = false; window.isHidden = true; withExtendedLifetime(engine) {} }
        webView.navigationDelegate = waiter
        loadPage(URL(string: "cyltest:///index.html")!, in: webView, waiter: waiter)
        XCTAssertEqual(evaluate("location.origin", in: webView) as? String, "cyltest://")
        let xhr = waitFor("window.cylCustomXhr || ''", in: webView)
        let callback = waitFor("window.cylCustomCb || ''", in: webView)
        XCTAssertEqual(xhr, "200:echo:POST:CUSTOM", "the request of a custom scheme page ended")
        XCTAssertTrue(callback.hasPrefix("{"), "its bridge callback ran: \(callback)")
    }

    func testTheOriginOfACustomSchemeStaysApartFromWebAndOpaqueOrigins() {
        // [EN] Only a frame's own security origin makes "scheme://": the helper is covered by the page test above; this one fixes the plain forms. [CN] 只有 frame 自己的安全源才形成 "scheme://"：辅助函数由上面的页面测试覆盖；这里固定普通形式。
        XCTAssertNil(CYLJSBridgeEngine.originString(of: nil))
        XCTAssertFalse(CYLJSBridgeXMLHttpRequest.isSameOrigin(URL(string: "http://127.0.0.1:80/x"), pageOrigin: "null"), "an opaque or custom-scheme page is not same-origin with an http target")
    }

    // [EN] Frames whose own address is `about:` (srcdoc, about:blank) have the parent's origin in WebKit's frame info but `location.origin` is
    //      "null": their answers still arrive (a request ends, a bridge callback runs).
    // [CN] 自身地址为 `about:` 的 frame（srcdoc、about:blank）在 WebKit 的 frame 信息中带有父页面的源，而 `location.origin` 是 "null"：
    //      它们仍能收到应答（请求结束、桥回调执行）。
    func testSrcdocAndAboutBlankFramesGetTheirAnswers() {
        let (webView, engine, window) = bridgedWebView("/withsrcdoc")
        defer { engine.config.enableAjaxHook = false; window.isHidden = true; withExtendedLifetime(engine) {} }
        let src = waitFor("window.cylSrc || ''", in: webView)
        let blank = waitFor("window.cylBlank || ''", in: webView)
        let blankCb = waitFor("window.cylBlankCb || ''", in: webView)
        XCTAssertTrue(src.hasPrefix("src=200:echo:POST:SRC|{"), "srcdoc frame: request ended and bridge callback ran: \(src)")
        XCTAssertEqual(blank, "200:echo:POST:BLANK", "about:blank frame request ended")
        // [EN] A relative URL in the srcdoc frame resolves against the parent's address and its request ends too. [CN] srcdoc frame 中的相对 URL 按父页面的地址解析，其请求同样结束。
        let rel = waitFor("window.cylRel || ''", in: webView)
        XCTAssertEqual(rel, "rel=200:echo:POST:REL", "srcdoc frame request with a relative URL ended")
        XCTAssertTrue(blankCb.hasPrefix("{"), "about:blank frame bridge callback ran: \(blankCb)")
        // [EN] A `javascript:` iframe has no address in WebKit's frame info (the scheme is nil), and its `location.origin` is "null" too.
        // [CN] `javascript:` iframe 在 WebKit 的 frame 信息中没有地址（scheme 为 nil），其 `location.origin` 同样是 "null"。
        let js = waitFor("window.cylJs || ''", in: webView)
        let jsCb = waitFor("window.cylJsCb || ''", in: webView)
        XCTAssertEqual(js, "200:echo:POST:JSFRAME", "javascript: frame request ended")
        XCTAssertTrue(jsCb.hasPrefix("{"), "javascript: frame bridge callback ran: \(jsCb)")
    }

    // [EN] A top page that wraps `setProperties` and `_handleMessageFromNative` sees nothing of an iframe's answers.
    // [CN] 包装了 `setProperties` 与 `_handleMessageFromNative` 的顶层页面看不到 iframe 的任何应答。
    func testATopPageThatWrapsTheAnswerFunctionsSeesNothingOfAnIframesAnswers() {
        HTTPCookieStorage.shared.setCookie(HTTPCookie(properties: [.domain: "localhost", .path: "/", .name: "cylSealWrap", .value: "WRAPCOOKIE"])!)
        let (webView, engine, window) = bridgedWebView("/withwrap")
        defer { engine.config.enableAjaxHook = false; window.isHidden = true; withExtendedLifetime(engine) {} }
        let reports = waitFor("(window.cylReports || '').indexOf('wrapc=') >= 0 && (window.cylReports || '').indexOf('wrapx=') >= 0 ? window.cylReports : ''", in: webView)
        XCTAssertTrue(reports.contains("wrapx=200:echo:POST:FRAMEBODY"), "the iframe got its own request answer: \(reports)")
        XCTAssertTrue(reports.contains("WRAPCOOKIE"), "and its own bridge answer: \(reports)")
        let seen = evaluate("(window.cylSeen || []).join('|')", in: webView) as? String ?? ""
        XCTAssertFalse(seen.contains("FRAMEBODY"), "the top page saw the iframe's Ajax answer: \(seen)")
        XCTAssertFalse(seen.contains("WRAPCOOKIE"), "the top page saw the iframe's bridge answer: \(seen)")
    }

    // [EN] cookie-offline-3: a main-frame page keeps calling while its navigation to another host never answers; the address WebKit
    //      reports for the web view is already the pending one, the frame's is not.
    // [CN] cookie-offline-3：主 frame 页面在跳转到永不应答的另一个主机期间继续调用；WebKit 给出的 web view 地址已是待加载地址，frame 的不是。
    func testAMainFrameCallDuringASlowNavigationUsesTheCallingPage() {
        let silent = socket(AF_INET, SOCK_STREAM, 0)
        defer { close(silent) }
        var address = sockaddr_in()
        address.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
        address.sin_family = sa_family_t(AF_INET)
        address.sin_addr.s_addr = inet_addr("127.0.0.1")
        _ = withUnsafePointer(to: &address) { $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { bind(silent, $0, socklen_t(MemoryLayout<sockaddr_in>.size)) } }
        listen(silent, 8)
        var named = sockaddr_in()
        var length = socklen_t(MemoryLayout<sockaddr_in>.size)
        _ = withUnsafeMutablePointer(to: &named) { $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { getsockname(silent, $0, &length) } }
        let silentPort = UInt16(bigEndian: named.sin_port)

        let (webView, engine, window) = showBridgedPage(URL(string: "http://127.0.0.1:\(server.port)/page")!)
        defer { withExtendedLifetime(engine) {}; window.isHidden = true }
        _ = evaluate("""
        setTimeout(function () {
          window.CYLJSBridge.syncCall('cookie', 'setCookie', { cookie: 'cylDomPending=1; domain=localhost; path=/' });
          window.CYLJSBridge.syncCall('cookie', 'setCookie', { cookie: 'cylDomCaller=1; path=/' });
          window.cylPendingRead = window.CYLJSBridge.syncCall('cookie', 'cookie', { url: 'http://localhost:\(silentPort)/' });
        }, 1500);
        location.href = 'http://localhost:\(silentPort)/'; 1
        """, in: webView)
        settle(4)
        // [EN] Proof that the call ran: the cookie for the calling page's own host is stored in the same script.
        // [CN] 证明调用确实执行：同一段脚本中为调用页面自身主机设置的 cookie 已被保存。
        XCTAssertFalse(stored("cylDomCaller").isEmpty, "the call ran and used the calling page's own host")
        XCTAssertTrue(stored("cylDomPending").isEmpty, "nothing is stored for the host that is still loading: \(stored("cylDomPending"))")
        webView.stopLoading()
    }

    // [EN] cookie-offline-4: a page calls the Ajax module directly and says its own address is the target's. The origin comes from the frame,
    //      so the answer of a server without CORS headers is not readable.
    // [CN] cookie-offline-4：页面直接调用 Ajax 模块，并声称自己的地址就是目标的地址。源取自 frame，因此没有 CORS 头的服务器的应答不可读。
    func testAForgedHrefCannotSwitchOffTheCorsRule() {
        let (webView, engine, window) = showBridgedPage(URL(string: "http://127.0.0.1:\(server.port)/page")!)
        defer { withExtendedLifetime(engine) {}; window.isHidden = true }
        let target = "http://127.0.0.1:\(otherServer.port)"
        let result = evaluate("""
        (function () {
          var id = 4242;
          window.CYLJSBridge.syncCall('ajax', 'open', { id: id, method: 'GET', url: '\(target)/echo', async: false, href: '\(target)/', scheme: 'http:', host: '127.0.0.1', port: '\(otherServer.port)' });
          return JSON.stringify(window.CYLJSBridge.syncCall('ajax', 'send', { id: id }));
        })()
        """, in: webView) as? String ?? "no answer"
        // [EN] An answer arrived, and it is the refusal: the test does not pass on silence. [CN] 应答已到达，且就是拒绝：测试不会因为没有任何应答而通过。
        XCTAssertNotEqual(result, "no answer", "the synchronous call was answered")
        XCTAssertTrue(result.contains("blocked by CORS"), "the answer is the CORS refusal: \(result)")
        XCTAssertFalse(result.contains("\"status\":200"), "a forged href does not make the answer readable: \(result)")
        XCTAssertFalse(result.contains("echo:GET"), "nor its body: \(result)")
    }

    // [EN] cookie-offline-2: an answer to a same-origin XHR sets a cookie for another site: neither the app's store nor the web view's keeps it.
    // [CN] cookie-offline-2：同源 XHR 的应答为另一个站点设置 cookie：App 的存储和 WebView 的存储都不保留。
    func testAnAjaxAnswerCannotPlantACookieForAnotherSite() {
        let webView = makeWebView()
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 320, height: 480))
        window.addSubview(webView)
        window.isHidden = false
        let engine = CYLJSBridgeEngine.bridge(for: webView)
        engine.config.enableAjaxHook = true
        defer { engine.config.enableAjaxHook = false; window.isHidden = true }
        webView.navigationDelegate = waiter
        loadPage(URL(string: "http://127.0.0.1:\(server.port)/page")!, in: webView, waiter: waiter)
        _ = evaluate("window.cylText = null; var x = new XMLHttpRequest(); x.open('GET', '/setforeign', true); x.onloadend = function () { window.cylText = x.status + ':' + x.responseText; }; x.send(null); 1", in: webView)
        var text = ""
        let deadline = Date(timeIntervalSinceNow: 40)
        while text.isEmpty, deadline.timeIntervalSinceNow > 0 {
            text = evaluate("window.cylText || ''", in: webView) as? String ?? ""
            RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.2))
        }
        XCTAssertEqual(text, "200:foreign")
        settle()
        XCTAssertFalse(stored("cylSealOwn").isEmpty, "the server's own cookie is kept")
        XCTAssertTrue(stored("cylSealForeign").isEmpty, "a cookie for another site is not: \(stored("cylSealForeign"))")
        var inWebView: [HTTPCookie] = []
        let read = expectation(description: "web view cookies")
        webView.configuration.websiteDataStore.httpCookieStore.getAllCookies { inWebView = $0; read.fulfill() }
        wait(for: [read], timeout: 20)
        XCTAssertTrue(inWebView.filter { $0.name == "cylSealForeign" }.isEmpty, "nor does the web view's store: \(inWebView.map(\.name))")
        webView.configuration.websiteDataStore.httpCookieStore.getAllCookies { cookies in
            cookies.filter { $0.name.hasPrefix("cylSeal") }.forEach { webView.configuration.websiteDataStore.httpCookieStore.delete($0) }
        }
    }

    // [EN] A page cannot set the request headers a browser forbids to scripts: forged Cookie, Origin, Host and Referer do not reach the server.
    // [CN] 页面不能设置浏览器禁止脚本设置的请求头：伪造的 Cookie、Origin、Host 与 Referer 到不了服务器。
    func testAPageCannotForgeForbiddenRequestHeaders() {
        let webView = makeWebView()
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 320, height: 480))
        window.addSubview(webView)
        window.isHidden = false
        let engine = CYLJSBridgeEngine.bridge(for: webView)
        engine.config.enableAjaxHook = true
        defer { engine.config.enableAjaxHook = false; window.isHidden = true }
        webView.navigationDelegate = waiter
        loadPage(URL(string: "http://127.0.0.1:\(server.port)/page")!, in: webView, waiter: waiter)
        _ = evaluate("""
        window.cylText = null; var x = new XMLHttpRequest(); x.open('GET', '/echo', true);
        x.setRequestHeader('Cookie', 'forged=1'); x.setRequestHeader('Origin', 'http://evil.example');
        x.setRequestHeader('Host', 'evil.example'); x.setRequestHeader('Referer', 'http://evil.example/'); x.setRequestHeader('X-Allowed', 'yes');
        x.onloadend = function () { window.cylText = x.status + ':' + x.responseText; }; x.send(null); 1
        """, in: webView)
        var text = ""
        let deadline = Date(timeIntervalSinceNow: 40)
        while text.isEmpty, deadline.timeIntervalSinceNow > 0 {
            text = evaluate("window.cylText || ''", in: webView) as? String ?? ""
            RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.2))
        }
        XCTAssertTrue(text.hasPrefix("200:"), text)
        let head = server.heads.last { $0.hasPrefix("GET /echo") } ?? ""
        XCTAssertFalse(head.contains("forged=1"), "no forged Cookie: \(head)")
        XCTAssertFalse(head.contains("evil.example"), "no forged Origin, Host or Referer: \(head)")
        XCTAssertTrue(head.lowercased().contains("x-allowed: yes"), "an ordinary header still goes: \(head)")
    }
}

// [EN] The header rule for calls from the page, tested on the functions (URLSession may drop such headers by itself).
// [CN] 页面调用的请求头规则，直接测试函数（URLSession 可能自行丢弃这类头）。
final class CYLJSBridgeHeaderRuleTests: XCTestCase {
    func testAHeaderNameMustBeAnHTTPToken() {
        XCTAssertNil(CYLJSBridgeXMLHttpRequest.acceptedHeader(name: "Cookie: sid=forged; x", value: "1"))
        XCTAssertNil(CYLJSBridgeXMLHttpRequest.acceptedHeader(name: "X-A\r\nCookie", value: "1"))
        XCTAssertNil(CYLJSBridgeXMLHttpRequest.acceptedHeader(name: "", value: "1"))
        XCTAssertNil(CYLJSBridgeXMLHttpRequest.acceptedHeader(name: "Cookie", value: "sid=1"))
        XCTAssertEqual(CYLJSBridgeXMLHttpRequest.acceptedHeader(name: "X-Token_1.a~", value: "1")?.name, "X-Token_1.a~")
    }

    func testAValueIsStrippedAtBothEndsAndRefusedWithALineBreakInside() {
        XCTAssertEqual(CYLJSBridgeXMLHttpRequest.acceptedHeader(name: "Authorization", value: "Basic YTpi\n")?.value, "Basic YTpi")
        XCTAssertEqual(CYLJSBridgeXMLHttpRequest.acceptedHeader(name: "X-A", value: " \t v \r\n")?.value, "v")
        XCTAssertNil(CYLJSBridgeXMLHttpRequest.acceptedHeader(name: "X-A", value: "a\r\nCookie: x"))
        XCTAssertNil(CYLJSBridgeXMLHttpRequest.acceptedHeader(name: "X-A", value: "a\0b"))
        // [EN] FIX: [167] A method override header that names CONNECT, TRACE or TRACK is dropped; other values and other headers stay.
        // [CN] FIX: [167] 值含 CONNECT、TRACE、TRACK 的方法覆盖头被丢弃；其他值与其他头保留。
        for name in ["X-HTTP-Method", "x-http-method-override", "X-Method-Override"] {
            for value in ["TRACE", "track", " Connect ", "put, trace", "GET,CONNECT"] {
                XCTAssertNil(CYLJSBridgeXMLHttpRequest.acceptedHeader(name: name, value: value), "\(name): \(value)")
            }
            XCTAssertEqual(CYLJSBridgeXMLHttpRequest.acceptedHeader(name: name, value: "PUT")?.value, "PUT")
        }
        XCTAssertEqual(CYLJSBridgeXMLHttpRequest.acceptedHeader(name: "X-Other", value: "TRACE")?.value, "TRACE")
    }

    func testARefererOrUserAgentWithALineBreakIsDetected() {
        XCTAssertTrue(CYLJSBridgeXMLHttpRequest.hasLineBreakOrNUL("https://a/\r\nX: y"))
        XCTAssertTrue(CYLJSBridgeXMLHttpRequest.hasLineBreakOrNUL("UA\0"))
        XCTAssertFalse(CYLJSBridgeXMLHttpRequest.hasLineBreakOrNUL("Mozilla/5.0 (iPhone)"))
    }
}

// [EN] SameSite for requests of a page to another site with `withCredentials`: Strict and Lax cookies stay back, an unmarked cookie is sent,
//      and every cookie is sent to the page's own host. The two sites are the same local server under `127.0.0.1` and `localhost`.
// [CN] 页面带 `withCredentials` 向其他站点发请求时的 SameSite：Strict 与 Lax 的 cookie 不发送，未标记的发送，发往页面自己的主机时全部发送。
//      两个站点是同一个本地服务的 `127.0.0.1` 与 `localhost` 两个名称。
final class CYLJSBridgeSameSiteTests: XCTestCase {
    private let waiter = CYLNavigationWaiter()
    private var server = CYLLocalHTTPServer()
    private let names = ["cylSsStrict", "cylSsLax", "cylSsNone"]

    override func setUp() {
        super.setUp()
        server = CYLLocalHTTPServer()
        XCTAssertTrue(server.start())
        for (name, policy) in [("cylSsStrict", HTTPCookieStringPolicy.sameSiteStrict), ("cylSsLax", .sameSiteLax)] {
            HTTPCookieStorage.shared.setCookie(HTTPCookie(properties: [.domain: "localhost", .path: "/", .name: name, .value: "1", .sameSitePolicy: policy])!)
        }
        HTTPCookieStorage.shared.setCookie(HTTPCookie(properties: [.domain: "localhost", .path: "/", .name: "cylSsNone", .value: "1"])!)
    }

    override func tearDown() {
        HTTPCookieStorage.shared.cookies?.filter { $0.name.hasPrefix("cylSs") }.forEach { HTTPCookieStorage.shared.deleteCookie($0) }
        CYLJSBridgeConfig.ajaxSameSiteHosts = []
        server.stop()
        super.tearDown()
    }

    private func cookiesSeen(pageHost: String, targetHost: String) -> String {
        let webView = makeWebView()
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 320, height: 480))
        window.addSubview(webView)
        window.isHidden = false
        let engine = CYLJSBridgeEngine.bridge(for: webView)
        engine.config.enableAjaxHook = true
        defer { engine.config.enableAjaxHook = false; window.isHidden = true }
        webView.navigationDelegate = waiter
        loadPage(URL(string: "http://\(pageHost):\(server.port)/page")!, in: webView, waiter: waiter)
        _ = evaluate("""
        window.cylText = null; var x = new XMLHttpRequest(); x.open('GET', 'http://\(targetHost):\(server.port)/cookies', true); x.withCredentials = true;
        x.onloadend = function () { window.cylText = x.status + ':' + x.responseText; }; x.send();
        """, in: webView)
        var text = ""
        let deadline = Date(timeIntervalSinceNow: 60)
        while text.isEmpty, deadline.timeIntervalSinceNow > 0 {
            text = evaluate("window.cylText || ''", in: webView) as? String ?? ""
            RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.2))
        }
        return text
    }

    func testStrictAndLaxCookiesStayBackAcrossSitesButAnUnmarkedOneIsSent() {
        let text = cookiesSeen(pageHost: "127.0.0.1", targetHost: "localhost")
        XCTAssertTrue(text.hasPrefix("200:"), "the request was answered: \(text)")
        XCTAssertFalse(text.contains("cylSsStrict"), "a Strict cookie went to another site: \(text)")
        XCTAssertFalse(text.contains("cylSsLax"), "a Lax cookie went to another site: \(text)")
        XCTAssertTrue(text.contains("cylSsNone"), "an unmarked cookie is sent as before: \(text)")
    }

    func testEveryCookieGoesToThePagesOwnHost() {
        let text = cookiesSeen(pageHost: "localhost", targetHost: "localhost")
        XCTAssertTrue(text.contains("cylSsStrict") && text.contains("cylSsLax") && text.contains("cylSsNone"), "the page's own host gets all: \(text)")
    }

    func testAListedPairOfHostsCountsAsOneSite() {
        CYLJSBridgeConfig.ajaxSameSiteHosts = ["127.0.0.1", "localhost"]
        let text = cookiesSeen(pageHost: "127.0.0.1", targetHost: "localhost")
        XCTAssertTrue(text.contains("cylSsStrict") && text.contains("cylSsLax") && text.contains("cylSsNone"), "listed hosts are one site: \(text)")
    }

    func testTheSameSiteRuleOnThePureFunctions() {
        let strict = HTTPCookie(properties: [.domain: ".example.com", .path: "/", .name: "a", .value: "1", .sameSitePolicy: HTTPCookieStringPolicy.sameSiteStrict])!
        let plain = HTTPCookie(properties: [.domain: "api.other.test", .path: "/", .name: "b", .value: "1", .sameSitePolicy: HTTPCookieStringPolicy.sameSiteLax])!
        XCTAssertTrue(CYLWebViewCookieManager.sameSiteAllows(strict, targetHost: "api.example.com", callerHost: "www.example.com", sameSiteHosts: []), "the domain covers the caller")
        XCTAssertTrue(CYLWebViewCookieManager.sameSiteAllows(plain, targetHost: "api.other.test", callerHost: "other.test", sameSiteHosts: []), "a parent and its subdomain")
        XCTAssertFalse(CYLWebViewCookieManager.sameSiteAllows(plain, targetHost: "api.other.test", callerHost: "evil.test", sameSiteHosts: []))
        XCTAssertFalse(CYLWebViewCookieManager.sameSiteAllows(plain, targetHost: "api.other.test", callerHost: "evil.test", sameSiteHosts: ["api.other.test"]), "one host listed is not enough")
        XCTAssertTrue(CYLWebViewCookieManager.sameSiteAllows(plain, targetHost: "api.other.test", callerHost: "evil.test", sameSiteHosts: ["API.other.test", "evil.test"]))
    }
}
