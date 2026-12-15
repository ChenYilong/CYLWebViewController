//
//  DemoCheckServer.swift
//  CYLWebViewControllerDemo
//
//  [EN] A small HTTP server inside the app (127.0.0.1, BSD sockets) for the "iOS 17 checks" page. It runs on the
//       device itself, so the checks need no network and see exactly what the server received: bodies, cookies,
//       redirects. The page is served on `http://127.0.0.1:port`; the same server under `http://localhost:port` is
//       the other origin of the cross-origin cookie checks.
//  [CN] App 内的小型 HTTP 服务（127.0.0.1，BSD socket），供“iOS 17 检查”页面使用。它运行在设备本机，检查无需网络，
//       并能看到服务端实际收到的内容：body、cookie、重定向。页面由 `http://127.0.0.1:port` 提供；同一服务在
//       `http://localhost:port` 下是跨域 cookie 检查的另一个源。
//

import Foundation

final class DemoCheckServer {
    static let shared = DemoCheckServer()
    private(set) var port: UInt16 = 0
    private var listenSocket: Int32 = -1
    private let lock = NSLock()
    private var beacons: [String] = []
    private var forms: [String] = []
    private var events: [String] = []

    /// [EN] A line for `/events` (what the native Ajax hook reported). [CN] `/events` 的一行（原生 Ajax hook 的上报）。
    func recordEvent(_ line: String) {
        lock.lock(); events.append(line); lock.unlock()
    }

    @discardableResult
    func startIfNeeded() -> Bool {
        if listenSocket >= 0 { return true }
        listenSocket = socket(AF_INET, SOCK_STREAM, 0)
        guard listenSocket >= 0 else { return false }
        var yes: Int32 = 1
        setsockopt(listenSocket, SOL_SOCKET, SO_REUSEADDR, &yes, socklen_t(MemoryLayout<Int32>.size))
        var address = sockaddr_in()
        address.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
        address.sin_family = sa_family_t(AF_INET)
        address.sin_addr.s_addr = inet_addr("127.0.0.1")
        address.sin_port = 0
        let bound = withUnsafePointer(to: &address) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { bind(listenSocket, $0, socklen_t(MemoryLayout<sockaddr_in>.size)) }
        }
        guard bound == 0, listen(listenSocket, 16) == 0 else { return false }
        var length = socklen_t(MemoryLayout<sockaddr_in>.size)
        _ = withUnsafeMutablePointer(to: &address) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { getsockname(listenSocket, $0, &length) }
        }
        port = UInt16(bigEndian: address.sin_port)
        let listening = listenSocket
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            while true {
                let client = accept(listening, nil, nil)
                if client < 0 { break }
                var noSigPipe: Int32 = 1
                setsockopt(client, SOL_SOCKET, SO_NOSIGPIPE, &noSigPipe, socklen_t(MemoryLayout<Int32>.size))
                DispatchQueue.global(qos: .userInitiated).async {
                    self?.serve(client)
                    close(client)
                }
            }
        }
        return true
    }

    private func serve(_ client: Int32) {
        var data = Data()
        let separator = Data("\r\n\r\n".utf8)
        var headerEnd: Range<Data.Index>?
        var contentLength = 0
        var buffer = [UInt8](repeating: 0, count: 4096)
        while true {
            if let end = headerEnd, data.count >= end.upperBound + contentLength { break }
            let count = recv(client, &buffer, buffer.count, 0)
            if count <= 0 { break }
            data.append(buffer, count: count)
            if headerEnd == nil, let end = data.range(of: separator) {
                headerEnd = end
                let head = String(decoding: data[..<end.lowerBound], as: UTF8.self)
                for line in head.components(separatedBy: "\r\n") where line.lowercased().hasPrefix("content-length:") {
                    contentLength = Int(line.dropFirst(15).trimmingCharacters(in: .whitespaces)) ?? 0
                }
            }
        }
        guard let end = headerEnd else { return }
        let head = String(decoding: data[..<end.lowerBound], as: UTF8.self)
        let requestLine = (head.components(separatedBy: "\r\n").first ?? "").components(separatedBy: " ")
        guard requestLine.count >= 2 else { return }
        let method = requestLine[0]
        let path = requestLine[1].components(separatedBy: "?").first ?? ""
        let body = String(decoding: data[end.upperBound...], as: UTF8.self)
        func header(_ name: String) -> String? {
            for line in head.components(separatedBy: "\r\n") where line.lowercased().hasPrefix(name.lowercased() + ":") {
                return line.dropFirst(name.count + 1).trimmingCharacters(in: .whitespaces)
            }
            return nil
        }

        var status = "200 OK"
        var extra = ""
        var contentType = "text/plain; charset=utf-8"
        var out = ""
        // [EN] CORS for the other origin: the asking origin, with credentials. [CN] 另一个源的 CORS：回显发起源并允许凭据。
        if let origin = header("Origin") {
            extra += "Access-Control-Allow-Origin: \(origin)\r\nAccess-Control-Allow-Credentials: true\r\n"
        }
        if method == "OPTIONS" {
            extra += "Access-Control-Allow-Methods: GET, POST\r\nAccess-Control-Allow-Headers: \(header("Access-Control-Request-Headers") ?? "*")\r\n"
            send(client, status: "204 No Content", extra: extra, type: contentType, body: Data())
            return
        }
        switch path {
        case "/":
            contentType = "text/html; charset=utf-8"
            if let url = Bundle.main.url(forResource: "ios17-checks", withExtension: "html"),
               let html = try? String(contentsOf: url, encoding: .utf8) {
                out = html
            } else {
                out = "ios17-checks.html is missing from the app bundle"
            }
        case "/echo":
            out = "echo:\(method):\(body)"
        case "/beacon":
            lock.lock(); beacons.append(body); lock.unlock()
            status = "204 No Content"
        case "/beacons":
            lock.lock(); out = beacons.joined(separator: "\n"); lock.unlock()
        case "/form":
            lock.lock(); forms.append(body); lock.unlock()
            contentType = "text/html; charset=utf-8"
            out = "<html><body>form received</body></html>"
        case "/forms":
            lock.lock(); out = forms.joined(separator: "\n"); lock.unlock()
        case "/events":
            lock.lock(); out = events.joined(separator: "\n"); lock.unlock()
        case "/landing":
            out = "landing:\(method):\(body)"
        case "/r302":   // POST → 302 → GET /landing, and a cookie set by the 302 itself
            status = "302 Found"
            extra += "Location: /landing\r\nSet-Cookie: cyl302=1; Path=/\r\n"
        case "/r307":   // 307 keeps the method and the body
            status = "307 Temporary Redirect"
            extra += "Location: /echo\r\n"
        case "/setc":
            extra += "Set-Cookie: cylJs=1; Path=/\r\nSet-Cookie: cylHttpOnly=1; Path=/; HttpOnly\r\n"
            out = "set"
        case "/delc":
            extra += "Set-Cookie: cylJs=; Path=/; Max-Age=0\r\n"
            out = "deleted"
        case "/cookies":
            out = "cookies:\(header("Cookie") ?? "")"
        default:
            status = "404 Not Found"
            out = "not found"
        }
        send(client, status: status, extra: extra, type: contentType, body: Data(out.utf8))
    }

    private func send(_ client: Int32, status: String, extra: String, type: String, body: Data) {
        let head = "HTTP/1.1 \(status)\r\nContent-Type: \(type)\r\nContent-Length: \(body.count)\r\nCache-Control: no-store\r\n\(extra)Connection: close\r\n\r\n"
        var bytes = Data(head.utf8)
        bytes.append(body)
        bytes.withUnsafeBytes { raw in
            var sent = 0
            while sent < bytes.count {
                let n = Foundation.send(client, raw.baseAddress!.advanced(by: sent), bytes.count - sent, 0)
                if n <= 0 { break }
                sent += n
            }
        }
    }
}
