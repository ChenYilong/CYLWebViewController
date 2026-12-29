import XCTest
import WebKit
@testable import CYLWebViewController

/// [EN] The requests the Ajax hook takes over go where the page's own requests go: with `CYLWebHostMapping` active, a request to a mapped name over http reaches the mapped address through
///      the local proxy (the bridge's own session carries the proxy). The names exist only in the mapping, so a request that
///      looks the name up in the system DNS fails with -1003. `proxyLog` is what the proxy saw: "host:port->address" for each connection it made.
/// [CN] Ajax hook 接管的请求与页面自己的请求走同一条路：`CYLWebHostMapping` 生效时，发往映射域名的 http 请求经本地代理到达映射的地址（桥自己的 session 带着代理）。
///      这些域名只存在于映射中，若请求用系统 DNS 解析它们，会以 -1003 失败。`proxyLog` 是代理看到的内容：它建立的每个连接的 "host:port->地址"。
@MainActor
final class CYLJSBridgeMappedHostTests: XCTestCase {
    private var server = CYLLocalHTTPServer()
    private var proxyLog: [String] = []
    private let lock = NSLock()

    // [EN] Measured on the iOS 17.5 simulator: a plain `URLSession` with `proxyConfigurations` does not send a plain http request to the proxy (-1003, the proxy log is empty), also in the first request of a session. On the
    //      iOS 26.5 simulator it does. Only these two versions were measured: the other 17.x and all 18.x versions are not. The skip below is by version (before iOS 18), not by a measurement at run time. So the tests that
    //      need the request to reach the proxy are skipped before iOS 18; the configuration test below needs no request and runs on every version.
    // [CN] 在 iOS 17.5 模拟器上实测：带 `proxyConfigurations` 的普通 `URLSession` 不会把普通 http 请求发给代理（-1003，代理日志为空），session 的第一个请求也一样。在 iOS 26.5 模拟器上会发给代理。
    //      只测过这两个版本：其他 17.x 和所有 18.x 版本没有测过。下面的跳过按版本（iOS 18 之前）而不是运行时测量。所以需要请求到达代理的测试在 iOS 18 之前跳过；下面的配置测试不需要请求，在所有版本上运行。
    override func setUpWithError() throws {
        try super.setUpWithError()
        if #unavailable(iOS 18), invocation?.selector != #selector(testThePreflightSessionAndTheOfflinePackagesSessionCarryTheProxy) {
            throw XCTSkip("iOS 17: plain http does not go through the URLSession proxy (measured on 17.5)")
        }
    }

    override func setUp() {
        super.setUp()
        server = CYLLocalHTTPServer()
        XCTAssertTrue(server.start())
        proxyLog = []
    }

    override func tearDown() {
        CYLWebHostMapping.proxy.connectionLogger = nil
        CYLWebHostMapping.fallbackToSystemDns = true
        CYLWebHostMapping.stop()
        server.stop()
        super.tearDown()
    }

    private func logged() -> [String] { lock.lock(); defer { lock.unlock() }; return proxyLog }

    private func mapping(_ mappings: [String: String]) async -> Bool {
        CYLWebHostMapping.proxy.connectionLogger = { [weak self] host, port, address, _ in
            guard let self else { return }
            self.lock.lock(); self.proxyLog.append("\(host):\(port)->\(address ?? "nil")"); self.lock.unlock()
        }
        return await withCheckedContinuation { c in CYLWebHostMapping.setHostMappings(mappings) { c.resume(returning: $0) } }
    }

    // [EN] Measurement, without a web view: a plain `URLSession` whose configuration carries the local proxy (`proxyConfigurations`, as the bridge's session) sends an http request to a mapped name.
    //      Whether the proxy sees it tells whether URLSession uses an HTTP CONNECT proxy for a plain http address.
    // [CN] 测量，不用 web view：配置带本地代理（`proxyConfigurations`，与桥的 session 相同）的普通 `URLSession` 向映射域名发送 http 请求。代理是否看到它，说明 URLSession 对普通 http 地址是否使用 HTTP CONNECT 代理。
    func testAPlainURLSessionWithTheProxyConfigurationReachesAMappedHttpHost() async throws {
        let host = "cyl-bridge-4.invalid"
        let active = await mapping([host: "127.0.0.1"])
        XCTAssertTrue(active)
        let configuration = CYLJSBridgeAjaxSessionRouter.makeConfiguration()
        XCTAssertFalse(configuration.proxyConfigurations.isEmpty, "the bridge's configuration carries the proxy")
        let session = URLSession(configuration: configuration)
        defer { session.finishTasksAndInvalidate() }
        var outcome = "none"
        do {
            let (data, response) = try await session.data(from: cylTestURL("http://\(host):\(server.port)/echo"))
            outcome = "\((response as? HTTPURLResponse)?.statusCode ?? 0):\(String(bytes: data, encoding: .utf8) ?? "")"
        } catch {
            outcome = "error:\((error as NSError).code)"
        }
        XCTAssertEqual(outcome, "200:echo:GET:")
        XCTAssertTrue(logged().contains("\(host):\(server.port)->127.0.0.1"), "the proxy saw the request: \(logged())")
    }

    // MARK: - The router, without a web view

    /// [EN] The target of a request sent through the bridge's own session: records the status or the error. [CN] 经桥自己的 session 发送的请求的接收方：记录状态码或错误。
    private final class Probe: CYLJSBridgeAjaxSessionTarget {
        var status = 0
        var body = Data()
        var errorCode: Int?
        let done = XCTestExpectation(description: "request done")
        func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) { errorCode = (error as NSError?)?.code; done.fulfill() }
        func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse, newRequest request: URLRequest, completionHandler: @escaping (URLRequest?) -> Void) { completionHandler(nil) }
        func urlSession(_ session: URLSession, dataTask: URLSessionDataTask, didReceive response: URLResponse, completionHandler: @escaping (URLSession.ResponseDisposition) -> Void) {
            status = (response as? HTTPURLResponse)?.statusCode ?? 0
            completionHandler(.allow)
        }
        func urlSession(_ session: URLSession, dataTask: URLSessionDataTask, didReceive data: Data) { body.append(data) }
        var outcome: String { errorCode.map { "error:\($0)" } ?? "\(status):\(String(bytes: body, encoding: .utf8) ?? "")" }
    }

    /// [EN] Sends a request through the router (the bridge's session) and waits for its end; the probe is kept alive until then (the router holds it weakly). [CN] 经路由（桥的 session）发送请求并等待结束；在此之前保持接收方存活（路由只弱引用它）。
    private func sendThroughTheRouter(_ method: String, _ url: String, body: String? = nil) async -> Probe {
        let probe = Probe()
        var request = URLRequest(url: cylTestURL(url))
        request.httpMethod = method
        request.httpBody = body.map { Data($0.utf8) }
        let task = CYLJSBridgeAjaxSessionRouter.shared.dataTask(with: request, for: probe)
        task.resume()
        await fulfillment(of: [probe.done], timeout: 30)
        return probe
    }

    // [EN] Mapping on before the router's session exists: a POST with a body to the mapped name goes through the proxy. [CN] 路由的 session 创建之前映射已开启：发往映射域名的带 body 的 POST 经过代理。
    func testTheRoutersFirstRequestToAMappedHostGoesThroughTheProxy() async {
        let host = "cyl-bridge-5.invalid"
        // [EN] The router makes its session for the first request (and a new one whenever the mapping's table or port changed). [CN] 路由在第一个请求时创建 session（映射的表或端口变化时再新建一个）。
        let active = await mapping([host: "127.0.0.1"])
        XCTAssertTrue(active)
        let probe = await sendThroughTheRouter("POST", "http://\(host):\(server.port)/echo", body: "a=first")
        XCTAssertEqual(probe.outcome, "200:echo:POST:a=first")
        XCTAssertTrue(logged().contains("\(host):\(server.port)->127.0.0.1"), "\(logged())")
    }

    // [EN] The router already sent a request (its session was made without the proxy); then the mapping is switched on: the next request goes through the proxy.
    // [CN] 路由已经发送过请求（其 session 是在没有代理时创建的）；然后开启映射：下一个请求经过代理。
    func testTheMappingSwitchedOnAfterTheRoutersFirstRequestApplies() async {
        let host = "cyl-bridge-6.invalid"
        CYLWebHostMapping.stop()
        let before = await sendThroughTheRouter("GET", "http://127.0.0.1:\(server.port)/echo")
        XCTAssertEqual(before.outcome, "200:echo:GET:")
        let active = await mapping([host: "127.0.0.1"])
        XCTAssertTrue(active)
        let probe = await sendThroughTheRouter("POST", "http://\(host):\(server.port)/echo", body: "a=after")
        XCTAssertEqual(probe.outcome, "200:echo:POST:a=after")
        XCTAssertTrue(logged().contains("\(host):\(server.port)->127.0.0.1"), "\(logged())")
    }

    // [EN] A request is still running when the mapping is switched on: it ends on its session, the next request goes through the proxy (a new session).
    // [CN] 开启映射时仍有请求在运行：它在自己的 session 上结束，下一个请求经过代理（新 session）。
    func testARequestRunningWhenTheMappingIsSwitchedOnEndsAndTheNextOneGoesThroughTheProxy() async {
        let host = "cyl-bridge-7.invalid"
        CYLWebHostMapping.stop()
        let running = Probe()
        let task = CYLJSBridgeAjaxSessionRouter.shared.dataTask(with: URLRequest(url: cylTestURL("http://127.0.0.1:\(server.port)/gate")), for: running)
        task.resume()
        // [EN] Until the server has the request (it waits at the gate): the task is in flight, no fixed time. [CN] 直到服务器收到该请求（它在 gate 处等待）：任务确实在进行中，不靠固定时间。
        while !server.requests.contains(where: { $0.contains(" /gate") }) {
            try? await Task.sleep(nanoseconds: 20_000_000)
        }
        let active = await mapping([host: "127.0.0.1"])
        XCTAssertTrue(active)
        let probe = await sendThroughTheRouter("POST", "http://\(host):\(server.port)/echo", body: "a=during")
        XCTAssertEqual(probe.outcome, "200:echo:POST:a=during", "a request made while an older one runs")
        server.releaseGate(1)
        await fulfillment(of: [running.done], timeout: 30)
        XCTAssertEqual(running.outcome, "200:gate", "the old request ended on its session")
        XCTAssertTrue(logged().contains("\(host):\(server.port)->127.0.0.1"), "\(logged())")
    }

    // [EN] The other sessions of the library that send a request to a host the page may have mapped carry the proxy as well: the CORS preflight and the offline package's network fallback. Without the
    //      proxy a mapped name would go to the system DNS (with `fallbackToSystemDns` off too).
    // [CN] 本库其他会向页面可能已映射的主机发送请求的 session 同样带着代理：CORS 预检与离线包的网络回退。没有代理时，映射的域名会去系统 DNS（`fallbackToSystemDns` 关闭时也一样）。
    func testThePreflightSessionAndTheOfflinePackagesSessionCarryTheProxy() async {
        let package = CYLOfflinePackage(scheme: "cyl-offline-mapped")
        XCTAssertTrue(CYLJSBridgeXMLHttpRequest.makePreflightSession().configuration.proxyConfigurations.isEmpty, "no mapping: no proxy")
        let withoutProxy = package.session
        XCTAssertTrue(withoutProxy.configuration.proxyConfigurations.isEmpty)
        let active = await mapping(["cyl-bridge-8.invalid": "127.0.0.1"])
        XCTAssertTrue(active)
        XCTAssertFalse(CYLJSBridgeXMLHttpRequest.makePreflightSession().configuration.proxyConfigurations.isEmpty, "the preflight goes through the proxy")
        XCTAssertFalse(package.session.configuration.proxyConfigurations.isEmpty, "the offline package's fallback goes through the proxy")
        XCTAssertFalse(package.session === withoutProxy, "a new session was made for the proxy")
        CYLWebHostMapping.stop()
        XCTAssertTrue(package.session.configuration.proxyConfigurations.isEmpty, "stopped: back to no proxy")
    }

    // [EN] `fallbackToSystemDns` off: a request of the bridge to a mapped name whose address does not answer fails (it never goes to the system DNS); on, the system DNS serves it.
    // [CN] `fallbackToSystemDns` 关闭：桥发往映射域名、但其地址没有应答的请求失败（绝不会去系统 DNS）；开启时由系统 DNS 提供服务。
    func testTheBridgesRequestToAMappedNameDoesNotGoToTheSystemDnsWhenTheFallbackIsOff() async throws {
        let savedTimeout = CYLWebHostMapping.proxy.connectTimeout
        CYLWebHostMapping.proxy.connectTimeout = 2
        defer { CYLWebHostMapping.proxy.connectTimeout = savedTimeout }
        // [EN] `localhost.` resolves in the system DNS, so only the mapping can make it fail; 127.0.0.9 answers nothing. [CN] `localhost.` 在系统 DNS 中能解析，所以只有映射才能让它失败；127.0.0.9 没有任何应答。
        let active = await mapping(["localhost.": "127.0.0.9"])
        XCTAssertTrue(active)
        CYLWebHostMapping.fallbackToSystemDns = false
        let refused = await sendThroughTheRouter("GET", "http://localhost.:\(server.port)/echo")
        try XCTSkipUnless(logged().contains { $0.hasPrefix("localhost.:") }, "this system's URLSession did not send the request to the proxy: nothing to compare")
        XCTAssertNotEqual(refused.outcome, "200:echo:GET:", "off: the mapped name does not go to the system DNS")
        XCTAssertTrue(logged().contains { $0.hasPrefix("localhost.:") && $0.hasSuffix("->nil") }, "the proxy tried the mapped address and failed: \(logged())")
        CYLWebHostMapping.fallbackToSystemDns = true
        let served = await sendThroughTheRouter("GET", "http://localhost.:\(server.port)/echo")
        XCTAssertEqual(served.outcome, "200:echo:GET:", "on: the system DNS serves it")
    }
}
