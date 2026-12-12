//
//  CYLWebViewTestSupport.swift
//  CYLWebViewControllerTests
//
//  [EN] Shared helpers: a navigation waiter, a JavaScript evaluator, a local HTTP server and a spy URLProtocol.
//  [CN] 公共辅助：导航等待、JavaScript 求值、本地 HTTP 服务与用于观察的 URLProtocol。
//

import WebKit
import XCTest
@testable import CYLWebViewController

/// [EN] Fulfils an expectation when a navigation finishes or fails.
/// [CN] 导航完成或失败时完成 expectation。
final class CYLNavigationWaiter: NSObject, WKNavigationDelegate {
    var expectation: XCTestExpectation?

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        expectation?.fulfill()
        expectation = nil
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        XCTFail("\(error)")
        expectation?.fulfill()
        expectation = nil
    }
}

/// [EN] Starts the WebKit processes once per test run. On a cold simulator of a loaded Mac the first launch took
/// about 2 minutes, longer than any wait of a single test; later web views start in under a second.
/// [CN] 每次测试运行只启动一次 WebKit 进程。在高负载 Mac 的冷启动模拟器上，首次启动约需 2 分钟，
/// 超过单个测试的等待时间；之后的 WebView 不到一秒即可启动。
enum CYLWebKitWarmUp {
    private static var done = false

    private final class Delegate: NSObject, WKNavigationDelegate {
        var finished = false
        var failed = false

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) { finished = true }

        func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
            failed = true
        }

        func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) { failed = true }
    }

    /// [EN] Loads one page over HTTP from a local server, so the WebContent and the networking process are both
    /// running. On a cold simulator the first load of a run can hang (seen locally and on the GitHub runner: the
    /// whole 10 minutes passed while later web views loaded in under a second), so every 20 seconds, or after a
    /// failure, a new web view tries again; 10 minutes at most.
    /// [CN] 通过 HTTP 从本地服务加载一个页面，使 WebContent 与网络进程都已启动。在冷启动的模拟器上，
    /// 一次运行的首次加载可能卡住（本地与 GitHub runner 都出现过：10 分钟耗尽，而之后的 WebView 不到一秒即可加载），
    /// 因此每 20 秒或失败后换一个新的 WebView 重试；最多 10 分钟。
    static func runOnce() {
        guard !done else { return }
        done = true
        let server = CYLLocalHTTPServer()
        guard server.start(), let url = URL(string: "http://127.0.0.1:\(server.port)/page") else { return }
        let delegate = Delegate()
        var webViews: [WKWebView] = []
        let deadline = Date(timeIntervalSinceNow: 600)
        var attemptEnd = Date.distantPast
        while !delegate.finished, deadline.timeIntervalSinceNow > 0 {
            if delegate.failed || attemptEnd.timeIntervalSinceNow <= 0 {
                delegate.failed = false
                attemptEnd = Date(timeIntervalSinceNow: 20)
                let webView = WKWebView(frame: .zero, configuration: WKWebViewConfiguration())
                webView.navigationDelegate = delegate
                webView.load(URLRequest(url: url))
                webViews.append(webView)
            }
            RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.1))
        }
        webViews.forEach { $0.navigationDelegate = nil }
        server.stop()
    }
}

extension XCTestCase {
    func makeWebView() -> CYLWebView {
        CYLWebKitWarmUp.runOnce()
        return CYLWebView(frame: CGRect(x: 0, y: 0, width: 320, height: 480), configuration: WKWebViewConfiguration())
    }

    func loadHTML(_ html: String, baseURL: String, in webView: WKWebView, waiter: CYLNavigationWaiter) {
        waiter.expectation = expectation(description: html)
        webView.navigationDelegate = waiter
        webView.loadHTMLString(html, baseURL: URL(string: baseURL))
        // [EN] The first page load of a test run starts the WebContent process; on a loaded Mac that took over 30 s.
        // [CN] 一次测试运行中的首次页面加载会启动 WebContent 进程；在高负载的 Mac 上曾超过 30 秒。
        waitForExpectations(timeout: 120)
    }

    @discardableResult
    func evaluate(_ script: String, in webView: WKWebView) -> Any? {
        var value: Any?
        let done = expectation(description: script)
        webView.evaluateJavaScript(script) { result, error in
            XCTAssertNil(error, "\(String(describing: error))")
            value = result
            done.fulfill()
        }
        wait(for: [done], timeout: 20)
        return value
    }
}

/// [EN] Takes no request; it only records what WebKit hands to URLProtocol.
/// [CN] 不接管任何请求，只记录 WebKit 交给 URLProtocol 的 URL。
final class CYLSpyURLProtocol: URLProtocol {
    private static let lock = NSLock()
    private static var urls: [String] = []

    static func reset() {
        lock.lock()
        urls.removeAll()
        lock.unlock()
    }

    static var seenURLs: [String] {
        lock.lock()
        defer { lock.unlock() }
        return urls
    }

    static func sawPath(_ path: String) -> Bool {
        lock.lock()
        defer { lock.unlock() }
        return urls.contains { $0.contains(path) }
    }

    override class func canInit(with request: URLRequest) -> Bool {
        lock.lock()
        urls.append(request.url?.absoluteString ?? "")
        lock.unlock()
        return false
    }
}

/// [EN] A small HTTP/1.1 server on 127.0.0.1 (BSD sockets). Routes: /page, /echo, /landing, /r302, /r307.
/// [CN] 127.0.0.1 上的小型 HTTP/1.1 服务（BSD socket）。路由：/page、/echo、/landing、/r302、/r307。
final class CYLLocalHTTPServer {
    private(set) var port: UInt16 = 0
    private var listenSocket: Int32 = -1
    private let lock = NSLock()
    private var recorded: [String] = []

    /// [EN] One entry per request: "METHOD path|body". [CN] 每个请求一条记录："METHOD path|body"。
    var requests: [String] {
        lock.lock()
        defer { lock.unlock() }
        return recorded
    }

    func start() -> Bool {
        listenSocket = socket(AF_INET, SOCK_STREAM, 0)
        guard listenSocket >= 0 else { return false }
        var yes: Int32 = 1
        setsockopt(listenSocket, SOL_SOCKET, SO_REUSEADDR, &yes, socklen_t(MemoryLayout<Int32>.size))
        var address = sockaddr_in()
        address.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
        address.sin_family = sa_family_t(AF_INET)
        address.sin_addr.s_addr = inet_addr("127.0.0.1")
        address.sin_port = 0
        let bound = withUnsafePointer(to: &address) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { bind(listenSocket, $0, socklen_t(MemoryLayout<sockaddr_in>.size)) }
        }
        guard bound == 0, listen(listenSocket, 16) == 0 else {
            close(listenSocket)
            return false
        }
        var length = socklen_t(MemoryLayout<sockaddr_in>.size)
        _ = withUnsafeMutablePointer(to: &address) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { getsockname(listenSocket, $0, &length) }
        }
        port = UInt16(bigEndian: address.sin_port)
        let listening = listenSocket
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            while true {
                let client = accept(listening, nil, nil)
                if client < 0 { break }
                var noSigPipe: Int32 = 1
                setsockopt(client, SOL_SOCKET, SO_NOSIGPIPE, &noSigPipe, socklen_t(MemoryLayout<Int32>.size))
                DispatchQueue.global(qos: .userInitiated).async {
                    self?.serve(client)
                    close(client)
                }
            }
        }
        return true
    }

    func stop() {
        close(listenSocket)
    }

    private func serve(_ client: Int32) {
        var data = Data()
        let separator = Data("\r\n\r\n".utf8)
        var headerEnd: Range<Data.Index>?
        var contentLength = 0
        var buffer = [UInt8](repeating: 0, count: 4096)
        while true {
            if let end = headerEnd, data.count >= end.upperBound + contentLength { break }
            let count = recv(client, &buffer, buffer.count, 0)
            if count <= 0 { break }
            data.append(buffer, count: count)
            if headerEnd == nil, let end = data.range(of: separator) {
                headerEnd = end
                let head = String(decoding: data[..<end.lowerBound], as: UTF8.self)
                for line in head.components(separatedBy: "\r\n") where line.lowercased().hasPrefix("content-length:") {
                    contentLength = Int(line.dropFirst(15).trimmingCharacters(in: .whitespaces)) ?? 0
                }
            }
        }
        guard let end = headerEnd else { return }
        let head = String(decoding: data[..<end.lowerBound], as: UTF8.self)
        let requestLine = (head.components(separatedBy: "\r\n").first ?? "").components(separatedBy: " ")
        guard requestLine.count >= 2 else { return }
        let method = requestLine[0]
        let path = requestLine[1].components(separatedBy: "?").first ?? ""
        let body = String(decoding: data[end.upperBound...], as: UTF8.self)
        lock.lock()
        recorded.append("\(method) \(path)|\(body)")
        lock.unlock()

        var status = "200 OK"
        var extraHeaders = ""
        var responseBody = ""
        switch path {
        case "/page":
            responseBody = "<html><head><title>page</title></head><body>page</body></html>"
        case "/echo":
            responseBody = "echo:\(method):\(body)"
        case "/landing":
            responseBody = "landing:\(method):\(body)"
        case "/r302":
            status = "302 Found"
            extraHeaders = "Location: /landing\r\nSet-Cookie: cyl302=1; Path=/\r\n"
        case "/r307":
            status = "307 Temporary Redirect"
            extraHeaders = "Location: /echo\r\n"
        default:
            status = "404 Not Found"
        }
        let bodyData = Data(responseBody.utf8)
        var response = Data("HTTP/1.1 \(status)\r\nContent-Type: text/html; charset=utf-8\r\nContent-Length: \(bodyData.count)\r\nCache-Control: no-store\r\nConnection: close\r\n\(extraHeaders)\r\n".utf8)
        response.append(bodyData)
        response.withUnsafeBytes { (bytes: UnsafeRawBufferPointer) in
            var sent = 0
            while sent < bytes.count {
                let count = send(client, bytes.baseAddress?.advanced(by: sent), bytes.count - sent, 0)
                if count <= 0 { break }
                sent += count
            }
        }
    }
}
