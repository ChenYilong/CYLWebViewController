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

import CYLLocalServerKit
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
}
