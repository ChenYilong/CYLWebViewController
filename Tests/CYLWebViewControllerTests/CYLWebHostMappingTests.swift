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
            webView.load(URLRequest(url: target ?? url))
            DispatchQueue.main.asyncAfter(deadline: .now() + 20) { waiter.done?(false) }
        }
    }

    func testAMappedHostLoadsFromItsIPAndAWrongIPFails() async throws {
        try XCTSkipUnless(serverIsUp(), "start: python3 -m http.server 8099 --bind 127.0.0.1")
        defer { CYLWebHostMapping.stop() }

        let active = await withCheckedContinuation { c in
            CYLWebHostMapping.setHostMappings(["cyl-mapped.invalid": "127.0.0.1"]) { c.resume(returning: $0) }
        }
        XCTAssertTrue(active)
        XCTAssertTrue(CYLWebHostMapping.isActive)
        let good = WKWebView(frame: .zero, configuration: WKWebViewConfiguration())
        // [EN] The first load after the proxy starts can lose the race with the proxy configuration on a cold
        //      simulator (seen once): one more attempt, in a fresh web view. [CN] 冷启动模拟器上，代理刚启动后的首次加载
        //      可能赶不上代理配置（出现过一次）：用新的 web view 再试一次。
        var loaded = await load(good)
        if !loaded { loaded = await load(WKWebView(frame: .zero, configuration: WKWebViewConfiguration())) }
        XCTAssertTrue(loaded, "the mapped IP serves the page: \(lastError)")

        CYLWebHostMapping.setHostMappings(["cyl-mapped.invalid": "127.0.0.9"])
        let bad = WKWebView(frame: .zero, configuration: WKWebViewConfiguration())
        let failed = await load(bad)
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
        func fresh() -> WKWebView {
            let configuration = WKWebViewConfiguration()
            CYLOfflinePackage.installRegistered(in: configuration)
            return WKWebView(frame: .zero, configuration: configuration)
        }
        _ = await load(fresh()) // [EN] warm-up, see above [CN] 预热，见上
        let unmapped = await load(fresh(), URL(string: "http://localhost:8099/")!)
        XCTAssertTrue(unmapped, "a host that is not mapped loads through the proxy: \(lastError)")
        let offline = await load(fresh(), URL(string: "cyl-offline-side://shop.example.com/")!)
        XCTAssertTrue(offline, "an offline package page loads while the proxy is on: \(lastError)")

        CYLWebHostMapping.stop()
        XCTAssertFalse(CYLWebHostMapping.isActive)
        try await Task.sleep(nanoseconds: 3_000_000_000)
        let afterStop = await load(fresh())
        XCTAssertFalse(afterStop, "after stop() the fake host is no longer mapped")
        let normal = await load(fresh(), URL(string: "http://localhost:8099/")!)
        XCTAssertTrue(normal, "after stop() normal hosts load directly: \(lastError)")
    }
}
