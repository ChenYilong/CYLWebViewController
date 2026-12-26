//
//  CYLLocalServerTests.swift
//  CYLLocalServerKitTests
//
//  [EN] Runs the real `CYLLocalServer` on the loopback interface and talks to it with `URLSession` (and, where URLSession would
//       change the request, with a raw `NWConnection`): GET / POST echo, longest-prefix routing, 404 / 500, the token, repeated
//       `Set-Cookie`, the assets route (MIME, `..` refused), stop frees the port, `127.0.0.1` and `localhost` reach it, a request
//       that arrives in two packets, a body over the limit. Written without a Swift toolchain, then compiled and run by CI (13 cases passed, run 50181726793); the
//       style is `async` tests, as `CYLWebHostMappingTests` and `CYLOfflinePackageTests`.
//  [CN] 在回环接口上运行真实的 `CYLLocalServer`，用 `URLSession` 访问（URLSession 会改动请求的地方改用原始 `NWConnection`）：
//       GET / POST 回显、最长前缀路由、404 / 500、令牌、重复的 `Set-Cookie`、资源路由（MIME、拒绝 `..`）、stop 释放端口、
//       `127.0.0.1` 与 `localhost` 都能访问、分两个包到达的请求、超限的请求体。编写时未编译（那里没有 Swift 工具链），之后在 CI 的 macOS 模拟器上 13 个用例全部通过（run 50181726793）；
//       风格为 `async` 测试，与 `CYLWebHostMappingTests`、`CYLOfflinePackageTests` 一致。
//

@testable import CYLLocalServerKit
import Darwin
import Foundation
import Network
import XCTest

/// [EN] Does not follow redirects, so that a test sees the 302 itself. [CN] 不跟随重定向，使测试能看到 302 本身。
private final class CYLNoRedirect: NSObject, URLSessionTaskDelegate {
    func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
                    newRequest request: URLRequest, completionHandler: @escaping (URLRequest?) -> Void) {
        completionHandler(nil)
    }
}

final class CYLLocalServerTests: XCTestCase {
    private var server: CYLLocalServer!
    private let noRedirect = CYLNoRedirect()

    override func setUp() {
        super.setUp()
        server = CYLLocalServer()
    }

    override func tearDown() {
        server.stop()
        server = nil
        super.tearDown()
    }

    // MARK: helpers / 辅助

    private func fetch(_ url: URL, method: String = "GET", body: Data? = nil, headers: [String: String] = [:]) async throws -> (HTTPURLResponse, Data) {
        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 10)
        request.httpMethod = method
        request.httpBody = body
        for (name, value) in headers { request.setValue(value, forHTTPHeaderField: name) }
        let configuration = URLSessionConfiguration.ephemeral
        configuration.httpCookieStorage = nil
        let session = URLSession(configuration: configuration, delegate: noRedirect, delegateQueue: nil)
        defer { session.finishTasksAndInvalidate() }
        let (data, response) = try await session.data(for: request)
        return (try XCTUnwrap(response as? HTTPURLResponse), data)
    }

    private func url(_ path: String, host: String = "127.0.0.1") throws -> URL {
        try XCTUnwrap(URL(string: server.origin(host: host) + path))
    }

    private func text(_ data: Data) -> String { String(decoding: data, as: UTF8.self) }

    /// [EN] Sends `parts` one after the other (0.2 s apart) over one TCP connection and returns everything the server wrote until
    ///      it closed the connection. [CN] 在一个 TCP 连接上依次发送 `parts`（间隔 0.2 秒），返回服务器在关闭连接之前写出的全部内容。
    private func raw(_ parts: [String]) async throws -> String {
        let port = try XCTUnwrap(NWEndpoint.Port(rawValue: server.port))
        return try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<String, Error>) in
            let connection = NWConnection(host: "127.0.0.1", port: port, using: .tcp)
            let queue = DispatchQueue(label: "CYLLocalServerTests.raw")
            var received = Data()
            var done = false
            func finish(_ result: Result<String, Error>) {
                guard !done else { return }
                done = true
                connection.cancel()
                continuation.resume(with: result)
            }
            func readMore() {
                connection.receive(minimumIncompleteLength: 1, maximumLength: 65536) { data, _, isComplete, error in
                    if let data = data { received.append(data) }
                    if isComplete || error != nil {
                        finish(.success(String(decoding: received, as: UTF8.self)))
                    } else {
                        readMore()
                    }
                }
            }
            func sendPart(_ index: Int) {
                guard index < parts.count else { return }
                connection.send(content: Data(parts[index].utf8), completion: .contentProcessed({ error in
                    if let error = error {
                        finish(.failure(error))
                    } else {
                        queue.asyncAfter(deadline: .now() + 0.2) { sendPart(index + 1) }
                    }
                }))
            }
            connection.stateUpdateHandler = { state in
                switch state {
                case .ready:
                    sendPart(0)
                    readMore()
                case .failed(let error):
                    finish(.failure(error))
                default:
                    break
                }
            }
            queue.asyncAfter(deadline: .now() + 10) { finish(.failure(URLError(.timedOut))) }
            connection.start(queue: queue)
        }
    }

    // MARK: tests / 测试

    func testStartGivesAPortAndStartTwiceIsSafe() throws {
        XCTAssertEqual(server.port, 0)
        XCTAssertFalse(server.isRunning)
        let first = try server.start()
        XCTAssertNotEqual(first, 0)
        XCTAssertTrue(server.isRunning)
        let second = try server.start()
        XCTAssertEqual(first, second)
        XCTAssertEqual(server.port, first)
        XCTAssertEqual(server.origin(), "http://127.0.0.1:\(first)")
        XCTAssertEqual(server.origin(host: "localhost"), "http://localhost:\(first)")
    }

    func testGetAndPostEcho() async throws {
        server.route("/echo") { request in
            CYLLocalResponse("echo:\(request.method):\(request.bodyText):\(request.headers["content-type"] ?? "-"):\(request.param("a") ?? "-")",
                             contentType: "text/plain; charset=utf-8")
        }
        try server.start()
        let (get, getBody) = try await fetch(try url("/echo?a=x%20y"))
        XCTAssertEqual(get.statusCode, 200)
        XCTAssertEqual(text(getBody), "echo:GET::-:x y")
        XCTAssertEqual(get.value(forHTTPHeaderField: "Content-Type"), "text/plain; charset=utf-8")
        let (post, postBody) = try await fetch(try url("/echo"), method: "POST", body: Data("hello 你好".utf8), headers: ["Content-Type": "application/json"])
        XCTAssertEqual(post.statusCode, 200)
        XCTAssertEqual(text(postBody), "echo:POST:hello 你好:application/json:-")
    }

    func testLongestPrefixWinsAndUnknownIs404() async throws {
        server.route("/a") { _ in CYLLocalResponse("a") }
        server.route("/a/b") { _ in CYLLocalResponse("ab") }
        server.route("/a/b/c") { _ in CYLLocalResponse("abc") }
        try server.start()
        let (_, one) = try await fetch(try url("/a/b/x"))
        XCTAssertEqual(text(one), "ab")
        let (_, two) = try await fetch(try url("/a/q"))
        XCTAssertEqual(text(two), "a")
        let (_, three) = try await fetch(try url("/a/b/c/d"))
        XCTAssertEqual(text(three), "abc")
        let (missing, _) = try await fetch(try url("/zzz"))
        XCTAssertEqual(missing.statusCode, 404)
    }

    // [EN] FIX (review of #57): a prefix is whole path segments. [CN] 评审 #57：前缀按完整路径段匹配。
    func testPrefixMatchesWholeSegmentsOnly() async throws {
        server.route("/echo") { _ in CYLLocalResponse("echo") }
        server.route("/dir/") { _ in CYLLocalResponse("dir") }
        try server.start()
        let (_, exact) = try await fetch(try url("/echo"))
        XCTAssertEqual(text(exact), "echo")
        let (_, below) = try await fetch(try url("/echo/x"))
        XCTAssertEqual(text(below), "echo")
        let (other, _) = try await fetch(try url("/echoes"))
        XCTAssertEqual(other.statusCode, 404)
        let (_, slash) = try await fetch(try url("/dir/a/b"))
        XCTAssertEqual(text(slash), "dir")
    }

    func testRouteReplacedByTheSamePrefix() async throws {
        server.route("/r") { _ in CYLLocalResponse("old") }
        server.route("/r") { _ in CYLLocalResponse("new") }
        try server.start()
        let (_, body) = try await fetch(try url("/r"))
        XCTAssertEqual(text(body), "new")
    }

    func testThrowingHandlerIs500AndServerKeepsWorking() async throws {
        struct Boom: Error {}
        server.route("/boom") { _ in throw Boom() }
        server.route("/ok") { _ in CYLLocalResponse("ok") }
        try server.start()
        let (boom, _) = try await fetch(try url("/boom"))
        XCTAssertEqual(boom.statusCode, 500)
        let (ok, body) = try await fetch(try url("/ok"))
        XCTAssertEqual(ok.statusCode, 200)
        XCTAssertEqual(text(body), "ok")
    }

    func testStatusAndRedirectAreSentAsAnswered() async throws {
        server.route("/teapot") { _ in CYLLocalResponse("short and stout", status: 418, contentType: "text/plain") }
        server.route("/go") { _ in CYLLocalResponse.redirect("/dest") }
        try server.start()
        let (teapot, _) = try await fetch(try url("/teapot"))
        XCTAssertEqual(teapot.statusCode, 418)
        let (redirect, _) = try await fetch(try url("/go"))
        XCTAssertEqual(redirect.statusCode, 302)
        XCTAssertEqual(redirect.value(forHTTPHeaderField: "Location"), "/dest")
    }

    func testTokenIsRequired() async throws {
        server.route("/secret") { _ in CYLLocalResponse("granted") }
        let token = CYLLocalServer.randomToken()
        XCTAssertEqual(token.count, 32)
        try server.start(token: token)
        let (none, _) = try await fetch(try url("/secret"))
        XCTAssertEqual(none.statusCode, 403)
        let (wrong, _) = try await fetch(try url("/secret?token=nope"))
        XCTAssertEqual(wrong.statusCode, 403)
        let (query, queryBody) = try await fetch(try url("/secret?token=\(token)"))
        XCTAssertEqual(query.statusCode, 200)
        XCTAssertEqual(text(queryBody), "granted")
        let (header, _) = try await fetch(try url("/secret"), headers: ["x-cyl-token": token])
        XCTAssertEqual(header.statusCode, 200)
    }

    // [EN] An empty token is refused: with it, a request of `?token=` would have been enough. A server with no token is `start()` or `start(token: nil)`.
    // [CN] 空令牌被拒绝：否则带 `?token=` 的请求就足够了。没有令牌的服务是 `start()` 或 `start(token: nil)`。
    func testAnEmptyTokenIsRefused() async throws {
        server.route("/secret") { _ in CYLLocalResponse("granted") }
        XCTAssertThrowsError(try server.start(token: "")) { error in
            guard case CYLLocalServerError.emptyToken = error else { return XCTFail("\(error)") }
        }
        XCTAssertFalse(server.isRunning, "nothing was started")
        try server.start(token: nil)
        let (open, _) = try await fetch(try url("/secret"))
        XCTAssertEqual(open.statusCode, 200, "nil is a server without a token")
    }

    func testRepeatedSetCookieSurvives() async throws {
        server.route("/cookies") { _ in
            CYLLocalResponse("set", headers: [("Set-Cookie", "a=1; Path=/"), ("Set-Cookie", "b=2; Path=/; HttpOnly")])
        }
        try server.start()
        let target = try url("/cookies")
        let (response, _) = try await fetch(target)
        let fields = response.allHeaderFields.reduce(into: [String: String]()) { result, pair in
            if let key = pair.key as? String, let value = pair.value as? String { result[key] = value }
        }
        let names = Set(HTTPCookie.cookies(withResponseHeaderFields: fields, for: target).map { $0.name })
        XCTAssertEqual(names, ["a", "b"])
    }

    func testAssetRouteServesMimeAndRefusesDotDot() async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent("cyl-local-server-\(UUID().uuidString)")
        let site = directory.appendingPathComponent("site")
        try FileManager.default.createDirectory(at: site.appendingPathComponent("sub"), withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        try "<html>index</html>".write(to: site.appendingPathComponent("index.html"), atomically: true, encoding: .utf8)
        try "var x = 1".write(to: site.appendingPathComponent("app.js"), atomically: true, encoding: .utf8)
        try "body {}".write(to: site.appendingPathComponent("sub/page.css"), atomically: true, encoding: .utf8)
        try Data([0, 0x61, 0x73, 0x6d]).write(to: site.appendingPathComponent("m.wasm"))
        try "top secret".write(to: directory.appendingPathComponent("secret.txt"), atomically: true, encoding: .utf8)
        try "dots".write(to: site.appendingPathComponent("a..b.txt"), atomically: true, encoding: .utf8)
        server.assetRoute("/web/", directory: site)
        try server.start()

        let (index, indexBody) = try await fetch(try url("/web/"))
        XCTAssertEqual(index.statusCode, 200)
        XCTAssertEqual(text(indexBody), "<html>index</html>")
        XCTAssertEqual(index.value(forHTTPHeaderField: "Content-Type"), "text/html; charset=utf-8")
        let (js, _) = try await fetch(try url("/web/app.js"))
        XCTAssertEqual(js.value(forHTTPHeaderField: "Content-Type"), "text/javascript; charset=utf-8")
        let (css, _) = try await fetch(try url("/web/sub/page.css"))
        XCTAssertEqual(css.value(forHTTPHeaderField: "Content-Type"), "text/css; charset=utf-8")
        let (wasm, wasmBody) = try await fetch(try url("/web/m.wasm"))
        XCTAssertEqual(wasm.value(forHTTPHeaderField: "Content-Type"), "application/wasm")
        XCTAssertEqual(wasmBody.count, 4)
        // [EN] Two dots inside a name are not a parent directory. [CN] 文件名里的两个点不是上级目录。
        let (dots, dotsBody) = try await fetch(try url("/web/a..b.txt"))
        XCTAssertEqual(dots.statusCode, 200)
        XCTAssertEqual(text(dotsBody), "dots")
        let (missing, _) = try await fetch(try url("/web/nope.html"))
        XCTAssertEqual(missing.statusCode, 404)

        // [EN] URLSession would normalise `..`, so these go out as raw bytes (plain and percent-encoded). [CN] URLSession 会规范化 `..`，所以用原始字节发送（明文与百分号编码）。
        let plain = try await raw(["GET /web/../secret.txt HTTP/1.1\r\nHost: x\r\n\r\n"])
        XCTAssertTrue(plain.hasPrefix("HTTP/1.1 404"), plain)
        XCTAssertFalse(plain.contains("top secret"))
        let encoded = try await raw(["GET /web/%2e%2e/secret.txt HTTP/1.1\r\nHost: x\r\n\r\n"])
        XCTAssertTrue(encoded.hasPrefix("HTTP/1.1 404"), encoded)
        XCTAssertFalse(encoded.contains("top secret"))
    }

    func testBothHostsReachTheServer() async throws {
        server.route("/dns") { request in CYLLocalResponse("host \(request.host)", contentType: "text/plain") }
        let port = try server.start()
        let (ip, ipBody) = try await fetch(try url("/dns", host: "127.0.0.1"))
        XCTAssertEqual(ip.statusCode, 200)
        XCTAssertEqual(text(ipBody), "host 127.0.0.1:\(port)")
        let (name, nameBody) = try await fetch(try url("/dns", host: "localhost"))
        XCTAssertEqual(name.statusCode, 200)
        XCTAssertEqual(text(nameBody), "host localhost:\(port)")
    }

    func testRequestInTwoPacketsAndConnectionClose() async throws {
        server.route("/echo") { request in CYLLocalResponse("echo:\(request.bodyText)", contentType: "text/plain") }
        try server.start()
        let answer = try await raw(["POST /echo HTTP/1.1\r\nHost: x\r\nContent-Le", "ngth: 11\r\n\r\nhello", " world"])
        XCTAssertTrue(answer.hasPrefix("HTTP/1.1 200 OK"), answer)
        XCTAssertTrue(answer.contains("Connection: close"), answer)
        XCTAssertTrue(answer.hasSuffix("echo:hello world"), answer)
    }

    func testBodyOverTheLimitAndChunkedAreRefused() async throws {
        server.route("/echo") { _ in CYLLocalResponse("should not run") }
        try server.start()
        let tooBig = try await raw(["POST /echo HTTP/1.1\r\nHost: x\r\nContent-Length: 99999999999\r\n\r\n"])
        XCTAssertTrue(tooBig.hasPrefix("HTTP/1.1 413"), tooBig)
        let chunked = try await raw(["POST /echo HTTP/1.1\r\nHost: x\r\nTransfer-Encoding: chunked\r\n\r\n0\r\n\r\n"])
        XCTAssertTrue(chunked.hasPrefix("HTTP/1.1 501"), chunked)
        let garbage = try await raw(["nonsense\r\n\r\n"])
        XCTAssertTrue(garbage.hasPrefix("HTTP/1.1 400"), garbage)
    }

    func testRepeatedHeaderLinesAreJoinedAndCookieIsOneList() async throws {
        server.route("/h") { request in CYLLocalResponse("cookie=\(request.headers["cookie"] ?? "-")|x=\(request.headers["x-multi"] ?? "-")") }
        try server.start()
        let answer = try await raw(["GET /h HTTP/1.1\r\nHost: x\r\nCookie: a=1\r\nCookie: b=2\r\nX-Multi: p\r\nX-Multi: q\r\n\r\n"])
        XCTAssertTrue(answer.hasSuffix("cookie=a=1; b=2|x=p, q"), answer)
    }

    func testHeadHasNoBody() async throws {
        server.route("/ping") { _ in CYLLocalResponse("pong") }
        try server.start()
        let answer = try await raw(["HEAD /ping HTTP/1.1\r\nHost: x\r\n\r\n"])
        XCTAssertTrue(answer.hasPrefix("HTTP/1.1 200"), answer)
        XCTAssertTrue(answer.hasSuffix("\r\n\r\n"), answer)
        XCTAssertFalse(answer.contains("pong"), answer)
    }

    func testACompleteRequestWithHeadersOverTheLimitIsAlso431() async throws {
        server.route("/ping") { _ in CYLLocalResponse("pong") }
        try server.start()
        // [EN] The blank line arrives in the same read: found on a simulator, a 70 KB header used to answer 200. [CN] 空行在同一次读取中到达：在模拟器上发现，70 KB 的头曾得到 200。
        let answer = try await raw(["GET /ping HTTP/1.1\r\nHost: x\r\nX-Long: " + String(repeating: "a", count: 70 * 1024) + "\r\n\r\n"])
        XCTAssertTrue(answer.hasPrefix("HTTP/1.1 431"), answer)
    }

    func testHeadersOverTheLimitAre431() async throws {
        server.route("/ping") { _ in CYLLocalResponse("pong") }
        try server.start()
        // [EN] Just over the 64 KiB limit and never terminated. [CN] 刚超过 64 KiB 上限，且没有结束空行。
        let answer = try await raw(["GET /ping HTTP/1.1\r\nX-Long: " + String(repeating: "a", count: 64 * 1024)])
        XCTAssertTrue(answer.hasPrefix("HTTP/1.1 431"), answer)
    }

    func testStopFreesThePort() async throws {
        server.route("/ping") { _ in CYLLocalResponse("pong") }
        let port = try server.start()
        let (before, _) = try await fetch(try url("/ping"))
        XCTAssertEqual(before.statusCode, 200)
        server.stop()
        XCTAssertFalse(server.isRunning)
        XCTAssertEqual(server.port, 0)
        // [EN] `stop()` returns once the socket is closed: the very next connection is refused, no polling. [CN] `stop()` 在 socket 关闭后才返回：紧接着的连接即被拒绝，无需轮询。
        let target = try XCTUnwrap(URL(string: "http://127.0.0.1:\(port)/ping"))
        do {
            _ = try await fetch(target)
            XCTFail("the port \(port) still answers right after stop()")
        } catch {
            // refused, as expected
        }
        // [EN] And the server can start again, with routes kept. [CN] 并且可以再次启动，路由保留。
        let again = try server.start()
        XCTAssertNotEqual(again, 0)
        let (after, body) = try await fetch(try url("/ping"))
        XCTAssertEqual(after.statusCode, 200)
        XCTAssertEqual(text(body), "pong")
    }

    /// [EN] A TCP connect to 127.0.0.1:`port` with `connect(2)`, nothing in between: true when it is refused. [CN] 用 `connect(2)` 直接连接 127.0.0.1:`port`，中间没有任何环节：被拒绝时返回 true。
    private func connectIsRefused(_ port: UInt16) -> Bool {
        let descriptor = socket(AF_INET, SOCK_STREAM, 0)
        guard descriptor >= 0 else { return false }
        defer { close(descriptor) }
        var address = sockaddr_in()
        address.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
        address.sin_family = sa_family_t(AF_INET)
        address.sin_port = port.bigEndian
        address.sin_addr.s_addr = inet_addr("127.0.0.1")
        let result = withUnsafePointer(to: &address) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { connect(descriptor, $0, socklen_t(MemoryLayout<sockaddr_in>.size)) }
        }
        return result != 0 && errno == ECONNREFUSED
    }

    // [EN] `stop()` returns when the socket is closed: the very next `connect(2)` is refused. Many rounds, so a late close would show.
    // [CN] `stop()` 在 socket 关闭时才返回：紧接着的 `connect(2)` 即被拒绝。多轮重复，关闭偏晚就会暴露。
    func testStopFreesThePortForADirectConnectInManyRounds() throws {
        for round in 1...40 {
            let port = try server.start()
            XCTAssertFalse(connectIsRefused(port), "round \(round): the running server accepts a connection")
            server.stop()
            XCTAssertTrue(connectIsRefused(port), "round \(round): the port \(port) is not refused right after stop()")
        }
    }

    // MARK: files below the served folder (FIX: [166]) / 文件夹之下的文件

    func testALinkOutOfTheServedFolderIsNotServedButALinkInsideIs() async throws {
        let fileManager = FileManager.default
        let root = fileManager.temporaryDirectory.appendingPathComponent("cyl-local-link-\(UUID().uuidString)")
        defer { try? fileManager.removeItem(at: root) }
        let site = root.appendingPathComponent("site"), outside = root.appendingPathComponent("outside")
        try fileManager.createDirectory(at: site, withIntermediateDirectories: true)
        try fileManager.createDirectory(at: outside, withIntermediateDirectories: true)
        try "top secret".write(to: outside.appendingPathComponent("s.txt"), atomically: true, encoding: .utf8)
        try "ok".write(to: site.appendingPathComponent("f.txt"), atomically: true, encoding: .utf8)
        try fileManager.createSymbolicLink(at: site.appendingPathComponent("out.txt"), withDestinationURL: outside.appendingPathComponent("s.txt"))
        try fileManager.createSymbolicLink(at: site.appendingPathComponent("in.txt"), withDestinationURL: site.appendingPathComponent("f.txt"))
        // [EN] A target without an extension: the Content-Type comes from the requested name (`in2.txt`), not from the target's name. [CN] 没有扩展名的目标：Content-Type 取自请求的名称（`in2.txt`），而不是目标的名称。
        try "plain".write(to: site.appendingPathComponent("noext"), atomically: true, encoding: .utf8)
        try fileManager.createSymbolicLink(at: site.appendingPathComponent("in2.txt"), withDestinationURL: site.appendingPathComponent("noext"))
        let through = root.appendingPathComponent("through")
        try fileManager.createSymbolicLink(at: through, withDestinationURL: site)
        server.assetRoute("/web/", directory: through)
        try server.start()
        let (file, fileBody) = try await fetch(try url("/web/f.txt"))
        XCTAssertEqual(file.statusCode, 200, "the folder is reached through a link")
        XCTAssertEqual(text(fileBody), "ok")
        let (inside, _) = try await fetch(try url("/web/in.txt"))
        XCTAssertEqual(inside.statusCode, 200, "a link to a file inside the folder")
        let (out, outBody) = try await fetch(try url("/web/out.txt"))
        XCTAssertEqual(out.statusCode, 404, "a link to a file outside the folder")
        XCTAssertFalse(text(outBody).contains("top secret"))
        let (renamed, renamedBody) = try await fetch(try url("/web/in2.txt"))
        XCTAssertEqual(renamed.statusCode, 200)
        XCTAssertEqual(text(renamedBody), "plain")
        XCTAssertTrue((renamed.value(forHTTPHeaderField: "Content-Type") ?? "").hasPrefix("text/plain"), "the type comes from the requested name: \(renamed.value(forHTTPHeaderField: "Content-Type") ?? "")")
        // [EN] The folder link is pointed to another folder later: the next request follows it (the folder is resolved at every request). [CN] 文件夹链接之后改指向另一个文件夹：下一个请求会跟随它（每次请求都解析文件夹）。
        let other = root.appendingPathComponent("other")
        try fileManager.createDirectory(at: other, withIntermediateDirectories: true)
        try "from other".write(to: other.appendingPathComponent("f.txt"), atomically: true, encoding: .utf8)
        try fileManager.removeItem(at: through)
        try fileManager.createSymbolicLink(at: through, withDestinationURL: other)
        let (moved, movedBody) = try await fetch(try url("/web/f.txt"))
        XCTAssertEqual(moved.statusCode, 200, "the link now leads to the other folder")
        XCTAssertEqual(text(movedBody), "from other")
        // [EN] A path with a wrong percent encoding is a 404, not the folder's index. [CN] 百分号编码错误的路径是 404，而不是文件夹的 index。
        try "index".write(to: other.appendingPathComponent("index.html"), atomically: true, encoding: .utf8)
        let (bad, _) = try await fetch(try url("/web/%zz"))
        XCTAssertEqual(bad.statusCode, 404)
    }

    // MARK: the token comes before the body (FIX: [98]) / 令牌先于请求体

    func testTheTokenIsCheckedAsSoonAsTheHeadIsComplete() async throws {
        server.route("/secret") { _ in CYLLocalResponse("granted") }
        try server.start(token: CYLLocalServer.randomToken())
        // [EN] The head promises a body of 1000 bytes that never comes: the 403 must not wait for it. [CN] 请求头声明了 1000 字节的请求体，但它永远不会到来：403 不能等它。
        let started = Date()
        let answer = try await raw(["POST /secret HTTP/1.1\r\nHost: x\r\nContent-Length: 1000\r\n\r\n"])
        XCTAssertTrue(answer.hasPrefix("HTTP/1.1 403"), answer)
        XCTAssertLessThan(Date().timeIntervalSince(started), 5, "the answer did not wait for the body")
    }

    // MARK: a refused upload still gets its answer (FIX) / 被拒绝的上传仍得到应答

    func testARefusedLargeUploadGetsItsAnswerInManyRounds() async throws {
        server.route("/up") { _ in CYLLocalResponse("should not run") }
        try server.start()
        let body = Data(repeating: 0x61, count: 9 * 1024 * 1024)
        for round in 1...15 {
            let (answer, _) = try await fetch(try url("/up"), method: "POST", body: body)
            XCTAssertEqual(answer.statusCode, 413, "round \(round)")
        }
    }

    // MARK: the limits (FIX) / 时限

    func testTheRequestTimeLimitEndsWhenTheRequestIsComplete() async throws {
        // [EN] A limit of 3 s and a handler of 4 s: the whole request arrives long before the limit on any machine, and only the answer outlasts it. [CN] 时限 3 秒、处理器 4 秒：整个请求在任何机器上都远早于时限到达，只有应答超过它。
        let saved = CYLLocalServer.requestTimeLimit
        CYLLocalServer.requestTimeLimit = 3
        defer { CYLLocalServer.requestTimeLimit = saved }
        server.route("/slow") { _ in
            Thread.sleep(forTimeInterval: 4)
            return CYLLocalResponse("slow answer")
        }
        try server.start()
        let (slow, body) = try await fetch(try url("/slow"))
        XCTAssertEqual(slow.statusCode, 200, "the request was complete in time: its answer is not cut off")
        XCTAssertEqual(text(body), "slow answer")
    }

    func testAnIncompleteRequestIsStillCutOffByTheRequestTimeLimit() async throws {
        let saved = CYLLocalServer.requestTimeLimit
        CYLLocalServer.requestTimeLimit = 0.5
        defer { CYLLocalServer.requestTimeLimit = saved }
        server.route("/echo") { _ in CYLLocalResponse("x") }
        try server.start()
        let started = Date()
        let answer = try await raw(["POST /echo HTTP/1.1\r\nHost: x\r\nContent-Length: 10\r\n\r\nabc"])
        XCTAssertEqual(answer, "", "the connection is closed without an answer")
        XCTAssertLessThan(Date().timeIntervalSince(started), 5)
    }

    // MARK: the listener (FIX) / 监听器

    func testAListenerThatFailsInTheForegroundIsMadeAgainOnTheSamePort() async throws {
        server.route("/ping") { _ in CYLLocalResponse("pong") }
        let port = try server.start()
        server.simulateListenerFailure()
        let deadline = Date(timeIntervalSinceNow: 10)
        while !server.isRunning, deadline.timeIntervalSinceNow > 0 { try await Task.sleep(nanoseconds: 100_000_000) }
        XCTAssertTrue(server.isRunning, "the server listens again")
        XCTAssertEqual(server.port, port, "on the port it had")
        let (answer, body) = try await fetch(try url("/ping"))
        XCTAssertEqual(answer.statusCode, 200)
        XCTAssertEqual(text(body), "pong")
    }

    func testTheNumberOfNewListenersIsLimited() throws {
        let saved = (CYLLocalServer.relistenLimit, CYLLocalServer.relistenDelay)
        CYLLocalServer.relistenLimit = 0
        defer { (CYLLocalServer.relistenLimit, CYLLocalServer.relistenDelay) = saved }
        try server.start()
        server.simulateListenerFailure()
        Thread.sleep(forTimeInterval: 0.5)
        XCTAssertFalse(server.isRunning, "with no attempt left the server stays down")
    }

    func testAListenerThatWaitsIsMadeAgainAfterTheBackground() {
        XCTAssertTrue(CYLLocalServer.restartsAfterBackground(.waiting(.posix(.ENETDOWN))))
        XCTAssertTrue(CYLLocalServer.restartsAfterBackground(.failed(.posix(.ECONNABORTED))))
        XCTAssertTrue(CYLLocalServer.restartsAfterBackground(.cancelled))
        XCTAssertFalse(CYLLocalServer.restartsAfterBackground(.ready))
        XCTAssertFalse(CYLLocalServer.restartsAfterBackground(.setup))
    }

    // [EN] The restart itself: a listener that the system parked in `waiting` takes no connection; the return to the foreground makes a new one and the server answers again.
    // [CN] 重启本身：被系统停在 `waiting` 的监听器不接受连接；回到前台时建立新的监听器，服务器重新应答。
    func testAParkedListenerIsReplacedAfterTheBackgroundAndAnswersAgain() async throws {
        server.route("/ping") { _ in CYLLocalResponse("pong") }
        _ = try server.start()
        let before = try await fetch(url("/ping"))
        XCTAssertEqual(text(before.1), "pong")
        server.simulateListenerWaiting()
        var request = URLRequest(url: try url("/ping"), cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 2)
        request.httpMethod = "GET"
        let parked = try? await URLSession(configuration: .ephemeral).data(for: request)
        XCTAssertNil(parked, "the parked listener answers nothing")
        server.simulateReturnToForeground()
        let deadline = Date(timeIntervalSinceNow: 10)
        while !server.isRunning, deadline.timeIntervalSinceNow > 0 { try await Task.sleep(nanoseconds: 100_000_000) }
        XCTAssertTrue(server.isRunning)
        let after = try await fetch(url("/ping"))
        XCTAssertEqual(text(after.1), "pong", "the new listener answers")
    }

    // MARK: the listener, in more detail / 监听器细节

    /// [EN] A plain socket that listens on `port` of 127.0.0.1, so that the server cannot take it. [CN] 在 127.0.0.1 的 `port` 上监听的普通 socket，服务器因此无法占用该端口。
    private func occupy(port: UInt16) -> Int32? {
        let deadline = Date(timeIntervalSinceNow: 5)
        while Date() < deadline {
            let sock = socket(AF_INET, SOCK_STREAM, 0)
            var addr = sockaddr_in()
            addr.sin_family = sa_family_t(AF_INET)
            addr.sin_port = port.bigEndian
            addr.sin_addr.s_addr = inet_addr("127.0.0.1")
            let bound = withUnsafePointer(to: &addr) { $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { bind(sock, $0, socklen_t(MemoryLayout<sockaddr_in>.size)) } }
            if bound == 0, listen(sock, 4) == 0 { return sock }
            close(sock)
            Thread.sleep(forTimeInterval: 0.02)
        }
        return nil
    }

    func testAnOccupiedPortAndALimitOfTwoLeaveTheServerDown() throws {
        let saved = (CYLLocalServer.relistenLimit, CYLLocalServer.relistenDelay)
        CYLLocalServer.relistenLimit = 2
        CYLLocalServer.relistenDelay = 0.3
        defer { (CYLLocalServer.relistenLimit, CYLLocalServer.relistenDelay) = saved }
        let port = try server.start()
        server.simulateListenerFailure()
        let taken = try XCTUnwrap(occupy(port: port), "the plain socket took the port")
        // [EN] The port is free again after 1.5 s: a limit of 3 to 5 would still have an attempt left to take it, a limit of 2 has none (the attempts run at about 0.3 s and 0.9 s (the delay doubles: the second comes 0.6 s after the first); a third would come at about 2.1 s, when the port is free again, so a limit of 3 or more ends with the server up). [CN] 1.5 秒后端口重新空闲：上限为 3 到 5 时还有尝试可以占用它，上限为 2 时没有（两次尝试在约 0.3 秒与 0.9 秒（延迟逐次加倍：第二次比第一次晚 0.6 秒）；第三次在约 2.1 秒，那时端口已空闲，所以上限不小于 3 时服务器最终会运行）。
        Thread.sleep(forTimeInterval: 1.5)
        close(taken)
        Thread.sleep(forTimeInterval: 1.5)
        XCTAssertFalse(server.isRunning, "both attempts found the port taken and no attempt is left")
    }

    func testAnOccupiedPortMakesTheServerTakeAnotherPortWithTheDefaultLimit() throws {
        let saved = CYLLocalServer.relistenDelay
        CYLLocalServer.relistenDelay = 0.3
        defer { CYLLocalServer.relistenDelay = saved }
        let port = try server.start()
        server.simulateListenerFailure()
        let taken = try XCTUnwrap(occupy(port: port), "the plain socket took the port")
        defer { close(taken) }
        let deadline = Date(timeIntervalSinceNow: 20)
        while !server.isRunning, deadline.timeIntervalSinceNow > 0 { Thread.sleep(forTimeInterval: 0.1) }
        XCTAssertTrue(server.isRunning, "after the same-port attempts the server listens on another port")
        XCTAssertNotEqual(server.port, port)
    }

    // [EN] The app comes back to the foreground while a same-port retry waits: the retry makes the listener, on the old port (it is not replaced by one on any port).
    // [CN] 同端口重试正在等待时应用回到前台：由该重试建立监听器，使用旧端口（不会被任意端口的监听器取代）。
    func testReturningToTheForegroundDuringARetryKeepsThePort() throws {
        let saved = CYLLocalServer.relistenDelay
        CYLLocalServer.relistenDelay = 1.0
        defer { CYLLocalServer.relistenDelay = saved }
        let port = try server.start()
        server.simulateListenerFailure()
        server.simulateReturnToForeground()
        let deadline = Date(timeIntervalSinceNow: 10)
        while !server.isRunning, deadline.timeIntervalSinceNow > 0 { Thread.sleep(forTimeInterval: 0.1) }
        XCTAssertTrue(server.isRunning)
        XCTAssertEqual(server.port, port, "the pending retry listened on the old port")
    }

    // [EN] A healthy listener is left alone by the return to the foreground. [CN] 回到前台时，健康的监听器保持不动。
    func testReturningToTheForegroundLeavesAReadyListenerAlone() throws {
        let port = try server.start()
        server.simulateReturnToForeground()
        XCTAssertTrue(server.isRunning)
        XCTAssertEqual(server.port, port)
    }
}
