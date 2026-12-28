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
        wait(for: [done], timeout: 90)
        return value
    }

    func testAPackageAnswersThePageAndItsXHRWithoutTheNetwork() throws {
        let (package, root) = try makePackage()
        defer { try? FileManager.default.removeItem(at: root) }
        let configuration = cylTestConfiguration()
        CYLOfflinePackage.registered = [package]
        defer { CYLOfflinePackage.registered = [] }
        CYLOfflinePackage.installRegistered(in: configuration)
        let webView = WKWebView(frame: CGRect(x: 0, y: 0, width: 320, height: 480), configuration: configuration)
        // [EN] In a window: a web view that is not on screen may have its script calls held back by WebKit. [CN] 放入窗口：不在屏幕上的 WebView，其脚本调用可能被 WebKit 暂缓。
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 320, height: 480))
        window.addSubview(webView)
        window.isHidden = false
        defer { window.isHidden = true }
        let waiter = Waiter()
        webView.navigationDelegate = waiter
        webView.load(URLRequest(url: try XCTUnwrap(URL(string: "cyl-offline-test://shop.example.com/"))))
        let deadline = Date(timeIntervalSinceNow: 90)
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
        let configuration = cylTestConfiguration()
        package.install(in: configuration)
        let webView = WKWebView(frame: CGRect(x: 0, y: 0, width: 320, height: 480), configuration: configuration)
        // [EN] In a window: a web view that is not on screen may have its script calls held back by WebKit. [CN] 放入窗口：不在屏幕上的 WebView，其脚本调用可能被 WebKit 暂缓。
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 320, height: 480))
        window.addSubview(webView)
        window.isHidden = false
        defer { window.isHidden = true }
        let waiter = Waiter()
        webView.navigationDelegate = waiter
        webView.load(URLRequest(url: try XCTUnwrap(URL(string: "cyl-offline-test://shop.example.com/"))))
        let deadline = Date(timeIntervalSinceNow: 90)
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
        var askedForImage = false
        package.resolver = { url in
            if url.path == "/missing.png" { DispatchQueue.main.async { askedForImage = true } }
            return url.path == "/index.html"
                ? CYLOfflineResource(data: Data("<html><body><img src='/missing.png'></body></html>".utf8), mimeType: "text/html") : nil
        }
        let configuration = cylTestConfiguration()
        package.install(in: configuration)
        let webView = WKWebView(frame: CGRect(x: 0, y: 0, width: 320, height: 480), configuration: configuration)
        // [EN] In a window: a web view that is not on screen may have its script calls held back by WebKit. [CN] 放入窗口：不在屏幕上的 WebView，其脚本调用可能被 WebKit 暂缓。
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 320, height: 480))
        window.addSubview(webView)
        window.isHidden = false
        defer { window.isHidden = true }
        let waiter = Waiter()
        webView.navigationDelegate = waiter
        webView.load(URLRequest(url: URL(string: "cyl-offline-stop://127.0.0.1:\(port)/index.html")!))
        // [EN] Wait until the page asked for the image and the fallback connected to the listener, with a limit: the test must reach the state it guards.
        // [CN] 等到页面请求了图片、回退连上了监听套接字（有时间上限）：测试必须到达它要保护的状态。
        var connected = false
        let deadline = Date(timeIntervalSinceNow: 40)
        while !(askedForImage && connected), deadline.timeIntervalSinceNow > 0 {
            RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.2))
            var pending = pollfd(fd: listener, events: Int16(POLLIN), revents: 0)
            if poll(&pending, 1, 0) > 0 { connected = true }
        }
        XCTAssertTrue(askedForImage && connected, "the page asked for the image: \(askedForImage), the fallback connected: \(connected)")
        webView.loadHTMLString("<html><body>left</body></html>", baseURL: URL(string: "https://example.com/"))
        // [EN] Time for the cancelled task to call its completion handler. [CN] 留出时间让被取消的任务调用完成回调。
        RunLoop.current.run(until: Date(timeIntervalSinceNow: 2))
        XCTAssertNotNil(webView.url)
    }

    /// [EN] A scheme task that only counts what the package answers it with.
    /// [CN] 只记录离线包对它做了什么应答的 scheme task。
    private final class FakeSchemeTask: NSObject, WKURLSchemeTask {
        let request: URLRequest
        private(set) var responses: [URLResponse] = []
        private(set) var received = Data()
        private(set) var finished = 0
        private(set) var failures: [Error] = []
        var calls: Int { responses.count + finished + failures.count + (received.isEmpty ? 0 : 1) }
        init(_ url: String) { request = URLRequest(url: URL(string: url)!) }
        func didReceive(_ response: URLResponse) { responses.append(response) }
        func didReceive(_ data: Data) { received.append(data) }
        func didFinish() { finished += 1 }
        func didFailWithError(_ error: Error) { failures.append(error) }
        func didPerformRedirection(_ response: HTTPURLResponse, newRequest request: URLRequest, completionHandler: @escaping (URLRequest?) -> Void) { completionHandler(request) }
    }

    private func silentListener() -> (socket: Int32, port: UInt16) {
        let listener = socket(AF_INET, SOCK_STREAM, 0)
        var address = sockaddr_in()
        address.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
        address.sin_family = sa_family_t(AF_INET)
        address.sin_addr.s_addr = inet_addr("127.0.0.1")
        _ = withUnsafePointer(to: &address) { $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { bind(listener, $0, socklen_t(MemoryLayout<sockaddr_in>.size)) } }
        listen(listener, 8)
        var named = sockaddr_in()
        var length = socklen_t(MemoryLayout<sockaddr_in>.size)
        _ = withUnsafeMutablePointer(to: &named) { $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { getsockname(listener, $0, &length) } }
        return (listener, UInt16(bigEndian: named.sin_port))
    }

    private func wait(seconds: TimeInterval) {
        let done = expectation(description: "wait")
        DispatchQueue.main.asyncAfter(deadline: .now() + seconds) { done.fulfill() }
        wait(for: [done], timeout: seconds + 20)
    }

    // [EN] gap-1 without WebKit: `stop` comes while the fallback request is open; the task that `stop` cancelled must not answer the
    //      stopped scheme task. The old code answered it with the cancellation error, on every system.
    // [CN] 不依赖 WebKit 的 gap-1：回退请求未完成时 `stop` 到来；被 `stop` 取消的任务不能再应答已停止的 scheme task。旧代码在所有系统上都会用取消错误应答。
    func testAStoppedSchemeTaskIsNotAnsweredAfterItsNetworkTaskWasCancelled() {
        let silent = silentListener()
        defer { close(silent.socket) }
        let package = CYLOfflinePackage(scheme: "cyl-offline-fake", directory: nil)
        let webView = WKWebView(frame: .zero, configuration: cylTestConfiguration())
        let task = FakeSchemeTask("cyl-offline-fake://127.0.0.1:\(silent.port)/missing.png")
        package.webView(webView, start: task)
        wait(seconds: 1)
        package.webView(webView, stop: task)
        wait(seconds: 2)
        XCTAssertEqual(task.calls, 0, "nothing answers a stopped task: \(task.failures)")
    }

    // [EN] cookie-offline-11: the fallback does not follow a redirect to another origin; the other server gets no request and the page gets an error.
    // [CN] cookie-offline-11：回退不跟随到其他源的重定向；另一个服务器收不到请求，页面得到错误。
    func testTheFallbackDoesNotFollowARedirectToAnotherOrigin() {
        let first = CYLLocalHTTPServer(), second = CYLLocalHTTPServer()
        XCTAssertTrue(first.start()); XCTAssertTrue(second.start())
        defer { first.stop(); second.stop() }
        first.redirectTarget = "http://127.0.0.1:\(second.port)/echo"
        let cookie = HTTPCookie(properties: [.domain: "127.0.0.1", .path: "/", .name: "cylOfflineSecret", .value: "SECRET"])!
        HTTPCookieStorage.shared.setCookie(cookie)
        defer { HTTPCookieStorage.shared.deleteCookie(cookie) }
        let package = CYLOfflinePackage(scheme: "cyl-offline-redirect", directory: nil)
        package.fallbackScheme = "http"
        let webView = WKWebView(frame: .zero, configuration: cylTestConfiguration())
        let task = FakeSchemeTask("cyl-offline-redirect://127.0.0.1:\(first.port)/togo")
        package.webView(webView, start: task)
        let deadline = Date(timeIntervalSinceNow: 90)
        while task.calls == 0, deadline.timeIntervalSinceNow > 0 { RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.1)) }
        XCTAssertEqual(task.failures.count, 1, "the page gets an error")
        XCTAssertTrue(task.responses.isEmpty, "and nothing of the 3xx answer")
        XCTAssertTrue(second.requests.isEmpty, "the other origin received no request: \(second.requests)")
    }

    // [EN] A refused redirect of one session is not held against a later session: a task number is only unique within a session and a new session (the mapping changed) counts from 1 again.
    //      Before, the 4 good requests after a refused redirect and a mapping change ended with -1011 (the refused set held bare task numbers).
    // [CN] 一个 session 中被拒绝的重定向不会算到之后的 session 头上：任务编号只在一个 session 内唯一，新 session（映射变化）又从 1 开始计数。此前，一次被拒绝的重定向与映射变化之后，
    //      4 个正常请求以 -1011 结束（被拒集合记的是裸任务编号）。
    func testARefusedRedirectDoesNotRefuseTheGoodRequestsOfALaterSession() {
        let first = CYLLocalHTTPServer(), second = CYLLocalHTTPServer()
        XCTAssertTrue(first.start()); XCTAssertTrue(second.start())
        defer { first.stop(); second.stop(); CYLWebHostMapping.stop() }
        first.redirectTarget = "http://127.0.0.1:\(second.port)/echo"
        let package = CYLOfflinePackage(scheme: "cyl-offline-sessions", directory: nil)
        package.fallbackScheme = "http"
        let webView = WKWebView(frame: .zero, configuration: cylTestConfiguration())
        func status(_ port: UInt16, _ path: String) -> String {
            let task = FakeSchemeTask("cyl-offline-sessions://127.0.0.1:\(port)\(path)")
            package.webView(webView, start: task)
            let deadline = Date(timeIntervalSinceNow: 90)
            while task.finished + task.failures.count == 0, deadline.timeIntervalSinceNow > 0 { RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.1)) }
            if let http = task.responses.first as? HTTPURLResponse { return String(http.statusCode) }
            return task.failures.isEmpty ? "none" : "error"
        }
        XCTAssertEqual(status(first.port, "/togo"), "error", "the redirect to another origin is refused")
        let mapped = expectation(description: "mapping")
        CYLWebHostMapping.setHostMappings(["cyl-offline-a.invalid": "127.0.0.1"]) { _ in mapped.fulfill() }
        wait(for: [mapped], timeout: 30)
        XCTAssertEqual((0..<4).map { _ in status(second.port, "/echo") }, ["200", "200", "200", "200"], "mapping on, a new session")
        CYLWebHostMapping.stop()
        XCTAssertEqual((0..<4).map { _ in status(second.port, "/echo") }, ["200", "200", "200", "200"], "after stop(), a new session again")
    }

    // [EN] cookie-offline-11: the answer of a server keeps its own CORS headers (none here); only files of the package get `*`.
    // [CN] cookie-offline-11：服务器的应答保留其自己的 CORS 头（这里没有）；只有包内文件带 `*`。
    func testOnlyFilesOfThePackageGetAWildcardCorsHeader() {
        let server = CYLLocalHTTPServer()
        XCTAssertTrue(server.start())
        defer { server.stop() }
        let package = CYLOfflinePackage(scheme: "cyl-offline-cors", directory: nil)
        package.fallbackScheme = "http"
        package.resolver = { $0.path == "/inside.js" ? CYLOfflineResource(data: Data("1".utf8), mimeType: "text/javascript") : nil }
        let webView = WKWebView(frame: .zero, configuration: cylTestConfiguration())
        let inside = FakeSchemeTask("cyl-offline-cors://127.0.0.1:\(server.port)/inside.js")
        package.webView(webView, start: inside)
        XCTAssertEqual((inside.responses.first as? HTTPURLResponse)?.value(forHTTPHeaderField: "Access-Control-Allow-Origin"), "*")
        let fallback = FakeSchemeTask("cyl-offline-cors://127.0.0.1:\(server.port)/page")
        package.webView(webView, start: fallback)
        let deadline = Date(timeIntervalSinceNow: 90)
        while fallback.finished == 0, deadline.timeIntervalSinceNow > 0 { RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.1)) }
        let http = fallback.responses.first as? HTTPURLResponse
        XCTAssertEqual(http?.statusCode, 200)
        XCTAssertNil(http?.value(forHTTPHeaderField: "Access-Control-Allow-Origin"), "the fallback adds no wildcard of its own")
    }

    // [EN] cookie-offline-7: a sibling folder whose name starts with the package folder's name is not served (encoded `..%2F`, which WebKit passes on).
    // [CN] cookie-offline-7：名称以包目录名开头的同级目录不会被提供（编码形式的 `..%2F`，WebKit 会原样传递）。
    func testASiblingFolderWithTheSamePrefixIsNotServed() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("cyl-sibling-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: root) }
        let package = root.appendingPathComponent("offline"), sibling = root.appendingPathComponent("offline-old/h")
        try FileManager.default.createDirectory(at: package.appendingPathComponent("h"), withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: sibling, withIntermediateDirectories: true)
        try "secret".write(to: sibling.appendingPathComponent("f.txt"), atomically: true, encoding: .utf8)
        try "ok".write(to: package.appendingPathComponent("h/f.txt"), atomically: true, encoding: .utf8)
        let offline = CYLOfflinePackage(scheme: "cyl-offline-sib", directory: package)
        offline.fallsBackToNetwork = false
        let webView = WKWebView(frame: .zero, configuration: cylTestConfiguration())
        let sneaky = FakeSchemeTask("cyl-offline-sib://h/..%2F..%2Foffline-old%2Fh%2Ff.txt")
        offline.webView(webView, start: sneaky)
        XCTAssertEqual((sneaky.responses.first as? HTTPURLResponse)?.statusCode, 404, "the sibling folder's file is not served")
        let normal = FakeSchemeTask("cyl-offline-sib://h/f.txt")
        offline.webView(webView, start: normal)
        XCTAssertEqual((normal.responses.first as? HTTPURLResponse)?.statusCode, 200)
    }

    // [EN] FIX: [165] A link inside the package that points to a file outside it is not served; a link to a file inside, and a package folder reached through a link, work.
    // [CN] FIX: [165] 包内指向包外文件的链接不会被提供；指向包内文件的链接、以及经链接访问的包目录都能正常使用。
    func testALinkOutOfThePackageIsNotServedButALinkInsideIs() throws {
        let fileManager = FileManager.default
        let root = fileManager.temporaryDirectory.appendingPathComponent("cyl-link-\(UUID().uuidString)")
        defer { try? fileManager.removeItem(at: root) }
        let real = root.appendingPathComponent("real"), site = real.appendingPathComponent("h"), outside = root.appendingPathComponent("outside")
        try fileManager.createDirectory(at: site, withIntermediateDirectories: true)
        try fileManager.createDirectory(at: outside, withIntermediateDirectories: true)
        try "secret".write(to: outside.appendingPathComponent("s.txt"), atomically: true, encoding: .utf8)
        try "ok".write(to: site.appendingPathComponent("f.txt"), atomically: true, encoding: .utf8)
        try fileManager.createSymbolicLink(at: site.appendingPathComponent("out.txt"), withDestinationURL: outside.appendingPathComponent("s.txt"))
        try fileManager.createSymbolicLink(at: site.appendingPathComponent("in.txt"), withDestinationURL: site.appendingPathComponent("f.txt"))
        let through = root.appendingPathComponent("through")
        try fileManager.createSymbolicLink(at: through, withDestinationURL: real)
        let offline = CYLOfflinePackage(scheme: "cyl-offline-link", directory: through)
        offline.fallsBackToNetwork = false
        let webView = WKWebView(frame: .zero, configuration: cylTestConfiguration())
        func status(_ path: String) -> Int? {
            let task = FakeSchemeTask("cyl-offline-link://h/\(path)")
            offline.webView(webView, start: task)
            return (task.responses.first as? HTTPURLResponse)?.statusCode
        }
        XCTAssertEqual(status("f.txt"), 200, "a file of the package, the folder reached through a link")
        XCTAssertEqual(status("in.txt"), 200, "a link to a file inside the package")
        XCTAssertEqual(status("out.txt"), 404, "a link to a file outside the package")
    }

    // [EN] The MIME type comes from the file a link points to, not from the name of the link: `pic.link` -> `p.png` is served as `image/png`.
    // [CN] MIME 类型取自链接指向的文件，而不是链接的名字：`pic.link` -> `p.png` 以 `image/png` 提供。
    func testTheTypeOfALinkedFileComesFromTheFileNotTheLinkName() throws {
        let fileManager = FileManager.default
        let root = fileManager.temporaryDirectory.appendingPathComponent("cyl-linktype-\(UUID().uuidString)")
        defer { try? fileManager.removeItem(at: root) }
        let site = root.appendingPathComponent("h")
        try fileManager.createDirectory(at: site, withIntermediateDirectories: true)
        try Data([0x89, 0x50, 0x4E, 0x47]).write(to: site.appendingPathComponent("p.png"))
        try fileManager.createSymbolicLink(at: site.appendingPathComponent("pic.link"), withDestinationURL: site.appendingPathComponent("p.png"))
        let offline = CYLOfflinePackage(scheme: "cyl-offline-linktype", directory: root)
        offline.fallsBackToNetwork = false
        let webView = WKWebView(frame: .zero, configuration: cylTestConfiguration())
        let task = FakeSchemeTask("cyl-offline-linktype://h/pic.link")
        offline.webView(webView, start: task)
        let response = task.responses.first as? HTTPURLResponse
        XCTAssertEqual(response?.statusCode, 200)
        XCTAssertEqual(response?.mimeType, "image/png")
    }
}
