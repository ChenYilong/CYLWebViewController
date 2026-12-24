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

    /// [EN] A second name, never loaded before the change under test: a host that was loaded before can load again over tunnels that WebKit opened
    ///      earlier (`CYLLocalProxy` documents that open tunnels keep running; two more loads were seen on 26.5), so only a fresh name decides.
    /// [CN] 第二个名称，在被测变更之前从未加载过：加载过的主机还可能经 WebKit 早先打开的隧道再次加载成功（`CYLLocalProxy` 说明已打开的隧道会继续运行；
    ///      在 26.5 上见到过多出两次加载），所以只有新名称才能说明问题。
    ///      The tests of this class share one process and one network session, so a name that must be fresh belongs to one test only: b to the first
    ///      test, c (`cyl-mapped-3.invalid`) to the second.
    /// [CN] （同上）这个类的测试共用一个进程和一个网络会话，所以必须是新的名称只属于一个测试：b 属于第一个测试，c（`cyl-mapped-3.invalid`）属于第二个。
    private let urlB = URL(string: "http://cyl-mapped-2.invalid:8099/")!
    private let urlC = URL(string: "http://cyl-mapped-3.invalid:8099/")!

    private func setMappings(_ mappings: [String: String]) async -> Bool {
        await withCheckedContinuation { c in
            CYLWebHostMapping.setHostMappings(mappings) { c.resume(returning: $0) }
        }
    }

    /// [EN] iOS 17 (measured on 17.5): WebKit sends https through `proxyConfigurations` (wss is not measured); a plain http request never reaches the proxy, so a mapped
    ///      http host does not load there. On 26.5 (measured) plain http goes through it too, and the tests below expect the page to load; they assume that iOS 18 and 27 behave like 26.5, which nobody measured (no iOS 18 simulator).
    /// [CN] iOS 17（在 17.5 上测得）：WebKit 把 https 交给 `proxyConfigurations`（wss 未测）；普通 http 请求到不了代理，所以映射的 http 域名在那里无法加载。
    ///      26.5 上（实测）普通 http 也经过代理，下面的测试期望页面能加载；它们假定 iOS 18 与 27 的行为和 26.5 相同，这一点没有人测过（没有 iOS 18 模拟器）。
    private var plainHTTPReachesTheProxy: Bool { ProcessInfo.processInfo.operatingSystemVersion.majorVersion >= 18 }

    /// [EN] Loads an https address of a mapped name (port 8099: the local server takes the connection the proxy makes; the TLS part fails) and returns the address the proxy connected to
    ///      for that host (the third argument of `connectionLogger`), nil when no CONNECT for it connected. [CN] 加载映射名称的 https 地址（端口 8099：本地服务接住代理发起的连接；TLS 部分失败），
    ///      返回代理为该域名连接到的地址（`connectionLogger` 的第三个参数），没有连上则为 nil。
    private func addressTheProxyConnectedTo(forHTTPSHost host: String) async -> String? {
        let lock = NSLock()
        var addresses = [String]()
        CYLWebHostMapping.proxy.connectionLogger = { logged, _, address, _ in
            guard logged == host, let address else { return }
            lock.lock(); addresses.append(address); lock.unlock()
        }
        defer { CYLWebHostMapping.proxy.connectionLogger = nil }
        _ = await load(windowedView(), URL(string: "https://\(host):8099/")!)
        lock.lock(); defer { lock.unlock() }
        return addresses.first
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
        if plainHTTPReachesTheProxy {
            XCTAssertTrue(loaded, "the mapped IP serves the page: \(lastError)")
        } else {
            XCTAssertFalse(loaded, "iOS 17: plain http never reaches the proxy, so the made-up host does not load")
            let address = await addressTheProxyConnectedTo(forHTTPSHost: "cyl-mapped.invalid")
            XCTAssertEqual(address, "127.0.0.1", "iOS 17: an https request to the mapped name reaches the proxy through the mapping, to the mapped IP")
        }

        // [EN] The name b was never loaded: its first load, and a second one, must fail on the wrong IP. [CN] 名称 b 从未加载过：在错误的 IP 上，它的第一次加载和第二次加载都必须失败。
        _ = await setMappings(["cyl-mapped.invalid": "127.0.0.9", "cyl-mapped-2.invalid": "127.0.0.9"])
        let failed = await load(sharedView(), urlB)
        XCTAssertFalse(failed, "an IP that serves nothing fails, which proves the mapping is used")
        let failedAgain = await load(sharedView(), urlB)
        XCTAssertFalse(failedAgain, "and it keeps failing")
        // [EN] Control: the name and the server are fine, and a change at run time takes effect. [CN] 对照：名称与服务器没有问题，运行时的变更会生效。
        _ = await setMappings(["cyl-mapped-2.invalid": "127.0.0.1"])
        let control = await load(sharedView(), urlB)
        if plainHTTPReachesTheProxy {
            XCTAssertTrue(control, "b loads from the mapped IP: \(lastError)")
        } else {
            XCTAssertFalse(control, "iOS 17: b is plain http and does not load")
            let address = await addressTheProxyConnectedTo(forHTTPSHost: "cyl-mapped-2.invalid")
            XCTAssertEqual(address, "127.0.0.1", "iOS 17: an https request to b reaches the proxy through the mapping, to the mapped IP")
        }
    }

    private func setAddresses(_ addresses: [String: [String]]) async -> Bool {
        await withCheckedContinuation { c in
            CYLWebHostMapping.setHostAddresses(addresses) { c.resume(returning: $0) }
        }
    }

    // [EN] Several addresses per host (as `setHostAddresses` on Android): the first does not answer, the second does; with no address that answers, the made-up host fails.
    // [CN] 每个域名多个地址（与 Android 的 `setHostAddresses` 一致）：第一个没有应答，第二个有；没有任何地址应答时，虚构的域名失败。
    func testTheSecondAddressServesWhenTheFirstDoesNotAnswer() async throws {
        try XCTSkipUnless(serverIsUp(), "start: python3 -m http.server 8099 --bind 127.0.0.1")
        try XCTSkipUnless(plainHTTPReachesTheProxy, "plain http does not reach the proxy on iOS 17")
        defer { CYLWebHostMapping.stop() }
        let active = await setAddresses(["cyl-mapped-4.invalid": ["127.0.0.9", "127.0.0.1"], "cyl-mapped-5.invalid": ["127.0.0.9"]])
        XCTAssertTrue(active)
        var loaded = await load(sharedView(), URL(string: "http://cyl-mapped-4.invalid:8099/")!)
        if !loaded { loaded = await load(windowedView(), URL(string: "http://cyl-mapped-4.invalid:8099/")!) }
        XCTAssertTrue(loaded, "the second address serves the page: \(lastError)")
        let failed = await load(sharedView(), URL(string: "http://cyl-mapped-5.invalid:8099/")!)
        XCTAssertFalse(failed, "a host whose only address does not answer fails (a made-up name has no system DNS answer)")
    }

    // [EN] `fallbackToSystemDns` (default true, as on Android): `localhost` is mapped to an address that does not answer. Off: the load fails. On: the system DNS serves it.
    // [CN] `fallbackToSystemDns`（默认 true，与 Android 一致）：`localhost` 映射到一个没有应答的地址。关闭时加载失败；开启时由系统 DNS 提供服务。
    func testFallbackToSystemDnsDecidesWhatHappensWhenEveryMappedAddressFails() async throws {
        try XCTSkipUnless(serverIsUp(), "start: python3 -m http.server 8099 --bind 127.0.0.1")
        try XCTSkipUnless(plainHTTPReachesTheProxy, "plain http does not reach the proxy on iOS 17")
        XCTAssertTrue(CYLWebHostMapping.fallbackToSystemDns, "on by default")
        // [EN] A silent address takes the proxy's connect time (10 s by default) before the next one is tried: 2 s keeps the load inside the 20 s limit of `load`. [CN] 没有应答的地址会占用代理的连接时间（默认 10 秒）之后才尝试下一个：2 秒使加载保持在 `load` 的 20 秒限制之内。
        let savedTimeout = CYLWebHostMapping.proxy.connectTimeout
        CYLWebHostMapping.proxy.connectTimeout = 2
        defer { CYLWebHostMapping.proxy.connectTimeout = savedTimeout; CYLWebHostMapping.fallbackToSystemDns = true; CYLWebHostMapping.stop() }
        CYLWebHostMapping.fallbackToSystemDns = false
        XCTAssertFalse(CYLWebHostMapping.proxy.fallbackToSystemDNS)
        _ = await setAddresses(["localhost": ["127.0.0.9"], "localhost.": ["127.0.0.9"]])
        let off = await load(sharedView(), URL(string: "http://localhost:8099/")!)
        XCTAssertFalse(off, "fallback off: the wrong answer fails visibly")
        CYLWebHostMapping.fallbackToSystemDns = true
        XCTAssertTrue(CYLWebHostMapping.proxy.fallbackToSystemDNS, "it reaches the running proxy at once")
        // [EN] A second spelling of the name (a trailing dot) in a new web view: the failed load of the first must not decide the second. [CN] 名称的第二种写法（末尾加点），用新的 web view：第一次失败的加载不能决定第二次。
        let on = await load(windowedView(), URL(string: "http://localhost.:8099/")!)
        XCTAssertTrue(on, "fallback on: the system DNS serves it: \(lastError)")
    }

    // [EN] `fallbackToSystemDns` is the proxy's own property: a value an app set on `CYLLocalProxy.shared` survives `setHostMappings` and `setHostAddresses`, and the other way round.
    // [CN] `fallbackToSystemDns` 就是代理自己的属性：应用在 `CYLLocalProxy.shared` 上设置的值，在 `setHostMappings` 与 `setHostAddresses` 之后仍然保留，反过来也一样。
    func testAValueSetOnTheProxyIsNotOverwrittenByTheMappingCalls() async {
        let saved = CYLWebHostMapping.proxy.fallbackToSystemDNS
        defer { CYLWebHostMapping.proxy.fallbackToSystemDNS = saved; CYLWebHostMapping.stop() }
        CYLWebHostMapping.proxy.fallbackToSystemDNS = false
        _ = await setMappings(["cyl-mapped-6.invalid": "127.0.0.1"])
        XCTAssertFalse(CYLWebHostMapping.proxy.fallbackToSystemDNS, "setHostMappings leaves it")
        XCTAssertFalse(CYLWebHostMapping.fallbackToSystemDns)
        _ = await setAddresses(["cyl-mapped-6.invalid": ["127.0.0.1"]])
        XCTAssertFalse(CYLWebHostMapping.proxy.fallbackToSystemDNS, "setHostAddresses leaves it")
        CYLWebHostMapping.fallbackToSystemDns = true
        XCTAssertTrue(CYLWebHostMapping.proxy.fallbackToSystemDNS, "writing the property reaches the proxy")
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
            CYLWebHostMapping.setHostMappings(["cyl-mapped.invalid": "127.0.0.1", "cyl-mapped-3.invalid": "127.0.0.1"]) { c.resume(returning: $0) }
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
        // [EN] c was mapped but never loaded: its first load after stop(), and a second one, must fail. [CN] c 已映射但从未加载过：stop() 之后它的第一次加载和第二次加载都必须失败。
        let afterStop = await load(fresh(), urlC)
        XCTAssertFalse(afterStop, "after stop() the fake host is no longer mapped")
        let stillOff = await load(fresh(), urlC)
        XCTAssertFalse(stillOff, "and it stays unmapped")
        let normal = await load(fresh(), URL(string: "http://localhost:8099/")!)
        XCTAssertTrue(normal, "after stop() normal hosts load directly: \(lastError)")
        // [EN] Control: mapped again, c loads. [CN] 对照：重新映射后 c 可以加载。
        _ = await setMappings(["cyl-mapped-3.invalid": "127.0.0.1"])
        let again = await load(fresh(), urlC)
        if plainHTTPReachesTheProxy {
            XCTAssertTrue(again, "c loads once it is mapped again: \(lastError)")
        } else {
            XCTAssertFalse(again, "iOS 17: c is plain http and does not load")
            let address = await addressTheProxyConnectedTo(forHTTPSHost: "cyl-mapped-3.invalid")
            XCTAssertEqual(address, "127.0.0.1", "iOS 17: an https request to c reaches the proxy once it is mapped again through the mapping, to the mapped IP")
        }
    }

    // [EN] FIX: [138] `stop()` comes while the proxy is still starting: the late start result must not set the proxy again or mark the mapping
    //      active, and the completion is called once, with false. No page is loaded.
    // [CN] FIX: [138] 代理还在启动时调用 `stop()`：迟到的启动结果不能再次设置代理、也不能把映射标为生效，completion 以 false 调用一次。不加载页面。
    func testAStopWhileTheProxyIsStartingIsNotUndoneByTheLateStartResult() async throws {
        CYLWebHostMapping.stop()
        var answers = [Bool]()
        let answered = expectation(description: "completion")
        CYLWebHostMapping.setHostMappings(["cyl-mapped-4.invalid": "127.0.0.1"]) { answers.append($0); answered.fulfill() }
        // [EN] The main thread is held for a second: the proxy finishes its start meanwhile and queues the result for the main queue, so the result arrives after `stop()`.
        // [CN] 主线程停留一秒：代理在此期间完成启动并把结果排入主队列，因此结果在 `stop()` 之后到达。
        Thread.sleep(forTimeInterval: 1.0)
        CYLWebHostMapping.stop()
        await fulfillment(of: [answered], timeout: 20)
        try await Task.sleep(nanoseconds: 1_500_000_000)
        XCTAssertEqual(answers, [false], "the completion is called once, and says the mapping is not active")
        XCTAssertFalse(CYLWebHostMapping.isActive, "the late start result did not mark the mapping active")
        XCTAssertNil(CYLWebHostMapping.activeProxyPort)
        XCTAssertTrue(WKWebsiteDataStore.default().proxyConfigurations.isEmpty, "the late start result did not set the proxy again")

        // [EN] Two calls back to back while the first start runs: the result of the start answers both, once each, with true. [CN] 第一次启动期间连续两次调用：启动结果以 true 各应答一次。
        var both = [String]()
        let bothAnswered = expectation(description: "both completions")
        bothAnswered.expectedFulfillmentCount = 2
        CYLWebHostMapping.setHostMappings(["cyl-mapped-4.invalid": "127.0.0.1"]) { both.append("first:\($0)"); bothAnswered.fulfill() }
        CYLWebHostMapping.setHostMappings(["cyl-mapped-4.invalid": "127.0.0.1"]) { both.append("second:\($0)"); bothAnswered.fulfill() }
        await fulfillment(of: [bothAnswered], timeout: 20)
        try await Task.sleep(nanoseconds: 500_000_000)
        XCTAssertEqual(both, ["first:true", "second:true"], "each completion once, in order")
        XCTAssertTrue(CYLWebHostMapping.isActive)
        CYLWebHostMapping.stop()

        // [EN] Control: a start that nothing stops still works. [CN] 对照：没有被 stop 的启动照常生效。
        let active = await withCheckedContinuation { c in
            CYLWebHostMapping.setHostMappings(["cyl-mapped-4.invalid": "127.0.0.1"]) { c.resume(returning: $0) }
        }
        XCTAssertTrue(active)
        XCTAssertTrue(CYLWebHostMapping.isActive)
        CYLWebHostMapping.stop()
    }
}
