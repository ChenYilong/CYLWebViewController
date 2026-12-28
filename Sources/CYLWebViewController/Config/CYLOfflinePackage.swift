//
//  CYLOfflinePackage.swift
//  CYLWebViewController
//
//  [EN] Offline packages on iOS 17+: the web view answers a custom scheme from local files. The local proxy
//       (CYLWebHostMapping) tunnels https through CONNECT and cannot answer it, and WebKit refuses a
//       WKURLSchemeHandler for http/https without a private API, so a package is served under its own scheme.
//  [CN] iOS 17+ 的离线包：WebView 用自定义 scheme 从本地文件作答。本地代理（CYLWebHostMapping）对 https 走
//       CONNECT 隧道，无法应答；WebKit 不允许在不用私有 API 的情况下给 http/https 注册 WKURLSchemeHandler，
//       因此离线包使用自己的 scheme。
//

import Foundation
import UniformTypeIdentifiers
import WebKit

/**
 [EN] One answer of an offline package. [CN] 离线包的一次应答。
 */
@objc public final class CYLOfflineResource: NSObject {
    @objc public let data: Data
    @objc public let mimeType: String
    @objc public init(data: Data, mimeType: String) {
        self.data = data
        self.mimeType = mimeType
    }
}

/**
 [EN] Serves `scheme://host/path` from a folder (`directory/host/path`), or from `resolver`. A URL that is not in the
      package is loaded from `https://host/path` when `fallsBackToNetwork` is on, else the load fails with 404.
      Pages must use this scheme (or relative URLs): the origin is `scheme://host`, not https.
 [CN] 从目录（`directory/host/path`）或 `resolver` 提供 `scheme://host/path`。包里没有的 URL，
      `fallsBackToNetwork` 开启时改从 `https://host/path` 加载，否则返回 404。页面须使用该 scheme（或相对 URL）：
      源是 `scheme://host` 而不是 https。
 */
@objc public final class CYLOfflinePackage: NSObject, WKURLSchemeHandler {
    /// [EN] The custom scheme. [CN] 自定义 scheme。
    @objc public let scheme: String
    /// [EN] The folder of the package, `directory/host/path`. [CN] 离线包目录：`directory/host/path`。
    @objc public var directory: URL?
    /// [EN] Looks a URL up first when set. [CN] 设置后优先用它查找 URL。
    @objc public var resolver: ((URL) -> CYLOfflineResource?)?
    /// [EN] Loads what the package lacks from `https`. Default on. [CN] 包里没有的内容改走 https，默认开启。
    @objc public var fallsBackToNetwork = true

    // [EN] The network fallback does not follow a redirect to another origin: the page asked for one host's address and must not get the
    //      answer of another host, and the redirected request would carry the app's cookies for that host (`HTTPCookieStorage.shared`).
    // [CN] 网络回退不跟随到其他源的重定向：页面请求的是某个主机的地址，不能得到另一个主机的应答，而且重定向后的请求会带上 App
    //      为该主机保存的 cookie（`HTTPCookieStorage.shared`）。
    private let redirectGuard = CYLOfflineRedirectGuard()
    private var storedSession: URLSession?
    private var storedSessionPort: UInt16?
    private var storedSessionGeneration = 0
    /// [EN] The session of the network fallback, made for the proxy of `CYLWebHostMapping` as it is now (a new one when it started, stopped or changed port; the old one ends its requests): a mapped name
    ///      is not known to the system DNS. [CN] 网络回退的 session，按 `CYLWebHostMapping` 当前的代理创建（代理启动、停止或换端口后新建一个；旧的把它的请求做完）：系统 DNS 不认识映射的域名。
    var session: URLSession {
        lock.lock(); defer { lock.unlock() }
        let port = CYLWebHostMapping.activeProxyPort
        // [EN] Also a new session when the table of `CYLWebHostMapping` changed (its counter): a connection kept to the old address is not used again. [CN] 当 `CYLWebHostMapping` 的表变化（其计数）时也新建 session：不再使用到旧地址的保持连接。
        let generation = CYLWebHostMapping.generation
        if let storedSession, storedSessionPort == port, storedSessionGeneration == generation { return storedSession }
        storedSession?.finishTasksAndInvalidate()
        let created = URLSession(configuration: CYLJSBridgeAjaxSessionRouter.proxied(.default, port: port), delegate: redirectGuard, delegateQueue: nil)
        storedSession = created
        storedSessionPort = port
        storedSessionGeneration = generation
        return created
    }
    /// [EN] The scheme of the fallback request; tests set "http" to reach a local server. [CN] 回退请求的 scheme；测试设为 "http" 以访问本地服务。
    var fallbackScheme = "https"
    private let lock = NSLock()
    private var tasks: [ObjectIdentifier: URLSessionDataTask] = [:]

    /// [EN] Packages that every web view of the library gets. [CN] 本库每个 WebView 都会注册的离线包。
    @objc public static var registered: [CYLOfflinePackage] = []

    @objc public init(scheme: String = "cyl-offline", directory: URL? = nil) {
        self.scheme = scheme
        self.directory = directory
    }

    /// [EN] Registers the package in a configuration. [CN] 把离线包注册到 configuration。
    @objc public func install(in configuration: WKWebViewConfiguration) {
        if configuration.urlSchemeHandler(forURLScheme: scheme) == nil {
            configuration.setURLSchemeHandler(self, forURLScheme: scheme)
        }
    }

    /// [EN] Registers every package of `registered`. [CN] 注册 `registered` 中的全部离线包。
    @objc public static func installRegistered(in configuration: WKWebViewConfiguration) {
        registered.forEach { $0.install(in: configuration) }
    }

    // MARK: - WKURLSchemeHandler

    public func webView(_ webView: WKWebView, start urlSchemeTask: WKURLSchemeTask) {
        guard let url = urlSchemeTask.request.url else {
            urlSchemeTask.didFailWithError(URLError(.badURL))
            return
        }
        if let resource = resolver?(url) ?? fileResource(for: url) {
            finish(urlSchemeTask, url: url, status: 200, mimeType: resource.mimeType, data: resource.data)
        } else if fallsBackToNetwork, let network = networkRequest(for: urlSchemeTask.request) {
            let key = ObjectIdentifier(urlSchemeTask)
            let created = CYLOfflineTaskBox()
            let task = session.dataTask(with: network) { [weak self] data, response, error in
                let finished = created.task
                // [EN] On the main queue, where WebKit calls `stop`: a task that `stop` already removed was stopped by WebKit, and
                //      answering it raises "This task has already been stopped" (the app ends). Nothing comes in between the check
                //      and the answer.
                // [CN] 在主队列执行（WebKit 在主线程调用 `stop`）：`stop` 已移除的任务已被 WebKit 停止，再应答会抛出
                //      "This task has already been stopped"（App 退出）。检查与应答之间不会插入其他操作。
                DispatchQueue.main.async {
                    guard let self else { return }
                    self.lock.lock(); let pending = self.tasks.removeValue(forKey: key); self.lock.unlock()
                    guard pending != nil else { return }
                    if let error {
                        urlSchemeTask.didFailWithError(error)
                    } else if let http = response as? HTTPURLResponse, !(finished.map { self.redirectGuard.wasRefused($0) } ?? false) {
                        finishNetwork(urlSchemeTask, url: url, http: http, data: data ?? Data())
                    } else {
                        // [EN] A refused redirect (its 3xx body is not passed on), or an answer that is not HTTP: the page gets an error.
                        // [CN] 被拒绝的重定向（其 3xx 内容不会交给页面），或不是 HTTP 的应答：页面得到错误。
                        urlSchemeTask.didFailWithError(URLError(.badServerResponse))
                    }
                }
            }
            created.task = task
            lock.lock(); tasks[key] = task; lock.unlock()
            task.resume()
        } else {
            finish(urlSchemeTask, url: url, status: 404, mimeType: "text/plain", data: Data("Not in the offline package".utf8))
        }
    }

    public func webView(_ webView: WKWebView, stop urlSchemeTask: WKURLSchemeTask) {
        let key = ObjectIdentifier(urlSchemeTask)
        lock.lock(); let task = tasks.removeValue(forKey: key); lock.unlock()
        task?.cancel()
    }

    // MARK: - Helpers

    private func fileResource(for url: URL) -> CYLOfflineResource? {
        guard let directory, let host = url.host else { return nil }
        var path = url.path
        if path.isEmpty || path.hasSuffix("/") { path += "index.html" }
        let file = directory.appendingPathComponent(host).appendingPathComponent(path)
        // [EN] No `..` out of the package folder, and no link out of it: FIX: [165] both paths are resolved first (`..` and symbolic links), so a link inside the package
        //      that points to a file outside it is not served; a link to a file inside keeps working, and so does a package folder that is itself reached through a link.
        // [CN] 不允许用 `..` 跳出离线包目录，也不允许用链接跳出：FIX: [165] 先解析两个路径（`..` 与符号链接），因此包内指向包外文件的链接不会被提供；
        //      指向包内文件的链接仍然可用，包目录本身经链接访问时也一样。
        let resolved = file.standardizedFileURL.resolvingSymlinksInPath()
        guard resolved.path.hasPrefix(directory.standardizedFileURL.resolvingSymlinksInPath().path + "/"),
              let data = try? Data(contentsOf: resolved) else { return nil }
        // [EN] The type comes from the file that is served, not from the name of a link to it. [CN] 类型取自实际提供的文件，而不是指向它的链接的名字。
        let type = UTType(filenameExtension: resolved.pathExtension)?.preferredMIMEType ?? "application/octet-stream"
        return CYLOfflineResource(data: data, mimeType: type)
    }

    private func networkRequest(for request: URLRequest) -> URLRequest? {
        guard let url = request.url, var parts = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return nil }
        parts.scheme = fallbackScheme
        guard let target = parts.url else { return nil }
        var copy = request
        copy.url = target
        return copy
    }

    private func finish(_ task: WKURLSchemeTask, url: URL, status: Int, mimeType: String, data: Data) {
        let headers = ["Content-Type": mimeType, "Content-Length": String(data.count), "Access-Control-Allow-Origin": "*"]
        guard let response = HTTPURLResponse(url: url, statusCode: status, httpVersion: "HTTP/1.1", headerFields: headers) else { return }
        task.didReceive(response)
        task.didReceive(data)
        task.didFinish()
    }
}

private func finishNetwork(_ task: WKURLSchemeTask, url: URL, http: HTTPURLResponse, data: Data) {
    var headers: [String: String] = [:]
    for (key, value) in http.allHeaderFields {
        if let key = key as? String, let value = value as? String { headers[key] = value }
    }
    // [EN] No `Access-Control-Allow-Origin: *` of our own: the answer of a server keeps the server's own CORS headers (or has none), so a page of
    //      one host cannot read what another host never opened to it. Files of the package are answered by `finish`, with `*`.
    // [CN] 不再自行添加 `Access-Control-Allow-Origin: *`：服务器的应答保留服务器自己的 CORS 头（或没有），因此一个主机的页面读不到另一个主机
    //      从未对它开放的内容。包内文件由 `finish` 应答，带 `*`。
    guard let response = HTTPURLResponse(url: url, statusCode: http.statusCode, httpVersion: "HTTP/1.1", headerFields: headers) else {
        task.didFailWithError(URLError(.cannotParseResponse))
        return
    }
    task.didReceive(response)
    task.didReceive(data)
    task.didFinish()
}

/// [EN] Refuses a redirect to another origin (scheme, host or port) and remembers which task it refused.
/// [CN] 拒绝到其他源（scheme、主机或端口）的重定向，并记住被拒绝的任务。
final class CYLOfflineRedirectGuard: NSObject, URLSessionTaskDelegate, @unchecked Sendable {
    private let lock = NSLock()
    // [EN] The task objects themselves, not their numbers: a task number is only unique within one session and a new session counts from 1 again. [CN] 记任务对象本身而不是编号：任务编号只在一个 session 内唯一，新 session 又从 1 开始计数。
    private let refused = NSHashTable<URLSessionTask>.weakObjects()

    func wasRefused(_ task: URLSessionTask) -> Bool {
        lock.lock(); defer { lock.unlock() }
        return refused.contains(task)
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
                    newRequest request: URLRequest, completionHandler: @escaping (URLRequest?) -> Void) {
        func origin(_ url: URL?) -> String {
            guard let url, let scheme = url.scheme?.lowercased(), let host = url.host?.lowercased() else { return "" }
            return "\(scheme)://\(host):\(url.port ?? (scheme == "https" ? 443 : 80))"
        }
        if origin(task.originalRequest?.url) == origin(request.url) {
            completionHandler(request)
        } else {
            lock.lock(); refused.add(task); lock.unlock()
            completionHandler(nil)
        }
    }
}

/// [EN] Hands the data task to its own completion handler. [CN] 把数据任务交给它自己的完成回调。
final class CYLOfflineTaskBox: @unchecked Sendable {
    var task: URLSessionDataTask?
}
