import XCTest
import CYLWebViewController
@testable import CYLWebViewControllerCronet

/// [EN] The bridge's requests go through Cronet with the HTTPDNS mapping. Needs `python3 -m http.server 8099 --bind 127.0.0.1`;
///      skipped when none listens. [CN] 需要本机 8099 端口服务，没有则跳过。
final class CYLJSBridgeCronetTransportTests: XCTestCase {
    private final class Recorder: NSObject, CYLJSBridgeAjaxDelegate {
        var status: Int?
        var body = Data()
        var error: Error?
        let done = XCTestExpectation(description: "done")
        func jsBridgeAjax(_ ajax: CYLJSBridgeAjaxDelegate, didReceive response: URLResponse?) { status = (response as? HTTPURLResponse)?.statusCode }
        func jsBridgeAjax(_ ajax: CYLJSBridgeAjaxDelegate, didReceive data: Data) { body.append(data) }
        func jsBridgeAjax(_ ajax: CYLJSBridgeAjaxDelegate, didCompleteWithError error: Error?) { self.error = error; done.fulfill() }
    }

    private func run(_ url: String, post: String? = nil) -> Recorder {
        let recorder = Recorder()
        var request = URLRequest(url: URL(string: url)!)
        if let post { request.httpMethod = "POST"; request.httpBody = Data(post.utf8) }
        let task = CYLJSBridgeCronetTransport.shared.task(with: request, callbackDelegate: recorder)
        task.resume()
        wait(for: [recorder.done], timeout: 30)
        return recorder
    }

    private final class Foreign: CYLJSBridgeAjaxTransport {
        func task(with request: URLRequest, callbackDelegate: NSObject & CYLJSBridgeAjaxDelegate) -> CYLJSBridgeAjaxTask { fatalError("never asked") }
    }

    // [EN] `install` refuses while another module's transport is set, and changes nothing then (same rule as the libcurl engine). [CN] 其他模块的传输层已设置时 `install` 拒绝，且不改变任何东西（与 libcurl 引擎同一规则）。
    func testInstallRefusesWhileAnotherTransportIsSet() {
        let foreign = Foreign()
        CYLJSBridgeConfig.ajaxTransport = foreign
        var foreignHandlerCalls = 0
        CYLWebHostMapping.mappingsHandler = { _ in foreignHandlerCalls += 1 }
        defer {
            CYLJSBridgeConfig.ajaxTransport = nil
            CYLWebHostMapping.mappingsHandler = nil
        }
        XCTAssertFalse(CYLJSBridgeCronet.install(hostMappings: ["cyl-mapped-9.invalid": "127.0.0.1"]), "refused")
        XCTAssertTrue(CYLJSBridgeConfig.ajaxTransport === foreign, "the other transport stays")
        CYLWebHostMapping.mappingsHandler?([:])
        XCTAssertEqual(foreignHandlerCalls, 1, "the other module's mapping handler stays")
        CYLJSBridgeConfig.ajaxTransport = nil
        XCTAssertTrue(CYLJSBridgeCronet.install(), "free again after the other one left")
        XCTAssertTrue(CYLJSBridgeCronet.install(), "a second install of its own is a replace")
        CYLJSBridgeCronet.uninstall()
    }

    // [EN] `uninstall` leaves a transport that another module installed afterwards. [CN] `uninstall` 不动之后由其他模块装入的传输层。
    func testUninstallLeavesAForeignTransport() {
        CYLJSBridgeCronet.install()
        let foreign = Foreign()
        CYLJSBridgeConfig.ajaxTransport = foreign
        var foreignHandlerCalls = 0
        CYLWebHostMapping.mappingsHandler = { _ in foreignHandlerCalls += 1 }
        defer {
            CYLJSBridgeConfig.ajaxTransport = nil
            CYLWebHostMapping.mappingsHandler = nil
        }
        CYLJSBridgeCronet.uninstall()
        XCTAssertTrue(CYLJSBridgeConfig.ajaxTransport === foreign)
        CYLWebHostMapping.mappingsHandler?([:])
        XCTAssertEqual(foreignHandlerCalls, 1, "the other module's mapping handler stays")
    }

    func testInstallSetsTheTransportAndUninstallRestoresTheBuiltInPath() {
        CYLJSBridgeCronet.install()
        XCTAssertNotNil(CYLJSBridgeConfig.ajaxTransport)
        CYLJSBridgeCronet.uninstall()
        XCTAssertNil(CYLJSBridgeConfig.ajaxTransport)
    }

    // [EN] FIX: [139] `CYLWebHostMapping.stop()` clears the mapping of Cronet: the host no longer resolves to the old address.
    // [CN] FIX: [139] `CYLWebHostMapping.stop()` 清除 Cronet 的映射：该域名不再解析到旧地址。
    func testStopOfTheHostMappingClearsTheMappingOfCronet() throws {
        guard (try? Data(contentsOf: URL(string: "http://127.0.0.1:8099/")!)) != nil else { throw XCTSkip("start: python3 -m http.server 8099 --bind 127.0.0.1") }
        CYLJSBridgeCronet.install(hostMappings: ["cyl-mapped-5.invalid": "127.0.0.1"])
        defer { CYLJSBridgeCronet.uninstall() }
        let before = run("http://cyl-mapped-5.invalid:8099/")
        XCTAssertNil(before.error)
        XCTAssertEqual(before.status, 200)
        CYLWebHostMapping.stop()
        let after = run("http://cyl-mapped-5.invalid:8099/")
        XCTAssertNotNil(after.error, "the host is no longer mapped, and .invalid does not resolve")
    }

    func testARequestUsesTheMappingAndAWrongIPFails() throws {
        guard (try? Data(contentsOf: URL(string: "http://127.0.0.1:8099/")!)) != nil else { throw XCTSkip("start: python3 -m http.server 8099 --bind 127.0.0.1") }
        CYLJSBridgeCronet.install(hostMappings: ["cyl-mapped.invalid": "127.0.0.1"])
        defer { CYLJSBridgeCronet.uninstall() }
        let good = run("http://cyl-mapped.invalid:8099/")
        XCTAssertNil(good.error)
        XCTAssertEqual(good.status, 200)
        XCTAssertFalse(good.body.isEmpty)

        CYLJSBridgeCronet.setHostMappings(["cyl-mapped.invalid": "::1"])
        let bad = run("http://cyl-mapped.invalid:8099/")
        XCTAssertNotNil(bad.error, "an address where nothing listens (::1; the server is on 127.0.0.1) fails, which proves the mapping is used")

        CYLJSBridgeCronet.install(hostMappings: ["cyl-mapped.invalid": "127.0.0.1"])
        let again = run("http://cyl-mapped.invalid:8099/")
        XCTAssertNil(again.error, "back to the serving address works again")
        XCTAssertEqual(again.status, 200)
        // [EN] A POST on the rebuilt engine (the local Python server answers 501 to POST: any answer shows it was sent).
        // [CN] 重建后的引擎上发 POST（本机 Python 服务对 POST 回 501：有应答即说明已发出）。
        let posted = run("http://cyl-mapped.invalid:8099/", post: "a=1")
        XCTAssertNil(posted.error)
        XCTAssertNotNil(posted.status)
    }

    // [EN] `install(hostMappings:)` after `setHostMappings`: the mappings passed to `install` are merged over the table in force (they were dropped before), so a request to either name reaches the server.
    // [CN] 在 `setHostMappings` 之后调用 `install(hostMappings:)`：传给 `install` 的映射合并在生效的表之上（此前被丢弃），因此发往两个域名的请求都能到达服务器。
    func testInstallMergesItsOwnMappingsOverTheTableInForce() {
        let server = CYLLocalHTTPServer()
        XCTAssertTrue(server.start())
        defer { server.stop() }
        let done = expectation(description: "table")
        CYLWebHostMapping.setHostMappings(["cyl-table.invalid": "127.0.0.1"]) { _ in done.fulfill() }
        wait(for: [done], timeout: 30)
        defer { CYLWebHostMapping.stop(); CYLJSBridgeCronet.uninstall() }
        XCTAssertTrue(CYLJSBridgeCronet.install(hostMappings: ["cyl-own.invalid": "127.0.0.1"]))
        let own = run("http://cyl-own.invalid:\(server.port)/echo")
        XCTAssertNil(own.error, "the mapping passed to install is used")
        XCTAssertEqual(own.status, 200)
        let table = run("http://cyl-table.invalid:\(server.port)/echo")
        XCTAssertNil(table.error, "the table in force stays")
        XCTAssertEqual(table.status, 200)
    }
}
