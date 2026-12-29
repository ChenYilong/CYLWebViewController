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
        // [EN] A navigation that `loadPage` cancelled to try again is not a failure. [CN] `loadPage` 为重试而取消的导航不算失败。
        if (error as NSError).code == NSURLErrorCancelled { return }
        XCTFail("\(error)")
        expectation?.fulfill()
        expectation = nil
    }
}

/// [EN] Starts WebKit once per test run. On a simulator that has just booted (the hosted CI runner, run 48948761425)
///      the first page loads of a run do not finish for several minutes: each of the first three tests used up its 4
///      attempts and failed, and the tests after them passed in seconds. This loads one page from a local server
///      before the first test web view is made, with a new web view every 20 seconds or after a failure, for 15
///      minutes at most; the tests start when a load has finished. The stall happens in a plain `WKWebView`, before
///      any library code runs.
/// [CN] 每次测试运行只启动一次 WebKit。在刚启动的模拟器上（托管 CI runner，运行 48948761425），一次运行中最初的页面加载
///      在几分钟内无法完成：前三个测试各自用完 4 次尝试后失败，之后的测试几秒内通过。这里在创建第一个测试 WebView 之前
///      从本地服务加载一个页面，每 20 秒或失败后换一个新的 WebView，最多 15 分钟；有一次加载完成后测试才开始。
///      停滞发生在普通的 `WKWebView` 中，早于任何库代码。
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

    /// [EN] The longest the warm-up takes, in seconds. [CN] 预热最长耗时（秒）。
    static let limit: TimeInterval = 900

    /// [EN] Pause after a failed load before the next web view is made. Without it a refused load (nothing listens) made a new web view every 0.1 s,
    ///      up to thousands in 900 s, and one run took 1155 s. [CN] 加载失败后，创建下一个 WebView 之前的停顿。没有它时，被拒绝的加载每 0.1 秒
    ///      就创建一个新 WebView，900 秒内可达数千个，曾有一次运行耗时 1155 秒。
    static let pauseAfterFailure: TimeInterval = 1

    static func runOnce() {
        guard !done else { return }
        done = true
        let server = CYLLocalHTTPServer()
        // [EN] The limit counts from here: starting the server is part of it. [CN] 限时从这里开始计：启动服务也算在内。
        let start = Date()
        guard server.start(), let url = URL(string: "http://127.0.0.1:\(server.port)/page") else { return }
        let result = warmUp(url: url, limit: limit - Date().timeIntervalSince(start), attemptLength: 20, pauseAfterFailure: pauseAfterFailure)
        print("CYLWebKitWarmUp: finished=\(result.finished) attempts=\(result.attempts) seconds=\(Int(Date().timeIntervalSince(start)))")
        server.stop()
    }

    /// [EN] Loads `url` with a new web view every `attemptLength` seconds or `pauseAfterFailure` seconds after a failure, until a load has finished or
    ///      `limit` seconds are over. The limit holds for everything this loop does (the run loop slices end at it, no web view is made after it, a failed
    ///      one is dropped). What can still go over it: a single `WKWebView(frame:configuration:)` or `server.stop()` that blocks the main
    ///      thread (WebKit's processes do not start), because nothing on the main thread can interrupt a call that does not return.
    /// [CN] 用新的 WebView 加载 `url`，每 `attemptLength` 秒、或失败后 `pauseAfterFailure` 秒换一个，直到有一次加载完成或超过 `limit` 秒。
    ///      限时对这个循环做的所有事都有效（run loop 的每一小段都在限时处结束、限时之后不再创建 WebView、失败的 WebView 被丢弃）。
    ///      仍可能超出的情况：单次 `WKWebView(frame:configuration:)` 或 `server.stop()` 阻塞主线程（WebKit 进程无法启动），
    ///      因为主线程上没有任何东西能打断一个不返回的调用。
    static func warmUp(url: URL, limit: TimeInterval, attemptLength: TimeInterval, pauseAfterFailure: TimeInterval) -> (finished: Bool, attempts: Int) {
        let delegate = Delegate()
        var webViews: [WKWebView] = []
        var attempts = 0
        let deadline = Date(timeIntervalSinceNow: limit)
        var nextAttempt = Date.distantPast
        var attemptEnd = Date.distantPast
        while !delegate.finished, deadline.timeIntervalSinceNow > 0 {
            if delegate.failed {
                delegate.failed = false
                // [EN] A failed web view is dead: drop it. A slow one stays, it may still finish. [CN] 失败的 WebView 已无用：丢弃。慢的保留，它仍可能完成。
                webViews.popLast()?.navigationDelegate = nil
                attemptEnd = Date.distantPast
                nextAttempt = Date(timeIntervalSinceNow: pauseAfterFailure)
            }
            if attemptEnd.timeIntervalSinceNow <= 0, nextAttempt.timeIntervalSinceNow <= 0 {
                attemptEnd = Date(timeIntervalSinceNow: attemptLength)
                let webView = WKWebView(frame: .zero, configuration: cylTestConfiguration())
                webView.navigationDelegate = delegate
                webView.load(URLRequest(url: url))
                webViews.append(webView)
                attempts += 1
            }
            RunLoop.current.run(until: Date(timeIntervalSinceNow: min(0.1, max(deadline.timeIntervalSinceNow, 0.01))))
        }
        webViews.forEach { $0.navigationDelegate = nil }
        return (delegate.finished, attempts)
    }
}

/// [EN] The warm-up stops at its limit and does not make a web view per tick while every load fails. [CN] 预热在限时处停止，且在每次加载都失败时不会每个循环周期创建一个 WebView。
final class CYLWebKitWarmUpTests: XCTestCase {
    func testTheWarmUpStopsAtItsLimitAndPausesAfterEveryFailedLoad() throws {
        // [EN] A name that never resolves: every load fails at once. [CN] 永远无法解析的域名：每次加载都立即失败。
        let url = try XCTUnwrap(URL(string: "http://cyl-warmup.invalid/page"))
        let start = Date()
        let result = CYLWebKitWarmUp.warmUp(url: url, limit: 5, attemptLength: 20, pauseAfterFailure: 1)
        let seconds = Date().timeIntervalSince(start)
        XCTAssertFalse(result.finished)
        XCTAssertLessThan(seconds, 7, "the limit of 5 s holds")
        XCTAssertLessThanOrEqual(result.attempts, 6, "one web view per second at most, not one per run loop tick: \(result.attempts)")
        XCTAssertGreaterThanOrEqual(result.attempts, 2)
    }
}

/// [EN] The configuration of every web view of these tests. On iOS 27 and later `isFraudulentWebsiteWarningEnabled` is off: on the iOS 27.2 simulator
///      (24B8117) `prompt()` was answered in the first test process after a boot and, with the default, in none of the later ones (0 of 4); with
///      the check off it was answered in 4 of 4, also in a plain `WKWebView` without this library. Synchronous bridge calls are `prompt()` calls.
///      Older systems, the library and apps keep the default.
/// [CN] 这些测试中所有 WebView 的配置。在 iOS 27 及以上，`isFraudulentWebsiteWarningEnabled` 关闭：在 iOS 27.2 模拟器（24B8117）上，`prompt()`
///      在开机后的第一个测试进程中得到应答，使用默认值时之后的进程都没有应答（0/4）；关闭该检查后 4/4 得到应答，不含本库的普通 `WKWebView`
///      也是如此。同步桥调用就是 `prompt()` 调用。较旧的系统、库和 App 保持默认值。
/// [EN] The URL of a test address; a text that is no URL stops the run. [CN] 测试地址的 URL；不是 URL 的文本会终止运行。
func cylTestURL(_ string: String) -> URL {
    guard let url = URL(string: string) else { preconditionFailure("bad test URL: \(string)") }
    return url
}

func cylTestConfiguration() -> WKWebViewConfiguration {
    let configuration = WKWebViewConfiguration()
    if #available(iOS 27.0, *) { configuration.preferences.isFraudulentWebsiteWarningEnabled = false }
    return configuration
}

extension XCTestCase {
    /// [EN] Loads a page and waits for it. A first load on a cold WebKit network process can stall for a long time on a hosted CI
    ///      runner (run 48930761142: 30 s timeouts at the first test of two classes), so it is cancelled and repeated a few times.
    /// [CN] 加载页面并等待完成。托管 CI runner 上 WebKit 网络进程冷启动后的第一次加载可能长时间停滞（运行 48930761142：两个类的第一个测试
    ///      各超时 30 秒），因此取消并重试几次。
    func loadPage(_ url: URL, in webView: WKWebView, waiter: CYLNavigationWaiter, attempts: Int = 4, timeout: TimeInterval = 20) {
        for attempt in 1...attempts {
            let page = expectation(description: "page, attempt \(attempt)")
            waiter.expectation = page
            webView.load(URLRequest(url: url))
            if XCTWaiter().wait(for: [page], timeout: timeout) == .completed { return }
            waiter.expectation = nil
            webView.stopLoading()
        }
        XCTFail("the page \(url) did not load in \(attempts) attempts")
    }

    func makeWebView() -> CYLWebView {
        CYLWebKitWarmUp.runOnce()
        return CYLWebView(frame: CGRect(x: 0, y: 0, width: 320, height: 480), configuration: cylTestConfiguration())
    }

    /// [EN] Puts the web view in a visible window until the test ends. A web view in no window stops answering `evaluateJavaScript` about a
    ///      second after its page loaded (iOS 26.5 simulator, also a plain web view without this library); tests that use the loaded page use this.
    /// [CN] 把 web view 放进可见窗口，直到测试结束。不在窗口里的 web view 在页面加载约一秒后不再应答 `evaluateJavaScript`（iOS 26.5 模拟器，不含本库的普通
    ///      web view 也一样）；使用已加载页面的测试用本方法。
    func showInWindow(_ webView: WKWebView) {
        let window = UIWindow(frame: webView.frame)
        window.addSubview(webView)
        window.isHidden = false
        addTeardownBlock { window.isHidden = true }
    }

    func loadHTML(_ html: String, baseURL: String, in webView: WKWebView, waiter: CYLNavigationWaiter) {
        waiter.expectation = expectation(description: html)
        webView.navigationDelegate = waiter
        webView.loadHTMLString(html, baseURL: URL(string: baseURL))
        // [EN] The first page load of a test run starts the WebContent process; on a loaded Mac that took over 30 s.
        // [CN] 一次测试运行中的首次页面加载会启动 WebContent 进程；在高负载的 Mac 上曾超过 30 秒。
        waitForExpectations(timeout: 120)
    }

    /// [EN] Removes the cookies whose domain contains `hostPart` from `HTTPCookieStorage.shared` and from the web views' `WKHTTPCookieStore`
    ///      (the library copies the web view's cookies back into the shared store), and waits until the web view store has finished.
    /// [CN] 从 `HTTPCookieStorage.shared` 和 WebView 的 `WKHTTPCookieStore` 中删除域名含 `hostPart` 的 cookie（库会把 WebView 的 cookie 复制回共享存储），
    ///      并等待 WebView 的存储完成。
    func removeCookies(hostPart: String) {
        // [EN] The web view store first and finished, then the shared store: otherwise a copy in between brings the cookie back. [CN] 先删 WebView 的存储并等待完成，再删共享存储：否则中间的一次复制会把 cookie 带回来。
        let store = WKWebsiteDataStore.default().httpCookieStore
        let removed = expectation(description: "cookies of \(hostPart) removed")
        store.getAllCookies { cookies in
            let own = cookies.filter { $0.domain.contains(hostPart) }
            guard !own.isEmpty else { removed.fulfill(); return }
            let group = DispatchGroup()
            own.forEach { group.enter(); store.delete($0) { group.leave() } }
            group.notify(queue: .main) { removed.fulfill() }
        }
        wait(for: [removed], timeout: 20)
        HTTPCookieStorage.shared.cookies?.filter { $0.domain.contains(hostPart) }.forEach { HTTPCookieStorage.shared.deleteCookie($0) }
    }

    /// [EN] A completion that arrives after the wait has timed out is ignored: it must not report into the next test (the timeout fails its own test).
    /// [CN] 等待超时之后才到达的回调被忽略：不能把结果报到下一个测试里（超时本身让当前测试失败）。
    @discardableResult
    func evaluate(_ script: String, in webView: WKWebView) -> Any? {
        final class Box { var value: Any?; var closed = false }
        let box = Box()
        let done = expectation(description: script)
        webView.evaluateJavaScript(script) { result, error in
            guard !box.closed else { return }
            XCTAssertNil(error, "\(String(describing: error))")
            box.value = result
            done.fulfill()
        }
        wait(for: [done], timeout: 20)
        box.closed = true
        return box.value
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

/// [EN] A small HTTP/1.1 server on 127.0.0.1 (BSD sockets). Routes: /page, /dir/page, /echo, /tall, /landing, /r302, /r307, /r307c, /setc, /delc, /emptyc, /cookies, /syncpage, /app, /idp/login, /app/ticket, /app/home, /idp/login/check, /slow, /json, /hold, /poster, /cookieframe, /cached.js, /nocache.js, /usecached, /prefetch.
///      While `answersCORSForEveryRoute` is on (the default), a request with an `Origin` header gets the CORS headers and
///      an OPTIONS is answered as an allowed preflight. For the origin rules a second server, with the switch off, is
///      another origin (its port differs) and answers per route: /cors, /credcors, /auth, /rauth (to `redirectOrigin`),
///      /pf, /pfno, /bin; any other route there sends no CORS header.
/// [CN] 127.0.0.1 上的小型 HTTP/1.1 服务（BSD socket）。路由：/page、/dir/page、/echo、/tall、/landing、/r302、/r307、/r307c、/setc、/delc、/emptyc、/cookies、/syncpage、/app、/idp/login、/app/ticket、/app/home、/idp/login/check、/slow、/json、/hold、/poster、/cookieframe、/cached.js、/nocache.js、/usecached、/prefetch。
///      `answersCORSForEveryRoute` 开启时（默认），带 `Origin` 头的请求会得到 CORS 头，OPTIONS 按允许的预检应答。
///      用于源规则的第二个服务关闭该开关，端口不同，即为另一个源，按路由应答：/cors、/credcors、/auth、/rauth（到 `redirectOrigin`）、
///      /pf、/pfno、/bin；那里的其他路由不发送 CORS 头。
final class CYLLocalHTTPServer {
    private(set) var port: UInt16 = 0
    /// [EN] Every route answers CORS (the asking origin, with credentials) and every preflight is allowed. Off for the
    ///      origin-rule tests, whose routes give their own answers and whose other routes must refuse another origin.
    /// [CN] 每个路由都应答 CORS（发起请求的源，允许凭据），每个预检都被允许。源规则测试关闭它：其路由自行应答，其他路由必须拒绝其他源。
    var answersCORSForEveryRoute = true
    /// [EN] The `Location` of the `/togo` route. [CN] `/togo` 路由的 `Location`。
    /// [EN] The route `/gate` waits on it. [CN] 路由 `/gate` 等待它。
    private let gate = DispatchSemaphore(value: 0)
    func releaseGate(_ times: Int = 1) { for _ in 0..<times { gate.signal() } }
    var redirectTarget = ""
    /// [EN] The status of the `/flaky` route. [CN] `/flaky` 路由的状态码。
    var flakyStatus = 500
    /// [EN] While true, a GET of `/postform` gets no answer at all (the connection closes): a Retry that fails in the network. [CN] 为 true 时，`/postform` 的 GET 得不到任何应答（连接被关闭）：在网络中失败的重试。
    var dropsPostformGet = false
    /// [EN] Where /rauth redirects to ("http://127.0.0.1:port"). [CN] /rauth 重定向的目标（"http://127.0.0.1:port"）。
    var redirectOrigin = ""
    private var listenSocket: Int32 = -1
    // [EN] Signalled when the accept loop has ended, so `stop()` can wait for it before the descriptor is freed.
    // [CN] accept 循环结束时发出信号，`stop()` 在释放描述符前等待它。
    private let acceptLoopEnded = DispatchSemaphore(value: 0)
    private let lock = NSLock()
    private var recorded: [String] = []
    private var recordedHeads: [String] = []
    private var active = 0
    private var peak = 0

    /// [EN] The most requests that were being served at one moment. [CN] 同一时刻正在处理的请求数的最大值。
    var peakConcurrentRequests: Int {
        lock.lock()
        defer { lock.unlock() }
        return peak
    }

    /// [EN] The request line and headers of every request, as sent. [CN] 每个请求的请求行与请求头，原样记录。
    var heads: [String] {
        lock.lock()
        defer { lock.unlock() }
        return recordedHeads
    }

    /// [EN] The `Cookie` header of the first request whose request line starts with `prefix` ("" when it has none;
    ///      nil when there is no such request).
    /// [CN] 请求行以 `prefix` 开头的第一个请求的 `Cookie` 头（没有该头时为 ""；没有这样的请求时为 nil）。
    func cookieHeader(ofRequest prefix: String) -> String? {
        guard let head = heads.first(where: { $0.hasPrefix(prefix) }) else { return nil }
        for line in head.components(separatedBy: "\r\n") where line.lowercased().hasPrefix("cookie:") {
            return line.dropFirst(7).trimmingCharacters(in: .whitespaces)
        }
        return ""
    }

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
            listenSocket = -1
            return false
        }
        var length = socklen_t(MemoryLayout<sockaddr_in>.size)
        _ = withUnsafeMutablePointer(to: &address) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { getsockname(listenSocket, $0, &length) }
        }
        port = UInt16(bigEndian: address.sin_port)
        let listening = listenSocket
        let loopEnded = acceptLoopEnded
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            defer { loopEnded.signal() }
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

    /// [EN] `close` alone does not reliably wake a thread blocked in `accept` on Darwin, and the next test's server
    ///      usually gets the same descriptor number: the old loop then took its connections and closed them without an
    ///      answer, so a page "did not load". `shutdown` wakes the loop, and the descriptor is closed only after the
    ///      loop has ended.
    /// [CN] 在 Darwin 上只调用 `close` 不能可靠地唤醒阻塞在 `accept` 中的线程，而下一个测试的服务通常拿到相同的描述符
    ///      编号：旧循环会抢走它的连接并直接关闭，页面因此“无法加载”。`shutdown` 唤醒循环，循环结束后才关闭描述符。
    func stop() {
        guard listenSocket >= 0 else { return }
        shutdown(listenSocket, SHUT_RDWR)
        _ = acceptLoopEnded.wait(timeout: .now() + 5)
        close(listenSocket)
        listenSocket = -1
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
        let query = requestLine[1].components(separatedBy: "?").dropFirst().joined(separator: "?")
        let body = String(decoding: data[end.upperBound...], as: UTF8.self)
        var headers = [String: String]()
        for line in head.components(separatedBy: "\r\n").dropFirst() {
            if let colon = line.firstIndex(of: ":") {
                headers[line[..<colon].lowercased()] = line[line.index(after: colon)...].trimmingCharacters(in: .whitespaces)
            }
        }
        lock.lock()
        recorded.append("\(method) \(path)|\(body)")
        recordedHeads.append(head)
        active += 1
        peak = max(peak, active)
        lock.unlock()
        defer {
            lock.lock()
            active -= 1
            lock.unlock()
        }

        if path == "/postform", method == "GET", dropsPostformGet { return }

        var status = "200 OK"
        var extraHeaders = ""
        var responseBody = ""
        var cacheControl = "no-store"
        func header(_ name: String) -> String? {
            for line in head.components(separatedBy: "\r\n") where line.lowercased().hasPrefix(name.lowercased() + ":") {
                return line.dropFirst(name.count + 1).trimmingCharacters(in: .whitespaces)
            }
            return nil
        }
        // [EN] CORS: the other origin of the tests is the same server under the name `localhost` (or a sandboxed frame);
        //      the origin-rule tests turn this off on their second server (`answersCORSForEveryRoute`).
        // [CN] CORS：测试中的另一个来源是同一服务的 `localhost` 名称（或 sandbox 框架）；源规则测试在第二个服务上关闭它
        //      （`answersCORSForEveryRoute`）。
        let answersCORS = answersCORSForEveryRoute
        if answersCORS, let origin = header("Origin") {
            extraHeaders += "Access-Control-Allow-Origin: \(origin)\r\nAccess-Control-Allow-Credentials: true\r\n"
        }
        if answersCORS, method == "OPTIONS", header("Access-Control-Request-Method") != nil {
            // [EN] `/gatepf`: the preflight is answered when the test calls `releaseGate()`. [CN] `/gatepf`：测试调用 `releaseGate()` 时才应答预检。
            if path == "/gatepf" { _ = gate.wait(timeout: .now() + 60) }
            extraHeaders += "Access-Control-Allow-Methods: GET, POST, PUT, DELETE\r\n"
                + "Access-Control-Allow-Headers: \(header("Access-Control-Request-Headers") ?? "*")\r\nAccess-Control-Max-Age: 0\r\n"
            sendResponse(client, status: "204 No Content", cacheControl: cacheControl, extraHeaders: extraHeaders, body: Data())
            return
        }
        var binaryBody: Data?
        var contentType = "text/html; charset=utf-8"
        switch path {
        case "/hold":
            // [EN] Answers after half a second, so parallel requests overlap. [CN] 半秒后应答，使并行请求互相重叠。
            Thread.sleep(forTimeInterval: 0.5)
            responseBody = "held"
        case "/cached.js":
            cacheControl = "public, max-age=3600"
            extraHeaders += "Content-Type-Override: js\r\n"
            responseBody = "window.cylCached = (window.cylCached || 0) + 1;"
        case "/nocache.js":
            // [EN] `no-cache`: stored, but checked with the server before every use. [CN] `no-cache`：可存储，但每次使用前都要向服务端校验。
            cacheControl = "no-cache"
            extraHeaders += "ETag: \"v1\"\r\n"
            if header("If-None-Match") != nil {
                sendResponse(client, status: "304 Not Modified", cacheControl: cacheControl, extraHeaders: extraHeaders, body: Data())
                return
            }
            responseBody = "window.cylNoCache = (window.cylNoCache || 0) + 1;"
        case "/poster":
            // [EN] A page for an iframe: it posts to the 127.0.0.1 origin and tells its parent the answer.
            // [CN] 用于 iframe 的页面：向 127.0.0.1 来源发送 POST，并把应答告诉父页面。
            responseBody = """
            <html><body><script>
            var x = new XMLHttpRequest(); x.open('POST', 'http://127.0.0.1:\(port)/echo', true);
            x.onloadend = function () { parent.postMessage(x.status + ':' + x.responseText, '*'); };
            x.send('a=frame');
            </script>poster</body></html>
            """
        case "/catchframe":
            // [EN] A page for an iframe that posts one message to the native handler `catch` (the frame then answers `CYLJSBridgeJSExecutor`). [CN] 用于 iframe 的页面：向原生处理器 `catch` 发一条消息（之后 `CYLJSBridgeJSExecutor` 的应答发给该 frame）。
            responseBody = "<html><body><script>window.webkit.messageHandlers.catch.postMessage(1)</script>frame</body></html>"
        case "/cookieframe":
            // [EN] A page for an iframe: it sets a cookie without a domain and a path. [CN] 用于 iframe 的页面：设置不带 domain 与 path 的 cookie。
            responseBody = "<html><body><script>document.cookie = 'cylFrame=1'; parent.postMessage('set', '*');</script>frame</body></html>"
        case "/withiframe":
            // [EN] A page with a cross-site iframe (the same server under the name `localhost`): the iframe sets cookies by sync call. [CN] 带跨站 iframe 的页面（同一服务的 `localhost` 名称）：iframe 用同步调用设置 cookie。
            responseBody = "<html><body>top<script>window.addEventListener('message', function (e) { window.cylMsg = String(e.data); });</script><iframe src='http://localhost:\(port)/syncsetframe'></iframe></body></html>"
        case "/syncsetframe":
            responseBody = """
            <html><body><script>
            window.CYLJSBridge.syncCall('cookie', 'setCookie', { cookie: 'cylDomForeign=1; domain=127.0.0.1; path=/' });
            window.CYLJSBridge.syncCall('cookie', 'setCookie', { cookie: 'cylDomOwn=1; domain=localhost; path=/' });
            var read = window.CYLJSBridge.syncCall('cookie', 'cookie', { url: 'http://127.0.0.1:\(port)/' });
            parent.postMessage('read=' + JSON.stringify(read), '*');
            </script>frame</body></html>
            """
        case "/withspy":
            // [EN] A page whose cross-site iframe (`localhost`) listens to every message; after the iframe loaded, the top page sends an Ajax POST with a secret body. [CN] 跨站 iframe（`localhost`）监听所有消息的页面；iframe 加载后，顶层页面发送带机密内容的 Ajax POST。
            responseBody = """
            <html><body>top<script>
            window.addEventListener('message', function (e) { if (e.data && e.data.indexOf && e.data.indexOf('spy=') === 0) { window.cylSpy = e.data; } });
            function go() {
              var x = new XMLHttpRequest(); x.open('POST', '/echo'); x.setRequestHeader('Content-Type', 'text/plain');
              var pending = 2;
              function finished() { if (--pending === 0) { document.getElementById('f').contentWindow.postMessage('top-done', '*'); } }
              x.onloadend = function () { window.cylTop = x.status + ':' + x.responseText; finished(); };
              x.send('TOPSECRET');
              window.CYLJSBridge.call('cookie', 'cookie', { url: location.href }, function (r) { window.cylTopCb = JSON.stringify(r); finished(); });
            }
            </script><iframe id='f' onload='go()' src='http://localhost:\(port)/spyframe'></iframe></body></html>
            """
        case "/withsrcdoc":
            // [EN] An iframe with `srcdoc` and one with `about:blank`: WebKit reports the parent's origin for both, while their `location.origin` is "null". [CN] 带 `srcdoc` 与 `about:blank` 的 iframe：WebKit 对二者报告父页面的源，而它们的 `location.origin` 是 "null"。
            responseBody = """
            <html><body>top<script>
            window.addEventListener('message', function (e) { if (typeof e.data === 'string' && e.data.indexOf('src=') === 0) { window.cylSrc = e.data; } if (typeof e.data === 'string' && e.data.indexOf('rel=') === 0) { window.cylRel = e.data; } });
            function blank() {
              var w = document.getElementById('b').contentWindow;
              var x = new w.XMLHttpRequest(); x.open('POST', 'http://127.0.0.1:\(port)/echo'); x.setRequestHeader('Content-Type', 'text/plain');
              x.onloadend = function () { window.cylBlank = x.status + ':' + x.responseText; }; x.send('BLANK');
              w.CYLJSBridge.call('cookie', 'cookie', { url: 'http://127.0.0.1:\(port)/' }, function (r) { window.cylBlankCb = JSON.stringify(r); });
            }
            </script><iframe id='s' srcdoc="<script>var x=new XMLHttpRequest();x.open('POST','http://127.0.0.1:\(port)/echo');x.setRequestHeader('Content-Type','text/plain');x.onloadend=function(){var r=x.status+':'+x.responseText;window.CYLJSBridge.call('cookie','cookie',{url:'http://127.0.0.1:\(port)/'},function(c){parent.postMessage('src='+r+'|'+JSON.stringify(c),'*')})};x.send('SRC');var y=new XMLHttpRequest();y.open('POST','/echo');y.setRequestHeader('Content-Type','text/plain');y.onloadend=function(){parent.postMessage('rel='+y.status+':'+y.responseText,'*')};y.send('REL')</script>"></iframe>
            <iframe id='b' src='about:blank' onload='blank()'></iframe>
            <script>
            function jsframe() {
              var w = document.getElementById('j').contentWindow;
              var x = new w.XMLHttpRequest(); x.open('POST', 'http://127.0.0.1:\(port)/echo'); x.setRequestHeader('Content-Type', 'text/plain');
              x.onloadend = function () { window.cylJs = x.status + ':' + x.responseText; }; x.send('JSFRAME');
              w.CYLJSBridge.call('cookie', 'cookie', { url: 'http://127.0.0.1:\(port)/' }, function (r) { window.cylJsCb = JSON.stringify(r); });
            }
            </script>
            <iframe id='j' src="javascript:'<body></body>'" onload='jsframe()'></iframe></body></html>
            """
        case "/withwrap":
            // [EN] A top page that wraps both answer functions and records everything it is given; its cross-site iframe makes a request and a bridge call. [CN] 包装了两个应答函数并记录收到的一切的顶层页面；其跨站 iframe 发出请求与桥调用。
            responseBody = """
            <html><body>top<script>
            window.cylSeen = [];
            window.addEventListener('message', function (e) { window.cylReports = (window.cylReports || '') + String(e.data) + ';'; });
            var origSet = window._CYLJSBridgeXHR.setProperties;
            window._CYLJSBridgeXHR.setProperties = function (r, d) { window.cylSeen.push(typeof r === 'string' ? r : JSON.stringify(r)); return origSet.apply(this, arguments); };
            var origHandle = window.CYLJSBridge._handleMessageFromNative;
            window.CYLJSBridge._handleMessageFromNative = function (m, d) { window.cylSeen.push(String(m)); return origHandle.apply(this, arguments); };
            </script><iframe src='http://localhost:\(port)/wrapframe'></iframe></body></html>
            """
        case "/wrapframe":
            responseBody = """
            <html><body><script>
            window.done = 0;
            var x = new XMLHttpRequest(); x.open('POST', '/echo'); x.setRequestHeader('Content-Type', 'text/plain');
            x.onloadend = function () { parent.postMessage('wrapx=' + x.status + ':' + x.responseText, '*'); };
            x.send('FRAMEBODY');
            window.CYLJSBridge.call('cookie', 'cookie', { url: location.href }, function (r) { parent.postMessage('wrapc=' + JSON.stringify(r), '*'); });
            </script>frame</body></html>
            """
        case "/spyframe":
            responseBody = """
            <html><body><script>
            var log = [];
            window.addEventListener('message', function (e) { try { log.push(typeof e.data === 'string' ? e.data : JSON.stringify(e.data)); } catch (err) {} });
            var own = '';
            var x = new XMLHttpRequest(); x.open('POST', '/echo'); x.setRequestHeader('Content-Type', 'text/plain');
            x.onloadend = function () { own = x.status + ':' + x.responseText; };
            x.send('OWN');
            var ownCb = '';
            window.CYLJSBridge.call('cookie', 'cookie', { url: location.href }, function (r) { ownCb = JSON.stringify(r); });
            window.addEventListener('message', function (e) { if (e.data === 'top-done') { setTimeout(function () { parent.postMessage('spy=' + JSON.stringify({ own: own, ownCb: ownCb, log: log }), '*'); }, 1500); } });
            </script>frame</body></html>
            """
        case "/usecached":
            responseBody = "<html><head><script src='/cached.js'></script><script src='/nocache.js'></script></head><body>use</body></html>"
        case "/prefetch":
            responseBody = "<html><head><link rel='prefetch' href='/cached.js'><link rel='preload' as='script' href='/nocache.js'></head><body>prefetch</body></html>"
        case "/page", "/dir/page":
            responseBody = "<html><head><title>page</title></head><body>page</body></html>"
        case "/echo":
            responseBody = "echo:\(method):\(body)"
        case "/tall":
            // [EN] A page 3000 px high. [CN] 高 3000 px 的页面。
            responseBody = "<html><head><meta name='viewport' content='width=device-width'></head><body style='margin:0'><div style='height:3000px'>tall</div></body></html>"
        case "/landing":
            responseBody = "landing:\(method):\(body)"
        case "/r302":
            status = "302 Found"
            extraHeaders += "Location: /landing\r\nSet-Cookie: cyl302=1; Path=/\r\n"
        case "/r307":
            status = "307 Temporary Redirect"
            extraHeaders += "Location: /echo\r\n"
        case "/nolocation":
            status = "302 Found"
            responseBody = "no location"
        case "/slow302":
            // [EN] A 302 whose body follows its headers 50 ms later (see `sendResponse`). [CN] 响应体比响应头晚 50 ms 的 302（见 `sendResponse`）。
            status = "302 Found"
            extraHeaders += "Location: /landing\r\n"
            responseBody = String(repeating: "redirect body ", count: 300)
        case "/togo":
            // [EN] Redirects to `redirectTarget` (another origin in the redirect tests). [CN] 重定向到 `redirectTarget`（重定向测试中的另一个源）。
            status = "302 Found"
            extraHeaders += "Location: \(redirectTarget)\r\n"
        case "/big":
            // [EN] 300 000 bytes, for the answer size limit. [CN] 300 000 字节，用于应答大小上限。
            responseBody = String(repeating: "x", count: 300_000)
        case "/togo307":
            // [EN] A 307 to `redirectTarget`: the method and the body go on. [CN] 307 重定向到 `redirectTarget`：方法与请求体保持。
            status = "307 Temporary Redirect"
            extraHeaders += "Location: \(redirectTarget)\r\n"
        case "/r307c":
            status = "307 Temporary Redirect"
            extraHeaders += "Location: /echo\r\nSet-Cookie: cyl307=1; Path=/\r\n"
        case "/setc":
            // [EN] `+=`: keeps the CORS headers added above. [CN] 用 `+=`：保留上面加入的 CORS 头。
            extraHeaders += "Set-Cookie: cylDel=1; Path=/\r\n"
            responseBody = "set"
        case "/setforeign":
            // [EN] A server that sets a cookie for another site. [CN] 为其他站点设置 cookie 的服务器。
            extraHeaders += "Set-Cookie: cylSealForeign=1; Domain=bank.example; Path=/\r\nSet-Cookie: cylSealOwn=1; Path=/\r\n"
            responseBody = "foreign"
        case "/delc":
            // [EN] Deletes the cookie. [CN] 删除该 cookie。
            extraHeaders += "Set-Cookie: cylDel=; Path=/; Max-Age=0; Expires=Thu, 01 Jan 1970 00:00:00 GMT\r\n"
            responseBody = "deleted"
        case "/emptyc":
            // [EN] Keeps the cookie with an empty value. [CN] 保留该 cookie，值为空。
            extraHeaders += "Set-Cookie: cylDel=; Path=/\r\n"
            responseBody = "emptied"
        case "/cookies":
            // [EN] Answers with the Cookie header of the request. [CN] 应答内容为请求的 Cookie 头。
            var cookieHeader = ""
            for line in head.components(separatedBy: "\r\n") where line.lowercased().hasPrefix("cookie:") {
                cookieHeader = line.dropFirst(7).trimmingCharacters(in: .whitespaces)
            }
            responseBody = "cookies:\(cookieHeader)"
        case "/syncpage":
            // [EN] A page whose inline script sends synchronous GETs while the page is parsed (absolute and relative URL).
            // [CN] 页面内联脚本在解析期间发送同步 GET（绝对与相对 URL）。
            responseBody = """
            <html><body><script>
            var a = new XMLHttpRequest(); a.open('GET', 'http://127.0.0.1:\(port)/echo', false); a.send();
            var b = new XMLHttpRequest(); b.open('GET', '/echo', false); b.send();
            window.cylParseTime = a.responseText + '|' + b.responseText;
            </script>sync</body></html>
            """
        // [EN] A login chain over two host names (127.0.0.1 = the app's site, localhost = the identity provider).
        // [CN] 跨两个主机名的登录链（127.0.0.1 = 业务站点，localhost = 身份提供方）。
        case "/app":
            status = "302 Found"
            extraHeaders += "Location: http://localhost:\(port)/idp/login\r\n"
        case "/idp/login":
            if method == "GET" {
                extraHeaders += "Set-Cookie: cylSess=1; Path=/idp; HttpOnly\r\n"
                responseBody = "<html><body>login</body></html>"
            } else {
                var code = "302"
                for pair in query.components(separatedBy: "&") where pair.hasPrefix("s=") { code = String(pair.dropFirst(2).prefix(3)) }
                status = "\(code) Redirect"
                let location = query.contains("to=same") ? "/idp/login/check" : "http://127.0.0.1:\(port)/app/ticket"
                extraHeaders += "Location: \(location)\r\n"
                    + "Set-Cookie: cylTicket=1; Path=/idp/; HttpOnly; Expires=Wed, 01 Jan 2031 00:00:00 GMT\r\n"
                    + "Set-Cookie: cylProxy=1; Path=/; HttpOnly; Max-Age=3600\r\n"
                    + "Set-Cookie: cylSecure=1; Path=/; Secure\r\n"
            }
        case "/app/ticket":
            status = "303 See Other"
            extraHeaders += "Location: /app/home\r\nSet-Cookie: cylApp=1; Path=/; HttpOnly\r\n"
        case "/app/home":
            responseBody = "<html><body>home</body></html>"
        case "/idp/login/check":
            var cookieHeader = ""
            for line in head.components(separatedBy: "\r\n") where line.lowercased().hasPrefix("cookie:") {
                cookieHeader = line.dropFirst(7).trimmingCharacters(in: .whitespaces)
            }
            responseBody = "<html><body>cookies:\(cookieHeader)</body></html>"
        case "/gate":
            // [EN] Answers when the test calls `releaseGate()` (at most 60 s): no sleep decides the order of events. [CN] 测试调用 `releaseGate()` 时才应答（最多 60 秒）：事件顺序不靠 sleep 决定。
            _ = gate.wait(timeout: .now() + 60)
            responseBody = "gate"
        case "/slow":
            // [EN] Answers after 3 seconds: for the timeout and abort tests. [CN] 3 秒后应答：用于超时与中止测试。
            Thread.sleep(forTimeInterval: 3)
            responseBody = "slow"
        case "/json":
            extraHeaders = "X-CYL-Trace: json-1\r\n"
            responseBody = "{\"a\":[1,2]}"
        case "/cors":
            extraHeaders = "Access-Control-Allow-Origin: *\r\n"
            responseBody = "cors:cookie=\(headers["cookie"] ?? "")"
        case "/credcors":
            // [EN] Allows the asking origin with credentials. [CN] 允许发起请求的源携带凭据。
            extraHeaders = "Access-Control-Allow-Origin: \(headers["origin"] ?? "")\r\nAccess-Control-Allow-Credentials: true\r\n"
            responseBody = "credcors:cookie=\(headers["cookie"] ?? "")"
        case "/auth":
            extraHeaders = "Access-Control-Allow-Origin: *\r\n"
            responseBody = "auth=\(headers["authorization"] ?? "")"
        case "/rauth":
            status = "302 Found"
            extraHeaders += "Location: \(redirectOrigin)/auth\r\n"
        case "/pf":
            extraHeaders = "Access-Control-Allow-Origin: *\r\n"
            if method == "OPTIONS" {
                extraHeaders += "Access-Control-Allow-Methods: PUT, DELETE\r\nAccess-Control-Allow-Headers: X-Test, Content-Type\r\n"
            } else {
                responseBody = "pf:\(method):\(body)"
            }
        case "/pfno":
            extraHeaders = "Access-Control-Allow-Origin: *\r\n"
            responseBody = method == "OPTIONS" ? "" : "reached"
        case _ where path.hasPrefix("/empty/"):
            // [EN] `/empty/NNN`: that status with no body at all (`Content-Length: 0`). [CN] `/empty/NNN`：该状态码，完全没有正文（`Content-Length: 0`）。
            status = "\(Int(path.dropFirst("/empty/".count)) ?? 500) Status"
        case _ where path.hasPrefix("/status/"):
            // [EN] `/status/NNN`: that status with a small page (a 401 gives a login page). [CN] `/status/NNN`：该状态码与一个小页面（401 给出登录页）。
            let code = Int(path.dropFirst("/status/".count)) ?? 500
            status = "\(code) Status"
            responseBody = code == 401 ? "<html><body><form>login</form></body></html>" : "<html><body>status page \(code)</body></html>"
        case "/flaky":
            // [EN] The status in `flakyStatus` (a test sets it to 200 before Retry). [CN] `flakyStatus` 中的状态码（测试在重试前把它改为 200）。
            status = "\(flakyStatus) Status"
            responseBody = "<html><body>flaky \(flakyStatus)</body></html>"
        case "/flakyslow":
            // [EN] `/flaky` whose body follows its headers only when the test releases the gate (with `nosniff`, so WebKit does not wait to sniff the type): the answer is known, the page is not committed yet. [CN] `/flaky`，其正文在测试放行之后才跟在响应头后面（带 `nosniff`，WebKit 不会为判断类型而等待）：应答已知，页面尚未提交。
            extraHeaders += "X-Content-Type-Options: nosniff\r\n"
            status = "\(flakyStatus) Status"
            responseBody = "<html><body>flaky \(flakyStatus)</body></html>"
        case "/flakyimg":
            // [EN] The status in `flakyStatus` and an image that waits at `/gate`: the page keeps loading until the test releases the gate. [CN] `flakyStatus` 中的状态码，外加在 `/gate` 等待的图片：页面一直加载到测试放行。
            status = "\(flakyStatus) Status"
            responseBody = "<html><body>flaky \(flakyStatus)<img src='/gate'></body></html>"
        case "/flakyimgcached":
            // [EN] `/flakyimg` that the web view may keep for ten minutes: a reload of the current history entry could show the stored answer without a request. [CN] 可被 web view 保存十分钟的 `/flakyimg`：重新加载当前历史条目时可能不发请求而显示保存的应答。
            cacheControl = "max-age=600"
            status = "\(flakyStatus) Status"
            responseBody = "<html><body>flaky \(flakyStatus)<img src='/gate'></body></html>"
        case "/replace500":
            // [EN] A 500 whose page changes its own address with `history.replaceState` while it still loads (an image at `/gate`). [CN] 状态码 500，其页面在仍在加载（`/gate` 处的图片）时用 `history.replaceState` 改自己的地址。
            status = "500 Status"
            responseBody = "<html><body>replace<script>history.replaceState(null, '', '/replaced')</script><img src='/gate'></body></html>"
        case "/formpage":
            responseBody = "<html><body><form id='f' method='post' action='/postform'><input name='a' value='1'></form></body></html>"
        case "/scriptpage":
            responseBody = "<html><head><title>no</title></head><body><script>document.title='yes'</script></body></html>"
        case "/formpageimg":
            responseBody = "<html><body><form id='f' method='post' action='/postformimg'><input name='a' value='1'></form></body></html>"
        case "/postformimg":
            // [EN] A POST is answered with 500 and a page whose image waits at `/gate` (the page still loads), the same address with GET with 200. [CN] POST 以 500 及一个图片在 `/gate` 等待的页面（页面仍在加载）应答，同一地址的 GET 以 200 应答。
            if method == "POST" { status = "500 Status"; responseBody = "<html><body>post failed<img src='/gate'></body></html>" } else { responseBody = "<html><body>get ok</body></html>" }
        case "/postform":
            // [EN] A POST is answered with 500, the same address with GET with 200. [CN] POST 以 500 应答，同一地址的 GET 以 200 应答。
            if method == "POST" { status = "500 Status"; responseBody = "<html><body>post failed</body></html>" } else { responseBody = "<html><body>get ok</body></html>" }
        case "/subresources500":
            responseBody = "<html><body>ok<iframe src='/status/500'></iframe><img src='/status/500'></body></html>"
        case "/bin":
            contentType = "application/octet-stream"
            binaryBody = Data((0..<256).map { UInt8($0) })
        case "/badutf8":
            // [EN] One byte that is not UTF-8, no charset. [CN] 一个不是 UTF-8 的字节，没有 charset。
            contentType = "text/plain"
            binaryBody = Data("ab".utf8) + Data([0xFF]) + Data("cd".utf8)
        case "/bombad":
            // [EN] A BOM, then a byte that is not UTF-8, charset utf-8. [CN] BOM，然后一个不是 UTF-8 的字节，charset 为 utf-8。
            contentType = "text/plain; charset=utf-8"
            binaryBody = Data([0xEF, 0xBB, 0xBF]) + Data("ab".utf8) + Data([0xFF]) + Data("cd".utf8)
        case "/gbk":
            // [EN] "你好" in GBK, no charset (a page that never said). [CN] GBK 编码的"你好"，没有 charset（页面从未声明）。
            contentType = "text/html"
            binaryBody = Data([0xC4, 0xE3, 0xBA, 0xC3])
        case "/gbkdeclared":
            contentType = "text/html; charset=gbk"
            binaryBody = Data([0xC4, 0xE3, 0xBA, 0xC3])
        default:
            status = "404 Not Found"
        }
        if extraHeaders.contains("Content-Type-Override: js") {
            contentType = "application/javascript"
        }
        sendResponse(client, status: status, cacheControl: cacheControl, contentType: contentType, extraHeaders: extraHeaders,
                     body: binaryBody ?? Data(responseBody.utf8), bodyDelay: path == "/slow302" ? 0.05 : 0, bodyAtGate: path == "/flakyslow")
    }

    private func sendResponse(_ client: Int32, status: String, cacheControl: String, contentType: String = "text/html; charset=utf-8",
                              extraHeaders: String, body bodyData: Data, bodyDelay: TimeInterval = 0, bodyAtGate: Bool = false) {
        var response = Data("HTTP/1.1 \(status)\r\nContent-Type: \(contentType)\r\nContent-Length: \(bodyData.count)\r\nCache-Control: \(cacheControl)\r\nConnection: close\r\n\(extraHeaders)\r\n".utf8)
        if bodyDelay > 0 || bodyAtGate {
            // [EN] The headers go out first, the body follows later (a 3xx whose transfer is not finished when the headers are read); `bodyAtGate` waits for `releaseGate()` instead of a time. [CN] 先发响应头，稍后再发响应体（读到响应头时传输还没有结束的 3xx）；`bodyAtGate` 等待 `releaseGate()` 而不是一段时间。
            response.withUnsafeBytes { _ = send(client, $0.baseAddress, $0.count, 0) }
            if bodyAtGate { _ = gate.wait(timeout: .now() + 60) } else { Thread.sleep(forTimeInterval: bodyDelay) }
            response = Data()
        }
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
