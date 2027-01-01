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
//       `/status/<n>`、`/slow?ms=`、`/cookie`、`/dns`。2026-12-25 在 iOS 26.5 模拟器上运行过（见 docs/Example-Test-Panel.md），未在真机上运行。App 被挂起后服务会失效：`start()` 可再次启动。
//

import CYLLocalServerKit
import Foundation

final class CYLExampleLocalServer {
    static let shared = CYLExampleLocalServer()

    private let server = CYLLocalServer()

    var port: UInt16 { server.port }

    /// [EN] Set by each start: every request carries it (docs/Local-Server.md). [CN] 每次启动时设置：每个请求都要带上它（docs/Local-Server.md）。
    private(set) var token = ""

    private init() {
        // [EN] Local names, so that the closures capture them and not `self`. [CN] 用局部名称，让闭包捕获它们而不是 `self`。
        let server = self.server
        // [EN] The shared pages: `Example-Shared` is a folder reference of the app target (DemoChecks reads it the same way).
        // [CN] 共享页面：`Example-Shared` 是 App target 的文件夹引用（DemoChecks 以同样方式读取）。
        if let web = Bundle.main.resourceURL?.appendingPathComponent("Example-Shared/web") {
            server.assetRoute("/web/", directory: web)
        }
        server.addExampleRoutes()
    }

    /// [EN] Starts the server if it is not running (waits until it listens); returns the port. Throws `CYLLocalServerError`.
    /// [CN] 未运行则启动（等待到开始监听）；返回端口。失败抛出 `CYLLocalServerError`。
    @discardableResult
    func start() throws -> UInt16 {
        if server.isRunning { return server.port }
        token = CYLLocalServer.randomToken()
        return try server.start(token: token)
    }

    /// [EN] `http://127.0.0.1:<port>` of the running server. [CN] 运行中服务的 `http://127.0.0.1:<port>`。
    var origin: String { server.origin(host: "127.0.0.1") }

    /// [EN] Replaces `{port}` and `{token}` of a scenario URL with those of this run. [CN] 把场景 URL 中的 `{port}`、`{token}` 换成本次运行的端口和令牌。
    func resolve(_ url: String) -> String {
        url.replacingOccurrences(of: "{port}", with: String(port)).replacingOccurrences(of: "{token}", with: token)
    }
}
