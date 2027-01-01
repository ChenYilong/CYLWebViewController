import CYLLocalServerKit
import Flutter
import Foundation

/**
 [EN] The channel of Dart's `CYLLocalServer`, as `CYLLocalServerHost` of Android: one server per engine; a start while it runs returns it when the token,
      the routes and the host names are the same, and fails otherwise. The example routes always want a token. `/web/` serves the folder `web` of the app bundle.
      Calls run on one serial queue: starting waits for the listener.
 [CN] Dart `CYLLocalServer` 的 channel，与 Android 的 `CYLLocalServerHost` 一致：每个引擎一个服务；运行中再次启动时令牌、路由与域名要求相同则返回同一服务，否则失败。
      示例路由总是需要令牌。`/web/` 提供 App 包内的 `web` 文件夹。调用在一个串行队列上执行：启动需要等待监听器。
 */
final class CYLFlutterLocalServer {
    static let channelName = "com.cyl.webview/CYLLocalServer"

    private let queue = DispatchQueue(label: "com.cyl.webview.flutter.localserver")
    private var server: CYLLocalServer?
    private var options: (token: String?, exampleRoutes: Bool, hosts: [String])?
    private var effectiveToken: String?

    func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        let arguments = call.arguments as? [String: Any] ?? [:]
        queue.async {
            let answer = self.answer(call.method, arguments)
            DispatchQueue.main.async { result(answer) }
        }
    }

    // [EN] The engine ends. [CN] 引擎结束。
    func close() {
        queue.async { self.stop() }
    }

    private func stop() {
        server?.stop()
        server = nil
    }

    private func answer(_ method: String, _ arguments: [String: Any]) -> Any? {
        switch method {
        case "start":
            let token = arguments["token"].flatMap { $0 is NSNull ? nil : $0 }
            let hosts = arguments["allowedHosts"].flatMap { $0 is NSNull ? nil : $0 } ?? [String]()
            guard token == nil || token is String, let exampleRoutes = arguments["exampleRoutes"] as? Bool, let names = hosts as? [String] else {
                return FlutterError(code: "bad_args", message: "token must be null or a string, exampleRoutes a boolean, allowedHosts a list of strings", details: nil)
            }
            do {
                return try start(token as? String, exampleRoutes, names)
            } catch {
                return FlutterError(code: "start_failed", message: "\(error)", details: nil)
            }
        case "stop":
            stop()
            return nil
        case "isRunning":
            return server?.isRunning == true
        default:
            return FlutterMethodNotImplemented
        }
    }

    private struct AlreadyRunning: Error, CustomStringConvertible {
        var description: String { "the local server is already running with another token, other routes or other host names; stop it first" }
    }

    private func start(_ token: String?, _ exampleRoutes: Bool, _ names: [String]) throws -> [String: Any] {
        if let server, let options {
            let sameToken = token == options.token || token != nil && token == effectiveToken
            guard sameToken, options.exampleRoutes == exampleRoutes, options.hosts == names else { throw AlreadyRunning() }
            // [EN] The listener may have died while the app was suspended; `start` makes it again. [CN] App 挂起时监听器可能已失效；`start` 会重新监听。
            let port = try server.start(token: effectiveToken)
            return ["port": Int(port), "token": effectiveToken ?? NSNull()]
        }
        let used = token ?? (exampleRoutes ? CYLLocalServer.randomToken() : nil)
        let fresh = CYLLocalServer()
        fresh.allowedHosts = Set(["127.0.0.1", "localhost", "[::1]"] + names)
        if exampleRoutes {
            if let web = Bundle.main.resourceURL?.appendingPathComponent("web") { fresh.assetRoute("/web/", directory: web) }
            fresh.addExampleRoutes()
        }
        let port = try fresh.start(token: used)
        server = fresh
        options = (token, exampleRoutes, names)
        effectiveToken = used
        return ["port": Int(port), "token": used ?? NSNull()]
    }
}
