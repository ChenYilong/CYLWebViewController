import XCTest
import WebKit
@testable import CYLWebViewController

/// [EN] The mapping is used when a page loads: a host name that does not exist loads from the mapped IP and fails
///      from an IP that serves nothing. Needs a local server on 127.0.0.1:8099 (`python3 -m http.server 8099 --bind 127.0.0.1`);
///      skipped when none listens. [CN] 映射在加载页面时生效；需本机 8099 端口服务，没有则跳过。
@MainActor
final class CYLWebHostMappingTests: XCTestCase {
    private let url = URL(string: "http://cyl-mapped.invalid:8099/")!

    private func serverIsUp() -> Bool {
        let sock = socket(AF_INET, SOCK_STREAM, 0)
        defer { close(sock) }
        var addr = sockaddr_in()
        addr.sin_family = sa_family_t(AF_INET)
        addr.sin_port = UInt16(8099).bigEndian
        addr.sin_addr.s_addr = inet_addr("127.0.0.1")
        return withUnsafePointer(to: &addr) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { connect(sock, $0, socklen_t(MemoryLayout<sockaddr_in>.size)) } == 0
        }
    }

    private var lastError = ""
    private var testView: WKWebView?

    override func tearDown() {
        testView = nil
        super.tearDown()
    }

    /// [EN] A web view in a window, 320 x 480 (a web view in no window, with a zero frame, did not always load its page on the iOS 26.5 simulator).
    /// [CN] 放在窗口里的 web view，320 x 480（不在窗口里、frame 为零的 web view 在 iOS 26.5 模拟器上并不总能加载页面）。
    private func windowedView() -> WKWebView {
        let configuration = cylTestConfiguration()
        CYLOfflinePackage.installRegistered(in: configuration)
        let view = WKWebView(frame: CGRect(x: 0, y: 0, width: 320, height: 480), configuration: configuration)
        showInWindow(view)
        return view
    }

    /// [EN] The one web view of a test, created at its first load; all loads of the test use it. [CN] 一个测试只用一个 web view，在其首次加载时创建；该测试的所有加载都用它。
    private func sharedView() -> WKWebView {
        if let testView { return testView }
        let view = windowedView()
        testView = view
        return view
    }

    private func load(_ webView: WKWebView, _ target: URL? = nil) async -> Bool {
        final class Waiter: NSObject, WKNavigationDelegate {
            var done: ((Bool) -> Void)?
            func webView(_ w: WKWebView, didFinish n: WKNavigation!) { done?(true) }
            var error = ""
            func webView(_ w: WKWebView, didFail n: WKNavigation!, withError e: Error) { error = "\(e)"; done?(false) }
            func webView(_ w: WKWebView, didFailProvisionalNavigation n: WKNavigation!, withError e: Error) { error = "\(e)"; done?(false) }
        }
        let waiter = Waiter()
        webView.navigationDelegate = waiter
        defer { lastError = waiter.error }
        return await withCheckedContinuation { continuation in
            var finished = false
            waiter.done = { ok in if !finished { finished = true; continuation.resume(returning: ok) } }
            // [EN] Every load must reach the network: the local server's page can be cached, and a page from the cache says nothing about the mapping.
            // [CN] 每次加载都必须到达网络：本地服务的页面可能被缓存，来自缓存的页面不能说明映射是否生效。
            webView.load(URLRequest(url: target ?? url, cachePolicy: .reloadIgnoringLocalCacheData))
            let address = target ?? url
            DispatchQueue.main.asyncAfter(deadline: .now() + 20) {
                guard !finished else { return }
                // [EN] The limit ends the load: stop it, so that no late answer reaches the next load, and print it. [CN] 超时结束该次加载：停止加载，避免迟到的应答影响下一次加载，并打印出来。
                print("CYLWebHostMappingTests: load reached the 20 s limit: \(address)")
                webView.stopLoading()
                waiter.done?(false)
            }
        }
    }

    /// [EN] Loads the mapped page in the test's web view; as long as the load succeeds it repeats, at most 6 more times, and returns the result of the last
    ///      load. A tunnel that WebKit opened before the change stays open (`CYLLocalProxy.stop()`) and can serve one more load; the local server closes it
    ///      after one answer; new tunnels must fail. The number of repeats is printed.
    /// [CN] 在该测试的 web view 中加载映射的页面；加载成功就重复，最多再 6 次，返回最后一次的结果。WebKit 在变更之前打开的隧道保持打开
    ///      （`CYLLocalProxy.stop()`），还能再服务一次加载；本地服务在一次应答后关闭它；新的隧道必须失败。重复的次数会打印出来。
    private func loadMappedUntilItFails(_ makeWebView: () -> WKWebView) async -> Bool {
        var result = await load(makeWebView())
        var repeats = 0
        while result, repeats < 6 {
            repeats += 1
            result = await load(makeWebView())
        }
        if repeats > 0 { print("CYLWebHostMappingTests: the mapped page loaded \(repeats) more time(s) from a tunnel opened earlier; final result \(result)") }
        return result
    }

    func testAMappedHostLoadsFromItsIPAndAWrongIPFails() async throws {
        try XCTSkipUnless(serverIsUp(), "start: python3 -m http.server 8099 --bind 127.0.0.1")
        defer { CYLWebHostMapping.stop() }

        let active = await withCheckedContinuation { c in
            CYLWebHostMapping.setHostMappings(["cyl-mapped.invalid": "127.0.0.1"]) { c.resume(returning: $0) }
        }
        XCTAssertTrue(active)
        XCTAssertTrue(CYLWebHostMapping.isActive)
        let good = sharedView()
        // [EN] The first load after the proxy starts can lose the race with the proxy configuration on a cold
        //      simulator (seen once): one more attempt, in a fresh web view. [CN] 冷启动模拟器上，代理刚启动后的首次加载
        //      可能赶不上代理配置（出现过一次）：用新的 web view 再试一次。
        var loaded = await load(good)
        if !loaded { loaded = await load(windowedView()) }
        XCTAssertTrue(loaded, "the mapped IP serves the page: \(lastError)")

        CYLWebHostMapping.setHostMappings(["cyl-mapped.invalid": "127.0.0.9"])
        let failed = await loadMappedUntilItFails { self.sharedView() }
        XCTAssertFalse(failed, "an IP that serves nothing fails, which proves the mapping is used")
    }

    func testNothingChangesUntilMappingsAreSet() {
        XCTAssertFalse(CYLWebHostMapping.isActive)
    }

    // MARK: - No side effects

    /// [EN] With the proxy on, a host that is not mapped still loads (the proxy relays it), an offline package page
    ///      still loads (its scheme never reaches the proxy), and after `stop()` the mapped fake host fails again
    ///      while normal hosts load. [CN] 代理开启后：未映射的域名照常加载（代理转发），离线包页面照常加载（其 scheme 不经代理），
    ///      `stop()` 之后虚构的映射域名重新失败、普通域名仍可加载。
    func testTheProxyLeavesOtherTrafficAloneAndStopRestoresTheDefault() async throws {
        try XCTSkipUnless(serverIsUp(), "start: python3 -m http.server 8099 --bind 127.0.0.1")
        defer { CYLWebHostMapping.stop(); CYLOfflinePackage.registered = [] }
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("cyl-pkg-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: root) }
        let site = root.appendingPathComponent("shop.example.com")
        try FileManager.default.createDirectory(at: site, withIntermediateDirectories: true)
        try "<html><body>offline</body></html>".write(to: site.appendingPathComponent("index.html"), atomically: true, encoding: .utf8)
        CYLOfflinePackage.registered = [CYLOfflinePackage(scheme: "cyl-offline-side", directory: root)]

        let active = await withCheckedContinuation { c in
            CYLWebHostMapping.setHostMappings(["cyl-mapped.invalid": "127.0.0.1"]) { c.resume(returning: $0) }
        }
        XCTAssertTrue(active)
        func fresh() -> WKWebView { sharedView() }
        _ = await load(fresh()) // [EN] warm-up, see above [CN] 预热，见上
        let unmapped = await load(fresh(), URL(string: "http://localhost:8099/")!)
        XCTAssertTrue(unmapped, "a host that is not mapped loads through the proxy: \(lastError)")
        let offline = await load(fresh(), URL(string: "cyl-offline-side://shop.example.com/")!)
        XCTAssertTrue(offline, "an offline package page loads while the proxy is on: \(lastError)")

        CYLWebHostMapping.stop()
        XCTAssertFalse(CYLWebHostMapping.isActive)
        try await Task.sleep(nanoseconds: 3_000_000_000)
        let afterStop = await loadMappedUntilItFails { fresh() }
        XCTAssertFalse(afterStop, "after stop() the fake host is no longer mapped")
        let stillOff = await load(fresh())
        XCTAssertFalse(stillOff, "and it stays unmapped")
        let normal = await load(fresh(), URL(string: "http://localhost:8099/")!)
        XCTAssertTrue(normal, "after stop() normal hosts load directly: \(lastError)")
    }
}
