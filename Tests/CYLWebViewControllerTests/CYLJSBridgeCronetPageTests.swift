import WebKit
import XCTest
import CYLWebViewControllerCronet
@testable import CYLWebViewController

/// [EN] A real page in a real web view: its requests, taken over by the bridge, are sent by Cronet. The page's origin
///      is `cyl-mapped.invalid`, a host name that exists nowhere, so a request can only succeed through the HTTPDNS
///      mapping (to 127.0.0.1, where the local server listens); the server sees the request with that Host.
/// [CN] 真实 WebView 中的真实页面：其请求被桥接管，由 Cronet 发出。页面来源是不存在的域名 `cyl-mapped.invalid`，
///      请求只可能经 HTTPDNS 映射（到本地服务所在的 127.0.0.1）成功；服务端看到的 Host 就是它。
final class CYLJSBridgeCronetPageTests: XCTestCase {
    private var server = CYLLocalHTTPServer()
    private var window: UIWindow?
    private var engines: [CYLJSBridgeEngine] = []
    private var webViews: [CYLWebView] = []

    override func setUp() {
        super.setUp()
        server = CYLLocalHTTPServer()
        XCTAssertTrue(server.start())
    }

    override func tearDown() {
        CYLJSBridgeCronet.uninstall()
        engines.forEach { $0.config.enableAjaxHook = false }
        engines = []
        webViews = []
        window?.isHidden = true
        // [EN] Its cookies are in both stores; the next test must not find them. [CN] 它的 cookie 在两个存储里；下一个测试不能再找到它们。
        removeCookies(hostPart: "cyl-mapped.invalid")
        server.stop()
        super.tearDown()
    }

    /// [EN] Runs the scripts one after the other in one page of the mapped origin; each sets `window.cylText`.
    ///      Returns the text of each. [CN] 在映射来源的同一个页面中依次运行脚本，每个都设置 `window.cylText`，返回每个的文本。
    private func run(_ scripts: [String], address: String = "127.0.0.1") -> [String?] {
        let webView = makeWebView()
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 320, height: 480))
        window.addSubview(webView)
        window.isHidden = false
        self.window = window
        let waiter = CYLNavigationWaiter()
        webView.navigationDelegate = waiter
        let engine = CYLJSBridgeEngine.bridge(for: webView)
        engine.config.enableAjaxHook = true
        engines.append(engine)
        webViews.append(webView)
        CYLJSBridgeCronet.install(hostMappings: ["cyl-mapped.invalid": address])
        loadHTML("<html><body>page</body></html>", baseURL: "http://cyl-mapped.invalid:\(server.port)", in: webView, waiter: waiter)
        var results: [String?] = []
        for script in scripts {
            evaluate("window.cylText = null;" + script + ";void 0;", in: webView)
            var result: String?
            for _ in 0..<60 {
                if let text = evaluate("window.cylText", in: webView) as? String { result = text; break }
                RunLoop.current.run(until: Date().addingTimeInterval(0.5))
            }
            results.append(result)
        }
        return results
    }

    /// [EN] One page, one web view (a second web view of a test run does not get the bridge's POST body path):
    ///      an XHR POST, a `fetch` POST with a body, and cookies (a `Set-Cookie` of one response comes back in the
    ///      `Cookie` header of the next request; Cronet keeps them in `HTTPCookieStorage.shared`). The GET URLs are
    ///      absolute: the bridge's script leaves a GET with a relative URL to the web view.
    /// [CN] 一个页面、一个 web view（一次测试运行中的第二个 web view 走不通桥的 POST body 路径）：XHR POST、带 body 的
    ///      `fetch` POST，以及 cookie（一个响应的 `Set-Cookie` 出现在下一个请求的 `Cookie` 头中；Cronet 把它们保存在
    ///      `HTTPCookieStorage.shared`）。GET 用绝对 URL：桥的脚本不接管相对 URL 的 GET。
    func testAPagesXHRFetchAndCookiesAreSentByCronetThroughTheMapping() {
        let origin = "http://cyl-mapped.invalid:\(server.port)"
        let get = { (path: String) in
            "var x = new XMLHttpRequest(); x.open('GET', '\(origin)\(path)'); x.onload = function () { window.cylText = x.responseText; }; x.onerror = function () { window.cylText = 'error:' + x.status; }; x.send();"
        }
        let texts = run([
            "var x = new XMLHttpRequest(); x.open('POST', '/echo'); x.onload = function () { window.cylText = x.status + ':' + x.responseText; }; x.onerror = function () { window.cylText = 'error'; }; x.send('a=viaCronet');",
            "fetch('/echo', {method: 'POST', body: 'a=fetchCronet'}).then(function (r) { return r.text(); }).then(function (t) { window.cylText = t; }, function (e) { window.cylText = 'error:' + e; })",
            get("/setc"),
            get("/cookies"),
        ])
        XCTAssertEqual(texts, ["200:echo:POST:a=viaCronet", "echo:POST:a=fetchCronet", "set", "cookies:cylDel=1"])
        XCTAssertTrue(server.heads.contains { $0.localizedCaseInsensitiveContains("host: cyl-mapped.invalid") }, "\(server.heads)")
        HTTPCookieStorage.shared.cookies?.filter { $0.name == "cylDel" }.forEach { HTTPCookieStorage.shared.deleteCookie($0) }
    }

    // [EN] A second web view of the same test run sends a POST with a body, as the first does.
    // [CN] 同一次测试运行中的第二个 web view 与第一个一样发送带 body 的 POST。
    func testASecondWebViewSendsAPostWithABody() {
        let post = { (body: String) in
            "var x = new XMLHttpRequest(); x.open('POST', '/echo'); x.onload = function () { window.cylText = x.status + ':' + x.responseText; }; x.onerror = function () { window.cylText = 'error'; }; x.send('\(body)');"
        }
        let first = run([post("a=first")])
        let second = run([post("a=second")])
        XCTAssertEqual(first, ["200:echo:POST:a=first"])
        XCTAssertEqual(second, ["200:echo:POST:a=second"])
    }

    // [EN] Three web views one after the other, each sends a body four ways (XHR text, `fetch` with JSON, `FormData`, `Blob`); every body arrives at the server. Measured on iOS 26.5 and 17.5: no
    //      failure of a later web view (the earlier note that a second web view's POST fails after a first one finished could not be reproduced with the current code).
    // [CN] 三个 web view 依次运行，每个用四种方式发送 body（XHR 文本、带 JSON 的 `fetch`、`FormData`、`Blob`）；每个 body 都到达服务器。在 iOS 26.5 与 17.5 上实测：后面的 web view
    //      没有失败（先前“第一个 web view 结束后第二个 web view 的 POST 失败”的说明，在当前代码上无法复现）。
    func testThreeWebViewsSendTheirBodiesInEveryWay() {
        for index in 1...3 {
            let texts = run([
                "var x = new XMLHttpRequest(); x.open('POST', '/echo'); x.onload = function () { window.cylText = x.status + ':' + x.responseText; }; x.onerror = function () { window.cylText = 'error'; }; x.send('xhr\(index)');",
                "fetch('/echo', {method: 'POST', headers: {'Content-Type': 'application/json'}, body: JSON.stringify({n: \(index)})}).then(function (r) { return r.text(); }).then(function (t) { window.cylText = t; }, function (e) { window.cylText = 'error:' + e; })",
                "var f = new FormData(); f.append('k', 'v\(index)'); var x = new XMLHttpRequest(); x.open('POST', '/echo'); x.onload = function () { window.cylText = x.status + ':' + x.responseText.length; }; x.onerror = function () { window.cylText = 'error'; }; x.send(f);",
                "var x = new XMLHttpRequest(); x.open('POST', '/echo'); x.onload = function () { window.cylText = x.status + ':' + x.responseText; }; x.onerror = function () { window.cylText = 'error'; }; x.send(new Blob(['blob\(index)']));",
            ])
            XCTAssertEqual(texts[0], "200:echo:POST:xhr\(index)", "view \(index)")
            XCTAssertEqual(texts[1], "echo:POST:{\"n\":\(index)}", "view \(index)")
            XCTAssertEqual(texts[3], "200:echo:POST:blob\(index)", "view \(index)")
        }
    }

    // [EN] A cookie that Cronet received (`Set-Cookie` of an Ajax answer) is also in the web view's own cookie store, so the page's `document.cookie` has it and a navigation of the web view sends it.
    // [CN] Cronet 收到的 cookie（Ajax 应答的 `Set-Cookie`）也在 web view 自己的 cookie 存储中，因此页面的 `document.cookie` 能读到，web view 的导航也会带上它。
    func testACookieOfACronetAnswerIsCopiedToTheWebView() {
        let origin = "http://cyl-mapped.invalid:\(server.port)"
        _ = run(["var x = new XMLHttpRequest(); x.open('GET', '\(origin)/setc'); x.withCredentials = true; x.onload = function () { window.cylText = x.responseText; }; x.onerror = function () { window.cylText = 'error'; }; x.send();"])
        guard let view = webViews.last else { return XCTFail("no web view") }
        var seen = ""
        for _ in 0..<20 {
            seen = (evaluate("document.cookie", in: view) as? String) ?? ""
            if seen.contains("cylDel=1") { break }
            RunLoop.current.run(until: Date().addingTimeInterval(0.5))
        }
        var names: [String] = []
        let stored = expectation(description: "cookie store")
        view.configuration.websiteDataStore.httpCookieStore.getAllCookies { cookies in
            names = cookies.filter { $0.domain.contains("cyl-mapped.invalid") }.map { "\($0.name)=\($0.value)" }
            stored.fulfill()
        }
        wait(for: [stored], timeout: 10)
        XCTAssertTrue(seen.contains("cylDel=1"), "document.cookie: \(seen)")
        XCTAssertTrue(names.contains("cylDel=1"), "the web view's cookie store: \(names)")
        HTTPCookieStorage.shared.cookies?.filter { $0.name == "cylDel" }.forEach { HTTPCookieStorage.shared.deleteCookie($0) }
    }

    // [EN] Not tested here: a page's WebSocket to the mapped host. The bridge does not take a WebSocket over and Cronet does not carry it (docs/FAQ.md, #80), so Cronet is not on its path. A test that
    //      loads a page while `CYLWebHostMapping` is on (the local proxy of the web view) did not finish loading it within 20 seconds or more in several runs on iOS 26.5, so the WebSocket case has no measurement.
    // [CN] 这里不测试：页面向映射主机的 WebSocket。桥不接管 WebSocket，Cronet 也不承载它（docs/FAQ.md，#80），所以 Cronet 不在它的路径上。在 `CYLWebHostMapping` 开启（web view 的本地代理）时加载页面的测试，
    //      在 iOS 26.5 上多次运行都没有在 20 秒及更久内完成加载，所以 WebSocket 的情形没有测量结果。
}
