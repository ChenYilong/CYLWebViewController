//
//  CYLExampleLocalServer.swift
//  CYLWebViewControllerDemo
//
//  [EN] The demo's own web server on the phone (`CYLLocalServer` of the `CYLLocalServerKit` package product, docs/Local-Server.md).
//       It serves the pages of `Example-Shared/web` from the app bundle under `/web/` and the endpoints that make the
//       "Local server" scenarios of `Example-Shared/catalog/cyl_webview_scenarios.json` testable offline, the same as the Android
//       `CYLExampleLocalServer`: `/echo`, `/sso/start` -> `/sso/hop` -> `/sso/final`, `/status/<n>`, `/slow?ms=`, `/cookie`, `/dns`.
//       The server dies when the app is suspended: `start()` runs it again.
//  [CN] 演示应用自己的手机端 Web 服务（`CYLLocalServerKit` 包产品中的 `CYLLocalServer`，docs/Local-Server.md）。它从 App 包的
//       `/web/` 下提供 `Example-Shared/web` 的页面，并提供让 `Example-Shared/catalog/cyl_webview_scenarios.json` 中“Local server”
//       场景可离线测试的接口，与 Android 的 `CYLExampleLocalServer` 一致：`/echo`、`/sso/start` -> `/sso/hop` -> `/sso/final`、
//       `/status/<n>`、`/slow?ms=`、`/cookie`、`/dns`。CI 已编译（演示应用构建通过），尚未在模拟器或真机上运行。App 被挂起后服务会失效：`start()` 可再次启动。
//

import CYLLocalServerKit
import Foundation

final class CYLExampleLocalServer {
    static let shared = CYLExampleLocalServer()

    private let server = CYLLocalServer()

    var port: UInt16 { server.port }

    private init() {
        // [EN] Local names, so that the closures capture them and not `self`. [CN] 用局部名称，让闭包捕获它们而不是 `self`。
        let server = self.server
        let plain = "text/plain; charset=utf-8"
        // [EN] The shared pages: `Example-Shared` is a folder reference of the app target (DemoChecks reads it the same way).
        // [CN] 共享页面：`Example-Shared` 是 App target 的文件夹引用（DemoChecks 以同样方式读取）。
        if let web = Bundle.main.resourceURL?.appendingPathComponent("Example-Shared/web") {
            server.assetRoute("/web/", directory: web)
        }
        server.route("/echo") { request in
            let contentType: Any = request.headers["content-type"] ?? NSNull()
            let json: [String: Any] = [
                "method": request.method,
                "contentType": contentType,
                "body": request.bodyText,
                "length": request.body.count,
            ]
            // [EN] No `\/` escapes: the page compares the text. [CN] 不转义 `/`：页面会比较文本。
            let data = try JSONSerialization.data(withJSONObject: json, options: [.sortedKeys, .withoutEscapingSlashes])
            return CYLLocalResponse(status: 200, body: data, contentType: "application/json; charset=utf-8")
        }
        server.route("/status/") { request in
            let last = request.path.split(separator: "/").last.map(String.init) ?? ""
            // [EN] Only 200...599: a 1xx is not a final answer, and a huge or junk number is a 400. [CN] 只接受 200...599：1xx 不是最终应答，过大或无效的数字返回 400。
            let code = Int(last) ?? 400
            return CYLLocalResponse("status \(last)", status: (200...599).contains(code) ? code : 400, contentType: plain)
        }
        server.route("/slow") { request in
            let ms = min(max(Int(request.param("ms") ?? "") ?? 1000, 0), 10_000)
            Thread.sleep(forTimeInterval: Double(ms) / 1000)
            return CYLLocalResponse("slow done after \(ms) ms", contentType: plain)
        }
        server.route("/cookie") { request in
            CYLLocalResponse("Cookie header the server got: \(request.headers["cookie"] ?? "(none)")", contentType: plain,
                             headers: [("Set-Cookie", "cylLocal=1; Path=/")])
        }
        server.route("/dns") { request in
            CYLLocalResponse("host \(request.host)", contentType: plain)
        }
        // [EN] The single sign-on style chain over two hosts of one server; each hop passes on the Cookie header it received.
        // [CN] 同一服务两个主机之间的单点登录式重定向链；每一跳把收到的 Cookie 头传下去。
        // [EN] `[weak server]`: the routes live inside the server. [CN] `[weak server]`：路由存放在服务器内部。
        server.route("/sso/start") { [weak server] request in
            guard let server = server else { return CYLLocalResponse("gone", status: 500, contentType: plain) }
            return CYLLocalResponse.redirect(server.origin(host: "localhost") + "/sso/hop?start=" + CYLExampleLocalServer.encode(request.headers["cookie"]),
                                             headers: [("Set-Cookie", "sid=chain; Path=/")])
        }
        server.route("/sso/hop") { [weak server] request in
            guard let server = server else { return CYLLocalResponse("gone", status: 500, contentType: plain) }
            return CYLLocalResponse.redirect(server.origin(host: "127.0.0.1") + "/sso/final?start=" + CYLExampleLocalServer.encode(request.param("start"))
                                             + "&hop=" + CYLExampleLocalServer.encode(request.headers["cookie"]),
                                             headers: [("Set-Cookie", "hop=chain; Path=/")])
        }
        server.route("/sso/final") { request in
            CYLLocalResponse.redirect("/web/local/sso.html?start=" + CYLExampleLocalServer.encode(request.param("start")) + "&hop=" + CYLExampleLocalServer.encode(request.param("hop"))
                                      + "&final=" + CYLExampleLocalServer.encode(request.headers["cookie"]))
        }
    }

    /// [EN] Starts the server if it is not running (waits until it listens); returns the port. Throws `CYLLocalServerError`.
    /// [CN] 未运行则启动（等待到开始监听）；返回端口。失败抛出 `CYLLocalServerError`。
    @discardableResult
    func start() throws -> UInt16 {
        if server.isRunning { return server.port }
        return try server.start()
    }

    /// [EN] `http://127.0.0.1:<port>` of the running server. [CN] 运行中服务的 `http://127.0.0.1:<port>`。
    var origin: String { server.origin(host: "127.0.0.1") }

    /// [EN] Replaces `{port}` of a scenario URL with the running port. [CN] 把场景 URL 中的 `{port}` 换成运行中的端口。
    func resolve(_ url: String) -> String {
        url.replacingOccurrences(of: "{port}", with: String(port))
    }

    private static func encode(_ text: String?) -> String {
        (text ?? "(none)").addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? ""
    }
}
