import Foundation
import Network

/**
 [EN] The one URLSession of the Ajax hook and the object that hands its callbacks to the protocol object of
 [EN] each task. The session is made at the first request with `CYLJSBridgeConfig.maximumConnectionsPerHost` and
 [EN] `CYLJSBridgeConfig.sessionConfigurationHandler`.
 [CN] Ajax hook 的唯一 URLSession，以及把回调交给各任务对应 protocol 对象的路由对象。session 在第一个请求时
 [CN] 按 `CYLJSBridgeConfig.maximumConnectionsPerHost` 与 `CYLJSBridgeConfig.sessionConfigurationHandler` 创建。
 */
protocol CYLJSBridgeAjaxSessionTarget: AnyObject {
    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?)
    func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse, newRequest request: URLRequest, completionHandler: @escaping (URLRequest?) -> Void)
    func urlSession(_ session: URLSession, dataTask: URLSessionDataTask, didReceive response: URLResponse, completionHandler: @escaping (URLSession.ResponseDisposition) -> Void)
    func urlSession(_ session: URLSession, dataTask: URLSessionDataTask, didReceive data: Data)
}

final class CYLJSBridgeAjaxSessionRouter: NSObject, URLSessionDataDelegate {
    static let shared = CYLJSBridgeAjaxSessionRouter()

    /// [EN] A task identifier is only unique within one session, and more than one session can have tasks in flight (see `dataTask`). [CN] 任务标识只在一个 session 内唯一，而且不止一个 session 可能有进行中的任务（见 `dataTask`）。
    private struct TaskKey: Hashable {
        let session: ObjectIdentifier
        let identifier: Int
    }

    private let lock = NSLock()
    private var targets: [TaskKey: CYLJSBridgeWeakProxy] = [:]
    private var storedSession: URLSession?
    // [EN] The proxy port the stored session was made with (nil: without the proxy). [CN] 当前 session 创建时使用的代理端口（nil：没有代理）。
    private var storedPort: UInt16?
    private var needsNewSession = false

    /// [EN] The local proxy started, stopped or changed port: the next request uses a session that matches (see `dataTask`). [CN] 本地代理启动、停止或端口变化：
    ///      下一个请求使用与之匹配的 session（见 `dataTask`）。
    func proxyDidChange() {
        lock.lock(); needsNewSession = true; lock.unlock()
    }

    // [EN] The configuration of the shared session: the connection limit, then the app's
    //      `CYLJSBridgeConfig.sessionConfigurationHandler` (for example to install Cronet).
    // [CN] 共享 session 的配置：先设置连接数上限，再交给 App 的 `CYLJSBridgeConfig.sessionConfigurationHandler`
    //      （例如装入 Cronet）。
    static func makeConfiguration() -> URLSessionConfiguration {
        makeConfiguration(proxyPort: CYLWebHostMapping.activeProxyPort)
    }

    static func makeConfiguration(proxyPort: UInt16?) -> URLSessionConfiguration {
        let configuration = URLSessionConfiguration.default
        configuration.httpMaximumConnectionsPerHost = max(1, CYLJSBridgeConfig.maximumConnectionsPerHost)
        // [EN] With `CYLWebHostMapping` active the bridge's own requests use the same local proxy as the page, so HTTPDNS covers them too (no Cronet needed). Measured on iOS 26.5:
        //      a plain http request to a mapped name goes through the proxy as well as an https one. [CN] `CYLWebHostMapping` 生效时，桥接自己发送的请求与页面使用同一个本地代理，
        //      HTTPDNS 同样覆盖它们（无需 Cronet）。在 iOS 26.5 上实测：发往映射域名的普通 http 请求与 https 请求一样经过代理。
        proxied(configuration, port: proxyPort)
        CYLJSBridgeConfig.sessionConfigurationHandler?(configuration)
        return configuration
    }

    /// [EN] `configuration` with the local proxy of `CYLWebHostMapping` (when it is active), for every other session of the library that sends a request to a host the page may have mapped
    ///      (the CORS preflight, the offline package's network fallback): a mapped name never goes to the system DNS from these either. [CN] 带上 `CYLWebHostMapping` 本地代理的 `configuration`（代理生效时），
    ///      供本库其他会向页面可能已映射的主机发送请求的 session 使用（CORS 预检、离线包的网络回退）：映射的域名同样不会经这些 session 去系统 DNS。
    @discardableResult
    static func proxied(_ configuration: URLSessionConfiguration, port: UInt16? = CYLWebHostMapping.activeProxyPort) -> URLSessionConfiguration {
        if let port, let nwPort = NWEndpoint.Port(rawValue: port) {
            configuration.proxyConfigurations = [ProxyConfiguration(httpCONNECTProxy: .hostPort(host: "127.0.0.1", port: nwPort))]
        }
        return configuration
    }

    /// [EN] FIX: A request that starts while the proxy has changed (started, stopped, other port) uses a session made for the proxy as it is now, also while an older request is still running: that one
    ///      ends on the session it started on (`finishTasksAndInvalidate`), and the callbacks of both sessions are told apart by session and task identifier. Before, the new session waited until no task
    ///      was in flight, so a request made meanwhile to a mapped name went out on the old session without the proxy and ended with -1003 (the system DNS does not know the name).
    /// [CN] FIX: 代理变化（启动、停止、换端口）之后开始的请求，使用按当前代理创建的 session，即使较早的请求仍在运行：较早的请求在它开始时的 session 上结束（`finishTasksAndInvalidate`），
    ///      两个 session 的回调按 session 与任务标识区分。此前新 session 要等到没有进行中的任务才创建，期间发往映射域名的请求仍走没有代理的旧 session，以 -1003 结束（系统 DNS 不认识该域名）。
    func dataTask(with request: URLRequest, for target: CYLJSBridgeAjaxSessionTarget) -> URLSessionDataTask {
        lock.lock()
        defer { lock.unlock() }
        let port = CYLWebHostMapping.activeProxyPort
        if let old = storedSession, needsNewSession || storedPort != port {
            old.finishTasksAndInvalidate()
            storedSession = nil
        }
        needsNewSession = false
        let current: URLSession
        if let storedSession {
            current = storedSession
        } else {
            // [EN] The delegate queue is serial (nil): the callbacks of one task keep their order. [CN] delegate 队列是串行的（nil）：同一任务的回调保持顺序。
            current = URLSession(configuration: CYLJSBridgeAjaxSessionRouter.makeConfiguration(proxyPort: port), delegate: self, delegateQueue: nil)
            storedSession = current
            storedPort = port
        }
        let task = current.dataTask(with: request)
        targets[TaskKey(session: ObjectIdentifier(current), identifier: task.taskIdentifier)] = CYLJSBridgeWeakProxy(target: target)
        return task
    }

    private func target(of task: URLSessionTask, in session: URLSession, remove: Bool = false) -> CYLJSBridgeAjaxSessionTarget? {
        lock.lock()
        defer { lock.unlock() }
        let key = TaskKey(session: ObjectIdentifier(session), identifier: task.taskIdentifier)
        let proxy = remove ? targets.removeValue(forKey: key) : targets[key]
        return proxy?.target as? CYLJSBridgeAjaxSessionTarget
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        target(of: task, in: session, remove: true)?.urlSession(session, task: task, didCompleteWithError: error)
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse, newRequest request: URLRequest, completionHandler: @escaping (URLRequest?) -> Void) {
        guard let target = target(of: task, in: session) else {
            completionHandler(nil)
            return
        }
        target.urlSession(session, task: task, willPerformHTTPRedirection: response, newRequest: request, completionHandler: completionHandler)
    }

    func urlSession(_ session: URLSession, dataTask: URLSessionDataTask, didReceive response: URLResponse, completionHandler: @escaping (URLSession.ResponseDisposition) -> Void) {
        guard let target = target(of: dataTask, in: session) else {
            completionHandler(.cancel)
            return
        }
        target.urlSession(session, dataTask: dataTask, didReceive: response, completionHandler: completionHandler)
    }

    func urlSession(_ session: URLSession, dataTask: URLSessionDataTask, didReceive data: Data) {
        target(of: dataTask, in: session)?.urlSession(session, dataTask: dataTask, didReceive: data)
    }
}
