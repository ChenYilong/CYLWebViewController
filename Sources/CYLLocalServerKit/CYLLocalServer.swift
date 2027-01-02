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
    /// [EN] `start(token:)` was given an empty token: a request with `?token=` would carry it. Pass `nil` for no token. [CN] `start(token:)` 得到空令牌：带 `?token=` 的请求就会满足它。不要令牌时传 `nil`。
    case emptyToken

    public var description: String {
        switch self {
        case .emptyToken: return "CYLLocalServer: the token is empty (pass nil for a server without a token)"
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
///      system assigns (`start` returns it); the same port is also held on `[::1]` when this system has an IPv6 loopback (`localhost` can resolve to either address), and another port is taken when it is held there. One request per connection (`Connection: close`). Routes are matched by path prefix,
///      the longest prefix wins, no route is a 404. With a token a request must carry it as the `token` query parameter or the
///      `x-cyl-token` header, else it gets a 403. Request bodies need a `Content-Length` (chunked is a 501) of at most
///      `maxBodyBytes` (else 413). Handlers run on a background queue, possibly several at once; they may block (a slow route).
///      The listener dies when the app is suspended: when the app comes back to the foreground and the listener is no longer
///      running, a new one is made and **the port can change**; read `port` again.
///      Threading: all state is guarded by one serial queue, every connection has its own serial queue; no state is shared otherwise.
/// [CN] 服务。仅回环：监听器绑定 127.0.0.1（`NWParameters.requiredLocalEndpoint`），端口由系统分配（`start` 返回）；系统有 IPv6 回环时，同一端口在 `[::1]` 上也被占住（`localhost` 可能解析到两个地址之一），该端口在那里已被占用时换一个端口。每个连接只处理一个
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

    /// [EN] How long a client has to send its whole request (head and body); the limit ends when the request is complete. Seconds. [CN] 客户端发完整个请求（头与体）的时限；请求完整时该时限即结束。单位秒。
    static var requestTimeLimit: TimeInterval = 15
    /// [EN] A separate limit for the answer: how long the server waits for the client to take it, counted from the moment it is written (a slow handler is not counted). Seconds.
    /// [CN] 应答的独立时限：从开始写出应答起，服务器等待客户端收下它的时间（处理器运行的时间不计）。单位秒。
    static var answerTimeLimit: TimeInterval = 60
    /// [EN] How long the rest of a refused request is read and thrown away, so that the client gets its answer (413, 403, 431) and not a reset. Seconds. [CN] 对被拒绝的请求，把剩余内容读掉并丢弃的时间，使客户端得到应答（413、403、431）而不是连接重置。单位秒。
    static var drainTimeLimit: TimeInterval = 3
    /// [EN] How many times a failed listener is made again in the foreground, and the pause before the first of them (it doubles). [CN] 前台监听器失败后重新监听的次数上限，以及第一次之前的停顿（逐次加倍）。
    static var relistenLimit = 5
    static var relistenDelay: TimeInterval = 0.1
    /// [EN] The attempts that keep the port of the failed listener; the later ones take any port. [CN] 沿用失败监听器端口的尝试次数；之后的尝试使用任意端口。
    static let relistenSamePortAttempts = 3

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
    private var hosts: Set<String>?

    /// [EN] The `Host` names answered (without port, lower case; `[::1]` with brackets). Others get a 403, which stops DNS rebinding. nil (default): every name.
    /// [CN] 应答的 `Host` 名（不含端口，小写；`[::1]` 带方括号）。其他返回 403，用于阻止 DNS 重绑定。nil（默认）：任何名称。
    public var allowedHosts: Set<String>? {
        get { queue.sync { hosts } }
        set { queue.sync { hosts = newValue.map { Set($0.map { $0.lowercased() }) } } }
    }

    private func refusesHost(_ headers: [String: String]) -> Bool {
        guard let allowed = allowedHosts else { return false }
        var name = (headers["host"] ?? "").lowercased()
        // [EN] The port goes; the colons of `[::1]` stay. [CN] 去掉端口；保留 `[::1]` 的冒号。
        if let colon = name.lastIndex(of: ":"), !name[colon...].contains("]") { name = String(name[..<colon]) }
        return !allowed.contains(name)
    }
    private var wantsRunning = false
    private var listener: NWListener?
    private var listenerPort: UInt16 = 0
    // [EN] The same port on `[::1]`: `localhost` may resolve to it, so something else must not be able to hold it. Nil when this system has no IPv6 loopback. [CN] 同一端口在 `[::1]` 上：`localhost` 可能解析到它，所以不能让别的东西占着它。系统没有 IPv6 回环时为 nil。
    private var companion: NWListener?
    private var companionAttempts = 0
    private var companionWasReady = false
    /// [EN] Test seam: the port the first listener of a `start()` asks for (0: the system chooses). [CN] 测试接缝：`start()` 的第一个监听器请求的端口（0：由系统选择）。
    var firstPortForTests: UInt16 = 0
    static let companionPortAttempts = 5
    private var startGroup: DispatchGroup?
    private var startPending = false
    private var startError: CYLLocalServerError?
    private var connections: [ObjectIdentifier: CYLLocalExchange] = [:]
    private var foregroundObserver: NSObjectProtocol?
    private var relistenAttempts = 0
    private var relistenPort: UInt16 = 0
    private var relistenPending = false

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

    /// [EN] Answers `prefix` and the paths below it, by whole path parts: `/echo` answers `/echo` and `/echo/x`, never `/echoes`; a `prefix` that ends in `/` answers every path that starts with it.
    ///      The longest matching `prefix` wins. Replaces a route with the same `prefix`. Call it before or after `start`.
    /// [CN] 处理 `prefix` 及其下的路径，按完整的路径段匹配：`/echo` 处理 `/echo` 与 `/echo/x`，不处理 `/echoes`；以 `/` 结尾的 `prefix` 处理所有以它开头的路径。
    ///      最长的匹配 `prefix` 优先。替换同 `prefix` 的路由。可在 `start` 之前或之后调用。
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
        // [EN] FIX: [166] Both the folder and each file are resolved (`..` and symbolic links) before they are compared: a link inside the folder that points to a file outside
        //      it is a 404, a link to a file inside keeps working, and so does a folder that is itself reached through a link.
        // [CN] FIX: [166] 比较之前先解析文件夹与每个文件（`..` 与符号链接）：文件夹内指向外部文件的链接返回 404，指向内部文件的链接仍可用，经链接访问的文件夹同样可用。
        // [EN] The folder is resolved at every request, not once here: a link to the folder that the app points elsewhere later is followed, and a deleted old folder does not
        //      turn every file into a 404. [CN] 每次请求时才解析文件夹，而不是在这里解析一次：App 之后改指向别处的文件夹链接会被跟随，被删除的旧文件夹不会让所有文件都变成 404。
        route(prefix) { request in
            let root = directory.standardizedFileURL.resolvingSymlinksInPath()
            let plain = "text/plain; charset=utf-8"
            // [EN] A path with a wrong percent encoding is a 404, not the folder's `index.html`. [CN] 百分号编码错误的路径返回 404，而不是文件夹的 `index.html`。
            guard var rel = String(request.path.dropFirst(prefix.count)).removingPercentEncoding else {
                return CYLLocalResponse("not found: \(request.path)", status: 404, contentType: plain)
            }
            if rel.isEmpty || rel.hasSuffix("/") { rel += "index.html" }
            if rel.split(separator: "/").contains("..") || rel.contains("\\") || rel.contains("\0") {
                return CYLLocalResponse("not found: \(rel)", status: 404, contentType: plain)
            }
            let file = root.appendingPathComponent(rel).standardizedFileURL.resolvingSymlinksInPath()
            guard file.path.hasPrefix(root.path + "/"), let data = try? Data(contentsOf: file) else {
                return CYLLocalResponse("not found: \(rel)", status: 404, contentType: plain)
            }
            return CYLLocalResponse(status: 200, body: data, contentType: CYLLocalServer.mimeOf((rel as NSString).lastPathComponent))
        }
    }

    /// [EN] Starts listening on 127.0.0.1 and **waits** (blocks the calling thread, normally a few milliseconds, at most `timeout`
    ///      seconds) until the listener is `.ready`, then returns the port. A running server just returns its port (and takes the
    ///      new `token`). Throws `CYLLocalServerError` on failure or timeout; the server is then stopped. An empty `token` throws `emptyToken` (pass `nil` for no token).
    /// [CN] 开始监听 127.0.0.1，并**等待**（阻塞调用线程，通常几毫秒，最多 `timeout` 秒）监听器进入 `.ready`，然后返回端口。
    ///      已运行则直接返回端口（并采用新的 `token`）。失败或超时抛出 `CYLLocalServerError`，此时服务已停止。空的 `token` 抛出 `emptyToken`（不要令牌时传 `nil`）。
    @discardableResult
    public func start(token: String? = nil, timeout: TimeInterval = 5) throws -> UInt16 {
        // [EN] An empty token is no token that anything could be told apart by: refused (before any state changes). [CN] 空令牌无法区分任何请求：被拒绝（在任何状态改变之前）。
        if token?.isEmpty == true { throw CYLLocalServerError.emptyToken }
        let group: DispatchGroup? = try queue.sync {
            self.token = token
            self.wantsRunning = true
            if listener == nil {
                relistenAttempts = 0
                companionAttempts = 0
                try beginListening(port: firstPortForTests)
            }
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

    private func beginListening(port: UInt16 = 0) throws {
        let parameters = NWParameters.tcp
        // [EN] Loopback only: bind the local endpoint to 127.0.0.1. `requiredInterfaceType = .loopback` is not used: it is a
        //      path constraint that this listener does not need, and a listener bound to the address cannot be reached from
        //      another interface at all. [CN] 仅回环：把本地端点绑定到 127.0.0.1。不用 `requiredInterfaceType = .loopback`：它是路径约束，
        //      这里不需要；绑定到该地址的监听器本来就无法从其他网络接口访问。
        parameters.requiredLocalEndpoint = NWEndpoint.hostPort(host: .ipv4(.loopback), port: NWEndpoint.Port(rawValue: port) ?? .any)
        parameters.allowLocalEndpointReuse = true
        let created = try NWListener(using: parameters)

        // [EN] A `start()` that still waits keeps its group: the new listener (made again after the background) answers it, instead of the old one timing it out and its `stop()`
        //      ending the healthy new listener. [CN] 仍在等待的 `start()` 保留它的 group：由新的监听器（后台之后重建）来回答它，而不是旧的监听器让它超时、其 `stop()` 又结束健康的新监听器。
        if !startPending {
            let group = DispatchGroup()
            group.enter()
            startGroup = group
            startPending = true
        }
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
                relistenAttempts = 0
                // [EN] `start()` returns once the same port is also held on `[::1]` (or this system has no IPv6 loopback). [CN] 同一端口在 `[::1]` 上也被占住（或系统没有 IPv6 回环）之后 `start()` 才返回。
                startCompanion(on: assigned, for: changed)
            } else {
                dropListener()
                finishStart(CYLLocalServerError.listenerFailed("ready without a port"))
            }
        case .failed(let error):
            // [EN] FIX: A listener that fails while the server runs (it was ready, or an earlier new one failed too) is made again: first on the same port, then on any port, at most
            //      `relistenLimit` times with a growing pause. A failure during the first `start()` is reported to its caller instead.
            // [CN] FIX: 服务运行期间失败的监听器（曾经就绪，或此前的新监听器也失败了）会被重新建立：先用同一端口，之后用任意端口，最多 `relistenLimit` 次，间隔逐次加长。
            //      第一次 `start()` 期间的失败则报告给它的调用者。
            let lostPort = listenerPort
            let wasRunning = lostPort != 0 || relistenAttempts > 0
            if lostPort != 0 { relistenPort = lostPort }
            dropListener()
            finishStart(CYLLocalServerError.listenerFailed("\(error)"))
            if wasRunning { scheduleRelisten() }
        case .cancelled:
            dropListener()
            finishStart(CYLLocalServerError.listenerFailed("cancelled"))
        case .setup, .waiting:
            break
        @unknown default:
            break
        }
    }

    // [EN] Listens on `[::1]` with the port of the primary listener. A browser resolves `localhost` to `::1` as well as to `127.0.0.1`, so a port that something else holds on `::1` would answer for this server's
    //      origin. When that port is held, the primary listener is made again on another port (at most `companionPortAttempts` times, then `start()` fails); when this system has no IPv6 loopback,
    //      the server goes on without it. No address reuse: sharing the port with a listener that is already there must fail.
    // [CN] 用主监听器的端口监听 `[::1]`。浏览器会把 `localhost` 解析为 `::1` 以及 `127.0.0.1`，所以该端口若被别的东西占在 `::1` 上，它就会代替本服务回答其来源。该端口被占用时，主监听器换一个端口重新建立
    //      （最多 `companionPortAttempts` 次，之后 `start()` 失败）；系统没有 IPv6 回环时，服务不带它继续。不使用地址复用：与已经存在的监听器共用端口必须失败。
    private func startCompanion(on port: UInt16, for primary: NWListener) {
        companion?.cancel()
        companion = nil
        let parameters = NWParameters.tcp
        parameters.requiredLocalEndpoint = NWEndpoint.hostPort(host: .ipv6(.loopback), port: NWEndpoint.Port(rawValue: port) ?? .any)
        guard let created = try? NWListener(using: parameters) else {
            finishStart(nil)
            return
        }
        companion = created
        created.newConnectionHandler = { [weak self, weak primary] connection in
            guard let self = self, let primary = primary, primary === self.listener else {
                connection.cancel()
                return
            }
            self.accept(connection)
        }
        created.stateUpdateHandler = { [weak self, weak created, weak primary] state in
            guard let self = self, let created = created, let primary = primary, created === self.companion, primary === self.listener else { return }
            self.companionStateChanged(state, of: created)
        }
        created.start(queue: queue)
    }

    private func companionStateChanged(_ state: NWListener.State, of created: NWListener) {
        switch state {
        case .ready:
            companionAttempts = 0
            companionWasReady = true
            finishStart(nil)
        case .failed(let error), .waiting(let error):
            companion = nil
            created.cancel()
            if companionWasReady {
                // [EN] FIX: The `[::1]` listener of a running server failed or was parked: the port may be taken there by another process while `localhost` pages still send the token to it. The pair is made again, first on the same port,
                //      then on another one if `[::1]` of it is held by then (the primary listener fails the same way and takes the path above). [CN] FIX: 运行中服务的 `[::1]` 监听器失败或被停住：该端口可能被其他进程占住，而 `localhost` 页面仍会把令牌发给它。
                //      两个监听器重新建立，先用同一端口，若其 `[::1]` 此时已被占用则换端口（主监听器同样失败并走上面的路径）。
                companionWasReady = false
                if listenerPort != 0 { relistenPort = listenerPort }
                dropListener()
                scheduleRelisten()
            } else if case .posix(let code) = error, code == .EADDRINUSE {
                portIsHeldOnIPv6()
            } else {
                // [EN] No IPv6 loopback here: the server goes on with 127.0.0.1 alone. [CN] 这里没有 IPv6 回环：服务只用 127.0.0.1 继续。
                finishStart(nil)
            }
        default:
            break
        }
    }

    /// [EN] Test seam: the `[::1]` listener fails as the system would report it. [CN] 测试接缝：按系统会报告的方式让 `[::1]` 监听器失败。
    func simulateCompanionFailure() {
        queue.sync { if let current = companion { companionStateChanged(.failed(.posix(.ECONNABORTED)), of: current) } }
    }

    /// [EN] Test seam: the `[::1]` listener disappears without a failure report (a parked or cancelled one). [CN] 测试接缝：`[::1]` 监听器无声消失（被停住或被取消）。
    func dropCompanionForTests() {
        queue.sync { companion?.cancel(); companion = nil }
    }

    /// [EN] Test seam: whether the `[::1]` listener exists. [CN] 测试接缝：`[::1]` 监听器是否存在。
    var hasCompanionForTests: Bool { queue.sync { companion != nil } }

    private func portIsHeldOnIPv6() {
        companionAttempts += 1
        dropListener()
        guard companionAttempts <= CYLLocalServer.companionPortAttempts else {
            companionAttempts = 0
            finishStart(CYLLocalServerError.listenerFailed("no port that is free on both 127.0.0.1 and ::1"))
            return
        }
        do { try beginListening() } catch {
            finishStart(CYLLocalServerError.listenerFailed("\(error)"))
        }
    }

    private func scheduleRelisten() {
        guard wantsRunning, !relistenPending, relistenAttempts < CYLLocalServer.relistenLimit else { return }
        relistenPending = true
        let attempt = relistenAttempts
        relistenAttempts += 1
        let delay = CYLLocalServer.relistenDelay * pow(2, Double(attempt))
        queue.asyncAfter(deadline: .now() + delay) { [weak self] in
            guard let self = self else { return }
            self.relistenPending = false
            guard self.wantsRunning, self.listener == nil else { return }
            let samePort = attempt < CYLLocalServer.relistenSamePortAttempts
            do { try self.beginListening(port: samePort ? self.relistenPort : 0) } catch {
                self.startError = CYLLocalServerError.listenerFailed("\(error)")
                self.scheduleRelisten()
            }
        }
    }

    /// [EN] Whether a listener in `state` is made again when the app comes back to the foreground: everything but one that is ready or still being set up (`waiting` too:
    ///      the system parks a listener there when it lost its network, and it may never come back by itself). [CN] 回到前台时，处于 `state` 的监听器是否要重建：除已就绪或仍在建立中的以外都要（`waiting` 也要：
    ///      监听器失去网络后系统会把它停在那里，它可能不会自己恢复）。
    static func restartsAfterBackground(_ state: NWListener.State) -> Bool {
        switch state {
        case .ready, .setup: return false
        case .waiting, .failed, .cancelled: return true
        @unknown default: return false
        }
    }

    /// [EN] Test seams: the failure of the listener and the return to the foreground, as the system would report them. [CN] 测试接缝：按系统会报告的方式模拟监听器失败与回到前台。
    func simulateListenerFailure() {
        queue.sync { if let current = listener { listenerStateChanged(.failed(.posix(.ECONNABORTED)), of: current) } }
    }

    /// [EN] A listener that the system parked in `waiting`: it takes no connection (they are cancelled) and reports `waiting` to the return to the foreground. [CN] 被系统停在 `waiting` 的监听器：不接受连接（连接被取消），回到前台时报告 `waiting`。
    func simulateListenerWaiting() {
        queue.sync {
            simulatedState = .waiting(.posix(.ENETDOWN))
            listener?.newConnectionHandler = { $0.cancel() }
        }
    }

    private var simulatedState: NWListener.State?

    func simulateReturnToForeground() {
        queue.sync { resumeAfterBackground() }
    }

    private func dropListener() {
        simulatedState = nil
        companionWasReady = false
        companion?.cancel()
        companion = nil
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
        // [EN] A same-port retry that is already waiting makes the new listener itself, on the old port. [CN] 已在等待的同端口重试会自己建立新监听器，使用旧端口。
        guard wantsRunning, !relistenPending else { return }
        // [EN] The `[::1]` listener counts too: one that was ready and is gone or parked is made again together with the primary one. [CN] `[::1]` 监听器同样要看：曾经就绪、现在已消失或被停住的，与主监听器一起重建。
        let companionLost = companionWasReady && (companion.map { CYLLocalServer.restartsAfterBackground($0.state) } ?? true)
        if let current = listener, !CYLLocalServer.restartsAfterBackground(simulatedState ?? current.state), !companionLost { return }
        dropListener()
        // [EN] A failed restart is kept in `startError` and reaches a `start()` that is waiting or under way (its own error, not its time limit): the next `start()` makes a new listener instead of returning a dead port.
        // [CN] 重启失败会记入 `startError`，并传给正在等待或进行中的 `start()`（得到的是这个错误，而不是超时）：下一次 `start()` 会建立新的监听器，而不是返回一个已失效的端口。
        do { try beginListening() } catch {
            let failure = CYLLocalServerError.listenerFailed("\(error)")
            startError = failure
            finishStart(failure)
        }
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

    /// [EN] FIX: [98] Whether the token of the server is missing or wrong in a request whose head is complete. Asked before the body is read, so a client without the token
    ///      cannot make the server keep a body in memory or hand it to a route. The server still reads and drops what the client sends for `drainTimeLimit` seconds after the 403 (no size limit within
    ///      that time). [CN] FIX: [98] 请求头完整时，请求缺少令牌或令牌错误。在读取请求体之前询问，因此没有令牌的客户端不能让服务器把请求体放进内存或交给路由。403 之后服务器仍会在
    ///      `drainTimeLimit` 秒内读取并丢弃客户端发来的内容（这段时间内没有大小限制）。
    fileprivate func refusesToken(query: String, headers: [String: String]) -> Bool {
        if refusesHost(headers) { return true }
        guard let required = queue.sync(execute: { token }) else { return false }
        let probe = CYLLocalRequest(method: "", path: "", query: query, headers: headers, body: Data())
        return probe.param("token") != required && headers["x-cyl-token"] != required
    }

    fileprivate func response(for request: CYLLocalRequest) -> CYLLocalResponse {
        let plain = "text/plain; charset=utf-8"
        let snapshot: (token: String?, routes: [Route]) = queue.sync { (token, routes) }
        if refusesHost(request.headers) { return CYLLocalResponse("forbidden: host not allowed", status: 403, contentType: plain) }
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
    private var requestComplete = false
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
        // [EN] FIX: A client that never finishes its request does not hold the connection forever. The limit ends when the request is complete (a handler may take longer);
        //      the answer has a limit of its own (`send`). [CN] FIX: 永不发完请求的客户端不会一直占着连接。请求完整时该时限即结束（处理器可以运行更久）；应答有自己的时限（见 `send`）。
        queue.asyncAfter(deadline: .now() + CYLLocalServer.requestTimeLimit) { [weak self] in
            guard let self = self, !self.requestComplete else { return }
            self.connection.cancel()
        }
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
                self.requestComplete = true
                self.send(CYLLocalResponse(text, status: status, contentType: "text/plain; charset=utf-8"), headOnly: false, drainsRest: true)
            case .request(let request):
                self.requestComplete = true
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
            let target = String(first[1])
            var path = target
            var query = ""
            if let mark = target.firstIndex(of: "?") {
                path = String(target[..<mark])
                query = String(target[target.index(after: mark)...])
            }
            if server?.refusesToken(query: query, headers: headers) == true { return .reject(403, "forbidden: token missing or wrong") }
            if length > CYLLocalServer.maxBodyBytes { return .reject(413, "body too large") }
            head = Head(method: String(first[0]), path: path, query: query, headers: headers, bodyStart: split.upperBound, length: length)
        }
        guard let ready = head else { return .needMore }
        guard buffer.endIndex - ready.bodyStart >= ready.length else { return .needMore }
        let body = Data(buffer[ready.bodyStart..<(ready.bodyStart + ready.length)])
        return .request(CYLLocalRequest(method: ready.method, path: ready.path, query: ready.query, headers: ready.headers, body: body))
    }

    private func send(_ response: CYLLocalResponse, headOnly: Bool, drainsRest: Bool = false) {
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
        // [EN] The answer has its own limit: a client that never takes it does not hold the connection. [CN] 应答有自己的时限：永不收下应答的客户端不会一直占着连接。
        queue.asyncAfter(deadline: .now() + CYLLocalServer.answerTimeLimit) { [weak self] in self?.connection.cancel() }
        connection.send(content: data, contentContext: .finalMessage, isComplete: true, completion: .contentProcessed({ [weak self] _ in
            guard let self = self else { return }
            if drainsRest { self.drain(until: .now() + CYLLocalServer.drainTimeLimit) } else { self.connection.cancel() }
        }))
    }

    /// [EN] FIX: After a refused request (413, 403, 431, 400) the rest of what the client sends is read and thrown away for a short, limited time: closing at once, with
    ///      the upload still on its way, resets the connection and the client may lose the answer. [CN] FIX: 请求被拒绝（413、403、431、400）之后，在有限的短时间内把客户端
    ///      继续发来的内容读掉并丢弃：上传还在进行时立即关闭会重置连接，客户端可能收不到应答。
    private func drain(until deadline: DispatchTime) {
        guard DispatchTime.now() < deadline else {
            connection.cancel()
            return
        }
        queue.asyncAfter(deadline: deadline) { [weak self] in self?.connection.cancel() }
        func readMore() {
            connection.receive(minimumIncompleteLength: 1, maximumLength: 256 * 1024) { [weak self] _, _, isComplete, error in
                guard let self = self else { return }
                if error != nil || isComplete || DispatchTime.now() >= deadline {
                    self.connection.cancel()
                } else {
                    readMore()
                }
            }
        }
        readMore()
    }
}
