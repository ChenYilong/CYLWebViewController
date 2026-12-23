//
//  CYLLocalServer.swift
//  CYLLocalServerKit
//
//  [EN] A small HTTP/1.1 server on the loopback address, on Network.framework (`NWListener`), for test pages and scenarios
//       and for pages that need a `http://localhost` origin (docs/Local-Server.md). The same public shape as the Android
//       `CYLLocalServer`: `start(token:)`, `stop()`, `port`, `origin(host:)`, routes by longest path prefix, an assets route,
//       an optional token. It lives in its own SwiftPM target (`CYLLocalServerKit`), not in `CYLWebViewController`: the library
//       stays server-free.
//  [CN] 回环地址上的小型 HTTP/1.1 服务，基于 Network.framework（`NWListener`），用于测试页面与场景，以及需要 `http://localhost`
//       来源的页面（docs/Local-Server.md）。公开形态与 Android 的 `CYLLocalServer` 一致：`start(token:)`、`stop()`、`port`、
//       `origin(host:)`、按最长路径前缀路由、资源路由、可选令牌。它在独立的 SwiftPM target（`CYLLocalServerKit`）中，不在
//       `CYLWebViewController` 里：库保持不含服务器。
//
//  Written without a Swift toolchain, then compiled and tested by CI on a macOS runner (13 XCTest cases on an iOS simulator passed, run 50181726793);
//  not yet run inside the demo app or on a device. / 编写时没有 Swift 工具链，之后由 CI 在 macOS 上编译并测试（13 个 XCTest 用例在 iOS 模拟器上通过，run 50181726793）；
//  尚未在演示应用或真机中运行。
//

import Foundation
import Network
import UIKit

/// [EN] Why `start` failed. [CN] `start` 失败的原因。
public enum CYLLocalServerError: Error, CustomStringConvertible {
    /// [EN] The listener did not become ready in time. [CN] 监听器没有在限定时间内就绪。
    case startTimedOut
    /// [EN] The listener failed, was cancelled, or has no port. [CN] 监听器失败、被取消或没有端口。
    case listenerFailed(String)

    public var description: String {
        switch self {
        case .startTimedOut: return "CYLLocalServer: the listener did not become ready in time"
        case .listenerFailed(let reason): return "CYLLocalServer: the listener failed: \(reason)"
        }
    }
}

/// [EN] One request. Header names are lower case; `host` is the Host header (a handler can tell `127.0.0.1` from `localhost`).
/// [CN] 一个请求。请求头名称为小写；`host` 是 Host 头（处理器据此区分 `127.0.0.1` 与 `localhost`）。
public struct CYLLocalRequest {
    public let method: String
    /// [EN] The path as sent, without the query and not percent-decoded. [CN] 原样路径，不含查询串，未做百分号解码。
    public let path: String
    public let query: String
    public let headers: [String: String]
    public let body: Data

    public var host: String { headers["host"] ?? "" }
    public var bodyText: String { String(decoding: body, as: UTF8.self) }

    /// [EN] The decoded value of a query parameter (`+` is a space), or nil. [CN] 查询参数解码后的值（`+` 表示空格），没有则为 nil。
    public func param(_ name: String) -> String? {
        for pair in query.split(separator: "&", omittingEmptySubsequences: true) {
            let parts = pair.split(separator: "=", maxSplits: 1, omittingEmptySubsequences: false)
            guard let key = parts.first, String(key) == name else { continue }
            let raw = parts.count > 1 ? String(parts[1]) : ""
            let spaced = raw.replacingOccurrences(of: "+", with: " ")
            return spaced.removingPercentEncoding ?? spaced
        }
        return nil
    }
}

/// [EN] The answer of a handler. `headers` are (name, value) pairs, so `Set-Cookie` can repeat (a dictionary cannot).
///      `Content-Length` and `Connection: close` are added by the server.
/// [CN] 处理器的应答。`headers` 是（名称，值）对，因此 `Set-Cookie` 可以重复（字典做不到）。`Content-Length` 与
///      `Connection: close` 由服务器添加。
public struct CYLLocalResponse {
    public var status: Int
    public var body: Data
    public var contentType: String
    public var headers: [(String, String)]

    public init(status: Int = 200, body: Data = Data(), contentType: String = "text/html; charset=utf-8", headers: [(String, String)] = []) {
        self.status = status
        self.body = body
        self.contentType = contentType
        self.headers = headers
    }

    public init(_ text: String, status: Int = 200, contentType: String = "text/html; charset=utf-8", headers: [(String, String)] = []) {
        self.init(status: status, body: Data(text.utf8), contentType: contentType, headers: headers)
    }

    /// [EN] A 302 to `location`. [CN] 指向 `location` 的 302。
    public static func redirect(_ location: String, headers: [(String, String)] = []) -> CYLLocalResponse {
        CYLLocalResponse(status: 302, headers: [("Location", location)] + headers)
    }
}

/// [EN] The server. Loopback only: the listener is bound to 127.0.0.1 (`NWParameters.requiredLocalEndpoint`), with a port the
///      system assigns (`start` returns it). One request per connection (`Connection: close`). Routes are matched by path prefix,
///      the longest prefix wins, no route is a 404. With a token a request must carry it as the `token` query parameter or the
///      `x-cyl-token` header, else it gets a 403. Request bodies need a `Content-Length` (chunked is a 501) of at most
///      `maxBodyBytes` (else 413). Handlers run on a background queue, possibly several at once; they may block (a slow route).
///      The listener dies when the app is suspended: when the app comes back to the foreground and the listener is no longer
///      running, a new one is made and **the port can change**; read `port` again.
///      Threading: all state is guarded by one serial queue, every connection has its own serial queue; no state is shared otherwise.
/// [CN] 服务。仅回环：监听器绑定 127.0.0.1（`NWParameters.requiredLocalEndpoint`），端口由系统分配（`start` 返回）。每个连接只处理一个
///      请求（`Connection: close`）。按路径前缀匹配路由，最长前缀优先，无匹配返回 404。设置了令牌时，请求必须以 `token` 查询参数或
///      `x-cyl-token` 头带上它，否则返回 403。请求体需要 `Content-Length`（chunked 返回 501），不超过 `maxBodyBytes`（否则 413）。
///      处理器在后台队列运行，可能同时运行多个；允许阻塞（慢响应路由）。App 被挂起时监听器会失效：回到前台且监听器不再运行时，
///      会新建一个，**端口可能变化**，需重新读取 `port`。
///      线程：所有状态由一个串行队列保护，每个连接有自己的串行队列；其余没有共享状态。
public final class CYLLocalServer {
    /// [EN] A route handler; a thrown error becomes a 500. [CN] 路由处理器；抛出错误会变成 500。
    public typealias Handler = (CYLLocalRequest) throws -> CYLLocalResponse

    /// [EN] The largest request body accepted (8 MB, as on Android). [CN] 接受的最大请求体（8 MB，与 Android 相同）。
    public static let maxBodyBytes = 8 * 1024 * 1024
    fileprivate static let maxHeaderBytes = 64 * 1024

    private struct Route {
        let prefix: String
        let handler: Handler
    }

    /// [EN] Guards every property below. Never wait for a listener callback while on it. [CN] 保护下面的所有属性。在其上时绝不要等待监听器回调。
    private let queue = DispatchQueue(label: "com.cyl.localserver.state")
    /// [EN] The parent of the per-connection queues; concurrent so that a slow handler blocks only its own connection.
    /// [CN] 各连接队列的父队列；并发，使慢处理器只阻塞自己的连接。
    private let workQueue = DispatchQueue(label: "com.cyl.localserver.work", qos: .userInitiated, attributes: .concurrent)
    private var routes: [Route] = []
    private var token: String?
    private var wantsRunning = false
    private var listener: NWListener?
    private var listenerPort: UInt16 = 0
    private var startGroup: DispatchGroup?
    private var startPending = false
    private var startError: CYLLocalServerError?
    private var connections: [ObjectIdentifier: CYLLocalExchange] = [:]
    private var foregroundObserver: NSObjectProtocol?

    public init() {}

    deinit {
        if let observer = foregroundObserver { NotificationCenter.default.removeObserver(observer) }
        listener?.cancel()
        connections.values.forEach { $0.cancel() }
    }

    /// [EN] Whether a listener is ready. [CN] 监听器是否就绪。
    public var isRunning: Bool { queue.sync { listener != nil && listenerPort != 0 } }

    /// [EN] The port, 0 while stopped. [CN] 端口；停止时为 0。
    public var port: UInt16 { queue.sync { listener != nil ? listenerPort : 0 } }

    /// [EN] "http://<host>:<port>"; `127.0.0.1` and `localhost` are two origins of one server. [CN] "http://<host>:<port>"；`127.0.0.1` 与 `localhost` 是同一服务的两个来源。
    public func origin(host: String = "127.0.0.1") -> String { "http://\(host):\(port)" }

    /// [EN] Answers every path that starts with `prefix` (replaces a route with the same prefix). Call it before or after `start`.
    /// [CN] 处理所有以 `prefix` 开头的路径（替换同前缀的路由）。可在 `start` 之前或之后调用。
    public func route(_ prefix: String, _ handler: @escaping Handler) {
        queue.sync {
            routes.removeAll { $0.prefix == prefix }
            routes.append(Route(prefix: prefix, handler: handler))
        }
    }

    /// [EN] Serves the files below `directory` for the paths below `prefix` (a path ending in `/` serves `index.html`). A path with a
    ///      `..` component (also percent-encoded) is a 404; the MIME type comes from the extension (`mimeOf`). For a folder of the app bundle:
    ///      `Bundle.main.resourceURL?.appendingPathComponent("Example-Shared/web")`.
    /// [CN] 为 `prefix` 之下的路径提供 `directory` 之下的文件（以 `/` 结尾的路径提供 `index.html`）。含 `..` 路径段的路径（包括百分号编码）
    ///      返回 404；MIME 类型由扩展名决定（`mimeOf`）。App 包内的文件夹：`Bundle.main.resourceURL?.appendingPathComponent("Example-Shared/web")`。
    public func assetRoute(_ prefix: String, directory: URL) {
        let root = directory.standardizedFileURL
        route(prefix) { request in
            let plain = "text/plain; charset=utf-8"
            var rel = String(request.path.dropFirst(prefix.count)).removingPercentEncoding ?? ""
            if rel.isEmpty || rel.hasSuffix("/") { rel += "index.html" }
            if rel.split(separator: "/").contains("..") || rel.contains("\\") || rel.contains("\0") {
                return CYLLocalResponse("not found: \(rel)", status: 404, contentType: plain)
            }
            let file = root.appendingPathComponent(rel).standardizedFileURL
            guard file.path.hasPrefix(root.path + "/"), let data = try? Data(contentsOf: file) else {
                return CYLLocalResponse("not found: \(rel)", status: 404, contentType: plain)
            }
            return CYLLocalResponse(status: 200, body: data, contentType: CYLLocalServer.mimeOf(file.lastPathComponent))
        }
    }

    /// [EN] Starts listening on 127.0.0.1 and **waits** (blocks the calling thread, normally a few milliseconds, at most `timeout`
    ///      seconds) until the listener is `.ready`, then returns the port. A running server just returns its port (and takes the
    ///      new `token`). Throws `CYLLocalServerError` on failure or timeout; the server is then stopped.
    /// [CN] 开始监听 127.0.0.1，并**等待**（阻塞调用线程，通常几毫秒，最多 `timeout` 秒）监听器进入 `.ready`，然后返回端口。
    ///      已运行则直接返回端口（并采用新的 `token`）。失败或超时抛出 `CYLLocalServerError`，此时服务已停止。
    @discardableResult
    public func start(token: String? = nil, timeout: TimeInterval = 5) throws -> UInt16 {
        let group: DispatchGroup? = try queue.sync {
            self.token = token
            self.wantsRunning = true
            if listener == nil { try beginListening() }
            return startGroup
        }
        if let group = group, group.wait(timeout: .now() + timeout) == .timedOut {
            stop()
            throw CYLLocalServerError.startTimedOut
        }
        return try queue.sync {
            guard listener != nil, listenerPort != 0 else { throw startError ?? CYLLocalServerError.listenerFailed("stopped") }
            if foregroundObserver == nil {
                foregroundObserver = NotificationCenter.default.addObserver(forName: UIApplication.willEnterForegroundNotification, object: nil, queue: nil) { [weak self] _ in
                    self?.queue.async { [weak self] in self?.resumeAfterBackground() }
                }
            }
            return listenerPort
        }
    }

    /// [EN] Stops listening, frees the port and cancels connections in flight. It returns when the system reports the listener
    ///      cancelled, which is when the socket is closed (at most 1 s, so a stuck system cannot hang the caller): a `start()` right
    ///      after it can bind again. Do not call it from a handler of this server's own queue.
    /// [CN] 停止监听、释放端口并取消进行中的连接。系统报告监听器已取消（即 socket 已关闭）时返回（最多等 1 秒，系统卡住时不会挂起调用者）：
    ///      紧接着的 `start()` 可以再次绑定。不要在本服务自己队列的回调中调用。
    public func stop() {
        let released = DispatchSemaphore(value: 0)
        var waiting = false
        queue.sync {
            wantsRunning = false
            if let observer = foregroundObserver {
                NotificationCenter.default.removeObserver(observer)
                foregroundObserver = nil
            }
            if let old = listener {
                // [EN] Replaces the handler of the listener being dropped: only its end is of interest now. [CN] 替换将被丢弃的监听器的回调：现在只关心它的结束。
                old.stateUpdateHandler = { state in
                    if case .cancelled = state { released.signal() }
                }
                waiting = true
            }
            dropListener()
            finishStart(CYLLocalServerError.listenerFailed("stopped"))
            let open = Array(connections.values)
            connections.removeAll()
            open.forEach { $0.cancel() }
        }
        if waiting { _ = released.wait(timeout: .now() + 1) }
    }

    /// [EN] A random token (hex) for `start(token:)`. [CN] 供 `start(token:)` 使用的随机令牌（十六进制）。
    public static func randomToken() -> String {
        (0..<16).map { _ in String(format: "%02x", UInt8.random(in: 0...255)) }.joined()
    }

    /// [EN] The MIME type of a file name by extension (`.wasm` is `application/wasm`, which `instantiateStreaming` needs).
    /// [CN] 按扩展名得到 MIME 类型（`.wasm` 为 `application/wasm`，`instantiateStreaming` 需要）。
    public static func mimeOf(_ name: String) -> String {
        switch (name as NSString).pathExtension.lowercased() {
        case "html", "htm": return "text/html; charset=utf-8"
        case "js", "mjs": return "text/javascript; charset=utf-8"
        case "css": return "text/css; charset=utf-8"
        case "json": return "application/json; charset=utf-8"
        case "wasm": return "application/wasm"
        case "txt": return "text/plain; charset=utf-8"
        case "svg": return "image/svg+xml"
        case "png": return "image/png"
        case "jpg", "jpeg": return "image/jpeg"
        case "gif": return "image/gif"
        case "webp": return "image/webp"
        case "mp4": return "video/mp4"
        case "mp3": return "audio/mpeg"
        default: return "application/octet-stream"
        }
    }

    fileprivate static func reason(_ status: Int) -> String {
        switch status {
        case 200: return "OK"
        case 204: return "No Content"
        case 301: return "Moved Permanently"
        case 302: return "Found"
        case 304: return "Not Modified"
        case 400: return "Bad Request"
        case 401: return "Unauthorized"
        case 403: return "Forbidden"
        case 404: return "Not Found"
        case 413: return "Payload Too Large"
        case 418: return "I'm a teapot"
        case 431: return "Request Header Fields Too Large"
        case 500: return "Internal Server Error"
        case 501: return "Not Implemented"
        case 503: return "Service Unavailable"
        default: return "Status"
        }
    }

    // MARK: - Listener (everything below runs on `queue`) / 监听器（以下都在 `queue` 上运行）

    private func beginListening() throws {
        let parameters = NWParameters.tcp
        // [EN] Loopback only: bind the local endpoint to 127.0.0.1. `requiredInterfaceType = .loopback` is not used: it is a
        //      path constraint that this listener does not need, and a listener bound to the address cannot be reached from
        //      another interface at all. [CN] 仅回环：把本地端点绑定到 127.0.0.1。不用 `requiredInterfaceType = .loopback`：它是路径约束，
        //      这里不需要；绑定到该地址的监听器本来就无法从其他网络接口访问。
        parameters.requiredLocalEndpoint = NWEndpoint.hostPort(host: .ipv4(.loopback), port: .any)
        parameters.allowLocalEndpointReuse = true
        let created = try NWListener(using: parameters)

        let group = DispatchGroup()
        group.enter()
        startGroup = group
        startPending = true
        startError = nil
        listenerPort = 0
        listener = created

        created.newConnectionHandler = { [weak self, weak created] connection in
            guard let self = self, let created = created, created === self.listener else {
                connection.cancel()
                return
            }
            self.accept(connection)
        }
        created.stateUpdateHandler = { [weak self, weak created] state in
            guard let self = self, let created = created else { return }
            self.listenerStateChanged(state, of: created)
        }
        created.start(queue: queue)
    }

    private func listenerStateChanged(_ state: NWListener.State, of changed: NWListener) {
        guard changed === listener else { return }
        switch state {
        case .ready:
            if let assigned = changed.port?.rawValue {
                listenerPort = assigned
                finishStart(nil)
            } else {
                dropListener()
                finishStart(CYLLocalServerError.listenerFailed("ready without a port"))
            }
        case .failed(let error):
            dropListener()
            finishStart(CYLLocalServerError.listenerFailed("\(error)"))
        case .cancelled:
            dropListener()
            finishStart(CYLLocalServerError.listenerFailed("cancelled"))
        case .setup, .waiting:
            break
        @unknown default:
            break
        }
    }

    private func dropListener() {
        listener?.cancel()
        listener = nil
        listenerPort = 0
    }

    /// [EN] Releases whoever waits in `start`, once per listener. [CN] 释放在 `start` 中等待的调用者，每个监听器只释放一次。
    private func finishStart(_ error: CYLLocalServerError?) {
        guard startPending else { return }
        startPending = false
        startError = error
        startGroup?.leave()
    }

    private func resumeAfterBackground() {
        guard wantsRunning else { return }
        if let current = listener {
            switch current.state {
            case .ready, .setup, .waiting: return
            case .failed, .cancelled: break
            @unknown default: return
            }
        }
        dropListener()
        // [EN] A failed restart is kept in `startError`: the next `start()` throws it instead of returning a dead port.
        // [CN] 重启失败会记入 `startError`：下一次 `start()` 抛出它，而不是返回一个已失效的端口。
        do { try beginListening() } catch { startError = CYLLocalServerError.listenerFailed("\(error)") }
    }

    private func accept(_ connection: NWConnection) {
        let exchange = CYLLocalExchange(connection: connection, server: self, parent: workQueue)
        let id = ObjectIdentifier(exchange)
        connections[id] = exchange
        exchange.onFinish = { [weak self] in
            self?.queue.async { [weak self] in self?.connections[id] = nil }
        }
        exchange.start()
    }

    // MARK: - Answering (called from the connection queues) / 应答（由各连接队列调用）

    fileprivate func response(for request: CYLLocalRequest) -> CYLLocalResponse {
        let plain = "text/plain; charset=utf-8"
        let snapshot: (token: String?, routes: [Route]) = queue.sync { (token, routes) }
        if let required = snapshot.token, request.param("token") != required, request.headers["x-cyl-token"] != required {
            return CYLLocalResponse("forbidden: token missing or wrong", status: 403, contentType: plain)
        }
        // [EN] A prefix matches whole path segments: `/echo` answers `/echo` and `/echo/x`, never `/echoes`. A prefix ending in `/`
        //      matches every path below it. [CN] 前缀按完整路径段匹配：`/echo` 匹配 `/echo` 与 `/echo/x`，不匹配 `/echoes`；以 `/` 结尾的前缀匹配其下所有路径。
        let matching = snapshot.routes.filter { route in
            route.prefix.hasSuffix("/") ? request.path.hasPrefix(route.prefix) : (request.path == route.prefix || request.path.hasPrefix(route.prefix + "/"))
        }
        guard let route = matching.max(by: { $0.prefix.count < $1.prefix.count }) else {
            return CYLLocalResponse("no route for \(request.path)", status: 404, contentType: plain)
        }
        do {
            return try route.handler(request)
        } catch {
            return CYLLocalResponse("handler failed: \(error)", status: 500, contentType: plain)
        }
    }
}

// [EN] Safe to share: every mutable property is read and written on `queue` only. [CN] 可以安全共享：所有可变属性只在 `queue` 上读写。
extension CYLLocalServer: @unchecked Sendable {}

/// [EN] One connection: reads until the head and the body are complete, asks the server for the answer, writes it, closes.
///      All of its state is touched on its own serial queue only (the connection's callbacks run there); `cancel()` is the one
///      call from other threads and only cancels the connection.
/// [CN] 一个连接：读取直到请求头与请求体完整，向服务器要应答，写出，关闭。它的状态只在自己的串行队列上访问（连接回调在其上运行）；
///      其他线程只会调用 `cancel()`，它只取消连接。
fileprivate final class CYLLocalExchange {
    private struct Head {
        let method: String
        let path: String
        let query: String
        let headers: [String: String]
        let bodyStart: Int
        let length: Int
    }

    private enum Parsed {
        case needMore
        case request(CYLLocalRequest)
        case reject(Int, String)
    }

    private let connection: NWConnection
    private weak var server: CYLLocalServer?
    private let queue: DispatchQueue
    private var buffer = Data()
    private var head: Head?
    private var finished = false
    var onFinish: (() -> Void)?

    init(connection: NWConnection, server: CYLLocalServer, parent: DispatchQueue) {
        self.connection = connection
        self.server = server
        self.queue = DispatchQueue(label: "com.cyl.localserver.connection", target: parent)
    }

    func start() {
        connection.stateUpdateHandler = { [weak self] state in
            switch state {
            case .failed, .cancelled: self?.finish()
            case .setup, .preparing, .ready, .waiting: break
            @unknown default: break
            }
        }
        connection.start(queue: queue)
        // [EN] A client that never finishes its request does not hold the connection forever. [CN] 永不发完请求的客户端不会一直占着连接。
        queue.asyncAfter(deadline: .now() + 15) { [weak self] in self?.connection.cancel() }
        receiveMore()
    }

    func cancel() { connection.cancel() }

    private func finish() {
        guard !finished else { return }
        finished = true
        onFinish?()
        onFinish = nil
    }

    private func receiveMore() {
        connection.receive(minimumIncompleteLength: 1, maximumLength: 256 * 1024) { [weak self] data, _, isComplete, error in
            guard let self = self else { return }
            if let data = data, !data.isEmpty { self.buffer.append(data) }
            if error != nil {
                self.connection.cancel()
                return
            }
            switch self.parse() {
            case .needMore:
                if isComplete { self.connection.cancel() } else { self.receiveMore() }
            case .reject(let status, let text):
                self.send(CYLLocalResponse(text, status: status, contentType: "text/plain; charset=utf-8"), headOnly: false)
            case .request(let request):
                guard let server = self.server else {
                    self.connection.cancel()
                    return
                }
                self.send(server.response(for: request), headOnly: request.method == "HEAD")
            }
        }
    }

    private func parse() -> Parsed {
        if head == nil {
            guard let split = buffer.range(of: Data([13, 10, 13, 10])) else {
                return buffer.count > CYLLocalServer.maxHeaderBytes ? .reject(431, "headers too large") : .needMore
            }
            // [EN] FIX: the limit also holds when the whole request, blank line included, arrives in one read (found on a simulator: a 70 KB header answered 200). [CN] FIX：整个请求（含空行）一次读完时同样要检查上限（在模拟器上发现：70 KB 的头得到 200）。
            if buffer.distance(from: buffer.startIndex, to: split.lowerBound) > CYLLocalServer.maxHeaderBytes { return .reject(431, "headers too large") }
            guard let text = String(data: buffer[buffer.startIndex..<split.lowerBound], encoding: .isoLatin1) else {
                return .reject(400, "bad request")
            }
            let lines = text.components(separatedBy: "\r\n")
            let first = lines[0].split(separator: " ")
            guard first.count >= 2 else { return .reject(400, "bad request line") }
            var headers: [String: String] = [:]
            for line in lines.dropFirst() {
                guard let colon = line.firstIndex(of: ":") else { continue }
                let name = line[..<colon].lowercased()
                let value = line[line.index(after: colon)...].trimmingCharacters(in: .whitespaces)
                // [EN] Repeated lines of one header are joined with ", " (RFC 9110), except `cookie`: one list joined with "; " (RFC 6265). [CN] 同名头的多行用 ", " 合并（RFC 9110），但 `cookie` 例外：它是一个以 "; " 连接的列表（RFC 6265）。
                if let earlier = headers[name] { headers[name] = earlier + (name == "cookie" ? "; " : ", ") + value } else { headers[name] = value }
            }
            if let encoding = headers["transfer-encoding"], encoding.lowercased().contains("chunked") {
                return .reject(501, "chunked request bodies are not supported")
            }
            var length = 0
            if let raw = headers["content-length"] {
                guard let parsed = Int(raw), parsed >= 0 else { return .reject(400, "bad content-length") }
                length = parsed
            }
            if length > CYLLocalServer.maxBodyBytes { return .reject(413, "body too large") }
            let target = String(first[1])
            var path = target
            var query = ""
            if let mark = target.firstIndex(of: "?") {
                path = String(target[..<mark])
                query = String(target[target.index(after: mark)...])
            }
            head = Head(method: String(first[0]), path: path, query: query, headers: headers, bodyStart: split.upperBound, length: length)
        }
        guard let ready = head else { return .needMore }
        guard buffer.endIndex - ready.bodyStart >= ready.length else { return .needMore }
        let body = Data(buffer[ready.bodyStart..<(ready.bodyStart + ready.length)])
        return .request(CYLLocalRequest(method: ready.method, path: ready.path, query: ready.query, headers: ready.headers, body: body))
    }

    private func send(_ response: CYLLocalResponse, headOnly: Bool) {
        func clean(_ value: String) -> String {
            value.replacingOccurrences(of: "\r", with: " ").replacingOccurrences(of: "\n", with: " ")
        }
        var text = "HTTP/1.1 \(response.status) \(CYLLocalServer.reason(response.status))\r\n"
        text += "Content-Type: \(clean(response.contentType))\r\nContent-Length: \(response.body.count)\r\nConnection: close\r\n"
        if !response.headers.contains(where: { $0.0.caseInsensitiveCompare("Cache-Control") == .orderedSame }) {
            text += "Cache-Control: no-store\r\n"
        }
        for (name, value) in response.headers {
            text += "\(clean(name)): \(clean(value))\r\n"
        }
        text += "\r\n"
        var data = text.data(using: .isoLatin1) ?? Data(text.utf8)
        if !headOnly { data.append(response.body) }
        connection.send(content: data, contentContext: .finalMessage, isComplete: true, completion: .contentProcessed({ [weak self] _ in
            self?.connection.cancel()
        }))
    }
}
