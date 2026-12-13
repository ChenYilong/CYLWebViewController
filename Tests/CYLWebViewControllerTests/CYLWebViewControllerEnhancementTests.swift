import WebKit
import XCTest
@testable import CYLWebViewController

/// [EN] Tests for the items of docs/Enhancements.md that were added on 2026-12-13.
/// [CN] docs/Enhancements.md 中 2026-12-13 新增条目的测试。
final class CYLWebViewControllerEnhancementTests: XCTestCase {
    private let waiter = CYLNavigationWaiter()

    // MARK: - The Ajax body cache is bounded by age and by count

    func testBodyCacheDropsOldAndExtraBodies() {
        let oldAge = CYLJSBridgeXMLBodyCacheRequest.maximumCachedBodyAge
        let oldCount = CYLJSBridgeXMLBodyCacheRequest.maximumCachedBodyCount
        defer {
            CYLJSBridgeXMLBodyCacheRequest.maximumCachedBodyAge = oldAge
            CYLJSBridgeXMLBodyCacheRequest.maximumCachedBodyCount = oldCount
        }
        let start = Date()
        let prefix = "cyl-cache-test-\(UUID().uuidString)-"
        func store(_ name: String, after seconds: TimeInterval) {
            CYLJSBridgeXMLBodyCacheRequest.storeRequestBody(["requestId": prefix + name, "value": name], requestId: prefix + name, now: start.addingTimeInterval(seconds))
        }
        func has(_ name: String) -> Bool { CYLJSBridgeXMLBodyCacheRequest.getRequestBody(prefix + name) != nil }

        // [EN] Age: a body older than the limit is dropped when the next one is cached.
        // [CN] 时间：超过上限的 body 在缓存下一个时被丢弃。
        CYLJSBridgeXMLBodyCacheRequest.maximumCachedBodyAge = 10
        CYLJSBridgeXMLBodyCacheRequest.maximumCachedBodyCount = 1000
        let before = CYLJSBridgeXMLBodyCacheRequest.cachedBodyCount
        store("old", after: 0)
        store("young", after: 8)
        XCTAssertTrue(has("old"))
        store("new", after: 12)
        XCTAssertFalse(has("old"), "12 s is over the 10 s limit")
        XCTAssertTrue(has("young"))
        XCTAssertTrue(has("new"))

        // [EN] A finished request removes its body. [CN] 请求完成后其 body 被删除。
        CYLJSBridgeXMLBodyCacheRequest.deleteRequestBody(prefix + "young")
        XCTAssertFalse(has("young"))
        CYLJSBridgeXMLBodyCacheRequest.deleteRequestBody(prefix + "new")
        XCTAssertEqual(CYLJSBridgeXMLBodyCacheRequest.cachedBodyCount, before)

        // [EN] Count: the oldest goes first. [CN] 数量：先丢弃最旧的。
        CYLJSBridgeXMLBodyCacheRequest.maximumCachedBodyAge = 1000
        CYLJSBridgeXMLBodyCacheRequest.maximumCachedBodyCount = before + 2
        store("a", after: 20)
        store("b", after: 21)
        store("c", after: 22)
        XCTAssertTrue(has("b"))
        XCTAssertTrue(has("c"))
        XCTAssertEqual(CYLJSBridgeXMLBodyCacheRequest.cachedBodyCount, before + 2)
        ["a", "b", "c"].forEach { CYLJSBridgeXMLBodyCacheRequest.deleteRequestBody(prefix + $0) }
    }

    // MARK: - White screen: after the web content process is really killed, the page is loaded again

    // [EN] WebKit reloads by itself when the navigation delegate does not implement
    //      `webViewWebContentProcessDidTerminate:`. `CYLWebView` is always its own navigation delegate, so this checks
    //      that its forwarding does not claim the callback. The process id is read by a private key, in this test only.
    // [CN] navigation delegate 未实现 `webViewWebContentProcessDidTerminate:` 时 WebKit 会自行刷新。`CYLWebView`
    //      始终是自己的 navigation delegate，这里验证它的转发不会占用该回调。进程号通过私有 key 读取，仅用于本测试。
    func testKilledWebContentProcessReloadsThePage() throws {
        let server = CYLLocalHTTPServer()
        XCTAssertTrue(server.start())
        defer { server.stop() }
        let webView = makeWebView()
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 320, height: 480))
        window.addSubview(webView)
        window.isHidden = false
        webView.navigationDelegate = waiter
        loadPage(try XCTUnwrap(URL(string: "http://127.0.0.1:\(server.port)/page")), in: webView, waiter: waiter)
        let pageRequests = { server.requests.filter { $0.contains("/page") }.count }
        let before = pageRequests()
        let pid = try XCTUnwrap((webView.value(forKey: "_webProcessIdentifier") as? NSNumber)?.int32Value)
        XCTAssertGreaterThan(pid, 0)
        XCTAssertEqual(kill(pid, SIGKILL), 0)
        let deadline = Date(timeIntervalSinceNow: 30)
        while deadline.timeIntervalSinceNow > 0, pageRequests() == before {
            RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.2))
        }
        XCTAssertEqual(pageRequests(), before + 1, "the page is requested again after the process was killed")
    }

    // MARK: - Cookies: a session cookie set by the page reaches the app's store without a made-up expiry date

    func testSessionCookieSetByThePageReachesTheAppStore() throws {
        let server = CYLLocalHTTPServer()
        XCTAssertTrue(server.start())
        defer { server.stop() }
        let webView = makeWebView()
        webView.navigationDelegate = waiter
        let url = try XCTUnwrap(URL(string: "http://127.0.0.1:\(server.port)/page"))
        loadPage(url, in: webView, waiter: waiter)
        evaluate("document.cookie = 'cylSession=1; path=/'; 1", in: webView)
        let copied = expectation(description: "copy")
        CYLWebViewCookieManager.copyWKHTTPCookieStoreToNSHTTPCookieStorage(forWebViewOniOS11: webView) { copied.fulfill() }
        wait(for: [copied], timeout: 20)
        let cookie = try XCTUnwrap((HTTPCookieStorage.shared.cookies(for: url) ?? []).first { $0.name == "cylSession" })
        XCTAssertTrue(cookie.isSessionOnly, "the cookie stays a session cookie")
        XCTAssertNil(cookie.expiresDate)
        HTTPCookieStorage.shared.deleteCookie(cookie)
    }

    // MARK: - Cookies: single sign-on paths. "/cas" and "/cas/" cookies both go to "/cas/login"

    func testCookiesWithAndWithoutTrailingSlashPathAreSent() throws {
        let storage = HTTPCookieStorage.shared
        let host = "cyl-sso-test.example.com"
        let cookies = try [("cylNoSlash", "/cas"), ("cylSlash", "/cas/"), ("cylOther", "/other")].map { name, path in
            try XCTUnwrap(HTTPCookie(properties: [.name: name, .value: "1", .domain: host, .path: path]))
        }
        cookies.forEach { storage.setCookie($0) }
        defer { cookies.forEach { storage.deleteCookie($0) } }
        let request = URLRequest(url: try XCTUnwrap(URL(string: "https://\(host)/cas/login?service=x")))
        let header = CYLWebViewCookieManager.fixRequest(request).value(forHTTPHeaderField: "Cookie") ?? ""
        XCTAssertTrue(header.contains("cylNoSlash=1"), header)
        XCTAssertTrue(header.contains("cylSlash=1"), header)
        XCTAssertFalse(header.contains("cylOther=1"), header)
    }

    // MARK: - Pages that must not be hooked: with the hook off, requests no longer pass URLProtocol

    func testRequestsLeaveURLProtocolWhenTheHookIsSwitchedOff() {
        let server = CYLLocalHTTPServer()
        XCTAssertTrue(server.start())
        defer { server.stop() }
        URLProtocol.registerClass(CYLSpyURLProtocol.self)
        defer { URLProtocol.unregisterClass(CYLSpyURLProtocol.self) }
        let webView = makeWebView()
        webView.navigationDelegate = waiter
        let engine = CYLJSBridgeEngine.bridge(for: webView)
        engine.config.enableAjaxHook = true
        loadPage(URL(string: "http://127.0.0.1:\(server.port)/page")!, in: webView, waiter: waiter)
        XCTAssertTrue(CYLSpyURLProtocol.sawPath("/page"), "with the hook on the request passes URLProtocol")

        engine.config.enableAjaxHook = false
        CYLSpyURLProtocol.reset()
        loadPage(URL(string: "http://127.0.0.1:\(server.port)/landing")!, in: webView, waiter: waiter)
        XCTAssertFalse(CYLSpyURLProtocol.sawPath("/landing"), "with the hook off WebKit loads the page itself")
    }

    // MARK: - A form inside an iframe that the page appended by script keeps its body

    func testFormInAScriptAppendedIframeKeepsItsBody() {
        let server = CYLLocalHTTPServer()
        XCTAssertTrue(server.start())
        defer { server.stop() }
        let webView = makeWebView()
        webView.navigationDelegate = waiter
        let engine = CYLJSBridgeEngine.bridge(for: webView)
        engine.config.enableAjaxHook = true
        defer {
            engine.config.enableAjaxHook = false
            URLProtocol.cylUnregisterScheme("http")
            URLProtocol.cylUnregisterScheme("https")
        }
        loadPage(URL(string: "http://127.0.0.1:\(server.port)/page")!, in: webView, waiter: waiter)
        let script = """
        var frame = document.createElement('iframe');
        frame.src = '/page?frame=1';
        frame.onload = function () {
          frame.onload = null;
          var doc = frame.contentDocument;
          var form = doc.createElement('form');
          form.method = 'post'; form.action = '/echo';
          var input = doc.createElement('input'); input.name = 'a'; input.value = 'iframeBody'; form.appendChild(input);
          var button = doc.createElement('input'); button.type = 'submit'; form.appendChild(button);
          doc.body.appendChild(form);
          button.click();
        };
        document.body.appendChild(frame); 1
        """
        evaluate(script, in: webView)
        let deadline = Date(timeIntervalSinceNow: 30)
        var echo: String?
        while deadline.timeIntervalSinceNow > 0, echo == nil {
            echo = server.requests.first { $0.contains("/echo") }
            RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.2))
        }
        XCTAssertTrue(echo?.contains("a=iframeBody") ?? false, "the form's body reaches the server: \(echo ?? "no request")")
        RunLoop.current.run(until: Date(timeIntervalSinceNow: 1))
        XCTAssertEqual(server.requests.filter { $0.contains("/echo") }.count, 1, "the form is sent once")
    }

    // MARK: - Content height: observing scrollView.contentSize sees the page grow (the recipe of the FAQ)

    func testObservedContentHeightGrowsWithThePage() {
        let webView = makeWebView()
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 320, height: 480))
        window.addSubview(webView)
        window.isHidden = false
        loadHTML("<html><head><meta name='viewport' content='width=device-width'></head><body style='margin:0'><div style='height:100px'>a</div></body></html>",
                 baseURL: "https://example.com/", in: webView, waiter: waiter)
        var heights: [CGFloat] = []
        let observation = webView.scrollView.observe(\.contentSize, options: [.new]) { _, change in
            if let height = change.newValue?.height { heights.append(height) }
        }
        evaluate("var d = document.createElement('div'); d.style.height = '3000px'; document.body.appendChild(d); 1", in: webView)
        let deadline = Date(timeIntervalSinceNow: 20)
        while deadline.timeIntervalSinceNow > 0, (heights.max() ?? 0) < 3000 {
            RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.1))
        }
        observation.invalidate()
        XCTAssertGreaterThanOrEqual(heights.max() ?? 0, 3000)
    }
}
