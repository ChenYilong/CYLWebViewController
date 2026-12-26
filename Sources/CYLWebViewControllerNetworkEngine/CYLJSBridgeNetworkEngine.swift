import Foundation
import CYLNetworkEngine
import CYLWebViewController

/**
 [EN] `CYLNetworkEngine` (our CYLCURLNetworking: libcurl by default) as the network stack of the requests the JavaScript
      bridge takes over, so HTTPDNS and the native network stack apply to hooked Ajax. Call
      `CYLJSBridgeNetworkEngine.install(hostMappings:)` once, early (before the first page loads). Opt-in: without it the
      built-in `URLSession` path and the local-proxy road (`CYLWebHostMapping`) are unchanged. The host mappings are the
      HTTPDNS answers (host to IP literal); the connection keeps the host name for SNI and the certificate check.
      The requests are sent by a `URLSession` that the engine installed itself into, so the web view gets the real
      response headers and the body as it arrives. Differences from the built-in path: redirects are
      followed by the bridge, hop by hop, not by the engine (the web view does not see a 301 / 302 / 303 of these requests). The package trait picks the engine:
      with the `Cronet` trait the engine cannot install into a session and `install` throws `unsupported`; use the
      product `CYLWebViewControllerCronet` for Cronet. `CYLWebHostMapping.mappingsHandler` holds one handler, so this
      and `CYLJSBridgeCronet` exclude each other.
 [CN] 把 `CYLNetworkEngine`（我们的 CYLCURLNetworking，默认 libcurl）作为 JavaScript 桥所接管请求的网络栈，使 HTTPDNS 与
      原生网络栈对被 hook 的 Ajax 生效。尽早调用一次 `CYLJSBridgeNetworkEngine.install(hostMappings:)`（在第一个页面加载之前）。
      需主动开启：不调用则内置 `URLSession` 路径与本地代理路径（`CYLWebHostMapping`）不变。hostMappings 是 HTTPDNS 答案
      （域名到 IP 字面量）；连接仍以域名做 SNI 与证书校验。请求由引擎自行装入的 `URLSession` 发送，因此 WebView 拿到真实的
      响应头，响应体边到边传。与内置路径的差别：重定向由桥逐跳跟随，而不是引擎（WebView 看不到这些请求的 301 / 302 / 303）。
      由 package trait 选择引擎：`Cronet` trait 下引擎无法装入 session，`install` 抛出 `unsupported`；Cronet 请用产品
      `CYLWebViewControllerCronet`。`CYLWebHostMapping.mappingsHandler` 只有一个，因此本类与 `CYLJSBridgeCronet` 互斥。
 */
/// [EN] Why `CYLJSBridgeNetworkEngine.install` refused. [CN] `CYLJSBridgeNetworkEngine.install` 拒绝的原因。
public enum CYLJSBridgeNetworkEngineError: Error, Equatable {
    /// [EN] Another module (for example `CYLJSBridgeCronet`) already set the Ajax transport: call its `uninstall()` first. [CN] 其他模块（例如 `CYLJSBridgeCronet`）已设置 Ajax 传输层：先调用它的 `uninstall()`。
    case anotherTransportInstalled
}

public enum CYLJSBridgeNetworkEngine {
    /// [EN] The name of the engine the trait built in ("libcurl" or "Cronet"). [CN] trait 编入的引擎名（"libcurl" 或 "Cronet"）。
    public static var engineName: String { CYLNetworkEngine.name }

    /**
     [EN] Makes the engine the transport of the bridge. `configure` adjusts the engine's configuration (its defaults come
          from `makeConfiguration()`); `dnsResolver` is set by this call. Throws what the engine throws (`unsupported`);
          nothing changes then. Throws `anotherTransportInstalled` while another module's transport is set (the two exclude each
          other; nothing changes then either). A second call replaces the mappings and the configuration.
          The CORS preflight (OPTIONS) of a hooked request goes through the engine too, so the mappings apply to it; this engine does not follow a redirect of the preflight (it is refused). Cronet follows such a
          redirect itself and cannot refuse it: there the answer of the final address is checked.
     [CN] 把引擎设为桥的传输层。`configure` 调整引擎配置（默认值来自 `makeConfiguration()`）；`dnsResolver` 由本调用设置。
          引擎抛出的错误（`unsupported`）原样抛出，此时不改变任何东西。其他模块的传输层已设置时抛出 `anotherTransportInstalled`
          （两者互斥，此时同样不改变任何东西）。再次调用会替换映射与配置。
          被接管请求的 CORS 预检（OPTIONS）同样经引擎发送，所以映射对它也适用；本引擎不跟随预检的重定向（被拒绝）。Cronet 自行跟随这种重定向、无法拒绝：那里被检查的是最终地址的应答。
     */
    public static func install(hostMappings: [String: String] = [:],
                               configure: ((any CYLNetworkEngineConfiguration) -> Void)? = nil) throws {
        if let current = CYLJSBridgeConfig.ajaxTransport, current !== CYLJSBridgeNetworkEngineTransport.shared {
            throw CYLJSBridgeNetworkEngineError.anotherTransportInstalled
        }
        let configuration = CYLNetworkEngine.current.makeConfiguration()
        configuration.dnsResolver = CYLJSBridgeNetworkEngineResolver.shared
        configure?(configuration)
        // [EN] The bridge follows redirects itself (see the transport): CORS, cookies and `Authorization` are decided per hop,
        //      and the host mapping applies to every hop. Not left to `configure`.
        // [CN] 重定向由桥自己跟随（见传输层）：CORS、cookie 与 `Authorization` 逐跳决定，域名映射对每一跳生效。不交给 `configure` 决定。
        configuration.isBuiltInRedirectionEnabled = false
        try CYLJSBridgeNetworkEngineTransport.shared.use(configuration)
        // [EN] The bridge does the cookie work itself (`withCredentials` only). The engine's own cookie storage would send the
        //      stored cookies of any host with every request and store every answer's cookies. GLOBAL to the process: it also
        //      switches the engine's cookie storage off for other libcurl traffic of the app; `uninstall` puts the old value back.
        // [CN] 桥自己处理 cookie（仅 `withCredentials`）。引擎自带的 cookie 存储会给任何主机的每个请求带上已存的 cookie，并保存每个应答的
        //      cookie。该开关对整个进程生效：同时关闭本应用其他 libcurl 流量的引擎 cookie 存储；`uninstall` 会恢复旧值。
        if !CYLJSBridgeNetworkEngineTransport.shared.cookieSwitchTaken {
            CYLJSBridgeNetworkEngineTransport.shared.cookieSwitchTaken = true
            CYLJSBridgeNetworkEngineTransport.shared.previousBuiltInCookies = CYLNetworkEngine.current.isBuiltInCookieStorageEnabled
        }
        try? CYLNetworkEngine.current.setBuiltInCookieStorageEnabled(false)
        CYLJSBridgeNetworkEngineResolver.shared.set(hostMappings)
        CYLJSBridgeConfig.ajaxTransport = CYLJSBridgeNetworkEngineTransport.shared
        // [EN] One HTTPDNS entry point: `CYLWebHostMapping.setHostMappings` feeds the engine too. [CN] 唯一的 HTTPDNS 入口：`CYLWebHostMapping.setHostMappings` 同时供给引擎。
        // [EN] An `install` after `setHostMappings` gets the table in force from the assignment (`mappingsHandler`); mappings passed to `install` itself are merged over it and win (whether or not the proxy is active). [CN] 在 `setHostMappings`
        //      之后调用的 `install` 从这次赋值得到生效的表（`mappingsHandler`）；传给 `install` 本身的映射合并在其上并优先（无论代理是否已生效）。
        CYLWebHostMapping.mappingsHandler = { CYLJSBridgeNetworkEngineResolver.shared.set($0) }
        if !hostMappings.isEmpty { CYLJSBridgeNetworkEngineResolver.shared.set(CYLWebHostMapping.hostMappingsInForce.merging(hostMappings) { _, passed in passed }) }
    }

    /// [EN] The engine's own cookie storage switch (global; `install` turns it off). [CN] 引擎自带 cookie 存储的开关（全局；`install` 会关闭它）。
    static var engineCookieStorageEnabled: Bool { CYLNetworkEngine.current.isBuiltInCookieStorageEnabled }

    /// [EN] New HTTPDNS answers; they replace the old ones and apply from the next request. [CN] 新的 HTTPDNS 答案，替换旧答案，从下一个请求起生效。
    public static func setHostMappings(_ hostMappings: [String: String]) {
        CYLJSBridgeNetworkEngineResolver.shared.set(hostMappings)
    }

    /// [EN] Back to the built-in `URLSession` path. Undoes only what `install` set: a transport another module put there
    ///      afterwards (for example `CYLJSBridgeCronet`) stays, and so does its host mapping handler.
    /// [CN] 回到内置 `URLSession` 路径。只撤销 `install` 设置的内容：之后由其他模块（例如 `CYLJSBridgeCronet`）设置的传输层保留，
    ///      其主机映射回调也保留。
    public static func uninstall() {
        if CYLJSBridgeConfig.ajaxTransport === CYLJSBridgeNetworkEngineTransport.shared {
            CYLJSBridgeConfig.ajaxTransport = nil
            CYLWebHostMapping.mappingsHandler = nil
        }
        CYLJSBridgeNetworkEngineResolver.shared.set([:])
        CYLJSBridgeNetworkEngineTransport.shared.end()
        if CYLJSBridgeNetworkEngineTransport.shared.cookieSwitchTaken {
            CYLJSBridgeNetworkEngineTransport.shared.cookieSwitchTaken = false
            // [EN] Only while the switch is still the one `install` set: a value the app chose in between stays. [CN] 仅当开关仍是 `install` 设置的值时才恢复：应用在此期间自行设置的值保持不变。
            if !CYLNetworkEngine.current.isBuiltInCookieStorageEnabled {
                try? CYLNetworkEngine.current.setBuiltInCookieStorageEnabled(CYLJSBridgeNetworkEngineTransport.shared.previousBuiltInCookies)
            }
        }
    }
}

/// [EN] The HTTPDNS answers the engine asks for, thread safe (the engine calls it on a network thread).
/// [CN] 引擎查询的 HTTPDNS 答案，线程安全（引擎在网络线程调用）。
final class CYLJSBridgeNetworkEngineResolver: CYLNetworkDNSResolving, @unchecked Sendable {
    static let shared = CYLJSBridgeNetworkEngineResolver()
    private let lock = NSLock()
    private var mappings: [String: String] = [:]

    func set(_ new: [String: String]) {
        lock.lock(); mappings = new; lock.unlock()
    }

    func resolve(domain: String) -> [String]? {
        lock.lock(); defer { lock.unlock() }
        return mappings[domain].map { [$0] }
    }
}

final class CYLJSBridgeNetworkEngineTransport: NSObject, CYLJSBridgeAjaxTransport, URLSessionDataDelegate, @unchecked Sendable {
    static let shared = CYLJSBridgeNetworkEngineTransport()

    private let lock = NSLock()
    /// [EN] The engine's cookie storage switch before `install` took it (`install` / `uninstall` run on the main thread). [CN] `install` 接管前引擎 cookie 存储的开关值（`install` / `uninstall` 在主线程调用）。
    var cookieSwitchTaken = false
    var previousBuiltInCookies = true
    private var session: URLSession?
    // [EN] Keyed by the task object: `taskIdentifier` is only unique inside one session, and `use` can replace the session while tasks run. [CN] 以任务对象为键：`taskIdentifier` 只在同一 session 内唯一，而 `use` 可能在任务运行时替换 session。
    private var targets: [ObjectIdentifier: CYLJSBridgeNetworkEngineTarget] = [:]

    /// [EN] A new session for `configuration`; tasks of the old one finish. [CN] 为 `configuration` 建新 session，旧 session 的任务继续完成。
    func use(_ configuration: any CYLNetworkEngineConfiguration) throws {
        let sessionConfiguration = URLSessionConfiguration.default
        sessionConfiguration.httpMaximumConnectionsPerHost = max(1, CYLJSBridgeConfig.maximumConnectionsPerHost)
        try CYLNetworkEngine.current.install(into: sessionConfiguration, configuration: configuration)
        // [EN] A serial delegate queue (nil): the callbacks of one task keep their order. [CN] 串行 delegate 队列（nil）：同一任务的回调保持顺序。
        let made = URLSession(configuration: sessionConfiguration, delegate: self, delegateQueue: nil)
        lock.lock()
        let old = session
        session = made
        lock.unlock()
        old?.finishTasksAndInvalidate()
    }

    /// [EN] Lets the tasks of the session finish and drops it (`uninstall`); the next `use` makes a new one. [CN] 让该 session 的任务完成并丢弃它（`uninstall`）；下一次 `use` 会建新 session。
    func end() {
        lock.lock()
        let old = session
        session = nil
        lock.unlock()
        old?.finishTasksAndInvalidate()
    }

    func task(with request: URLRequest, callbackDelegate: NSObject & CYLJSBridgeAjaxDelegate) -> CYLJSBridgeAjaxTask {
        lock.lock()
        let current = session ?? URLSession(configuration: .default, delegate: self, delegateQueue: nil)
        session = current
        let task = current.dataTask(with: request)
        targets[ObjectIdentifier(task)] = CYLJSBridgeNetworkEngineTarget(delegate: callbackDelegate)
        lock.unlock()
        return task
    }

    private func target(of task: URLSessionTask, remove: Bool = false) -> (NSObject & CYLJSBridgeAjaxDelegate)? {
        lock.lock(); defer { lock.unlock() }
        let target = remove ? targets.removeValue(forKey: ObjectIdentifier(task)) : targets[ObjectIdentifier(task)]
        return target?.delegate
    }

    func urlSession(_ session: URLSession, dataTask: URLSessionDataTask, didReceive response: URLResponse,
                    completionHandler: @escaping (URLSession.ResponseDisposition) -> Void) {
        guard let delegate = target(of: dataTask) else { return completionHandler(.cancel) }
        delegate.jsBridgeAjax(delegate, didReceive: response)
        completionHandler(.allow)
    }

    /**
     [EN] The engine does not follow redirects (`isBuiltInRedirectionEnabled` is off): each hop comes here and goes to the request object
          (`CYLJSBridgeXMLHttpRequest`), which decides it (CORS of the 3xx, http(s) only, method rule, cookies, preflight, hop limit), refuses
          it with nil and starts the next hop as a new task when the old one has ended. A callback delegate that cannot decide gets nil.
     [CN] 引擎不自行跟随重定向（`isBuiltInRedirectionEnabled` 已关闭）：每一跳都来到这里并交给请求对象（`CYLJSBridgeXMLHttpRequest`），
          由它决定（3xx 的 CORS、只跟随 http(s)、方法规则、cookie、预检、跳数上限），以 nil 拒绝，并在旧任务结束后以新任务发起下一跳。
          无法决定的回调代理得到 nil。
     */
    func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
                    newRequest request: URLRequest, completionHandler: @escaping (URLRequest?) -> Void) {
        guard let delegate = target(of: task), let forwarding = delegate as? URLSessionTaskDelegate,
              delegate.responds(to: #selector(URLSessionTaskDelegate.urlSession(_:task:willPerformHTTPRedirection:newRequest:completionHandler:))) else {
            return completionHandler(nil)
        }
        forwarding.urlSession?(session, task: task, willPerformHTTPRedirection: response, newRequest: request, completionHandler: completionHandler)
    }

    func urlSession(_ session: URLSession, dataTask: URLSessionDataTask, didReceive data: Data) {
        guard let delegate = target(of: dataTask) else { return }
        delegate.jsBridgeAjax(delegate, didReceive: data)
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        guard let delegate = target(of: task, remove: true) else { return }
        delegate.jsBridgeAjax(delegate, didCompleteWithError: error)
    }
}

/// [EN] Weak: a finished page frees its request object, the task then ends silently. [CN] 弱引用：页面结束后请求对象被释放，任务静默结束。
final class CYLJSBridgeNetworkEngineTarget {
    weak var delegate: (NSObject & CYLJSBridgeAjaxDelegate)?
    init(delegate: NSObject & CYLJSBridgeAjaxDelegate) { self.delegate = delegate }
}
