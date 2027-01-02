//
//  CYLLocalServerHost.swift
//  CYLLocalServerKit
//
//  [EN] The one server a wrapper (the Flutter and React Native plugins) gives its app, as `CYLLocalServerHost` of Android.
//  [CN] 封装层（Flutter、React Native 插件）提供给 App 的唯一服务，与 Android 的 `CYLLocalServerHost` 一致。
//

import Foundation

/**
 [EN] One server per instance. The example routes always want a token: without one from the app a random one is made. A start while it runs returns the same
      server when the token, the routes and the host names are the same, and fails otherwise. Only `127.0.0.1`, `localhost`, `[::1]` and `allowedHosts` are
      answered. `/web/` serves the folder `web` of the app bundle. Call it from one serial queue, not the main thread: starting waits for the listener.
 [CN] 每个实例一个服务。示例路由总是需要令牌：App 未给出时生成随机令牌。运行中再次启动时，令牌、路由与域名要求相同则返回同一服务，否则失败。只应答
      `127.0.0.1`、`localhost`、`[::1]` 与 `allowedHosts`。`/web/` 提供 App 包内的 `web` 文件夹。应在一个串行队列（非主线程）上调用：启动需要等待监听器。
 */
public final class CYLLocalServerHost {
    public struct AlreadyRunning: Error, CustomStringConvertible {
        public var description: String { "the local server is already running with another token, other routes or other host names; stop it first" }
    }

    private struct Options {
        let token: String?
        let exampleRoutes: Bool
        let hosts: [String]
    }

    private var server: CYLLocalServer?
    private var options: Options?
    private var effectiveToken: String?

    public init() {}

    deinit { server?.stop() }

    public var isRunning: Bool { server?.isRunning == true }

    public func start(token: String?, exampleRoutes: Bool, allowedHosts: [String]) throws -> (port: UInt16, token: String?) {
        if let server, let options {
            let sameToken = token == options.token || token != nil && token == effectiveToken
            guard sameToken, options.exampleRoutes == exampleRoutes, options.hosts == allowedHosts else { throw AlreadyRunning() }
            // [EN] The listener may have died while the app was suspended; `start` makes it again. [CN] App 挂起时监听器可能已失效；`start` 会重新监听。
            return (try server.start(token: effectiveToken), effectiveToken)
        }
        let used = token ?? (exampleRoutes ? CYLLocalServer.randomToken() : nil)
        let fresh = CYLLocalServer()
        fresh.allowedHosts = Set(["127.0.0.1", "localhost", "[::1]"] + allowedHosts)
        if exampleRoutes {
            if let web = Bundle.main.resourceURL?.appendingPathComponent("web") { fresh.assetRoute("/web/", directory: web) }
            fresh.addExampleRoutes()
        }
        let port = try fresh.start(token: used)
        server = fresh
        options = Options(token: token, exampleRoutes: exampleRoutes, hosts: allowedHosts)
        effectiveToken = used
        return (port, used)
    }

    public func stop() {
        server?.stop()
        server = nil
    }
}
