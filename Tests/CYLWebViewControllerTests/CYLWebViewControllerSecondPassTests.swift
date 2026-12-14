import WebKit
import XCTest
@testable import CYLWebViewController

private final class CYLForwardingAjaxManager: NSObject, CYLJSBridgeAjaxDelegateManager, URLSessionDataDelegate {
    private var session: URLSession?
    private var callbacks: [Int: NSObject & CYLJSBridgeAjaxDelegate] = [:]
    private let lock = NSLock()
    private(set) var hosts: [String] = []

    override init() {
        super.init()
        session = URLSession(configuration: .ephemeral, delegate: self, delegateQueue: nil)
    }

    func invalidate() {
        session?.invalidateAndCancel()
        session = nil
    }

    func dataTask(with request: URLRequest, callbackDelegate: NSObject & CYLJSBridgeAjaxDelegate) -> URLSessionDataTask {
        // [EN] Where an app would resolve the host with HTTPDNS and send the request to the address it got.
        // [CN] App 可以在这里用 HTTPDNS 解析主机，并把请求发往得到的地址。
        let task = (session ?? URLSession.shared).dataTask(with: request)
        lock.lock()
        hosts.append(request.url?.host ?? "")
        callbacks[task.taskIdentifier] = callbackDelegate
        lock.unlock()
        return task
    }

    private func callback(of task: URLSessionTask, remove: Bool = false) -> (NSObject & CYLJSBridgeAjaxDelegate)? {
        lock.lock()
        defer { lock.unlock() }
        return remove ? callbacks.removeValue(forKey: task.taskIdentifier) : callbacks[task.taskIdentifier]
    }

    func urlSession(_ session: URLSession, dataTask: URLSessionDataTask, didReceive response: URLResponse, completionHandler: @escaping (URLSession.ResponseDisposition) -> Void) {
        if let callback = callback(of: dataTask) { callback.jsBridgeAjax(callback, didReceive: response) }
        completionHandler(.allow)
    }

    func urlSession(_ session: URLSession, dataTask: URLSessionDataTask, didReceive data: Data) {
        if let callback = callback(of: dataTask) { callback.jsBridgeAjax(callback, didReceive: data) }
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        if let callback = callback(of: task, remove: true) { callback.jsBridgeAjax(callback, didCompleteWithError: error) }
    }
}

private final class CYLPoolAskingWebView: CYLWebView {
    static var asked = 0

    override func componentViewWillEnterPool() {
        super.componentViewWillEnterPool()
        // [EN] Asks the pool while the pool calls it. [CN] 在复用池调用它的同时访问复用池。
        if CYLWebViewPool.sharedInstance().containsReusableWebView(with: CYLPoolAskingWebView.self) {
            CYLPoolAskingWebView.asked += 1
        }
    }
}

/// [EN] The rows that were still open after the second pass over the notes (task 21): each case here replays one of
///      them against the local server on the simulator.
/// [CN] 第二轮复核笔记（任务 21）之后仍未完成的条目：这里的每个用例在模拟器上对本地服务重放其中一条。
final class CYLWebViewControllerSecondPassTests: XCTestCase {
    private var server = CYLLocalHTTPServer()
    private var windows: [UIWindow] = []
    private var engines: [CYLJSBridgeEngine] = []
    private var events: [(CYLJSBridgeAjaxHookEvent, [String: Any])] = []
    private let eventsLock = NSLock()

    private var site: String { "http://127.0.0.1:\(server.port)" }
    private var otherSite: String { "http://localhost:\(server.port)" }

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
        URLProtocol.cylUnregisterScheme("http")
        URLProtocol.cylUnregisterScheme("https")
        windows.forEach { $0.isHidden = true }
        windows = []
        CYLJSBridgeConfig.ajaxHookEventHandler = nil
        CYLJSBridgeConfig.ajaxDelegateManager = nil
        CYLJSBridgeConfig.ajaxHookIncludedPageRules = ["*"]
        CYLJSBridgeConfig.ajaxHookExcludedPageRules = []
        CYLJSBridgeConfig.cookieHookExcludedPageRules = []
        CYLJSBridgeConfig.syncsCookiesForInterceptedRequests = true
        CYLJSBridgeConfig.ajaxHookBodySizeReportThreshold = 1024 * 1024
        WKWebView.cylAllowsPrivateWebKitAPI = false
        CYLWebViewPool.sharedInstance().clearAllReusableWebViews()
        server.stop()
        super.tearDown()
    }

    private func deleteTestCookies() {
        let storage = HTTPCookieStorage.shared
        for cookie in storage.cookies ?? [] where cookie.name.hasPrefix("cyl") {
            storage.deleteCookie(cookie)
        }
    }

    private func show(_ webView: WKWebView) {
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 320, height: 480))
        window.addSubview(webView)
        window.isHidden = false
        windows.append(window)
    }

    private func makeShownWebView(hook: Bool?) -> (CYLWebView, CYLJSBridgeEngine, CYLNavigationWaiter) {
        let webView = makeWebView()
        show(webView)
        let waiter = CYLNavigationWaiter()
        webView.navigationDelegate = waiter
        objc_setAssociatedObject(webView, "cylTestWaiter", waiter, .OBJC_ASSOCIATION_RETAIN)
        let engine = CYLJSBridgeEngine.bridge(for: webView)
        if let hook { engine.config.enableAjaxHook = hook }
        engines.append(engine)
        return (webView, engine, waiter)
    }

    private func load(_ address: String, in webView: WKWebView, _ waiter: CYLNavigationWaiter) {
        loadPage(URL(string: address.hasPrefix("http") ? address : site + address) ?? URL(fileURLWithPath: "/"), in: webView, waiter: waiter)
    }

    private func text(of script: String, in webView: WKWebView, timeout: TimeInterval = 30) -> String? {
        evaluate("window.cylText = null; " + script + "; 1", in: webView)
        let deadline = Date(timeIntervalSinceNow: timeout)
        while deadline.timeIntervalSinceNow > 0 {
            if let text = evaluate("window.cylText || ''", in: webView) as? String, !text.isEmpty { return text }
            RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.1))
        }
        return nil
    }

    private func post(_ body: String, to url: String, in webView: WKWebView) -> String? {
        text(of: """
        var x = new XMLHttpRequest(); x.open('POST', '\(url)', true);
        x.onloadend = function () { window.cylText = x.status + ':' + x.responseText; }; x.send('\(body)')
        """, in: webView)
    }

    private func get(_ url: String, in webView: WKWebView) -> String? {
        text(of: """
        var x = new XMLHttpRequest(); x.open('GET', '\(url)', true);
        x.onloadend = function () { window.cylText = x.status + ':' + x.responseText; }; x.send()
        """, in: webView)
    }

    private func recordEvents() {
        events = []
        CYLJSBridgeConfig.ajaxHookEventHandler = { [weak self] event, info in
            self?.eventsLock.lock()
            self?.events.append((event, info))
            self?.eventsLock.unlock()
        }
    }

    private func recorded(_ event: CYLJSBridgeAjaxHookEvent) -> [[String: Any]] {
        eventsLock.lock()
        defer { eventsLock.unlock() }
        return events.filter { $0.0 == event }.map { $0.1 }
    }

    private func wait(_ seconds: TimeInterval, until condition: () -> Bool) {
        let deadline = Date(timeIntervalSinceNow: seconds)
        while deadline.timeIntervalSinceNow > 0, !condition() {
            RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.1))
        }
    }

    private func killWebContentProcess(of webView: WKWebView) throws {
        // [EN] The process id is read by a private key, in the tests only. [CN] 进程号通过私有 key 读取，仅用于测试。
        let pid = try XCTUnwrap((webView.value(forKey: "_webProcessIdentifier") as? NSNumber)?.int32Value)
        XCTAssertGreaterThan(pid, 0)
        XCTAssertEqual(kill(pid, SIGKILL), 0)
    }

    // MARK: - Cross-origin requests

    /// [EN] A cross-origin POST with a custom header: WebKit sends an OPTIONS preflight with the same URL (request id
    ///      included) first. The preflight must not take the cached body; the POST after it carries it.
    /// [CN] 带自定义请求头的跨域 POST：WebKit 先发送 URL 相同（含请求 id）的 OPTIONS 预检。预检不能取走缓存的 body，
    ///      之后的 POST 才带上它。
    func testCrossOriginPostWithAPreflightKeepsItsBody() {
        let (webView, _, waiter) = makeShownWebView(hook: true)
        load("/page", in: webView, waiter)
        let cachedBefore = CYLJSBridgeXMLBodyCacheRequest.cachedBodyCount
        XCTAssertEqual(text(of: """
        var x = new XMLHttpRequest(); x.open('POST', '\(otherSite)/echo', true);
        x.setRequestHeader('X-CYL-Custom', '1'); x.setRequestHeader('Content-Type', 'application/json');
        x.onloadend = function () { window.cylText = x.status + ':' + x.responseText; }; x.send('{"a":"cors"}')
        """, in: webView), "200:echo:POST:{\"a\":\"cors\"}")
        let echoes = server.requests.filter { $0.contains(" /echo|") }
        XCTAssertEqual(echoes, ["OPTIONS /echo|", "POST /echo|{\"a\":\"cors\"}"], "the preflight has no body, the POST has its own")
        XCTAssertEqual(CYLJSBridgeXMLBodyCacheRequest.cachedBodyCount, cachedBefore, "the body is removed after the POST")
    }

    /// [EN] A cross-origin POST without a preflight (a simple request) keeps its body too.
    /// [CN] 不需要预检的跨域 POST（简单请求）同样保留 body。
    func testCrossOriginSimplePostKeepsItsBody() {
        let (webView, _, waiter) = makeShownWebView(hook: true)
        load("/page", in: webView, waiter)
        XCTAssertEqual(post("a=simple", to: otherSite + "/echo", in: webView), "200:echo:POST:a=simple")
        XCTAssertEqual(server.requests.filter { $0.contains(" /echo|") }, ["POST /echo|a=simple"])
    }

    /// [EN] An XMLHttpRequest sent inside a cross-origin iframe, and inside a sandboxed iframe, keeps its body.
    /// [CN] 跨域 iframe 内、以及 sandbox iframe 内发送的 XMLHttpRequest 保留 body。
    func testXHRInACrossOriginAndInASandboxedIframeKeepsItsBody() {
        let (webView, _, waiter) = makeShownWebView(hook: true)
        load("/page", in: webView, waiter)
        for attributes in ["src='\(otherSite)/poster'", "sandbox='allow-scripts' src='\(site)/poster'"] {
            let before = server.requests.filter { $0 == "POST /echo|a=frame" }.count
            let answer = text(of: """
            window.onmessage = function (e) { window.cylText = String(e.data); };
            var holder = document.createElement('div'); holder.innerHTML = "<iframe \(attributes)></iframe>";
            document.body.appendChild(holder)
            """, in: webView)
            XCTAssertEqual(answer, "200:echo:POST:a=frame", attributes)
            XCTAssertEqual(server.requests.filter { $0 == "POST /echo|a=frame" }.count, before + 1, attributes)
        }
    }

    /// [EN] A file in a `FormData` (what `<input type=file>` gives a page) reaches the server with its name and content.
    /// [CN] `FormData` 中的文件（即 `<input type=file>` 交给页面的对象）带着文件名与内容到达服务端。
    func testAFileInFormDataReachesTheServer() {
        let (webView, _, waiter) = makeShownWebView(hook: true)
        load("/page", in: webView, waiter)
        let answer = text(of: """
        var form = new FormData(); form.append('note', 'n1');
        form.append('upload', new File(['file-content-1'], 'a.txt', {type: 'text/plain'}));
        var x = new XMLHttpRequest(); x.open('POST', '/echo', true);
        x.onloadend = function () { window.cylText = String(x.status); }; x.send(form)
        """, in: webView)
        XCTAssertEqual(answer, "200")
        let body = server.requests.first { $0.hasPrefix("POST /echo|") } ?? ""
        XCTAssertTrue(body.contains("filename=\"a.txt\""), body)
        XCTAssertTrue(body.contains("file-content-1"), body)
        XCTAssertTrue(body.contains("name=\"note\""), body)
    }

    // MARK: - Synchronous request with a long body

    /// [EN] A synchronous body over 512 KB is handed over in parts, not through `prompt`: the callback still runs
    ///      before the line after `send` (order 1, 2, 3), and the parts never reach the server.
    /// [CN] 超过 512 KB 的同步请求 body 分段传递，不再走 `prompt`：回调仍先于 `send` 之后的语句执行（顺序 1、2、3），
    ///      且分段不会到达服务端。
    func testSynchronousRequestOver512KBKeepsItsOrderAndBody() {
        let (webView, _, waiter) = makeShownWebView(hook: true)
        load("/page", in: webView, waiter)
        let result = evaluate("""
        (function () {
          var log = [];
          var body = new Array(1300 * 1024 + 1).join('a');
          var xhr = new XMLHttpRequest();
          xhr.onreadystatechange = function () { if (xhr.readyState === 4) { log.push('1'); } };
          xhr.open('POST', '/echo', false);
          xhr.send(body);
          log.push('2:' + xhr.status + ':' + xhr.responseText.length);
          log.push('3');
          return log.join(',');
        })()
        """, in: webView) as? String
        XCTAssertEqual(result, "1,2:200:\(1300 * 1024 + "echo:POST:".count),3")
        XCTAssertFalse(server.requests.contains { $0.contains("CYLJSBridgeBodyCache") })
    }

    // MARK: - Cookies

    /// [EN] A `Secure` cookie goes into the header of an https request and not of an http one; a cookie with two
    ///      paths gives two pairs of the same name, the longer path first.
    /// [CN] `Secure` cookie 写入 https 请求头，不写入 http 请求头；同名但 path 不同的 cookie 会给出两个同名键值对，
    ///      path 较长的在前。
    func testSecureCookieAndTwoCookiesOfOneNameInTheRequestHeader() throws {
        let storage = HTTPCookieStorage.shared
        for properties: [HTTPCookiePropertyKey: Any] in [
            [.name: "cylSecure", .value: "s", .domain: "cyl-secure.example.com", .path: "/", .secure: "TRUE"],
            [.name: "cylDup", .value: "root", .domain: "cyl-secure.example.com", .path: "/"],
            [.name: "cylDup", .value: "deep", .domain: "cyl-secure.example.com", .path: "/idp"],
        ] {
            storage.setCookie(try XCTUnwrap(HTTPCookie(properties: properties)))
        }
        func header(_ address: String, fix: Bool = false) throws -> String {
            let url = try XCTUnwrap(URL(string: address))
            if fix {
                return CYLWebViewCookieManager.fixRequest(URLRequest(url: url)).value(forHTTPHeaderField: "Cookie") ?? ""
            }
            let request = NSMutableURLRequest(url: url)
            CYLWebViewCookieManager.syncRequestCookie(request)
            return request.value(forHTTPHeaderField: "Cookie") ?? ""
        }
        XCTAssertTrue(try header("https://cyl-secure.example.com/a").contains("cylSecure=s"))
        XCTAssertFalse(try header("http://cyl-secure.example.com/a").contains("cylSecure"))
        XCTAssertTrue(try header("https://cyl-secure.example.com/a", fix: true).contains("cylSecure=s"))
        XCTAssertFalse(try header("http://cyl-secure.example.com/a", fix: true).contains("cylSecure"))
        let pairs = try header("https://cyl-secure.example.com/idp/login").components(separatedBy: "; ").filter { $0.hasPrefix("cylDup=") }
        XCTAssertEqual(pairs, ["cylDup=deep", "cylDup=root"])
        XCTAssertEqual(try header("https://cyl-secure.example.com/other").components(separatedBy: "; ").filter { $0.hasPrefix("cylDup=") }, ["cylDup=root"])
        XCTAssertTrue(CYLWebViewCookieManager.ajaxCookieScripts().contains("cylSecure=s;domain=cyl-secure.example.com;path=\\/;Secure;"))
    }

    /// [EN] A cookie set inside an iframe of another host belongs to that host and to the directory of the iframe's
    ///      page, not to the top page.
    /// [CN] 在另一主机的 iframe 内设置的 cookie 属于该主机与该 iframe 页面所在目录，而不是顶层页面。
    func testACookieSetInsideAnIframeBelongsToTheIframe() throws {
        let (webView, _, waiter) = makeShownWebView(hook: true)
        load("/dir/page", in: webView, waiter)
        XCTAssertEqual(text(of: """
        window.onmessage = function (e) { window.cylText = String(e.data); };
        var holder = document.createElement('div'); holder.innerHTML = "<iframe src='\(otherSite)/cookieframe'></iframe>";
        document.body.appendChild(holder)
        """, in: webView), "set")
        var cookie: HTTPCookie?
        wait(10) {
            cookie = (HTTPCookieStorage.shared.cookies ?? []).first { $0.name == "cylFrame" }
            return cookie != nil
        }
        let found = try XCTUnwrap(cookie, "the cookie did not reach the app's store")
        XCTAssertEqual(found.domain, "localhost")
        XCTAssertEqual(found.path, "/")
    }

    /// [EN] A copy between the cookie stores calls its completion once: when WebKit answers, or after the timeout
    ///      when it never does.
    /// [CN] cookie 存储之间的复制只调用一次 completion：WebKit 应答时，或它一直不应答时在超时之后。
    func testCookieCopyCompletionIsCalledOnceEvenWithoutAnAnswer() {
        var calls = 0
        let never = DispatchGroup()
        never.enter()
        CYLWebViewCookieManager.cylNotifyOnce(never, timeout: 0.3) { calls += 1 }
        RunLoop.current.run(until: Date(timeIntervalSinceNow: 1))
        XCTAssertEqual(calls, 1, "the timeout calls the completion")
        never.leave()
        RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.3))
        XCTAssertEqual(calls, 1, "a late answer does not call it again")

        var quick = 0
        let done = DispatchGroup()
        CYLWebViewCookieManager.cylNotifyOnce(done, timeout: 0.3) { quick += 1 }
        RunLoop.current.run(until: Date(timeIntervalSinceNow: 1))
        XCTAssertEqual(quick, 1)

        // [EN] The real copies, both directions, with a web view that has loaded nothing.
        // [CN] 真实的双向复制，使用尚未加载任何内容的 WebView。
        let webView = makeWebView()
        HTTPCookieStorage.shared.setCookie(HTTPCookie(properties: [.name: "cylCopy", .value: "1", .domain: "127.0.0.1", .path: "/"])!)
        var toWeb = 0
        var toApp = 0
        CYLWebViewCookieManager.copyNSHTTPCookieStorageToWKHTTPCookieStore(forWebViewOniOS11: webView) { toWeb += 1 }
        CYLWebViewCookieManager.copyWKHTTPCookieStoreToNSHTTPCookieStorage(forWebViewOniOS11: webView) { toApp += 1 }
        wait(CYLWebViewCookieManager.cookieCopyTimeout + 2) { toWeb == 1 && toApp == 1 }
        RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.5))
        XCTAssertEqual([toWeb, toApp], [1, 1])
    }

    /// [EN] With `syncsCookiesForInterceptedRequests` off, an intercepted request is not given the app's cookies.
    /// [CN] 关闭 `syncsCookiesForInterceptedRequests` 后，被拦截的请求不会被写入 App 的 cookie。
    func testTheCookieStepOfInterceptedRequestsCanBeSwitchedOff() throws {
        let (webView, _, waiter) = makeShownWebView(hook: true)
        load("/page", in: webView, waiter)
        // [EN] A new name for every run: the web view's store is kept between runs, and a cookie of an earlier run
        //      that was copied there would be sent by WebKit itself.
        // [CN] 每次运行使用新名字：WebView 的存储在多次运行之间保留，之前运行复制进去的 cookie 会由 WebKit 自己发送。
        let name = "cylAppOnly" + UUID().uuidString.prefix(8)
        let cookie = try XCTUnwrap(HTTPCookie(properties: [.name: name, .value: "1", .domain: "127.0.0.1", .path: "/", .init("HttpOnly"): "TRUE"]))
        HTTPCookieStorage.shared.setCookie(cookie)
        defer { HTTPCookieStorage.shared.deleteCookie(cookie) }
        CYLJSBridgeConfig.syncsCookiesForInterceptedRequests = false
        // [EN] Absolute addresses: only a request with a request id is sent by the library (a relative GET has none
        //      and is loaded by the app process's default loader, which always uses the app's store).
        // [CN] 使用绝对地址：只有带请求 id 的请求才由本库发出（相对地址的 GET 没有 id，由 App 进程的默认加载器加载，
        //      它始终使用 App 的存储）。
        let answer = get(site + "/cookies?1", in: webView) ?? "no answer"
        XCTAssertTrue(answer.hasPrefix("200:cookies:"), answer)
        XCTAssertFalse(answer.contains(name), answer)
        CYLJSBridgeConfig.syncsCookiesForInterceptedRequests = true
        XCTAssertTrue(get(site + "/cookies?2", in: webView)?.contains(name + "=1") ?? false)
    }

    // MARK: - Page rules (white list / black list)

    /// [EN] A page on the black list is not hooked while the app's switch stays on; the next page off the list is
    ///      hooked again. The list can change at run time (for example from a server).
    /// [CN] 黑名单中的页面不被 hook，而 App 的开关保持开启；下一个不在名单中的页面重新被 hook。名单可在运行期变更（例如来自服务端）。
    func testAPageOnTheBlackListIsNotHooked() {
        let (webView, engine, waiter) = makeShownWebView(hook: true)
        load("/page", in: webView, waiter)
        XCTAssertTrue(engine.config.isAjaxHookActive)
        CYLJSBridgeConfig.ajaxHookExcludedPageRules = ["http://localhost:\(server.port)"]
        load(otherSite + "/page", in: webView, waiter)
        XCTAssertFalse(engine.config.isAjaxHookActive)
        XCTAssertTrue(engine.config.enableAjaxHook)
        XCTAssertEqual(evaluate("window.CYLJSBridgeConfig.ajaxHook", in: webView) as? Bool, false)
        CYLSpyURLProtocol.reset()
        URLProtocol.registerClass(CYLSpyURLProtocol.self)
        defer { URLProtocol.unregisterClass(CYLSpyURLProtocol.self) }
        XCTAssertEqual(post("a=listed", to: "/echo", in: webView), "200:echo:POST:a=listed")
        XCTAssertFalse(CYLSpyURLProtocol.sawPath("/echo"), "a page on the black list is still intercepted")
        load("/landing", in: webView, waiter)
        XCTAssertTrue(engine.config.isAjaxHookActive)
        XCTAssertEqual(evaluate("window.CYLJSBridgeConfig.ajaxHook", in: webView) as? Bool, true)
        XCTAssertEqual(post("a=unlisted", to: "/echo", in: webView), "200:echo:POST:a=unlisted")
        XCTAssertTrue(CYLSpyURLProtocol.sawPath("/echo"))
    }

    /// [EN] The white list: only the pages it names are hooked. [CN] 白名单：只有名单中的页面被 hook。
    func testOnlyPagesOnTheWhiteListAreHooked() {
        CYLJSBridgeConfig.ajaxHookIncludedPageRules = ["http://127.0.0.1:\(server.port)"]
        let (webView, engine, waiter) = makeShownWebView(hook: true)
        load("/page", in: webView, waiter)
        XCTAssertTrue(engine.config.isAjaxHookActive)
        load(otherSite + "/page", in: webView, waiter)
        XCTAssertFalse(engine.config.isAjaxHookActive)
        XCTAssertEqual(post("a=outside", to: "/echo", in: webView), "200:echo:POST:a=outside")
    }

    /// [EN] A page on the cookie black list does not write to the app's cookie store.
    /// [CN] cookie 黑名单中的页面不会写入 App 的 cookie 存储。
    func testAPageOnTheCookieBlackListDoesNotReachTheAppStore() {
        CYLJSBridgeConfig.cookieHookExcludedPageRules = ["http://localhost:\(server.port)"]
        let (webView, _, waiter) = makeShownWebView(hook: true)
        load(otherSite + "/page", in: webView, waiter)
        evaluate("document.cookie = 'cylThird=1'; 1", in: webView)
        load("/page", in: webView, waiter)
        evaluate("document.cookie = 'cylOwn=1'; 1", in: webView)
        wait(5) { (HTTPCookieStorage.shared.cookies ?? []).contains { $0.name == "cylOwn" } }
        let names = Set((HTTPCookieStorage.shared.cookies ?? []).map(\.name))
        XCTAssertTrue(names.contains("cylOwn"))
        XCTAssertFalse(names.contains("cylThird"))
    }

    // MARK: - Reporting

    /// [EN] The hook reports a body over the threshold, a body dropped by the limit, the request that then arrives
    ///      without it, a failed request and a switch made by a page.
    /// [CN] hook 上报：超过阈值的 body、因上限被丢弃的 body、随后到达时已没有 body 的请求、失败的请求、页面所做的开关。
    func testTheHookReportsItsEvents() {
        recordEvents()
        let (webView, _, waiter) = makeShownWebView(hook: true)
        load("/page", in: webView, waiter)

        CYLJSBridgeConfig.ajaxHookBodySizeReportThreshold = 1000
        XCTAssertEqual(post(String(repeating: "b", count: 2000), to: "/echo", in: webView)?.count, "200:echo:POST:".count + 2000)
        XCTAssertEqual(post("a=small", to: "/echo", in: webView), "200:echo:POST:a=small")
        let over = recorded(.bodyOverThreshold)
        XCTAssertEqual(over.count, 1)
        XCTAssertEqual(over.first?["size"] as? Int, 2000)

        // [EN] The limit drops the first body before its request comes. [CN] 上限在请求到来之前丢弃了第一个 body。
        let oldCount = CYLJSBridgeXMLBodyCacheRequest.maximumCachedBodyCount
        CYLJSBridgeXMLBodyCacheRequest.maximumCachedBodyCount = 1
        defer { CYLJSBridgeXMLBodyCacheRequest.maximumCachedBodyCount = oldCount }
        CYLJSBridgeXMLBodyCacheRequest.storeRequestBody(["requestId": "9001", "value": "lost", "bodyType": "String"], requestId: "9001")
        CYLJSBridgeXMLBodyCacheRequest.storeRequestBody(["requestId": "9002", "value": "kept", "bodyType": "String"], requestId: "9002")
        XCTAssertTrue(recorded(.bodyDropped).compactMap { $0["requestId"] as? String }.contains("9001"))
        XCTAssertEqual(text(of: """
        var x = new XMLHttpRequest(); window._CYLJSBridgeXHR.originOpen.call(x, 'POST', '/echo?CYLJSBridge-RequestId=9001', true);
        x.onloadend = function () { window.cylText = x.status + ':' + x.responseText; }; window._CYLJSBridgeXHR.originSend.call(x, 'ignored')
        """, in: webView), "200:echo:POST:")
        XCTAssertEqual(recorded(.bodyMissing).count, 1)
        CYLJSBridgeXMLBodyCacheRequest.deleteRequestBody("9002")

        // [EN] A request to a port nobody listens on. [CN] 向无人监听的端口发送请求。
        XCTAssertEqual(text(of: """
        var x = new XMLHttpRequest(); x.open('POST', 'http://127.0.0.1:\(closedPort())/echo', true);
        x.onloadend = function () { window.cylText = 'status:' + x.status; }; x.send('a=1')
        """, in: webView), "status:0")
        XCTAssertEqual(recorded(.requestFailed).count, 1)
        XCTAssertNotNil(recorded(.requestFailed).first?["error"])

        evaluate("window.CYLJSBridgeConfig.enableAjaxHook(0); 1", in: webView)
        wait(10) { !self.recorded(.pageSwitchedHook).isEmpty }
        XCTAssertEqual(recorded(.pageSwitchedHook).count, 1)
        XCTAssertEqual(recorded(.pageSwitchedHook).first?["enabled"] as? Bool, false)
    }

    /// [EN] A port that was just in use and is closed now. [CN] 刚刚使用过、现已关闭的端口。
    private func closedPort() -> UInt16 {
        let other = CYLLocalHTTPServer()
        XCTAssertTrue(other.start())
        let port = other.port
        other.stop()
        return port
    }

    // MARK: - Network library delegate (HTTPDNS entry point)

    /// [EN] With `ajaxDelegateManager` set, the app's own network code sends the intercepted request (the place for
    ///      HTTPDNS) and the page gets the answer; setting it from several threads is safe.
    /// [CN] 设置 `ajaxDelegateManager` 后，由 App 自己的网络代码发送被拦截的请求（HTTPDNS 的接入点），页面得到应答；
    ///      多线程设置是安全的。
    func testTheNetworkLibraryDelegateSendsTheRequest() {
        let manager = CYLForwardingAjaxManager()
        defer { manager.invalidate() }
        DispatchQueue.concurrentPerform(iterations: 2000) { index in
            CYLJSBridgeConfig.ajaxDelegateManager = index % 2 == 0 ? manager : nil
            _ = CYLJSBridgeConfig.ajaxDelegateManager
        }
        CYLJSBridgeConfig.ajaxDelegateManager = manager
        let (webView, _, waiter) = makeShownWebView(hook: true)
        load("/page", in: webView, waiter)
        XCTAssertEqual(post("a=library", to: "/echo", in: webView), "200:echo:POST:a=library")
        XCTAssertTrue(manager.hosts.contains("127.0.0.1"), "the request did not pass the manager")
        XCTAssertEqual(server.requests.filter { $0.hasPrefix("POST /echo|") }, ["POST /echo|a=library"])
    }

    /// [EN] `sessionConfigurationHandler` (the entry point for another network stack such as Cronet) gets the
    ///      configuration of the shared session after the connection limit is set, and what it sets stays. The
    ///      configuration is built directly: the shared session itself is made once per process, maybe by an earlier test.
    /// [CN] `sessionConfigurationHandler`（换用 Cronet 等其他网络栈的接入点）在连接数上限设置之后拿到共享 session 的配置，
    ///      其修改会保留。这里直接构建配置：共享 session 每个进程只创建一次，可能已被之前的测试创建。
    func testTheSessionConfigurationHandlerCustomizesTheSharedSession() {
        var received: URLSessionConfiguration?
        var limitSeen = 0
        CYLJSBridgeConfig.sessionConfigurationHandler = { configuration in
            received = configuration
            limitSeen = configuration.httpMaximumConnectionsPerHost
            configuration.httpAdditionalHeaders = ["X-CYL-Network-Stack": "custom"]
        }
        defer { CYLJSBridgeConfig.sessionConfigurationHandler = nil }

        let configuration = CYLJSBridgeAjaxSessionRouter.makeConfiguration()

        XCTAssertTrue(received === configuration, "the handler did not get the configuration of the session")
        XCTAssertEqual(limitSeen, max(1, CYLJSBridgeConfig.maximumConnectionsPerHost))
        XCTAssertEqual(configuration.httpAdditionalHeaders?["X-CYL-Network-Stack"] as? String, "custom")

        CYLJSBridgeConfig.sessionConfigurationHandler = nil
        XCTAssertNil(CYLJSBridgeAjaxSessionRouter.makeConfiguration().httpAdditionalHeaders?["X-CYL-Network-Stack"])
    }

    // MARK: - Many requests at once

    /// [EN] Forty requests sent at once: all are answered, and no more than WebKit's own limit per host are on the
    ///      wire together (the one session per request does not add up to forty connections).
    /// [CN] 同时发出四十个请求：全部得到应答，且同时在途的请求不超过 WebKit 自身的单主机上限
    ///      （每个请求一个 session 并不会形成四十个连接）。
    func testFortyRequestsAtOnceStayWithinTheConnectionLimitOfWebKit() {
        let (webView, _, waiter) = makeShownWebView(hook: true)
        load("/page", in: webView, waiter)
        let answer = text(of: """
        var left = 40, ok = 0;
        for (var i = 0; i < 40; i++) { (function () {
          var x = new XMLHttpRequest(); x.open('POST', '/hold?n=' + i, true);
          x.onloadend = function () { if (x.status === 200) { ok++; } if (--left === 0) { window.cylText = 'ok:' + ok; } };
          x.send('n=' + i);
        })(); }
        """, in: webView, timeout: 60)
        XCTAssertEqual(answer, "ok:40")
        print("CYLMeasure peakConcurrentRequests=\(server.peakConcurrentRequests)")
        // [EN] One more than the limit is allowed: WebKit sends the next request as soon as an answer arrives, and this
        //      server can count it before it has counted the answered one as finished.
        // [CN] 允许比上限多一个：应答一到 WebKit 就发下一个请求，而测试服务器可能先计入新请求、后扣除已完成的请求。
        XCTAssertLessThanOrEqual(server.peakConcurrentRequests, CYLJSBridgeConfig.maximumConnectionsPerHost + 1)
    }

    // MARK: - HTTP cache

    /// [EN] The note's cache remark: a resource with `max-age` is not requested again (so the app cannot intercept
    ///      it), one with `no-cache` is requested every time.
    /// [CN] 笔记中关于缓存的说明：带 `max-age` 的资源不会再次请求（App 也就无从拦截），带 `no-cache` 的资源每次都会请求。
    func testNoCacheResourcesAreRequestedEveryTimeAndCachedOnesAreNot() {
        clearWebsiteData()
        let (webView, _, waiter) = makeShownWebView(hook: true)
        load("/usecached", in: webView, waiter)
        load("/page", in: webView, waiter)
        load("/usecached", in: webView, waiter)
        XCTAssertEqual(server.requests.filter { $0.contains("/cached.js") }.count, 1)
        XCTAssertEqual(server.requests.filter { $0.contains("/nocache.js") }.count, 2)
        XCTAssertEqual(evaluate("window.cylCached + ':' + window.cylNoCache", in: webView) as? String, "1:1")
    }

    private func clearWebsiteData() {
        let cleared = expectation(description: "clear")
        WKWebsiteDataStore.default().removeData(ofTypes: [WKWebsiteDataTypeDiskCache, WKWebsiteDataTypeMemoryCache],
                                                modifiedSince: Date(timeIntervalSince1970: 0)) { cleared.fulfill() }
        wait(for: [cleared], timeout: 30)
    }

    /// [EN] What WebKit does with `<link rel="prefetch">` and `<link rel="preload">` on this system: recorded, so the
    ///      FAQ states what was seen.
    /// [CN] 本系统上 WebKit 对 `<link rel="prefetch">` 与 `<link rel="preload">` 的处理：记录下来，FAQ 按所见描述。
    func testWhatWebKitDoesWithPrefetchAndPreloadLinks() {
        clearWebsiteData()
        let (webView, _, waiter) = makeShownWebView(hook: nil)
        load("/prefetch", in: webView, waiter)
        RunLoop.current.run(until: Date(timeIntervalSinceNow: 3))
        let prefetch = server.requests.filter { $0.contains("/cached.js") }.count
        let preload = server.requests.filter { $0.contains("/nocache.js") }.count
        print("CYLMeasure prefetchRequests=\(prefetch) preloadRequests=\(preload)")
        XCTAssertEqual(preload, 1, "rel=preload fetches the resource")
        XCTAssertEqual(prefetch, CYLWebViewControllerSecondPassTests.expectedPrefetchRequests, "rel=prefetch on this WebKit")
    }

    /// [EN] Seen on the iOS 26.5 simulator. [CN] iOS 26.5 模拟器上的实测值。
    static let expectedPrefetchRequests = 0

    // MARK: - Preloader and prerender

    /// [EN] The preloader fills the HTTP cache in a hidden web view: the first real page gets the cacheable resource
    ///      without a request.
    /// [CN] 预加载器在隐藏的 WebView 中填充 HTTP 缓存：首个真实页面无需请求即可得到可缓存的资源。
    func testThePreloaderFillsTheCacheForTheFirstPage() throws {
        clearWebsiteData()
        let loaded = expectation(description: "preload")
        var finished: [URL] = []
        let urls = [try XCTUnwrap(URL(string: site + "/usecached")), try XCTUnwrap(URL(string: "http://127.0.0.1:\(closedPort())/none"))]
        CYLWebViewPreloader.shared.preload(urls) { finished = $0; loaded.fulfill() }
        wait(for: [loaded], timeout: 90)
        XCTAssertEqual(finished, [urls[0]], "the URL that cannot be loaded is left out and does not stop the list")
        XCTAssertEqual(server.requests.filter { $0.contains("/cached.js") }.count, 1)
        let (webView, _, waiter) = makeShownWebView(hook: nil)
        load("/usecached", in: webView, waiter)
        XCTAssertEqual(evaluate("window.cylCached", in: webView) as? Int, 1)
        XCTAssertEqual(server.requests.filter { $0.contains("/cached.js") }.count, 1, "the first page asked the server again")
    }

    /// [EN] A page rendered off screen is handed out once, already loaded; showing it sends no request.
    /// [CN] 离屏渲染的页面只发放一次，且已加载完成；展示它不会发出请求。
    func testAPrerenderedPageIsHandedOutLoaded() throws {
        let url = try XCTUnwrap(URL(string: site + "/page"))
        var configured = 0
        CYLWebViewPreloader.shared.prerender(URLRequest(url: url), webViewClass: CYLWebView.self) { webView in
            configured += 1
            _ = CYLJSBridgeEngine.bridge(for: webView)
        }
        XCTAssertEqual(configured, 1)
        wait(60) { CYLWebViewPreloader.shared.hasFinishedPrerendering(url) }
        XCTAssertTrue(CYLWebViewPreloader.shared.hasFinishedPrerendering(url))
        let holder = NSObject()
        let webView = try XCTUnwrap(CYLWebViewPreloader.shared.takePrerenderedWebView(for: url, holder: holder))
        XCTAssertNil(CYLWebViewPreloader.shared.takePrerenderedWebView(for: url, holder: holder), "handed out twice")
        XCTAssertFalse(webView.isLoading)
        show(webView)
        XCTAssertEqual(evaluate("document.body.innerText + ':' + !!window.CYLJSBridge", in: webView) as? String, "page:true")
        XCTAssertEqual(server.requests.filter { $0.contains("/page") }.count, 1)
        CYLWebViewPool.sharedInstance().enqueueWebView(webView)
    }

    /// [EN] The time to the first finished page, with a new web view and with one the pool made ahead. Recorded, not
    ///      asserted: the numbers depend on the machine.
    /// [CN] 首个页面加载完成的耗时：新建 WebView 与复用池提前创建的 WebView。只记录不断言：数值取决于机器。
    func testFirstPageTimeWithAndWithoutThePool() throws {
        let pool = CYLWebViewPool.sharedInstance()
        let url = try XCTUnwrap(URL(string: site + "/page"))
        func firstPage(pooled: Bool) throws -> TimeInterval {
            let holder = NSObject()
            let waiter = CYLNavigationWaiter()
            if pooled {
                pool.enqueueWebView(with: CYLWebView.self)
                // [EN] The pool had time to start the web view, as in an app that prepares at launch.
                // [CN] 给复用池留出启动 WebView 的时间，如同 App 在启动时预先准备。
                RunLoop.current.run(until: Date(timeIntervalSinceNow: 1))
            }
            let start = Date()
            let webView: WKWebView = pooled
                ? try XCTUnwrap(pool.dequeueWebView(with: CYLWebView.self, webViewHolder: holder))
                : CYLWebView(frame: CGRect(x: 0, y: 0, width: 320, height: 480), configuration: WKWebViewConfiguration())
            show(webView)
            webView.navigationDelegate = waiter
            let done = expectation(description: "page")
            waiter.expectation = done
            webView.load(URLRequest(url: url))
            wait(for: [done], timeout: 60)
            let seconds = Date().timeIntervalSince(start)
            webView.navigationDelegate = nil
            windows.removeLast().isHidden = true
            return seconds
        }
        _ = makeWebView()
        var fresh: [TimeInterval] = []
        var pooled: [TimeInterval] = []
        for _ in 0..<5 {
            fresh.append(try firstPage(pooled: false))
            pool.clearAllReusableWebViews()
            pooled.append(try firstPage(pooled: true))
            pool.clearAllReusableWebViews()
        }
        func milliseconds(_ values: [TimeInterval]) -> String { values.map { String(Int($0 * 1000)) }.joined(separator: ",") }
        print("CYLMeasure firstPageMilliseconds fresh=[\(milliseconds(fresh))] pooled=[\(milliseconds(pooled))]")
        XCTAssertEqual(fresh.count + pooled.count, 10)
    }

    // MARK: - Pool

    /// [EN] Without the private API a web view that has shown a page is not handed out again (its back list cannot
    ///      be emptied); the web view the pool made ahead is.
    /// [CN] 不使用私有 API 时，展示过页面的 WebView 不会再次发放（无法清空其返回列表）；复用池提前创建的 WebView 可以发放。
    func testWithoutThePrivateAPIAUsedWebViewIsNotHandedOutAgain() throws {
        XCTAssertFalse(WKWebView.cylAllowsPrivateWebKitAPI, "the private API is off by default")
        let pool = CYLWebViewPool.sharedInstance()
        pool.clearAllReusableWebViews()
        let holder = NSObject()
        let first = try XCTUnwrap(pool.dequeueWebView(with: CYLWebView.self, webViewHolder: holder) as? CYLWebView)
        XCTAssertTrue(first.cylCanBeReused)
        show(first)
        let waiter = CYLNavigationWaiter()
        first.navigationDelegate = waiter
        load("/page", in: first, waiter)
        load("/landing", in: first, waiter)
        XCTAssertEqual(first.backForwardList.backList.map { $0.url.path }, ["/page"], "nothing private touched the back list")
        XCTAssertFalse(first.cylCanBeReused)
        // [EN] Each finished page made the pool prepare a web view ahead. [CN] 每个加载完成的页面都让复用池提前准备了一个 WebView。
        let waiting = pool.waitingWebViewCount(with: CYLWebView.self)
        XCTAssertGreaterThan(waiting, 0)
        pool.enqueueWebView(first)
        XCTAssertFalse(pool.isWaitingInPool(first))
        XCTAssertEqual(pool.waitingWebViewCount(with: CYLWebView.self), waiting)
        let second = try XCTUnwrap(pool.dequeueWebView(with: CYLWebView.self, webViewHolder: holder) as? CYLWebView)
        XCTAssertFalse(second === first)
        XCTAssertFalse(second.canGoBack)
        XCTAssertNil(second.backForwardList.currentItem)
    }

    /// [EN] A web view whose web content process ended is marked invalid: the pool does not take it back, and one
    ///      that was waiting in the pool is not handed out.
    /// [CN] WebContent 进程结束的 WebView 被标记为无效：复用池不再收回它；在池中等待的则不会被发放。
    func testAWebViewWhoseProcessEndedIsNotHandedOutByThePool() throws {
        WKWebView.cylAllowsPrivateWebKitAPI = true
        let pool = CYLWebViewPool.sharedInstance()
        pool.clearAllReusableWebViews()
        let holder = NSObject()
        let used = try XCTUnwrap(pool.dequeueWebView(with: CYLWebView.self, webViewHolder: holder) as? CYLWebView)
        show(used)
        let waiter = CYLNavigationWaiter()
        used.navigationDelegate = waiter
        load("/page", in: used, waiter)
        XCTAssertFalse(used.cylInvalid)
        try killWebContentProcess(of: used)
        wait(30) { used.cylInvalid }
        XCTAssertTrue(used.cylInvalid, "the end of the process did not mark the web view")
        pool.clearAllReusableWebViews()
        pool.enqueueWebView(used)
        XCTAssertFalse(pool.isWaitingInPool(used))

        // [EN] A web view that waits in the pool with a page (it was used and taken back) and then loses its process.
        // [CN] 带着页面在池中等待的 WebView（用过后被收回），随后失去进程。
        let other = try XCTUnwrap(pool.dequeueWebView(with: CYLWebView.self, webViewHolder: holder) as? CYLWebView)
        show(other)
        other.navigationDelegate = waiter
        load("/page", in: other, waiter)
        pool.clearAllReusableWebViews()
        pool.enqueueWebView(other)
        XCTAssertTrue(pool.isWaitingInPool(other))
        RunLoop.current.run(until: Date(timeIntervalSinceNow: 1))
        let requestsBefore = server.requests.count
        try killWebContentProcess(of: other)
        wait(30) { other.cylInvalid }
        XCTAssertTrue(other.cylInvalid)
        RunLoop.current.run(until: Date(timeIntervalSinceNow: 1))
        XCTAssertEqual(server.requests.count, requestsBefore, "a web view that waits in the pool is not loaded again")
        let next = try XCTUnwrap(pool.dequeueWebView(with: CYLWebView.self, webViewHolder: holder) as? CYLWebView)
        XCTAssertFalse(next === other, "the pool handed out a web view without a process")
        XCTAssertFalse(next.cylInvalid)
    }

    /// [EN] The white-screen cases of the Q&A note: the process of a web view that is not on screen ends (what
    ///      happens to an app in the background); when the web view is shown again the page is there.
    /// [CN] Q&A 笔记中的白屏场景：不在屏幕上的 WebView 的进程结束（App 处于后台时发生的情况）；WebView 再次显示时页面已恢复。
    func testAHiddenWebViewWhoseProcessEndedShowsItsPageAgain() throws {
        let (webView, _, waiter) = makeShownWebView(hook: nil)
        load("/page", in: webView, waiter)
        let window = try XCTUnwrap(windows.last)
        webView.removeFromSuperview()
        window.isHidden = true
        NotificationCenter.default.post(name: UIApplication.didEnterBackgroundNotification, object: UIApplication.shared)
        let before = server.requests.filter { $0.contains("/page") }.count
        try killWebContentProcess(of: webView)
        wait(30) { self.server.requests.filter { $0.contains("/page") }.count > before }
        NotificationCenter.default.post(name: UIApplication.willEnterForegroundNotification, object: UIApplication.shared)
        window.addSubview(webView)
        window.isHidden = false
        var text = ""
        wait(30) {
            text = self.evaluate("document.body ? document.body.innerText : ''", in: webView) as? String ?? ""
            return text == "page"
        }
        XCTAssertEqual(text, "page", "white screen: the page did not come back")
        XCTAssertTrue(webView.cylInvalid, "the pool must not reuse this web view")
    }

    /// [EN] A memory warning empties the waiting web views of every pool; a pool that was released no longer listens.
    /// [CN] 内存警告会清空每个复用池中等待的 WebView；已释放的复用池不再监听。
    func testMemoryWarningEmptiesThePoolAndAReleasedPoolDoesNotListen() {
        let pool = CYLWebViewPool.sharedInstance()
        pool.clearAllReusableWebViews()
        pool.enqueueWebView(with: CYLWebView.self)
        XCTAssertEqual(pool.waitingWebViewCount(with: CYLWebView.self), 1)
        weak var released: CYLWebViewPool?
        autoreleasepool {
            let own = CYLWebViewPool()
            own.enqueueWebView(with: CYLWebView.self)
            XCTAssertEqual(own.waitingWebViewCount(with: CYLWebView.self), 1)
            NotificationCenter.default.post(name: UIApplication.didReceiveMemoryWarningNotification, object: UIApplication.shared)
            XCTAssertEqual(own.waitingWebViewCount(with: CYLWebView.self), 0)
            released = own
        }
        XCTAssertEqual(pool.waitingWebViewCount(with: CYLWebView.self), 0)
        XCTAssertNil(released, "the pool is kept alive (by the notification center)")
        NotificationCenter.default.post(name: UIApplication.didReceiveMemoryWarningNotification, object: UIApplication.shared)
    }

    /// [EN] A web view subclass that asks the pool something in `componentViewWillEnterPool` does not stop the main
    ///      thread when the pool reloads its waiting web views (the pool's lock is not held during the call).
    /// [CN] 在 `componentViewWillEnterPool` 中访问复用池的 WebView 子类，不会在复用池刷新等待中的 WebView 时卡住主线程
    ///      （调用期间不持有复用池的锁）。
    func testThePoolDoesNotHoldItsLockWhileItCallsAWebView() {
        let pool = CYLWebViewPool.sharedInstance()
        pool.clearAllReusableWebViews(with: CYLPoolAskingWebView.self)
        pool.enqueueWebView(with: CYLPoolAskingWebView.self)
        CYLPoolAskingWebView.asked = 0
        let returned = expectation(description: "reload returned")
        DispatchQueue.main.async {
            pool.reloadAllReusableWebViews()
            returned.fulfill()
        }
        wait(for: [returned], timeout: 10)
        XCTAssertEqual(CYLPoolAskingWebView.asked, 1)
        pool.clearAllReusableWebViews(with: CYLPoolAskingWebView.self)
    }

    // MARK: - Threads

    /// [EN] The dictionary of the body cache is enumerated on one thread while others write: no crash, and every
    ///      key that was enumerated is a key that was stored.
    /// [CN] body 缓存所用的字典在一个线程上被枚举，同时其他线程在写入：不崩溃，枚举到的每个 key 都是存入过的 key。
    func testSafeDictionaryIsEnumeratedWhileItIsWritten() {
        let dictionary = CYLJSBridgeSafeDictionary()
        // [EN] One key before the writers: they may not have started when the reads are over. [CN] 写线程可能在读完后才开始，先放一个 key。
        dictionary.setObject(0, forKey: "k" as NSString)
        let writers = DispatchGroup()
        for writer in 0..<4 {
            DispatchQueue.global().async(group: writers) {
                for index in 0..<3000 {
                    let key = "k\(writer)-\(index)" as NSString
                    dictionary.setObject(index, forKey: key)
                    if index % 3 == 0 { dictionary.removeObject(forKey: key) }
                }
            }
        }
        var seen = 0
        for _ in 0..<300 {
            for key in dictionary.keyEnumerator() {
                XCTAssertTrue((key as? String)?.hasPrefix("k") ?? false)
                // [EN] The value may be gone already: a pair loop (`for (key, value) in`) would trap here.
                // [CN] value 可能已被删除：键值对循环（`for (key, value) in`）在此会 trap。
                _ = dictionary.object(forKey: key)
                seen += 1
            }
        }
        XCTAssertEqual(writers.wait(timeout: .now() + 30), .success)
        XCTAssertEqual(dictionary.count, 4 * 2000 + 1)
        XCTAssertGreaterThan(seen, 0)
    }

    /// [EN] An engine whose last reference is dropped on a background thread removes its message handler on the main
    ///      thread, and the web view can be bridged again.
    /// [CN] 最后一个引用在后台线程释放的 engine 会在主线程移除自己的 message handler，WebView 可以再次建立 bridge。
    func testAnEngineReleasedOnABackgroundThreadCleansUpOnTheMainThread() {
        let webView = makeWebView()
        weak var weakEngine: CYLJSBridgeEngine?
        let released = expectation(description: "released")
        autoreleasepool {
            var engine: CYLJSBridgeEngine? = CYLJSBridgeEngine.bridge(for: webView)
            weakEngine = engine
            webView.cylEngine = nil
            let box = engine
            engine = nil
            DispatchQueue.global().async {
                XCTAssertFalse(Thread.isMainThread)
                _ = box?.bridgeReady
                DispatchQueue.global().async { released.fulfill() }
            }
        }
        wait(for: [released], timeout: 20)
        wait(10) { weakEngine == nil }
        XCTAssertNil(weakEngine)
        RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.5))
        // [EN] A second bridge works: the handler name is free again. [CN] 再次建立 bridge 可以工作：handler 名称已释放。
        let engine = CYLJSBridgeEngine.bridge(for: webView)
        engines.append(engine)
        show(webView)
        let waiter = CYLNavigationWaiter()
        webView.navigationDelegate = waiter
        load("/page", in: webView, waiter)
        XCTAssertEqual(evaluate("!!window.CYLJSBridge", in: webView) as? Bool, true)
    }

    /// [EN] A multipart body is read on a background thread while the main thread waits for that reader. Before, the
    ///      reader hopped to the main thread with `main.sync` and both stopped for ever.
    /// [CN] 在后台线程读取 multipart body，同时主线程等待该读取线程。此前读取线程用 `main.sync` 切到主线程，两者永久停住。
    func testMultipartBodyIsReadWhileTheMainThreadWaits() throws {
        let request = NSMutableURLRequest(url: try XCTUnwrap(URL(string: "http://127.0.0.1/upload")))
        let formData = CYLJSBridgeStreamingMultipartFormData(urlRequest: request, stringEncoding: String.Encoding.utf8.rawValue)
        formData.appendPart(withForm: Data("v1".utf8), name: "field")
        formData.appendPart(withFileData: Data(repeating: 0x61, count: 200_000), name: "file", fileName: "a.txt", mimeType: "text/plain")
        let stream = try XCTUnwrap(formData.requestByFinalizingMultipartFormData().httpBodyStream)
        let finished = DispatchSemaphore(value: 0)
        var total = 0
        DispatchQueue.global().async {
            stream.open()
            var buffer = [UInt8](repeating: 0, count: 16 * 1024)
            while stream.hasBytesAvailable {
                let count = stream.read(&buffer, maxLength: buffer.count)
                if count <= 0 { break }
                total += count
            }
            stream.close()
            finished.signal()
        }
        // [EN] The main thread blocks here, as a caller that waits for an upload would. [CN] 主线程在此阻塞，如同等待上传完成的调用方。
        XCTAssertEqual(finished.wait(timeout: .now() + 20), .success, "the reader waits for the main thread")
        XCTAssertGreaterThan(total, 200_000)
    }

    // MARK: - Permissions

    /// [EN] A page asks for the microphone: `mediaCapturePermissionHandler` decides, and a denial reaches the page.
    /// [CN] 页面请求麦克风：由 `mediaCapturePermissionHandler` 决定，拒绝会传达给页面。
    func testThePermissionHandlerDecidesAMediaCaptureRequest() {
        let (webView, _, waiter) = makeShownWebView(hook: nil)
        var asked: [String] = []
        webView.mediaCapturePermissionHandler = { origin, _, type, decision in
            asked.append("\(origin.host):\(type.rawValue)")
            decision(.deny)
        }
        // [EN] `localhost` is a secure context, which `getUserMedia` needs. [CN] `localhost` 属于安全上下文，`getUserMedia` 需要它。
        load(otherSite + "/page", in: webView, waiter)
        let answer = text(of: """
        if (!navigator.mediaDevices) { window.cylText = 'no mediaDevices'; } else {
          navigator.mediaDevices.getUserMedia({audio: true}).then(function () { window.cylText = 'granted'; },
            function (e) { window.cylText = 'rejected:' + e.name; }); }
        """, in: webView)
        XCTAssertEqual(asked, ["localhost:\(WKMediaCaptureType.microphone.rawValue)"])
        XCTAssertEqual(answer, "rejected:NotAllowedError")
    }

    // MARK: - User agent

    /// [EN] `.append` without the private API reads the system's user agent with JavaScript and registers
    ///      "<system> <custom>"; with the switch on the private selector answers at once; an empty string registers
    ///      nothing.
    /// [CN] 不使用私有 API 的 `.append` 通过 JavaScript 读取系统 user agent 并注册 "<系统> <自定义>"；开关开启时私有
    ///      selector 立即应答；空字符串不注册任何内容。
    func testCustomUserAgentWithAndWithoutThePrivateAPI() {
        let defaults = UserDefaults.standard
        let before = defaults.volatileDomain(forName: UserDefaults.registrationDomain)
        defer { defaults.setVolatileDomain(before, forName: UserDefaults.registrationDomain) }
        _ = makeWebView()

        var nothing: String? = "unset"
        WKWebView.cylConfigCustomUA(withType: .append, uaString: "") { nothing = $0 }
        XCTAssertNil(nothing)

        var appended: String?
        let done = expectation(description: "ua")
        WKWebView.cylConfigCustomUA(withType: .append, uaString: "CYLApp/1.0") { appended = $0; done.fulfill() }
        XCTAssertNil(appended, "without the private API the answer comes later")
        wait(for: [done], timeout: 60)
        XCTAssertTrue(appended?.hasPrefix("Mozilla/5.0") ?? false, appended ?? "nil")
        XCTAssertTrue(appended?.hasSuffix(" CYLApp/1.0") ?? false, appended ?? "nil")
        XCTAssertEqual(defaults.string(forKey: "UserAgent"), appended)

        WKWebView.cylAllowsPrivateWebKitAPI = true
        var atOnce: String?
        WKWebView.cylConfigCustomUA(withType: .append, uaString: "CYLApp/2.0") { atOnce = $0 }
        XCTAssertTrue(atOnce?.hasPrefix("Mozilla/5.0") ?? false, atOnce ?? "nil")
        XCTAssertTrue(atOnce?.hasSuffix(" CYLApp/2.0") ?? false, atOnce ?? "nil")

        var replaced: String?
        WKWebView.cylConfigCustomUA(withType: .replace, uaString: "CYLOnly/3.0") { replaced = $0 }
        XCTAssertEqual(replaced, "CYLOnly/3.0")
        XCTAssertEqual(defaults.string(forKey: "UserAgent"), "CYLOnly/3.0")
    }

    // MARK: - Console

    /// [EN] `console` is not hooked: a page that logs keeps working with the hook on.
    /// [CN] `console` 未被 hook：开启 hook 时，输出日志的页面照常工作。
    func testConsoleIsNotHooked() {
        let (webView, _, waiter) = makeShownWebView(hook: true)
        load("/page", in: webView, waiter)
        XCTAssertEqual(evaluate("console.log('a', {b: 1}); console.error('c'); String(console.log).indexOf('native code') >= 0", in: webView) as? Bool, true)
    }
}
