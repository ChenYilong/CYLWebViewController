import WebKit
import XCTest
@testable import CYLWebViewController

/// [EN] A real WKWebView loads a page and its XHR from an offline package under a custom scheme.
/// [CN] 真实 WKWebView 从自定义 scheme 的离线包加载页面及其 XHR。
final class CYLOfflinePackageTests: XCTestCase {
    private final class Waiter: NSObject, WKNavigationDelegate {
        var finished = false
        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) { finished = true }
    }

    private func makePackage() throws -> (CYLOfflinePackage, URL) {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("cyl-pkg-\(UUID().uuidString)")
        let site = root.appendingPathComponent("shop.example.com")
        try FileManager.default.createDirectory(at: site, withIntermediateDirectories: true)
        try "<html><body>offline page</body></html>".write(to: site.appendingPathComponent("index.html"), atomically: true, encoding: .utf8)
        try "{\"from\":\"package\"}".write(to: site.appendingPathComponent("data.json"), atomically: true, encoding: .utf8)
        let package = CYLOfflinePackage(scheme: "cyl-offline-test", directory: root)
        package.fallsBackToNetwork = false
        return (package, root)
    }

    private func run(_ script: String, in webView: WKWebView) -> String? {
        let done = expectation(description: "script")
        var value: String?
        webView.callAsyncJavaScript(script, arguments: [:], in: nil, in: .page) { result in
            if case let .success(any) = result { value = any as? String }
            done.fulfill()
        }
        wait(for: [done], timeout: 30)
        return value
    }

    func testAPackageAnswersThePageAndItsXHRWithoutTheNetwork() throws {
        let (package, root) = try makePackage()
        defer { try? FileManager.default.removeItem(at: root) }
        let configuration = WKWebViewConfiguration()
        CYLOfflinePackage.registered = [package]
        defer { CYLOfflinePackage.registered = [] }
        CYLOfflinePackage.installRegistered(in: configuration)
        let webView = WKWebView(frame: CGRect(x: 0, y: 0, width: 320, height: 480), configuration: configuration)
        let waiter = Waiter()
        webView.navigationDelegate = waiter
        webView.load(URLRequest(url: try XCTUnwrap(URL(string: "cyl-offline-test://shop.example.com/"))))
        let deadline = Date(timeIntervalSinceNow: 30)
        while !waiter.finished, deadline.timeIntervalSinceNow > 0 { RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.1)) }
        XCTAssertTrue(waiter.finished, "the page did not load")
        XCTAssertEqual(run("return document.body.innerText", in: webView), "offline page")
        XCTAssertEqual(run("const r = await fetch('/data.json'); return r.status + ':' + await r.text()", in: webView), "200:{\"from\":\"package\"}")
        XCTAssertEqual(run("const r = await fetch('/missing.json'); return String(r.status)", in: webView), "404")
        XCTAssertEqual(run("return await new Promise(function (ok) { var x = new XMLHttpRequest(); x.open('GET', '/data.json'); x.onloadend = function () { ok(x.status + ':' + x.getResponseHeader('Content-Type')) }; x.send() })", in: webView), "200:application/json")
    }

    func testAPathOutsideThePackageFolderIsNotServed() throws {
        let (package, root) = try makePackage()
        defer { try? FileManager.default.removeItem(at: root) }
        XCTAssertNil(package.resolver)
        let outside = root.deletingLastPathComponent().appendingPathComponent("cyl-outside.txt")
        try "secret".write(to: outside, atomically: true, encoding: .utf8)
        defer { try? FileManager.default.removeItem(at: outside) }
        let configuration = WKWebViewConfiguration()
        package.install(in: configuration)
        let webView = WKWebView(frame: .zero, configuration: configuration)
        let waiter = Waiter()
        webView.navigationDelegate = waiter
        webView.load(URLRequest(url: try XCTUnwrap(URL(string: "cyl-offline-test://shop.example.com/"))))
        let deadline = Date(timeIntervalSinceNow: 30)
        while !waiter.finished, deadline.timeIntervalSinceNow > 0 { RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.1)) }
        XCTAssertEqual(run("const r = await fetch('/../../cyl-outside.txt'); return String(r.status)", in: webView), "404")
    }

    // [EN] gap-1: a page that is left while the package loads a file from the network. WebKit calls `stop`, `stop` cancels the task, and the
    //      cancelled task must not answer the stopped scheme task ("This task has already been stopped" ends the app). The "server"
    //      is a listening socket that never answers, so the TLS handshake of the fallback hangs until the page is left.
    // [CN] gap-1：包正从网络加载某文件时离开页面。WebKit 调用 `stop`，`stop` 取消任务，被取消的任务不能再应答已停止的 scheme 任务
    //      （"This task has already been stopped" 会使 App 退出）。"服务器"是一个从不应答的监听套接字，回退的 TLS 握手会一直挂起，直到离开页面。
    func testLeavingAPageDuringTheNetworkFallbackDoesNotEndTheApp() throws {
        let listener = socket(AF_INET, SOCK_STREAM, 0)
        defer { close(listener) }
        var address = sockaddr_in()
        address.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
        address.sin_family = sa_family_t(AF_INET)
        address.sin_addr.s_addr = inet_addr("127.0.0.1")
        let bound = withUnsafePointer(to: &address) { $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { bind(listener, $0, socklen_t(MemoryLayout<sockaddr_in>.size)) } }
        XCTAssertEqual(bound, 0)
        XCTAssertEqual(listen(listener, 8), 0)
        var bound2 = sockaddr_in()
        var length = socklen_t(MemoryLayout<sockaddr_in>.size)
        _ = withUnsafeMutablePointer(to: &bound2) { $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { getsockname(listener, $0, &length) } }
        let port = UInt16(bigEndian: bound2.sin_port)

        let package = CYLOfflinePackage(scheme: "cyl-offline-stop", directory: nil)
        package.resolver = { url in
            url.path == "/index.html"
                ? CYLOfflineResource(data: Data("<html><body><img src='/missing.png'></body></html>".utf8), mimeType: "text/html") : nil
        }
        let configuration = WKWebViewConfiguration()
        package.install(in: configuration)
        let webView = WKWebView(frame: CGRect(x: 0, y: 0, width: 320, height: 480), configuration: configuration)
        let waiter = Waiter()
        webView.navigationDelegate = waiter
        webView.load(URLRequest(url: URL(string: "cyl-offline-stop://127.0.0.1:\(port)/index.html")!))
        // [EN] Let the image request reach the network task. [CN] 让图片请求到达网络任务。
        RunLoop.current.run(until: Date(timeIntervalSinceNow: 3))
        webView.loadHTMLString("<html><body>left</body></html>", baseURL: URL(string: "https://example.com/"))
        // [EN] Time for the cancelled task to call its completion handler. [CN] 留出时间让被取消的任务调用完成回调。
        RunLoop.current.run(until: Date(timeIntervalSinceNow: 2))
        XCTAssertNotNil(webView.url)
    }
}
