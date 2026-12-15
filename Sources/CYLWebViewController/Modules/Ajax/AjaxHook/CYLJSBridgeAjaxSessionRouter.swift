import Foundation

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

    private let lock = NSLock()
    private var targets: [Int: CYLJSBridgeWeakProxy] = [:]
    private lazy var session: URLSession = {
        // [EN] The delegate queue is serial (nil): the callbacks of one task keep their order.
        // [CN] delegate 队列是串行的（nil）：同一任务的回调保持顺序。
        return URLSession(configuration: CYLJSBridgeAjaxSessionRouter.makeConfiguration(), delegate: self, delegateQueue: nil)
    }()

    // [EN] The configuration of the shared session: the connection limit, then the app's
    //      `CYLJSBridgeConfig.sessionConfigurationHandler` (for example to install Cronet).
    // [CN] 共享 session 的配置：先设置连接数上限，再交给 App 的 `CYLJSBridgeConfig.sessionConfigurationHandler`
    //      （例如装入 Cronet）。
    static func makeConfiguration() -> URLSessionConfiguration {
        let configuration = URLSessionConfiguration.default
        configuration.httpMaximumConnectionsPerHost = max(1, CYLJSBridgeConfig.maximumConnectionsPerHost)
        CYLJSBridgeConfig.sessionConfigurationHandler?(configuration)
        return configuration
    }

    func dataTask(with request: URLRequest, for target: CYLJSBridgeAjaxSessionTarget) -> URLSessionDataTask {
        let task = session.dataTask(with: request)
        lock.lock()
        targets[task.taskIdentifier] = CYLJSBridgeWeakProxy(target: target)
        lock.unlock()
        return task
    }

    private func target(of task: URLSessionTask, remove: Bool = false) -> CYLJSBridgeAjaxSessionTarget? {
        lock.lock()
        defer { lock.unlock() }
        let proxy = remove ? targets.removeValue(forKey: task.taskIdentifier) : targets[task.taskIdentifier]
        return proxy?.target as? CYLJSBridgeAjaxSessionTarget
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        target(of: task, remove: true)?.urlSession(session, task: task, didCompleteWithError: error)
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse, newRequest request: URLRequest, completionHandler: @escaping (URLRequest?) -> Void) {
        guard let target = target(of: task) else {
            completionHandler(nil)
            return
        }
        target.urlSession(session, task: task, willPerformHTTPRedirection: response, newRequest: request, completionHandler: completionHandler)
    }

    func urlSession(_ session: URLSession, dataTask: URLSessionDataTask, didReceive response: URLResponse, completionHandler: @escaping (URLSession.ResponseDisposition) -> Void) {
        guard let target = target(of: dataTask) else {
            completionHandler(.cancel)
            return
        }
        target.urlSession(session, dataTask: dataTask, didReceive: response, completionHandler: completionHandler)
    }

    func urlSession(_ session: URLSession, dataTask: URLSessionDataTask, didReceive data: Data) {
        target(of: dataTask)?.urlSession(session, dataTask: dataTask, didReceive: data)
    }
}
