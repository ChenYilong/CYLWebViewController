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
        waitForExpectations(timeout: 30)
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
    private func postWithXHR(toPath path: String) -> [String: Any] {
        guard let webView else { return [:] }
        let script = """
        window.cylResult = null;
        var xhr = new XMLHttpRequest();
        xhr.open('POST', '\(path)', true);
        xhr.setRequestHeader('Content-Type', 'application/x-www-form-urlencoded');
        xhr.onloadend = function () { window.cylResult = { status: xhr.status, text: xhr.responseText, url: xhr.responseURL || '' }; };
        xhr.send('a=1'); 1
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
