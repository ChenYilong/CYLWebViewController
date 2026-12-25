import Foundation
import CYLCronet
import CYLWebViewController

/**
 [EN] Cronet (CYLCURLNetworking) as the network stack of the requests the JavaScript bridge takes over. Call
      `CYLJSBridgeCronet.install(hostMappings:)` once, early (before the first page loads). Opt-in: without it the
      built-in `URLSession` path is unchanged. The host mappings are the HTTPDNS answers (host to IP literal); the
      connection keeps the host name for SNI and the certificate check.
      Differences from the built-in path: Cronet follows redirects itself (the web view does not see a 301 / 302 / 303
      of these requests), and the response arrives as a whole (no streaming of the body).
      The CORS preflight (OPTIONS) of such a request goes through Cronet too, so the mappings apply to it; Cronet follows a redirect of the preflight itself and cannot refuse it, so the answer of the final
      address is what is checked.
 [CN] 把 Cronet（CYLCURLNetworking）作为 JavaScript 桥所接管请求的网络栈。尽早调用一次
      `CYLJSBridgeCronet.install(hostMappings:)`（在第一个页面加载之前）。需主动开启：不调用则内置 `URLSession` 路径不变。
      hostMappings 是 HTTPDNS 答案（域名到 IP 字面量）；连接仍以域名做 SNI 与证书校验。
      与内置路径的差别：Cronet 自行跟随重定向（WebView 看不到这些请求的 301 / 302 / 303），响应整体到达（不流式）。
      这类请求的 CORS 预检（OPTIONS）同样经 Cronet 发送，所以映射对它也适用；Cronet 自行跟随预检的重定向、无法拒绝它，因此被检查的是最终地址的应答。
 */
public enum CYLJSBridgeCronet {
    /// [EN] Starts the Cronet engine and makes it the transport of the bridge. Returns false, with nothing changed and the engine not started, when another module's transport
    ///      is set (they exclude each other; call its `uninstall()` first) and writes one line to the log, because the result can be dropped. A second call of its own replaces
    ///      the mappings and returns true. [CN] 启动 Cronet 引擎并设为桥的传输层。其他模块的传输层已设置时返回 false，不改变任何东西，引擎也不会启动（两者互斥；先调用它的
    ///      `uninstall()`），并因结果可被忽略而写一行日志。自己再次调用会替换映射并返回 true。
    @discardableResult
    public static func install(hostMappings: [String: String] = [:]) -> Bool {
        if let current = CYLJSBridgeConfig.ajaxTransport, current !== CYLJSBridgeCronetTransport.shared {
            NSLog("CYLJSBridge Warning: CYLJSBridgeCronet.install was refused: another module's transport is set (call its uninstall() first)")
            return false
        }
        // [EN] `CYLCronet.start` does nothing once the engine runs, so a second `install` hands the answers over as new
        //      mappings (an empty dictionary builds a new engine without rules, as `CYLWebHostMapping.stop()` does; here it is skipped).
        // [CN] 引擎运行后 `CYLCronet.start` 不再有效，因此再次 `install` 把答案作为新映射交给它（空字典会新建一个不含规则的引擎，
        //      `CYLWebHostMapping.stop()` 即这样做；这里则跳过）。
        if CYLCronet.engineVersion.isEmpty {
            let options = CYLCronetOptions()
            options.hostMappings = hostMappings
            CYLCronet.start(options: options)
        } else if !hostMappings.isEmpty {
            CYLCronet.setHostMappings(hostMappings)
        }
        CYLJSBridgeConfig.ajaxTransport = CYLJSBridgeCronetTransport.shared
        // [EN] One HTTPDNS entry point: `CYLWebHostMapping.setHostMappings` feeds Cronet too. [CN] 唯一的 HTTPDNS 入口：`CYLWebHostMapping.setHostMappings` 同时供给 Cronet。
        // [EN] An `install` after `setHostMappings` gets the table in force from the assignment (`mappingsHandler`); mappings passed to `install` itself are merged over it and win (whether or not the proxy is active). [CN] 在 `setHostMappings`
        //      之后调用的 `install` 从这次赋值得到生效的表（`mappingsHandler`）；传给 `install` 本身的映射合并在其上并优先（无论代理是否已生效）。
        CYLWebHostMapping.mappingsHandler = { CYLCronet.setHostMappings($0) }
        if !hostMappings.isEmpty { CYLCronet.setHostMappings(CYLWebHostMapping.hostMappingsInForce.merging(hostMappings) { _, passed in passed }) }
        return true
    }

    /// [EN] New HTTPDNS answers (builds a new engine; call when they change, not per request). [CN] 新的 HTTPDNS 答案（会新建引擎；答案变化时调用，不要每个请求调用）。
    public static func setHostMappings(_ hostMappings: [String: String]) {
        CYLCronet.setHostMappings(hostMappings)
    }

    /// [EN] Back to the built-in `URLSession` path. Undoes only what `install` set: a transport another module put there afterwards (for example `CYLJSBridgeNetworkEngine`)
    ///      stays, and so does its host mapping handler. [CN] 回到内置 `URLSession` 路径。只撤销 `install` 设置的内容：之后由其他模块（例如 `CYLJSBridgeNetworkEngine`）设置的
    ///      传输层保留，其主机映射回调也保留。
    public static func uninstall() {
        guard CYLJSBridgeConfig.ajaxTransport === CYLJSBridgeCronetTransport.shared else { return }
        CYLJSBridgeConfig.ajaxTransport = nil
        CYLWebHostMapping.mappingsHandler = nil
    }
}

final class CYLJSBridgeCronetTransport: CYLJSBridgeAjaxTransport {
    static let shared = CYLJSBridgeCronetTransport()

    func task(with request: URLRequest, callbackDelegate: NSObject & CYLJSBridgeAjaxDelegate) -> CYLJSBridgeAjaxTask {
        CYLJSBridgeCronetTask(request: request, delegate: callbackDelegate)
    }
}

final class CYLJSBridgeCronetTask: CYLJSBridgeAjaxTask {
    private let request: URLRequest
    private weak var delegate: (NSObject & CYLJSBridgeAjaxDelegate)?
    private let lock = NSLock()
    private var cronetTask: CYLCronetTask?
    private var cancelled = false
    private var started = false

    init(request: URLRequest, delegate: NSObject & CYLJSBridgeAjaxDelegate) {
        self.request = request
        self.delegate = delegate
    }

    func resume() {
        lock.lock()
        if started || cancelled { lock.unlock(); return }
        started = true
        lock.unlock()
        guard let url = request.url?.absoluteString else {
            finish(error: NSError(domain: NSURLErrorDomain, code: NSURLErrorBadURL))
            return
        }
        var body = request.httpBody
        if body == nil, let stream = request.httpBodyStream { body = Self.read(stream) }
        let task = CYLCronet.request(url: url, method: request.httpMethod ?? "GET",
                                     headers: request.allHTTPHeaderFields, body: body) { [weak self] response, error in
            self?.complete(response, error)
        }
        lock.lock()
        cronetTask = task
        let wasCancelled = cancelled
        lock.unlock()
        if task == nil {
            finish(error: NSError(domain: CYLCronet.errorDomain, code: 1,
                                  userInfo: [NSLocalizedDescriptionKey: "Cronet is not started"]))
        } else if wasCancelled {
            task?.cancel()
        }
    }

    func cancel() {
        lock.lock()
        cancelled = true
        let task = cronetTask
        lock.unlock()
        task?.cancel()
    }

    private func complete(_ response: CYLCronetResponse?, _ error: Error?) {
        lock.lock(); let isCancelled = cancelled; lock.unlock()
        if isCancelled { return }
        guard let response, error == nil,
              let url = URL(string: response.url) ?? request.url,
              let http = HTTPURLResponse(url: url, statusCode: response.status, httpVersion: "HTTP/1.1", headerFields: response.headers) else {
            finish(error: error ?? NSError(domain: NSURLErrorDomain, code: NSURLErrorBadServerResponse))
            return
        }
        guard let delegate else { return }
        delegate.jsBridgeAjax(delegate, didReceive: http)
        if !response.body.isEmpty { delegate.jsBridgeAjax(delegate, didReceive: response.body) }
        delegate.jsBridgeAjax(delegate, didCompleteWithError: nil)
    }

    private func finish(error: Error) {
        guard let delegate else { return }
        delegate.jsBridgeAjax(delegate, didCompleteWithError: error)
    }

    private static func read(_ stream: InputStream) -> Data {
        var data = Data()
        stream.open()
        defer { stream.close() }
        var buffer = [UInt8](repeating: 0, count: 16 * 1024)
        while stream.hasBytesAvailable {
            let count = stream.read(&buffer, maxLength: buffer.count)
            if count <= 0 { break }
            data.append(buffer, count: count)
        }
        return data
    }
}
