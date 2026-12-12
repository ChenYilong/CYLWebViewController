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

    override func setUp() {
        super.setUp()
        server = CYLLocalHTTPServer()
        XCTAssertTrue(server.start())
        URLProtocol.registerClass(CYLSpyURLProtocol.self)
        CYLSpyURLProtocol.reset()

        let webView = makeWebView()
        webView.navigationDelegate = waiter
        let engine = CYLJSBridgeEngine.bridge(for: webView)
        // [EN] Registers http / https for URLProtocol in WebKit and turns the JS hook on.
        // [CN] 在 WebKit 中为 URLProtocol 注册 http / https，并打开 JS hook。
        engine.config.enableAjaxHook = true
        self.webView = webView
        self.engine = engine

        waiter.expectation = expectation(description: "page")
        webView.load(URLRequest(url: url(forPath: "/page")))
        // [EN] The first page load of a test run starts the WebContent process; on a loaded Mac that took over 30 s.
        // [CN] 一次测试运行中的首次页面加载会启动 WebContent 进程；在高负载的 Mac 上曾超过 30 秒。
        waitForExpectations(timeout: 120)
    }

    override func tearDown() {
        engine?.config.enableAjaxHook = false
        URLProtocol.cylUnregisterScheme("http")
        URLProtocol.cylUnregisterScheme("https")
        URLProtocol.unregisterClass(CYLSpyURLProtocol.self)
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
    private var webView: CYLWebView?
    private var engine: CYLJSBridgeEngine?
    private let waiter = CYLNavigationWaiter()

    override func setUp() {
        super.setUp()
        server = CYLLocalHTTPServer()
        XCTAssertTrue(server.start())
        CYLJSBridgeEngine.ajaxHookMode = .ajaxHook
        URLProtocol.registerClass(CYLSpyURLProtocol.self)
        CYLSpyURLProtocol.reset()

        let webView = makeWebView()
        let engine = CYLJSBridgeEngine.bridge(for: webView)
        engine.config.enableAjaxHook = true
        self.webView = webView
        self.engine = engine

        waiter.expectation = expectation(description: "page")
        webView.navigationDelegate = waiter
        webView.load(URLRequest(url: URL(string: "http://127.0.0.1:\(server.port)/page") ?? URL(fileURLWithPath: "/")))
        // [EN] The first page load of a test run starts the WebContent process; on a loaded Mac that took over 30 s.
        // [CN] 一次测试运行中的首次页面加载会启动 WebContent 进程；在高负载的 Mac 上曾超过 30 秒。
        waitForExpectations(timeout: 120)
    }

    override func tearDown() {
        engine?.config.enableAjaxHook = false
        CYLJSBridgeEngine.ajaxHookMode = .protocolHook
        URLProtocol.unregisterClass(CYLSpyURLProtocol.self)
        webView?.navigationDelegate = nil
        webView = nil
        engine = nil
        server.stop()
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
}
