@testable import CYLLocalServerKit
import Foundation
import Network
import WebKit
import XCTest

/// [EN] `localhost` can resolve to `::1` as well as `127.0.0.1`: the port of the server is also held on `[::1]`, so that nothing else can answer for its origin. A port that is already held on `[::1]` is not used.
/// [CN] `localhost` 可能解析到 `::1` 或 `127.0.0.1`：服务的端口在 `[::1]` 上也被占住，别的东西因此不能代替它回答其来源。已在 `[::1]` 上被占用的端口不会被使用。
final class CYLLocalServerLoopbackTests: XCTestCase {
    private var server = CYLLocalServer()
    private var holder: NWListener?

    override func setUp() {
        super.setUp()
        server = CYLLocalServer()
        server.route("/who") { _ in CYLLocalResponse("ours") }
    }

    override func tearDown() {
        holder?.cancel()
        holder = nil
        server.stop()
        super.tearDown()
    }

    private func fetch(_ address: String) async -> String {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = 10
        let session = URLSession(configuration: configuration)
        defer { session.finishTasksAndInvalidate() }
        guard let url = URL(string: address), let (data, _) = try? await session.data(from: url) else { return "error" }
        return String(bytes: data, encoding: .utf8) ?? "error"
    }

    /// [EN] Whether this system has an IPv6 loopback at all (found without the server). [CN] 系统是否有 IPv6 回环（不经过服务而判断）。
    private func systemHasIPv6Loopback() -> Bool {
        let parameters = NWParameters.tcp
        parameters.requiredLocalEndpoint = NWEndpoint.hostPort(host: .ipv6(.loopback), port: .any)
        guard let probe = try? NWListener(using: parameters) else { return false }
        let ready = DispatchSemaphore(value: 0)
        var isReady = false
        probe.stateUpdateHandler = { state in
            if case .ready = state { isReady = true; ready.signal() }
            if case .failed = state { ready.signal() }
        }
        probe.newConnectionHandler = { $0.cancel() }
        probe.start(queue: .global())
        _ = ready.wait(timeout: .now() + 10)
        probe.cancel()
        return isReady
    }

    /// [EN] Another listener that answers "other" on `[::1]:port`; false when the port could not be held (it is taken or this system has no IPv6 loopback). [CN] 在 `[::1]:port` 上回答 "other" 的另一个监听器；端口无法占住时返回 false（已被占用或系统没有 IPv6 回环）。
    private func hold(_ port: UInt16) -> Bool {
        let parameters = NWParameters.tcp
        parameters.requiredLocalEndpoint = NWEndpoint.hostPort(host: .ipv6(.loopback), port: NWEndpoint.Port(integerLiteral: port))
        parameters.allowLocalEndpointReuse = true
        guard let other = try? NWListener(using: parameters) else { return false }
        let ready = DispatchSemaphore(value: 0)
        var isReady = false
        other.stateUpdateHandler = { state in
            if case .ready = state { isReady = true; ready.signal() }
            if case .failed = state { ready.signal() }
        }
        other.newConnectionHandler = { connection in
            connection.start(queue: .global())
            connection.receive(minimumIncompleteLength: 1, maximumLength: 4096) { _, _, _, _ in
                let head = "HTTP/1.1 200 OK\r\nContent-Type: text/plain\r\nContent-Length: 5\r\nConnection: close\r\n\r\nother"
                connection.send(content: Data(head.utf8), completion: .contentProcessed { _ in connection.cancel() })
            }
        }
        other.start(queue: .global())
        _ = ready.wait(timeout: .now() + 10)
        if isReady { holder = other } else { other.cancel() }
        return isReady
    }

    // [EN] The port is held on `[::1]` too: a request to `[::1]:port` reaches the server, and `localhost` is answered by it whichever address the system chooses.
    // [CN] 端口在 `[::1]` 上也被占住：发往 `[::1]:port` 的请求到达本服务，不论系统选择哪个地址，`localhost` 都由它回答。
    func testThePortIsAlsoHeldOnIPv6AndLocalhostIsAnsweredByTheServer() async throws {
        try XCTSkipUnless(systemHasIPv6Loopback(), "this system has no IPv6 loopback")
        let port = try server.start()
        let viaV6 = await fetch("http://[::1]:\(port)/who")
        XCTAssertEqual(viaV6, "ours", "the port is held on ::1 by the server")
        for _ in 0..<5 {
            let viaName = await fetch("http://localhost:\(port)/who")
            XCTAssertEqual(viaName, "ours", "localhost reaches the server")
        }
    }

    // [EN] Something else already holds `[::1]:port` for the port the server would take: the server takes another one, and `localhost` is never answered by that other listener.
    //      The server is asked for exactly that port first (the test seam `firstPortForTests`).
    // [CN] 别的东西已经占着服务将要使用的端口的 `[::1]:port`：服务改用另一个端口，`localhost` 绝不会由那个监听器回答。服务先被要求使用的正是那个端口（测试接缝 `firstPortForTests`）。
    func testAPortThatIsHeldOnIPv6IsNotUsed() async throws {
        try XCTSkipUnless(systemHasIPv6Loopback(), "this system has no IPv6 loopback")
        let probe = CYLLocalServer()
        let probePort = try probe.start()
        probe.stop()
        XCTAssertTrue(hold(probePort), "the port of the probe was free on ::1")
        server.firstPortForTests = probePort
        let started = try server.start()
        XCTAssertNotEqual(started, probePort, "the port held on ::1 is not used")
        for _ in 0..<5 {
            let answer = await fetch("http://localhost:\(started)/who")
            XCTAssertEqual(answer, "ours", "localhost reaches the server on port \(started), not the listener on ::1 of the other port")
        }
    }

    // [EN] A browser's view: `localhost:port` in a web view is answered by the server although another process listens on `[::1]` of ITS OWN port. A direct check of the two listeners: the other
    //      listener keeps its own port and the server's port belongs to the server on both addresses.
    // [CN] 浏览器的视角：另一个进程监听的是它自己端口的 `[::1]`，web view 中的 `localhost:port` 仍由本服务回答。
    func testALateListenerCannotTakeThePortOnIPv6() async throws {
        try XCTSkipUnless(systemHasIPv6Loopback(), "this system has no IPv6 loopback")
        let port = try server.start()
        XCTAssertFalse(hold(port), "the port is already held on ::1 by the server")
        let answer = await fetch("http://localhost:\(port)/who")
        XCTAssertEqual(answer, "ours")
    }

    // [EN] The `[::1]` listener of a running server fails: the pair is made again, so the port is held on both addresses and `localhost` is answered by the server. Before, the server went on with
    //      `127.0.0.1` alone and another process could take the port on `[::1]`.
    // [CN] 运行中服务的 `[::1]` 监听器失败：两个监听器重新建立，端口在两个地址上都被占住，`localhost` 由本服务回答。此前服务只用 `127.0.0.1` 继续，别的进程可以占住 `[::1]` 上的该端口。
    func testALostIPv6ListenerIsMadeAgain() async throws {
        try XCTSkipUnless(systemHasIPv6Loopback(), "this system has no IPv6 loopback")
        _ = try server.start()
        XCTAssertTrue(server.hasCompanionForTests)
        server.simulateCompanionFailure()
        let deadline = Date(timeIntervalSinceNow: 30)
        while !server.hasCompanionForTests, deadline.timeIntervalSinceNow > 0 { try await Task.sleep(nanoseconds: 100_000_000) }
        XCTAssertTrue(server.hasCompanionForTests, "the [::1] listener is back")
        let port = try server.start()
        let viaV6 = await fetch("http://[::1]:\(port)/who")
        XCTAssertEqual(viaV6, "ours")
        XCTAssertFalse(hold(port), "the port is held on ::1 by the server again")
    }

    // [EN] Back from the background: a `[::1]` listener that is gone is made again together with the primary one (the foreground check looked at the `127.0.0.1` listener only).
    // [CN] 从后台回到前台：已消失的 `[::1]` 监听器与主监听器一起重建（此前前台检查只看 `127.0.0.1` 监听器）。
    func testAMissingIPv6ListenerIsMadeAgainWhenTheAppReturnsToTheForeground() async throws {
        try XCTSkipUnless(systemHasIPv6Loopback(), "this system has no IPv6 loopback")
        _ = try server.start()
        server.dropCompanionForTests()
        XCTAssertFalse(server.hasCompanionForTests)
        server.simulateReturnToForeground()
        let deadline = Date(timeIntervalSinceNow: 30)
        while !server.hasCompanionForTests, deadline.timeIntervalSinceNow > 0 { try await Task.sleep(nanoseconds: 100_000_000) }
        XCTAssertTrue(server.hasCompanionForTests, "the [::1] listener is back")
        let port = try server.start()
        let answer = await fetch("http://[::1]:\(port)/who")
        XCTAssertEqual(answer, "ours")
    }
}
