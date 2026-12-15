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
}
