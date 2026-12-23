import WebKit
import XCTest
@testable import CYLWebViewController

/// [EN] A login that goes through redirects on two host names, replayed against the local server: the app's site
///      (127.0.0.1) sends the page to the identity provider (localhost); the login form answers with a redirect back
///      and sets cookies with different paths and flags on that redirect. Every hop's `Cookie` header is checked.
/// [CN] 经过两个主机名之间重定向的登录流程，对本地服务重放：业务站点（127.0.0.1）把页面转到身份提供方（localhost）；
///      登录表单的应答是带 cookie（不同 path 与标志）的重定向。逐跳检查 `Cookie` 请求头。
class CYLWebViewControllerLoginRedirectTests: XCTestCase {
    var server = CYLLocalHTTPServer()
    var webView: CYLWebView?
    var engine: CYLJSBridgeEngine?
    let waiter = CYLNavigationWaiter()
    private var window: UIWindow?

    var appSite: String { "http://127.0.0.1:\(server.port)" }
    var identityProvider: String { "http://localhost:\(server.port)" }

    override func setUp() {
        super.setUp()
        server = CYLLocalHTTPServer()
        XCTAssertTrue(server.start())
        deleteTestCookies()
        let webView = makeWebView()
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 320, height: 480))
        window.addSubview(webView)
        window.isHidden = false
        self.window = window
        webView.navigationDelegate = waiter
        let engine = CYLJSBridgeEngine.bridge(for: webView)
        engine.config.enableAjaxHook = true
        self.webView = webView
        self.engine = engine
    }

    override func tearDown() {
        // [EN] Before the switch goes off: switching off copies the app's cookies into the web view's store.
        // [CN] 先于关闭开关执行：关闭开关会把 App 的 cookie 复制到 WebView 的存储。
        deleteTestCookies()
        engine?.config.enableAjaxHook = false
        window?.isHidden = true
        window = nil
        webView?.navigationDelegate = nil
        webView = nil
        engine = nil
        deleteTestCookies()
        server.stop()
        super.tearDown()
    }

    private func isTestCookie(_ cookie: HTTPCookie) -> Bool {
        cookie.name.hasPrefix("cyl") && (cookie.domain.contains("127.0.0.1") || cookie.domain.contains("localhost"))
    }

    /// [EN] Removes the test cookies from the app's store and from the web view's store.
    /// [CN] 从 App 的存储与 WebView 的存储中删除测试 cookie。
    private func deleteTestCookies() {
        let storage = HTTPCookieStorage.shared
        for cookie in storage.cookies ?? [] where isTestCookie(cookie) { storage.deleteCookie(cookie) }
        let store = WKWebsiteDataStore.default().httpCookieStore
        for cookie in webViewStoreCookies() where isTestCookie(cookie) {
            let deleted = expectation(description: "deleted \(cookie.name)")
            store.delete(cookie) { deleted.fulfill() }
            wait(for: [deleted], timeout: 20)
        }
    }

    func webViewStoreCookies() -> [HTTPCookie] {
        var found: [HTTPCookie] = []
        let read = expectation(description: "web view cookies")
        WKWebsiteDataStore.default().httpCookieStore.getAllCookies { cookies in
            found = cookies
            read.fulfill()
        }
        wait(for: [read], timeout: 20)
        return found
    }

    func appStoreCookie(_ name: String) -> HTTPCookie? {
        (HTTPCookieStorage.shared.cookies ?? []).first { $0.name == name && isTestCookie($0) }
    }

    /// [EN] Runs a script that starts a navigation and waits until that navigation has finished.
    /// [CN] 执行一段会引发导航的脚本，并等待该导航结束。
    func navigate(by script: String) {
        guard let webView else { return XCTFail("no web view") }
        let finished = expectation(description: script)
        waiter.expectation = finished
        webView.evaluateJavaScript(script + "; 1", completionHandler: nil)
        wait(for: [finished], timeout: 60)
    }

    /// [EN] An asynchronous XMLHttpRequest; returns "status:responseText". [CN] 异步 XMLHttpRequest，返回 "status:responseText"。
    func xhr(_ method: String, _ url: String, body: String? = nil) -> String? {
        guard let webView else { return nil }
        evaluate("""
        window.cylText = null;
        var x = new XMLHttpRequest();
        x.open('\(method)', '\(url)', true);
        x.onloadend = function () { window.cylText = x.status + ':' + x.responseText; };
        x.send(\(body.map { "'\($0)'" } ?? "")); 1
        """, in: webView)
        let deadline = Date(timeIntervalSinceNow: 30)
        while deadline.timeIntervalSinceNow > 0 {
            if let text = evaluate("window.cylText || ''", in: webView) as? String, !text.isEmpty { return text }
            RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.1))
        }
        return nil
    }

    /// [EN] The chain: app site → 302 → login page → the form is sent → `status` back to the app site → 303 → home;
    ///      then the page goes to the identity provider again by script.
    /// [CN] 流程：业务站点 → 302 → 登录页 → 提交表单 → 以 `status` 重定向回业务站点 → 303 → 首页；随后页面用脚本再次访问身份提供方。
    func runChain(status: Int) {
        guard let webView else { return XCTFail("no web view") }
        loadPage(URL(string: appSite + "/app") ?? URL(fileURLWithPath: "/"), in: webView, waiter: waiter)
        XCTAssertEqual(evaluate("location.host + location.pathname", in: webView) as? String, "localhost:\(server.port)/idp/login")
        navigate(by: """
        var form = document.createElement('form'); form.method = 'post'; form.action = '/idp/login?s=\(status)';
        var input = document.createElement('input'); input.name = 'user'; input.value = 'u1'; form.appendChild(input);
        var button = document.createElement('input'); button.type = 'submit'; form.appendChild(button);
        document.body.appendChild(form); button.click()
        """)
        XCTAssertEqual(evaluate("location.host + location.pathname", in: webView) as? String, "127.0.0.1:\(server.port)/app/home")
        navigate(by: "location.href = '\(identityProvider)/idp/login/check'")
    }

    private static var probeResult: Bool?

    /// [EN] Whether a plain `WKWebView` (no bridge) sends a Secure cookie of its own store over loopback `http://localhost` (loopback only, not other hosts). [CN] 不带桥的普通 `WKWebView` 是否会通过回环地址 `http://localhost` 发送（仅回环地址，其他主机不会）自己存储中的 Secure cookie。
    func platformSendsSecureCookiesOverLoopbackHTTP() -> Bool {
        if let known = Self.probeResult { return known }
        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = .nonPersistent()
        let plain = WKWebView(frame: CGRect(x: 0, y: 0, width: 320, height: 480), configuration: configuration)
        let probeWindow = UIWindow(frame: CGRect(x: 0, y: 0, width: 320, height: 480))
        probeWindow.addSubview(plain)
        probeWindow.isHidden = false
        defer { probeWindow.isHidden = true }
        let stored = expectation(description: "probe cookie stored")
        let cookie = HTTPCookie(properties: [.domain: "localhost", .path: "/", .name: "cylProbeSecure", .value: "1", .secure: "TRUE"])!
        configuration.websiteDataStore.httpCookieStore.setCookie(cookie) { stored.fulfill() }
        wait(for: [stored], timeout: 30)
        let probeWaiter = CYLNavigationWaiter()
        plain.navigationDelegate = probeWaiter
        loadPage(URL(string: identityProvider + "/cookies")!, in: plain, waiter: probeWaiter)
        let body = evaluate("document.body.innerText", in: plain) as? String ?? ""
        let result = body.contains("cylProbeSecure")
        NSLog("CYLTEST platform sends a Secure cookie over loopback http: %@ (%@)", result ? "yes" : "no", body)
        Self.probeResult = result
        return result
    }

    func checkChain(status: Int, file: StaticString = #filePath, line: UInt = #line) {
        runChain(status: status)
        guard let webView else { return }
        let login = server.cookieHeader(ofRequest: "POST /idp/login") ?? "no request"
        XCTAssertTrue(login.contains("cylSess=1"), "the login POST carries the session cookie of path /idp: \(login)", file: file, line: line)
        XCTAssertTrue(server.requests.contains { $0.hasPrefix("POST /idp/login|") && $0.hasSuffix("user=u1") }, "\(server.requests)", file: file, line: line)

        let ticket = server.heads.first { $0.contains(" /app/ticket ") } ?? "no request"
        for name in ["cylSess", "cylTicket", "cylProxy", "cylSecure"] {
            XCTAssertFalse(ticket.contains(name), "a cookie of the identity provider went to the app site: \(ticket)", file: file, line: line)
        }
        let home = server.cookieHeader(ofRequest: "GET /app/home") ?? "no request"
        XCTAssertTrue(home.contains("cylApp=1"), "the hop after the 303 carries the cookie that the 303 set: \(home)", file: file, line: line)

        let check = server.cookieHeader(ofRequest: "GET /idp/login/check") ?? "no request"
        for name in ["cylSess=1", "cylTicket=1", "cylProxy=1"] {
            XCTAssertTrue(check.contains(name), "\(name) is missing in the later request to /idp/login/check: \(check)", file: file, line: line)
        }
        // [EN] `check` is a navigation of the main frame: WebKit sends it from its own cookie store, which the bridge does not control. Since iOS 27
        //      WebKit itself hands a Secure cookie to loopback `http://localhost` and `http://127.0.0.1` (loopback only; measured by `platformSendsSecureCookiesOverLoopbackHTTP`: a plain web view
        //      without the bridge). Where the platform does not, the Secure cookie must stay back as before; where it does, the requests of the
        //      bridge itself are checked by `CYLSecureCookieOverHTTPTests`.
        // [CN] `check` 是主 frame 的导航：由 WebKit 从它自己的 cookie 存储发送，桥无法控制。自 iOS 27 起 WebKit 自己会把 Secure cookie 交给
        //      回环地址 `http://localhost` 与 `http://127.0.0.1`（仅回环地址；由 `platformSendsSecureCookiesOverLoopbackHTTP` 用不带桥的普通 WebView 实测）。平台不这样做时，Secure cookie
        //      必须照旧留下；平台这样做时，桥自己发出的请求由 `CYLSecureCookieOverHTTPTests` 检查。
        if !platformSendsSecureCookiesOverLoopbackHTTP() {
            XCTAssertFalse(check.contains("cylSecure"), "a Secure cookie went out over http: \(check)", file: file, line: line)
        }
        XCTAssertFalse(check.contains("cylApp"), check, file: file, line: line)

        let visible = evaluate("document.cookie", in: webView) as? String ?? "no answer"
        for name in ["cylSess", "cylTicket", "cylProxy"] {
            XCTAssertFalse(visible.contains(name), "an HttpOnly cookie is visible to the page: \(visible)", file: file, line: line)
        }

        XCTAssertEqual(appStoreCookie("cylSess")?.path, "/idp", file: file, line: line)
        XCTAssertEqual(appStoreCookie("cylTicket")?.path, "/idp/", file: file, line: line)
        XCTAssertNotNil(appStoreCookie("cylTicket")?.expiresDate, "the ticket cookie keeps its expiry date", file: file, line: line)
        XCTAssertEqual(appStoreCookie("cylTicket")?.isHTTPOnly, true, file: file, line: line)
        XCTAssertEqual(appStoreCookie("cylProxy")?.isHTTPOnly, true, file: file, line: line)
        XCTAssertEqual(appStoreCookie("cylApp")?.domain, "127.0.0.1", file: file, line: line)
    }

    func testLoginChainThrough302CarriesTheCookiesOfEveryHop() { checkChain(status: 302) }

    func testLoginChainThrough301CarriesTheCookiesOfEveryHop() { checkChain(status: 301) }

    func testLoginChainThrough303CarriesTheCookiesOfEveryHop() { checkChain(status: 303) }

    func testLoginChainThrough307CarriesTheCookiesOfEveryHop() { checkChain(status: 307) }

    func testLoginChainThrough308CarriesTheCookiesOfEveryHop() { checkChain(status: 308) }

    /// [EN] The note's screenshots show the two stores disagreeing. While the hook is on in the default mode, the
    ///      app's store is the one that is used and the web view's own store is not written. When the hook is
    ///      switched off, the cookies are copied to the web view's store, and the next page load (now WebKit's own)
    ///      carries them. In the `.ajaxHook` mode WebKit loads the pages itself, so its store has them all along.
    /// [CN] 笔记截图显示两个存储不一致。默认模式下 hook 开启期间，使用的是 App 的存储，WebView 自己的存储不被写入。
    ///      关闭 hook 时，cookie 被复制到 WebView 的存储，之后的页面加载（此时由 WebKit 自己完成）会带上它们。
    ///      `.ajaxHook` 模式下页面始终由 WebKit 加载，其存储中一直有这些 cookie。
    func testCookiesOfTheChainAreInTheWebViewStoreOnceTheHookIsOff() {
        runChain(status: 302)
        engine?.config.enableAjaxHook = false
        var names = Set<String>()
        let deadline = Date(timeIntervalSinceNow: 20)
        while deadline.timeIntervalSinceNow > 0 {
            names = Set(webViewStoreCookies().filter { $0.name.hasPrefix("cyl") }.map(\.name))
            if names.isSuperset(of: ["cylSess", "cylTicket", "cylProxy", "cylApp"]) { break }
            RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.2))
        }
        for name in ["cylSess", "cylTicket", "cylProxy", "cylApp"] {
            XCTAssertTrue(names.contains(name), "\(name) is not in the web view's store: \(names.sorted())")
        }
        navigate(by: "location.href = '\(identityProvider)/idp/login/check?off=1'")
        let later = server.cookieHeader(ofRequest: "GET /idp/login/check?off=1") ?? "no request"
        for name in ["cylSess=1", "cylTicket=1", "cylProxy=1"] {
            XCTAssertTrue(later.contains(name), "\(name) is missing after the hook was switched off: \(later)")
        }
    }

    /// [EN] The login is sent by XMLHttpRequest: the request after the redirect carries the session cookie and the
    ///      cookies that the redirect itself set; a later navigation carries them too.
    /// [CN] 用 XMLHttpRequest 发送登录：重定向后的请求携带会话 cookie 以及重定向本身设置的 cookie；之后的导航同样携带。
    func testLoginSentByXHRCarriesTheCookiesAfterTheRedirect() {
        guard let webView else { return XCTFail("no web view") }
        loadPage(URL(string: appSite + "/idp/login") ?? URL(fileURLWithPath: "/"), in: webView, waiter: waiter)
        let answer = xhr("POST", appSite + "/idp/login?to=same", body: "user=u1") ?? "no answer"
        for name in ["cylSess=1", "cylTicket=1", "cylProxy=1"] {
            XCTAssertTrue(answer.contains(name), "\(name) is missing after the redirect: \(answer)")
        }
        XCTAssertFalse(answer.contains("cylSecure"), answer)
        XCTAssertTrue(server.requests.contains("POST /idp/login|user=u1"), "\(server.requests)")

        navigate(by: "location.href = '\(appSite)/idp/login/check?nav=1'")
        let later = server.cookieHeader(ofRequest: "GET /idp/login/check?nav=1") ?? "no request"
        for name in ["cylSess=1", "cylTicket=1", "cylProxy=1"] {
            XCTAssertTrue(later.contains(name), "\(name) is missing in the navigation after the login: \(later)")
        }
    }
}
