//
//  CYLWebViewControllerEndToEndTests.swift
//  CYLWebViewControllerTests
//
//  [EN] End-to-end tests of the Ajax protocol hook against a real HTTP server on 127.0.0.1:
//       the request must pass through URLProtocol, keep its body, and handle redirects (issues #66, #71, 307).
//  [CN] Ajax protocol hook 的端到端测试，使用 127.0.0.1 上的真实 HTTP 服务：
//       请求必须经过 URLProtocol、保留 body，并正确处理重定向（issue #66、#71、307）。
//

import WebKit
import XCTest
@testable import CYLWebViewController

final class CYLWebViewControllerEndToEndTests: XCTestCase {
    private var server = CYLLocalHTTPServer()
    private var webView: CYLWebView?
    private var engine: CYLJSBridgeEngine?
    private let waiter = CYLNavigationWaiter()
    // [EN] Shown in a window, as in `CYLWebViewControllerAjaxHookModeTests`: WebKit suspends the web content process of
    //      a web view in no window once it is idle, and the page or an evaluation then never answered (seen in
    //      `testFormDataBodyReachesTheServerAsMultipart` and `testIssue66Redirect302IsFollowedByTheWebView` on several
    //      branches whose diff does not touch them).
    // [CN] 与 `CYLWebViewControllerAjaxHookModeTests` 相同，放在 window 中显示：不在 window 中的 WebView 空闲后其 WebContent
    //      进程会被 WebKit 挂起，页面或脚本执行便得不到应答（在多个未改动这些测试的分支上出现于
    //      `testFormDataBodyReachesTheServerAsMultipart` 与 `testIssue66Redirect302IsFollowedByTheWebView`）。
    private var window: UIWindow?

    override func setUp() {
        super.setUp()
        server = CYLLocalHTTPServer()
        XCTAssertTrue(server.start())
        URLProtocol.registerClass(CYLSpyURLProtocol.self)
        CYLSpyURLProtocol.reset()

        let webView = makeWebView()
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 320, height: 480))
        window.addSubview(webView)
        window.isHidden = false
        self.window = window
        webView.navigationDelegate = waiter
        let engine = CYLJSBridgeEngine.bridge(for: webView)
        // [EN] Registers http / https for URLProtocol in WebKit and turns the JS hook on.
        // [CN] 在 WebKit 中为 URLProtocol 注册 http / https，并打开 JS hook。
        engine.config.enableAjaxHook = true
        self.webView = webView
        self.engine = engine

        loadPage(url(forPath: "/page"), in: webView, waiter: waiter)
    }

    override func tearDown() {
        engine?.config.enableAjaxHook = false
        URLProtocol.cylUnregisterScheme("http")
        URLProtocol.cylUnregisterScheme("https")
        URLProtocol.unregisterClass(CYLSpyURLProtocol.self)
        window?.isHidden = true
        window = nil
        webView?.navigationDelegate = nil
        webView = nil
        engine = nil
        server.stop()
        super.tearDown()
    }

    private func url(forPath path: String) -> URL {
        URL(string: "http://127.0.0.1:\(server.port)\(path)") ?? URL(fileURLWithPath: "/")
    }

    /// [EN] Sends an XMLHttpRequest POST with the body "a=1" and returns { status, text, url } when it finishes.
    /// [CN] 发送 body 为 "a=1" 的 XMLHttpRequest POST，结束后返回 { status, text, url }。
    private func postWithXHR(toPath path: String, send: String = "xhr.setRequestHeader('Content-Type', 'application/x-www-form-urlencoded'); xhr.send('a=1');") -> [String: Any] {
        guard let webView else { return [:] }
        let script = """
        window.cylResult = null;
        var xhr = new XMLHttpRequest();
        xhr.open('POST', '\(path)', true);
        xhr.onloadend = function () { window.cylResult = { status: xhr.status, text: xhr.responseText, url: xhr.responseURL || '' }; };
        \(send) 1
        """
        evaluate(script, in: webView)
        let deadline = Date(timeIntervalSinceNow: 30)
        while deadline.timeIntervalSinceNow > 0 {
            if let result = evaluate("window.cylResult", in: webView) as? [String: Any] {
                return result
            }
            RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.1))
        }
        XCTFail("the request to \(path) did not finish")
        return [:]
    }

    // MARK: - Issue #87 at run time: WebKit still hands requests to URLProtocol

    func testRequestsPassThroughURLProtocol() {
        XCTAssertTrue(CYLSpyURLProtocol.sawPath("/page"), "the page request did not reach URLProtocol: the scheme registration has no effect on this system")
    }

    // MARK: - The body of an XMLHttpRequest POST reaches the server

    func testXHRPostBodyReachesTheServer() {
        let result = postWithXHR(toPath: "/echo")
        XCTAssertTrue(CYLSpyURLProtocol.sawPath("/echo"), "the request did not pass through URLProtocol")
        XCTAssertEqual(result["status"] as? Int, 200)
        XCTAssertEqual(result["text"] as? String, "echo:POST:a=1")
        XCTAssertTrue(server.requests.contains("POST /echo|a=1"), "\(server.requests)")
    }

    // MARK: - A FormData body (a text field and a Blob) is rebuilt as multipart/form-data

    func testFormDataBodyReachesTheServerAsMultipart() {
        let send = "var fd = new FormData(); fd.append('a', '1'); fd.append('f', new Blob(['hello'], { type: 'text/plain' }), 'f.txt'); fd.append('n', new Blob(['raw']), 'n.bin'); xhr.send(fd);"
        let result = postWithXHR(toPath: "/echo", send: send)
        XCTAssertEqual(result["status"] as? Int, 200)
        let body = server.requests.first { $0.hasPrefix("POST /echo|") } ?? ""
        XCTAssertTrue(body.contains("Content-Disposition: form-data; name=\"a\"\r\n\r\n1\r\n"), body)
        XCTAssertTrue(body.contains("Content-Disposition: form-data; name=\"f\"; filename=\"f.txt\"\r\nContent-Type: text/plain\r\n\r\nhello\r\n"), body)
        XCTAssertTrue(body.contains("filename=\"n.bin\""), body)
        XCTAssertTrue(body.contains("\r\n\r\nraw\r\n"), body)
        XCTAssertTrue(body.hasSuffix("--\r\n"), "the closing boundary is missing: \(body)")
    }

    // MARK: - Issue #82: a typed array body is sent as bytes

    func testIssue82TypedArrayBodyReachesTheServerAsBytes() {
        // [EN] A view into the middle of a buffer: only the bytes of the view are the body.
        // [CN] 指向缓冲区中段的视图：只有视图内的字节是 body。
        let send = "xhr.send(new Uint8Array([120, 97, 61, 49, 38, 98, 61, 50, 120]).subarray(1, 8));"
        let result = postWithXHR(toPath: "/echo", send: send)
        XCTAssertEqual(result["status"] as? Int, 200)
        XCTAssertTrue(server.requests.contains("POST /echo|a=1&b=2"), "\(server.requests)")
    }

    func testIssue82SendBeaconTypedArrayReachesTheServerAsBytes() {
        guard let webView else { return XCTFail("no web view") }
        evaluate("navigator.sendBeacon('/echo', new Uint8Array([120, 97, 61, 49, 38, 98, 61, 50, 120]).subarray(1, 8)); 1", in: webView)
        let deadline = Date(timeIntervalSinceNow: 30)
        while !server.requests.contains("POST /echo|a=1&b=2"), deadline.timeIntervalSinceNow > 0 {
            RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.1))
        }
        XCTAssertTrue(server.requests.contains("POST /echo|a=1&b=2"), "\(server.requests)")
    }

    // MARK: - Issue #66 / #71: a 302 goes back to the web view

    func testIssue66Redirect302IsFollowedByTheWebView() {
        let result = postWithXHR(toPath: "/r302")
        let requests = server.requests
        XCTAssertTrue(requests.contains("POST /r302|a=1"), "\(requests)")
        XCTAssertTrue(requests.contains("GET /landing|"), "\(requests) seen by URLProtocol: \(CYLSpyURLProtocol.seenURLs)")
        XCTAssertEqual(result["status"] as? Int, 200)
        XCTAssertEqual(result["text"] as? String, "landing:GET:")
        XCTAssertTrue((result["url"] as? String ?? "").hasSuffix("/landing"), "\(result)")
        // [EN] #71: the cookie set by the 302 response is saved. [CN] #71：302 响应设置的 cookie 被保存。
        let saved = (HTTPCookieStorage.shared.cookies ?? []).contains { $0.name == "cyl302" }
        XCTAssertTrue(saved, "the Set-Cookie of the 302 response was not saved")
    }

    // MARK: - 307 keeps the method and the body

    func testRedirect307KeepsTheBody() {
        let result = postWithXHR(toPath: "/r307")
        let requests = server.requests
        XCTAssertTrue(requests.contains("POST /r307|a=1"), "\(requests)")
        XCTAssertTrue(requests.contains("POST /echo|a=1"), "\(requests)")
        XCTAssertEqual(result["status"] as? Int, 200)
        XCTAssertEqual(result["text"] as? String, "echo:POST:a=1")
    }
}

/// [EN] The `.ajaxHook` mode: XMLHttpRequest is replaced in JavaScript and the request is sent by native code
///      (CYLJSBridgeXMLHttpRequest), without URLProtocol.
/// [CN] `.ajaxHook` 模式：XMLHttpRequest 在 JavaScript 中被替换，请求由原生代码（CYLJSBridgeXMLHttpRequest）发送，不经过 URLProtocol。
final class CYLWebViewControllerAjaxHookModeTests: XCTestCase {
    private var server = CYLLocalHTTPServer()
    // [EN] Another origin: same host, another port. [CN] 另一个源：同一主机，不同端口。
    private var otherServer = CYLLocalHTTPServer()
    private var webView: CYLWebView?
    private var engine: CYLJSBridgeEngine?
    private let waiter = CYLNavigationWaiter()
    // [EN] The web view is shown in a window: WebKit suspends the web content process of a web view that is in no
    //      window once it is idle for about a second, and an evaluation after that never answered (the abort test
    //      waits one second; it failed in some runs and the test after it with it).
    // [CN] WebView 放在 window 中显示：不在任何 window 中的 WebView，其 WebContent 进程空闲约一秒后会被 WebKit 挂起，
    //      此后的脚本执行得不到应答（abort 测试会等待一秒；它在部分运行中失败，并连带其后的测试失败）。
    private var window: UIWindow?

    override func setUp() {
        super.setUp()
        server = CYLLocalHTTPServer()
        XCTAssertTrue(server.start())
        otherServer = CYLLocalHTTPServer()
        // [EN] Per-route CORS answers only: /echo there must refuse another origin. [CN] 只按路由应答 CORS：那里的 /echo 必须拒绝其他源。
        otherServer.answersCORSForEveryRoute = false
        XCTAssertTrue(otherServer.start())
        server.redirectOrigin = "http://127.0.0.1:\(otherServer.port)"
        CYLJSBridgeEngine.ajaxHookMode = .ajaxHook
        URLProtocol.registerClass(CYLSpyURLProtocol.self)
        CYLSpyURLProtocol.reset()

        let webView = makeWebView()
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 320, height: 480))
        window.addSubview(webView)
        window.isHidden = false
        self.window = window
        let engine = CYLJSBridgeEngine.bridge(for: webView)
        engine.config.enableAjaxHook = true
        self.webView = webView
        self.engine = engine

        webView.navigationDelegate = waiter
        loadPage(URL(string: "http://127.0.0.1:\(server.port)/page") ?? URL(fileURLWithPath: "/"), in: webView, waiter: waiter)
    }

    override func tearDown() {
        engine?.config.enableAjaxHook = false
        CYLJSBridgeEngine.ajaxHookMode = .protocolHook
        URLProtocol.unregisterClass(CYLSpyURLProtocol.self)
        window?.isHidden = true
        window = nil
        webView?.navigationDelegate = nil
        webView = nil
        engine = nil
        server.stop()
        otherServer.stop()
        super.tearDown()
    }

    func testXHRPostIsSentByNativeCode() {
        guard let webView else { return XCTFail("no web view") }
        let script = """
        window.cylResult = null;
        var xhr = new XMLHttpRequest();
        xhr.open('POST', '/echo', true);
        xhr.setRequestHeader('Content-Type', 'application/x-www-form-urlencoded');
        xhr.onreadystatechange = function () { if (xhr.readyState === 4) { window.cylResult = JSON.stringify({ status: xhr.status, text: xhr.responseText }); } };
        xhr.send('a=1'); 1
        """
        evaluate(script, in: webView)
        var result: [String: Any]?
        let deadline = Date(timeIntervalSinceNow: 30)
        while result == nil, deadline.timeIntervalSinceNow > 0 {
            if let json = evaluate("window.cylResult || ''", in: webView) as? String, let data = json.data(using: .utf8), !json.isEmpty {
                result = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]
            }
            RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.1))
        }
        XCTAssertEqual(result?["status"] as? Int, 200)
        XCTAssertEqual(result?["text"] as? String, "echo:POST:a=1")
        XCTAssertTrue(server.requests.contains("POST /echo|a=1"), "\(server.requests)")
        // [EN] The web view itself made no request for /echo. [CN] WebView 自身没有发出 /echo 请求。
        XCTAssertFalse(CYLSpyURLProtocol.seenURLs.contains { $0.contains("CYLJSBridge-RequestId") })
    }

    func testIssue82TypedArrayBodyIsSentByNativeCode() {
        guard let webView else { return XCTFail("no web view") }
        let script = """
        window.cylResult = null;
        var xhr = new XMLHttpRequest();
        xhr.open('POST', '/echo', true);
        xhr.setRequestHeader('Content-Type', 'application/x-www-form-urlencoded');
        xhr.onreadystatechange = function () { if (xhr.readyState === 4) { window.cylResult = JSON.stringify({ status: xhr.status, text: xhr.responseText }); } };
        xhr.send(new Uint8Array([120, 97, 61, 49, 38, 98, 61, 50, 120]).subarray(1, 8)); 1
        """
        evaluate(script, in: webView)
        var result: [String: Any]?
        let deadline = Date(timeIntervalSinceNow: 30)
        while result == nil, deadline.timeIntervalSinceNow > 0 {
            if let json = evaluate("window.cylResult || ''", in: webView) as? String, let data = json.data(using: .utf8), !json.isEmpty {
                result = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]
            }
            RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.1))
        }
        XCTAssertEqual(result?["status"] as? Int, 200)
        XCTAssertEqual(result?["text"] as? String, "echo:POST:a=1&b=2")
        XCTAssertTrue(server.requests.contains("POST /echo|a=1&b=2"), "\(server.requests)")
        // [EN] The web view itself made no request for /echo. [CN] WebView 自身没有发出 /echo 请求。
        XCTAssertFalse(CYLSpyURLProtocol.seenURLs.contains { $0.contains("CYLJSBridge-RequestId") })
    }

    // MARK: - [EN] The cases of the merged ajax-hook engine (cyl-ajax-hook, docs/AjaxHook.md) [CN] 合并后的 ajax-hook 引擎覆盖的场景

    // [EN] JavaScript shared by the tests below: `cylTrack(xhr)` records readystatechange at DONE (through the `on…`
    //      callback) and load / error / timeout / abort / loadend (through `addEventListener`), and puts the result
    //      into `window.cylResult` after loadend.
    // [CN] 以下测试共用的 JavaScript：`cylTrack(xhr)` 记录 DONE 时的 readystatechange（通过 `on…` 回调）以及
    //      load / error / timeout / abort / loadend（通过 `addEventListener`），并在 loadend 之后把结果写入 `window.cylResult`。
    private let trackScript = """
    window.cylResult = null;
    function cylTrack(xhr, extra) {
      var log = [];
      xhr.onreadystatechange = function () { if (xhr.readyState === 4) { log.push('readystatechange'); } };
      ['load', 'error', 'timeout', 'abort', 'loadend'].forEach(function (type) {
        xhr.addEventListener(type, function () { log.push(type); });
      });
      xhr.addEventListener('loadend', function () {
        setTimeout(function () {
          var result = { events: log, status: xhr.status, readyState: xhr.readyState };
          if (extra) { extra(result); }
          window.cylResult = JSON.stringify(result);
        }, 0);
      });
      return log;
    }

    """

    private func result(of script: String, timeout: TimeInterval = 30) -> [String: Any]? {
        guard let webView else {
            XCTFail("no web view")
            return nil
        }
        evaluate(trackScript + script + "; 1", in: webView)
        var result: [String: Any]?
        let deadline = Date(timeIntervalSinceNow: timeout)
        while result == nil, deadline.timeIntervalSinceNow > 0 {
            if let json = evaluate("window.cylResult || ''", in: webView) as? String, let data = json.data(using: .utf8), !json.isEmpty {
                result = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]
            }
            RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.1))
        }
        return result
    }

    /// [EN] A finished request: `load` and `loadend` reach `addEventListener` listeners, `open` with two arguments is
    ///      asynchronous, and a response header is found whatever the case of its name.
    /// [CN] 请求完成：`addEventListener` 的监听能收到 `load` 与 `loadend`，只传两个参数的 `open` 为异步请求，
    ///      响应头的查找不区分大小写。
    func testAjaxHookLoadAndLoadendReachListeners() {
        let result = result(of: """
        var xhr = new XMLHttpRequest();
        xhr.open('GET', '/json');
        xhr.responseType = 'json';
        cylTrack(xhr, function (result) {
          result.a = xhr.response && xhr.response.a;
          result.trace = xhr.getResponseHeader('x-cyl-TRACE');
          result.all = xhr.getAllResponseHeaders().toLowerCase();
        });
        xhr.send()
        """)
        XCTAssertEqual(result?["events"] as? [String], ["readystatechange", "load", "loadend"])
        XCTAssertEqual(result?["status"] as? Int, 200)
        XCTAssertEqual(result?["a"] as? [Int], [1, 2])
        XCTAssertEqual(result?["trace"] as? String, "json-1")
        XCTAssertTrue((result?["all"] as? String ?? "").contains("x-cyl-trace: json-1"), "\(String(describing: result))")
        XCTAssertTrue(server.requests.contains("GET /json|"), "\(server.requests)")
    }

    /// [EN] A request which cannot connect: readystatechange (4), `error`, `loadend`, status 0.
    /// [CN] 无法连接的请求：readystatechange (4)、`error`、`loadend`，status 为 0。
    func testAjaxHookNetworkErrorReachesThePage() {
        let result = result(of: """
        var xhr = new XMLHttpRequest();
        xhr.open('GET', 'http://127.0.0.1:1/refused', true);
        cylTrack(xhr);
        xhr.send()
        """)
        XCTAssertEqual(result?["events"] as? [String], ["readystatechange", "error", "loadend"])
        XCTAssertEqual(result?["status"] as? Int, 0)
        XCTAssertEqual(result?["readyState"] as? Int, 4)
    }

    /// [EN] `xhr.timeout` shorter than the answer: `timeout` and `loadend`, long before the server answers.
    /// [CN] `xhr.timeout` 短于应答时间：服务应答之前就收到 `timeout` 与 `loadend`。
    func testAjaxHookTimeoutReachesThePage() {
        let start = Date()
        let result = result(of: """
        var xhr = new XMLHttpRequest();
        xhr.open('GET', '/slow', true);
        xhr.timeout = 400;
        cylTrack(xhr);
        xhr.send()
        """)
        XCTAssertEqual(result?["events"] as? [String], ["readystatechange", "timeout", "loadend"])
        XCTAssertEqual(result?["status"] as? Int, 0)
        XCTAssertLessThan(Date().timeIntervalSince(start), 2.5)
    }

    /// [EN] `abort` of a request in flight: `abort` and `loadend`, the state back to UNSENT, and nothing more when the
    ///      cancelled native request ends.
    /// [CN] 中止进行中的请求：收到 `abort` 与 `loadend`，状态回到 UNSENT；被取消的原生请求结束时不再有任何事件。
    func testAjaxHookAbortReachesThePage() {
        guard let webView else { return XCTFail("no web view") }
        let result = result(of: """
        var xhr = new XMLHttpRequest();
        xhr.open('GET', '/slow', true);
        window.cylAbortLog = cylTrack(xhr);
        xhr.send();
        setTimeout(function () { xhr.abort(); }, 400)
        """)
        XCTAssertEqual(result?["events"] as? [String], ["readystatechange", "abort", "loadend"])
        XCTAssertEqual(result?["status"] as? Int, 0)
        XCTAssertEqual(result?["readyState"] as? Int, 0)
        RunLoop.current.run(until: Date(timeIntervalSinceNow: 1))
        XCTAssertEqual(evaluate("window.cylAbortLog.join(',')", in: webView) as? String, "readystatechange,abort,loadend")
    }

    /// [EN] One xhr used for two requests: the second one has its own result and its own events.
    /// [CN] 同一个 xhr 发送两次请求：第二次请求有自己的结果与事件。
    func testAjaxHookXHRIsUsedAgain() {
        let result = result(of: """
        var xhr = new XMLHttpRequest();
        var first = null;
        xhr.open('POST', '/echo', true);
        xhr.onload = function () {
          if (first !== null) { return; }
          first = xhr.responseText;
          // [EN] After the loadend of the first request. [CN] 在第一次请求的 loadend 之后。
          setTimeout(function () {
            xhr.open('POST', '/echo', true);
            var state = xhr.readyState + ':' + xhr.status;
            cylTrack(xhr, function (result) { result.first = first; result.second = xhr.responseText; result.state = state; });
            xhr.send('b=2');
          }, 0);
        };
        xhr.send('a=1')
        """)
        XCTAssertEqual(result?["first"] as? String, "echo:POST:a=1")
        XCTAssertEqual(result?["second"] as? String, "echo:POST:b=2")
        XCTAssertEqual(result?["state"] as? String, "1:0")
        XCTAssertEqual(result?["events"] as? [String], ["readystatechange", "load", "loadend"])
        XCTAssertTrue(server.requests.contains("POST /echo|a=1") && server.requests.contains("POST /echo|b=2"), "\(server.requests)")
    }

    /// [EN] A `FormData` body (with a file) and a `Blob` body are read asynchronously before they go to native code.
    /// [CN] `FormData`（含文件）与 `Blob` 的 body 先异步读取，再交给原生。
    func testAjaxHookFormDataBodyIsSentAsMultipart() {
        let result = result(of: """
        var xhr = new XMLHttpRequest();
        xhr.open('POST', '/echo', true);
        cylTrack(xhr);
        var fd = new FormData();
        fd.append('a', '1');
        fd.append('f', new Blob(['hello'], { type: 'text/plain' }), 'f.txt');
        xhr.send(fd)
        """)
        XCTAssertEqual(result?["events"] as? [String], ["readystatechange", "load", "loadend"])
        XCTAssertEqual(result?["status"] as? Int, 200)
        let body = server.requests.first { $0.hasPrefix("POST /echo|") } ?? ""
        XCTAssertTrue(body.contains("Content-Disposition: form-data; name=\"a\"\r\n\r\n1\r\n"), body)
        XCTAssertTrue(body.contains("filename=\"f.txt\""), body)
        XCTAssertTrue(body.contains("\r\n\r\nhello\r\n"), body)
    }

    func testAjaxHookBlobBodyIsSentAsBytes() {
        let result = result(of: """
        var xhr = new XMLHttpRequest();
        xhr.open('POST', '/echo', true);
        xhr.setRequestHeader('Content-Type', 'application/x-www-form-urlencoded');
        cylTrack(xhr, function (result) { result.text = xhr.responseText; });
        xhr.send(new Blob(['a=1&', 'b=2']))
        """)
        XCTAssertEqual(result?["events"] as? [String], ["readystatechange", "load", "loadend"])
        XCTAssertEqual(result?["text"] as? String, "echo:POST:a=1&b=2")
        XCTAssertTrue(server.requests.contains("POST /echo|a=1&b=2"), "\(server.requests)")
    }

    // MARK: - [EN] Origin rules (docs/AjaxHook.md): the page is on `server`, `otherServer` (another port) is another origin
    //          [CN] 源规则（docs/AjaxHook.md）：页面在 `server` 上，`otherServer`（另一个端口）是另一个源

    private var otherOrigin: String { "http://127.0.0.1:\(otherServer.port)" }

    private func requests(of path: String) -> [String] {
        return otherServer.requests.filter { $0.contains(" \(path)|") }
    }

    /// [EN] Cookies go with a same-origin request, not with another origin without `withCredentials`; `*` does not
    ///      allow a credentialed request; an answer without `Access-Control-Allow-Origin` does not reach the page.
    ///      Cookies ignore the port, so the cookie of the page's host is one the other origin could get.
    /// [CN] 同源请求携带 Cookie，跨源请求在没有 `withCredentials` 时不携带；`*` 不允许携带凭据的请求；
    ///      没有 `Access-Control-Allow-Origin` 的应答不会交给页面。Cookie 不区分端口，因此页面主机的 Cookie 本可发给另一个源。
    func testAjaxHookCookiesAndCorsFollowTheOrigin() {
        let cookies = [HTTPCookie(properties: [.domain: "127.0.0.1", .path: "/", .name: "cylsame", .value: "1"])].compactMap { $0 }
        XCTAssertEqual(cookies.count, 1)
        cookies.forEach { HTTPCookieStorage.shared.setCookie($0) }
        defer { cookies.forEach { HTTPCookieStorage.shared.deleteCookie($0) } }

        let same = result(of: """
        var xhr = new XMLHttpRequest();
        xhr.open('GET', '/cors', true);
        cylTrack(xhr, function (result) { result.text = xhr.responseText; });
        xhr.send()
        """)
        XCTAssertTrue((same?["text"] as? String ?? "").contains("cylsame=1"), "\(String(describing: same))")

        let other = result(of: """
        var xhr = new XMLHttpRequest();
        xhr.open('GET', '\(otherOrigin)/cors', true);
        cylTrack(xhr, function (result) { result.text = xhr.responseText; });
        xhr.send()
        """)
        XCTAssertEqual(other?["status"] as? Int, 200)
        XCTAssertEqual(other?["text"] as? String, "cors:cookie=")

        let credentialed = result(of: """
        var xhr = new XMLHttpRequest();
        xhr.open('GET', '\(otherOrigin)/cors', true);
        xhr.withCredentials = true;
        cylTrack(xhr);
        xhr.send()
        """)
        XCTAssertEqual(credentialed?["events"] as? [String], ["readystatechange", "error", "loadend"])

        // [EN] A server that allows the page with credentials gets the cookie (and the `Origin` it echoes).
        // [CN] 允许本页面携带凭据的服务端能收到 Cookie（并回显 `Origin`）。
        let allowed = result(of: """
        var xhr = new XMLHttpRequest();
        xhr.open('GET', '\(otherOrigin)/credcors', true);
        xhr.withCredentials = true;
        cylTrack(xhr, function (result) { result.text = xhr.responseText; });
        xhr.send()
        """)
        XCTAssertTrue((allowed?["text"] as? String ?? "").contains("cylsame=1"), "\(String(describing: allowed))")

        let noCors = result(of: """
        var xhr = new XMLHttpRequest();
        xhr.open('GET', '\(otherOrigin)/echo', true);
        cylTrack(xhr, function (result) { result.text = xhr.responseText; });
        xhr.send()
        """)
        XCTAssertEqual(noCors?["events"] as? [String], ["readystatechange", "error", "loadend"])
        XCTAssertEqual(noCors?["status"] as? Int, 0)
        XCTAssertEqual(noCors?["text"] as? String, "")
    }

    /// [EN] A non-simple request to another origin is sent only after its OPTIONS preflight allows it.
    /// [CN] 发往其他源的非简单请求，只有在 OPTIONS 预检允许后才会发送。
    func testAjaxHookPreflightGuardsANonSimpleRequest() {
        let allowed = result(of: """
        var xhr = new XMLHttpRequest();
        xhr.open('PUT', '\(otherOrigin)/pf', true);
        xhr.setRequestHeader('X-Test', '1');
        xhr.setRequestHeader('Content-Type', 'application/json');
        cylTrack(xhr, function (result) { result.text = xhr.responseText; });
        xhr.send('{}')
        """)
        XCTAssertEqual(allowed?["text"] as? String, "pf:PUT:{}", "\(String(describing: allowed))")
        XCTAssertEqual(requests(of: "/pf"), ["OPTIONS /pf|", "PUT /pf|{}"])

        let refused = result(of: """
        var xhr = new XMLHttpRequest();
        xhr.open('DELETE', '\(otherOrigin)/pfno', true);
        cylTrack(xhr);
        xhr.send()
        """)
        XCTAssertEqual(refused?["events"] as? [String], ["readystatechange", "error", "loadend"])
        // [EN] The request itself never left. [CN] 请求本身从未发出。
        XCTAssertEqual(requests(of: "/pfno"), ["OPTIONS /pfno|"])
    }

    /// [EN] `Authorization` is not sent on to another origin by a redirect.
    /// [CN] 重定向不会把 `Authorization` 带到其他源。
    func testAjaxHookAuthorizationIsDroppedOnARedirectToAnotherOrigin() {
        // [EN] Control: URLSession sends the page's `Authorization` to the same origin.
        // [CN] 对照：URLSession 会把页面的 `Authorization` 发给同源。
        let same = result(of: """
        var xhr = new XMLHttpRequest();
        xhr.open('GET', '/auth', true);
        xhr.setRequestHeader('Authorization', 'Bearer t');
        cylTrack(xhr, function (result) { result.text = xhr.responseText; });
        xhr.send()
        """)
        XCTAssertEqual(same?["text"] as? String, "auth=Bearer t", "\(String(describing: same))")

        let redirected = result(of: """
        var xhr = new XMLHttpRequest();
        xhr.open('GET', '/rauth', true);
        xhr.setRequestHeader('Authorization', 'Bearer t');
        cylTrack(xhr, function (result) { result.text = xhr.responseText; });
        xhr.send()
        """)
        XCTAssertEqual(redirected?["text"] as? String, "auth=", "\(String(describing: redirected))")
    }

    /// [EN] `arraybuffer` and `blob` answers keep their bytes. [CN] `arraybuffer` 与 `blob` 应答保持原始字节。
    func testAjaxHookBinaryAnswerStaysBytes() {
        let buffer = result(of: """
        var xhr = new XMLHttpRequest();
        xhr.open('GET', '/bin', true);
        xhr.responseType = 'arraybuffer';
        cylTrack(xhr, function (result) {
          var bytes = new Uint8Array(xhr.response);
          result.length = bytes.length; result.first = bytes[0]; result.last = bytes[255];
        });
        xhr.send()
        """)
        XCTAssertEqual(buffer?["length"] as? Int, 256, "\(String(describing: buffer))")
        XCTAssertEqual(buffer?["first"] as? Int, 0)
        XCTAssertEqual(buffer?["last"] as? Int, 255)

        let blob = result(of: """
        var xhr = new XMLHttpRequest();
        xhr.open('GET', '/bin', true);
        xhr.responseType = 'blob';
        cylTrack(xhr, function (result) { result.size = xhr.response && xhr.response.size; });
        xhr.send()
        """)
        XCTAssertEqual(blob?["size"] as? Int, 256, "\(String(describing: blob))")
    }

    /// [EN] A synchronous request is done when `send` returns.
    /// [CN] 同步请求在 `send` 返回时已完成。
    func testAjaxHookSynchronousRequest() {
        guard let webView else { return XCTFail("no web view") }
        let text = evaluate("""
        (function () {
          var xhr = new XMLHttpRequest();
          xhr.open('POST', '/echo', false);
          xhr.send('s=1');
          return xhr.readyState + ':' + xhr.status + ':' + xhr.responseText;
        })()
        """, in: webView) as? String
        XCTAssertEqual(text, "4:200:echo:POST:s=1")
    }

    /// [EN] The order of the "Ajax hook open problems" note: the callback of a synchronous request (1) runs before the
    ///      line after `send` (2, 3). The default mode does not keep this order (see CYLWebViewControllerAjaxNoteCaseTests).
    /// [CN] “Ajax hook 待解决问题”笔记中的顺序：同步请求的回调 (1) 先于 `send` 之后的语句 (2、3) 执行。
    ///      默认模式不能保持该顺序（见 CYLWebViewControllerAjaxNoteCaseTests）。
    func testAjaxHookSynchronousRequestOrder() {
        guard let webView else { return XCTFail("no web view") }
        let order = evaluate("""
        (function () {
          var log = [];
          var xhr = new XMLHttpRequest();
          xhr.open('POST', '/echo', false);
          xhr.onreadystatechange = function () { if (xhr.readyState === 4) { log.push('1'); } };
          xhr.send('bodyData');
          log.push('2:' + xhr.responseText);
          log.push('3');
          return log.join(',');
        })()
        """, in: webView) as? String
        XCTAssertEqual(order, "1,2:echo:POST:bodyData,3")
    }

}
