import XCTest
import WebKit
import Network
import Security
@testable import CYLWebViewController
@testable import CYLWebViewControllerNetworkEngine

/// [EN] A local HTTPS server for the tests (Network framework, one identity from `CYLTestOnlyTLSFixtures`). Every request is answered with "<Host header>|<SNI>" and a CORS header;
///      `seen` holds the pairs the server saw. [CN] 测试用的本地 HTTPS 服务（Network framework，使用 `CYLTestOnlyTLSFixtures` 的一个身份）。每个请求都应答 "<Host 头>|<SNI>" 并带 CORS 头；
///      `seen` 记录服务器看到的配对。
private final class CYLLocalTLSServer: @unchecked Sendable {
    private let listener: NWListener
    private let queue = DispatchQueue(label: "cyl.test.tls")
    private let lock = NSLock()
    private var pairs: [String] = []
    private var failedHandshakes = 0
    private var connectionCount = 0
    private(set) var port: UInt16 = 0

    init?(identityBase64: String) {
        let clean = identityBase64.filter { !$0.isWhitespace }
        guard let data = Data(base64Encoded: clean) else { return nil }
        var items: CFArray?
        guard SecPKCS12Import(data as CFData, [kSecImportExportPassphrase as String: CYLTestOnlyTLSFixtures.password] as CFDictionary, &items) == errSecSuccess,
              let first = (items as? [[String: Any]])?.first, let raw = first[kSecImportItemIdentity as String],
              CFGetTypeID(raw as CFTypeRef) == SecIdentityGetTypeID(),
              let identity = sec_identity_create(unsafeDowncast(raw as AnyObject, to: SecIdentity.self)) else { return nil }
        let tls = NWProtocolTLS.Options()
        sec_protocol_options_set_local_identity(tls.securityProtocolOptions, identity)
        sec_protocol_options_set_min_tls_protocol_version(tls.securityProtocolOptions, .TLSv12)
        guard let listener = try? NWListener(using: NWParameters(tls: tls, tcp: NWProtocolTCP.Options()), on: .any) else { return nil }
        self.listener = listener
    }

    func start() -> Bool {
        let ready = DispatchSemaphore(value: 0)
        listener.stateUpdateHandler = { [weak self] state in
            if case .ready = state { self?.port = self?.listener.port?.rawValue ?? 0; ready.signal() }
            if case .failed = state { ready.signal() }
        }
        listener.newConnectionHandler = { [weak self] connection in self?.serve(connection) }
        listener.start(queue: queue)
        _ = ready.wait(timeout: .now() + 10)
        return port != 0
    }

    func stop() { listener.cancel() }

    /// [EN] How many connections reached the server: a refused certificate still shows here (the client connected, then ended the handshake), so "nothing seen" is not "nothing tried".
    ///      [CN] 到达服务器的连接数：被拒绝的证书也会在这里出现（客户端已连接，随后结束握手），所以"没有看到请求"不等于"没有尝试"。
    var connections: Int { lock.lock(); defer { lock.unlock() }; return connectionCount }

    /// [EN] "Host|SNI" of each request that arrived. [CN] 每个到达请求的 "Host|SNI"。
    var seen: [String] { lock.lock(); defer { lock.unlock() }; return pairs }

    private func serve(_ connection: NWConnection) {
        lock.lock(); connectionCount += 1; lock.unlock()
        connection.stateUpdateHandler = { [weak self] state in
            if case .failed = state { self?.lock.lock(); self?.failedHandshakes += 1; self?.lock.unlock() }
        }
        connection.start(queue: queue)
        connection.receive(minimumIncompleteLength: 1, maximumLength: 8192) { [weak self] data, _, _, _ in
            guard let self, let data, let text = String(data: data, encoding: .utf8) else { connection.cancel(); return }
            let host = text.components(separatedBy: "\r\n").first { $0.lowercased().hasPrefix("host:") }.map { String($0.dropFirst(5)).trimmingCharacters(in: .whitespaces) } ?? ""
            var sni = ""
            if let metadata = connection.metadata(definition: NWProtocolTLS.definition) as? NWProtocolTLS.Metadata,
               let name = sec_protocol_metadata_get_server_name(metadata.securityProtocolMetadata) {
                sni = String(cString: name)
            }
            let pair = "\(host)|\(sni)"
            self.lock.lock(); self.pairs.append(pair); self.lock.unlock()
            let body = pair
            let head = "HTTP/1.1 200 OK\r\nContent-Type: text/plain\r\nAccess-Control-Allow-Origin: *\r\nContent-Length: \(body.utf8.count)\r\nConnection: close\r\n\r\n"
            connection.send(content: Data((head + body).utf8), completion: .contentProcessed { _ in connection.cancel() })
        }
    }
}

/// [EN] HTTPS with a mapped host through the libcurl engine: the engine connects to the mapped address, and keeps the host name for SNI, the `Host` header and the certificate check.
///      The CA is given with `caFilePath` (`install(configure:)`); the check of the certificate is on in every case. The server is local, its certificates come from `CYLTestOnlyTLSFixtures`.
/// [CN] 经 libcurl 引擎、使用映射域名的 HTTPS：引擎连接到映射的地址，并保留域名用于 SNI、`Host` 头与证书校验。CA 通过 `caFilePath`（`install(configure:)`）提供；
///      所有情况下证书校验都保持开启。服务器在本地，证书来自 `CYLTestOnlyTLSFixtures`。
final class CYLJSBridgeNetworkEngineTLSTests: XCTestCase {
    private var pageServer = CYLLocalHTTPServer()
    private var tlsServer: CYLLocalTLSServer?
    private var window: UIWindow?
    private var engine: CYLJSBridgeEngine?
    private var caFile = ""
    private let host = "cyl-tls-ok.test"

    override func setUpWithError() throws {
        try super.setUpWithError()
        pageServer = CYLLocalHTTPServer()
        XCTAssertTrue(pageServer.start())
        caFile = NSTemporaryDirectory() + "cyl-test-ca-\(UUID().uuidString).pem"
        try CYLTestOnlyTLSFixtures.caPEM.write(toFile: caFile, atomically: true, encoding: .utf8)
    }

    override func tearDown() {
        CYLJSBridgeNetworkEngine.uninstall()
        CYLJSBridgeConfig.ajaxTransport = nil
        engine?.config.enableAjaxHook = false
        engine = nil
        window?.isHidden = true
        window = nil
        tlsServer?.stop()
        pageServer.stop()
        try? FileManager.default.removeItem(atPath: caFile)
        super.tearDown()
    }

    private func startTLS(_ identity: String) throws -> CYLLocalTLSServer {
        let server = try XCTUnwrap(CYLLocalTLSServer(identityBase64: identity), "the test identity loads")
        XCTAssertTrue(server.start())
        tlsServer = server
        return server
    }

    private func showHookedPage() -> CYLWebView {
        let webView = makeWebView()
        window = UIWindow(frame: CGRect(x: 0, y: 0, width: 320, height: 480))
        window?.addSubview(webView)
        window?.isHidden = false
        engine = CYLJSBridgeEngine.injectAjaxHook(into: webView)
        let waiter = CYLNavigationWaiter()
        webView.navigationDelegate = waiter
        loadPage(cylTestURL("http://127.0.0.1:\(pageServer.port)/page"), in: webView, waiter: waiter)
        return webView
    }

    private func get(_ url: String, in webView: CYLWebView) -> String? {
        evaluate("""
        window.cylText = null; var x = new XMLHttpRequest(); x.open('GET', '\(url)', true);
        x.onloadend = function () { window.cylText = x.status + ':' + x.responseText; };
        x.send(null); 1
        """, in: webView)
        let deadline = Date(timeIntervalSinceNow: 40)
        while deadline.timeIntervalSinceNow > 0 {
            if let text = evaluate("window.cylText || ''", in: webView) as? String, !text.isEmpty { return text }
            RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.1))
        }
        return nil
    }

    private func install(mapped name: String, withCA: Bool) throws {
        let file = caFile
        try CYLJSBridgeNetworkEngine.install(hostMappings: [name: "127.0.0.1"]) { configuration in
            if withCA { configuration.caFilePath = file }
        }
    }

    // [EN] The right name and the CA given: 200, and the server saw the host name for the `Host` header and the SNI, not the address.
    // [CN] 域名正确且提供了 CA：200，且服务器在 `Host` 头与 SNI 中看到的是域名而不是地址。
    func testTheRightNameAndTheCAGiven() throws {
        let server = try startTLS(CYLTestOnlyTLSFixtures.okP12Base64)
        try install(mapped: host, withCA: true)
        let webView = showHookedPage()
        let result = get("https://\(host):\(server.port)/tls", in: webView)
        XCTAssertEqual(result, "200:\(host):\(server.port)|\(host)")
        XCTAssertEqual(server.seen, ["\(host):\(server.port)|\(host)"], "Host and SNI are the name, not 127.0.0.1")
    }

    // [EN] A certificate for another name is refused (the name check stays on), although the CA is given.
    // [CN] 另一个域名的证书被拒绝（域名检查保持开启），即使提供了 CA。
    func testACertificateForAnotherNameIsRefused() throws {
        let server = try startTLS(CYLTestOnlyTLSFixtures.otherP12Base64)
        try install(mapped: host, withCA: true)
        let webView = showHookedPage()
        let result = get("https://\(host):\(server.port)/tls", in: webView)
        XCTAssertEqual(result?.hasPrefix("0:"), true, "refused: \(String(describing: result))")
        XCTAssertTrue(server.seen.isEmpty, "no request got through: \(server.seen)")
        XCTAssertGreaterThanOrEqual(server.connections, 1, "the client did connect (the refusal came from the handshake, not from a request that never left)")
    }

    // [EN] Without the CA the certificate is not trusted: refused.
    // [CN] 没有提供 CA 时证书不受信任：被拒绝。
    func testWithoutTheCAThePeerIsRefused() throws {
        let server = try startTLS(CYLTestOnlyTLSFixtures.okP12Base64)
        try install(mapped: host, withCA: false)
        let webView = showHookedPage()
        let result = get("https://\(host):\(server.port)/tls", in: webView)
        XCTAssertEqual(result?.hasPrefix("0:"), true, "refused: \(String(describing: result))")
        XCTAssertTrue(server.seen.isEmpty, "no request got through: \(server.seen)")
        XCTAssertGreaterThanOrEqual(server.connections, 1, "the client did connect (the refusal came from the handshake, not from a request that never left)")
    }
}
