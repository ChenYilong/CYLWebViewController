//
//  CYLJSBridgeAjaxURLProtocol.swift
//  CYLJSBridge
//
//  Created by karos li on 2020/6/20.
//

import Foundation

private let cylJSBridgeNSURLProtocolKey = "kCYLJSBridgeNSURLProtocolKey"
private let cylJSBridgeRequestId = "CYLJSBridge-RequestId"
// [EN] The carrier request of a synchronous body (see `cacheBodyWithSyncRequest` in CYLJSBridgeAjaxProtocolHook.ts,
//      which has the same three strings: change both sides together).
// [CN] 同步请求 body 的载体请求（见 CYLJSBridgeAjaxProtocolHook.ts 的 `cacheBodyWithSyncRequest`，其中有相同的三个字符串：
//      两端必须同时修改）。
private let cylJSBridgeBodyCachePath = "/CYLJSBridgeBodyCache"
private let cylJSBridgeBodyCacheHeader = "CYLJSBridge-Body"
private let cylJSBridgeBodyCacheAnswer = "CYLJSBridgeBodyCached"
// [EN] A body too long for one header comes in parts: "<requestId>:<index>:<count>".
// [CN] 一个请求头放不下的 body 分段到达："<requestId>:<index>:<count>"。
private let cylJSBridgeBodyCachePartHeader = "CYLJSBridge-Body-Part"
private var cylJSBridgeBodyParts: [String: [Int: String]] = [:]
private let cylJSBridgeBodyPartsLock = NSLock()
// [EN] `(?:&|\?|%3f)` and `(?:=|%3d)` are alternations (the regexes are case-insensitive). The Objective-C code
//      used the character classes `[&|\?|%3f]` and `[=|%3d]`, which match one character of the set, so the
//      encoded forms `%3f` / `%3d` were never matched as a whole.
// [CN] `(?:&|\?|%3f)` 与 `(?:=|%3d)` 是“或”分支（正则不区分大小写）。Objective-C 代码用的是字符集 `[&|\?|%3f]` 与
//      `[=|%3d]`，只匹配集合中的一个字符，编码后的 `%3f` / `%3d` 从未被整体匹配。
private let cylJSBridgeUrlRequestIdRegex = "^.*?(?:&|\\?|%3f)?CYLJSBridge-RequestId(?:=|%3d)(\\d+).*?$"
private let cylJSBridgeUrlRequestIdPairRegex = "^.*?((?:&|\\?|%3f)?CYLJSBridge-RequestId(?:=|%3d)\\d+).*?$"
private let cylJSBridgeOpenUrlRequestIdRegex = "^.*#%5E%5E%5E%5E(\\d+)%5E%5E%5E%5E$"
private let cylJSBridgeOpenUrlRequestIdPairRegex = "^.*(#%5E%5E%5E%5E\\d+%5E%5E%5E%5E)$"

/**
 [EN] The URLProtocol of the Ajax protocol hook: it takes the requests that carry a request id, puts the cached
 [EN] body back and sends them.
 [CN] Ajax protocol hook 的 URLProtocol：接管带有请求 id 的请求，补回缓存的 body 后发送。
 */
@objc(CYLJSBridgeAjaxURLProtocol)
// [EN] The URLSession delegate methods below are found by their `@objc(URLSession:…)` selectors through the weak
//      proxy; the class does not declare `URLSessionDataDelegate`, because that protocol is `Sendable` and
//      `URLProtocol` is not.
// [CN] 下面的 URLSession delegate 方法通过弱代理按 `@objc(URLSession:…)` selector 查找；类没有声明
//      `URLSessionDataDelegate`，因为该协议是 `Sendable`，而 `URLProtocol` 不是。
public class CYLJSBridgeAjaxURLProtocol: URLProtocol, CYLJSBridgeAjaxDelegate {
    private var customTask: CYLJSBridgeAjaxTask?
    private var requestId: String?
    // [EN] Set once a redirect was reported to the client: every later callback of the cancelled task is dropped.
    //      Read and written only on the session's serial delegate queue.
    // [CN] 向 client 报告重定向后置位：被取消任务之后的所有回调都被丢弃。只在 session 的串行 delegate 队列上读写。
    private var redirectReported = false
    // [EN] A CORS preflight (OPTIONS) has the URL of the request that follows it, request id included: it must not
    //      take the cached body, and must not remove it when it ends.
    // [CN] CORS 预检（OPTIONS）与随后的请求 URL 相同，包含请求 id：它不能取走缓存的 body，结束时也不能删除。
    private var isPreflight = false

    override public class func canInit(with request: URLRequest) -> Bool {
        // [EN] See whether the request was handled already, to prevent an endless loop.
        // [CN] 看看是否已经处理过了，防止无限循环
        if URLProtocol.property(forKey: cylJSBridgeNSURLProtocolKey, in: request) != nil {
            return false
        }

        /**
         //?CYLJSBridge-RequestId=159274166292276828
         [EN] The URL carries a RequestId.
         [CN] 链接有 RequestId
         */
        if let absoluteString = request.url?.absoluteString, absoluteString.contains(cylJSBridgeRequestId) {
            return true
        }

        if isBodyCarrier(request) {
            return true
        }

        return false
    }

    private class func isBodyCarrier(_ request: URLRequest) -> Bool {
        return request.url?.path == cylJSBridgeBodyCachePath && request.value(forHTTPHeaderField: cylJSBridgeBodyCacheHeader) != nil
    }

    /**
     FIX: a synchronous XMLHttpRequest ran its callback after the code that follows `send`.
     [EN] The page hands the body of a synchronous request over in a header of this second request instead of through
     [EN] `window.prompt`. It is answered here and never reaches a server.
     [CN] 页面把同步请求的 body 放在这个第二请求的请求头里交给原生，而不是通过 `window.prompt`。该请求在此直接应答，不会到达服务器。
     */
    private func answerBodyCarrier() {
        var stored = false
        var payload = request.value(forHTTPHeaderField: cylJSBridgeBodyCacheHeader)
        // [EN] A body in parts: keep each part; the last one completes the payload. (Before, a body over 512 KB went
        //      through `window.prompt` and the callbacks of the synchronous request came late again.)
        // [CN] 分段的 body：保存每一段；最后一段到达时拼出完整内容。（此前超过 512 KB 的 body 改走 `window.prompt`，
        //      同步请求的回调又会变晚。）
        if let part = request.value(forHTTPHeaderField: cylJSBridgeBodyCachePartHeader) {
            let fields = part.components(separatedBy: ":")
            if fields.count == 3, let index = Int(fields[1]), let count = Int(fields[2]), index >= 0, index < count, count <= 4096 {
                cylJSBridgeBodyPartsLock.lock()
                var parts = cylJSBridgeBodyParts[fields[0]] ?? [:]
                parts[index] = payload ?? ""
                if parts.count == count {
                    cylJSBridgeBodyParts[fields[0]] = nil
                    payload = (0..<count).map { parts[$0] ?? "" }.joined()
                } else {
                    // [EN] Parts of a request that never completes must not pile up. [CN] 永不完整的请求的分段不能堆积。
                    if cylJSBridgeBodyParts.count > 8 {
                        cylJSBridgeBodyParts.removeAll()
                    }
                    cylJSBridgeBodyParts[fields[0]] = parts
                    payload = nil
                    stored = true
                }
                cylJSBridgeBodyPartsLock.unlock()
            } else {
                payload = nil
            }
        }
        if let payload = payload?.removingPercentEncoding,
           let data = payload.data(using: .utf8),
           let params = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any],
           let requestId = params["requestId"] {
            CYLJSBridgeXMLBodyCacheRequest.storeRequestBody(params, requestId: "\(requestId)")
            stored = true
        }

        guard let url = request.url,
              let response = HTTPURLResponse(url: url, statusCode: stored ? 200 : 400, httpVersion: "HTTP/1.1",
                                             headerFields: ["Content-Type": "text/plain; charset=utf-8", "Cache-Control": "no-store"]) else {
            client?.urlProtocol(self, didFailWithError: NSError(domain: NSURLErrorDomain, code: NSURLErrorUnknown, userInfo: nil))
            return
        }
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: Data((stored ? cylJSBridgeBodyCacheAnswer : "").utf8))
        client?.urlProtocolDidFinishLoading(self)
    }

    override public class func canonicalRequest(for request: URLRequest) -> URLRequest {
        return request
    }

    override public class func requestIsCacheEquivalent(_ a: URLRequest, to b: URLRequest) -> Bool {
        return super.requestIsCacheEquivalent(a, to: b)
    }

    override public init(request: URLRequest, cachedResponse: CachedURLResponse?, client: URLProtocolClient?) {
        super.init(request: request, cachedResponse: cachedResponse, client: client)
    }

    override public func startLoading() {
        if CYLJSBridgeAjaxURLProtocol.isBodyCarrier(request) {
            answerBodyCarrier()
            return
        }
        guard let mutableReqeust = (request as NSURLRequest).mutableCopy() as? NSMutableURLRequest else {
            // [EN] Every exit must tell the client, or the load in WebKit stays pending forever.
            // [CN] 每个出口都必须通知 client，否则 WebKit 中的加载会一直挂起。
            client?.urlProtocol(self, didFailWithError: NSError(domain: NSURLErrorDomain, code: NSURLErrorUnknown, userInfo: nil))
            return
        }
        // [EN] Mark the request we handled, to prevent an endless loop.
        // [CN] 给我们处理过的请求设置一个标识符, 防止无限循环,
        URLProtocol.setProperty(true, forKey: cylJSBridgeNSURLProtocolKey, in: mutableReqeust)

        var requestId: String?
        //?CYLJSBridge-RequestId=159274166292276828
        if let absoluteString = mutableReqeust.url?.absoluteString, absoluteString.contains(cylJSBridgeRequestId) {
            requestId = fetchRequestId(absoluteString)
            // [EN] Remove the temporary request id key-value pair.
            // [CN] 移除临时的请求id键值对
            if let reqeustPair = fetchRequestIdPair(absoluteString) {
                let absString = absoluteString.replacingOccurrences(of: reqeustPair, with: "")
                mutableReqeust.url = URL(string: absString)
            }
        }

        self.requestId = requestId

        /**
         [EN] The shared understanding: NSHTTPCookieStorage is the only store Cookies are read from and saved to. The
         [EN] WKWebView Cookie need not be the latest; only NSHTTPCookieStorage must be, and every request reads its
         [EN] Cookie from NSHTTPCookieStorage. Since the request is proxied, the Cookie stored in NSHTTPCookieStorage
         [EN] is used in full, which avoids the problem of a stale WKWebView Cookie.

         [EN] The Cookie is synced in all of these cases:
         [EN] 1. The first request of an H5 page: sync the latest Cookie from NSHTTPCookieStorage, because before the
         [EN]    first request the Cookie is stored in NSHTTPCookieStorage.
         [EN] 2. An asynchronous ajax request: sync the latest Cookie from NSHTTPCookieStorage. JS injection can keep
         [EN]    the WKWebView Cookie up to date for asynchronous requests, but not the Set-Cookie of an ajax response,
         [EN]    which is stored in NSHTTPCookieStorage.
         [EN] 3. The H5 page reads document.cookie and sets the Cookie request header: HTTP Only Cookies cannot be read
         [EN]    that way, so sync the latest Cookie from NSHTTPCookieStorage.

         [EN] This sets the Cookie more than once, but NSHTTPCookieStorage stays the only store read from and saved to.
         [EN] The one case not handled is an H5 page that reads document.cookie for its own logic; the hook of
         [EN] document.cookie.get now reads the latest Cookie from NSHTTPCookieStorage.

         [CN] 统一的理解：NSHTTPCookieStorage 是唯一读取和存储 Cookie 的仓库，此时是可以不用保证 WKWebView Cookie 是否是最新的，只需要保证 NSHTTPCookieStorage 是最新的，并且每个请求从 NSHTTPCookieStorage 读取 Cookie 即可。因为既然已经代理了请求，就应该全权使用 NSHTTPCookieStorage 存储的 Cookie，来避免 WKWebView 的 Cookie 不是最新的问题。

         [CN] 当有如下场景时，都可以统一同步 Cookie
         [CN] 1、当 H5 是首次请求时，可以使用 NSHTTPCookieStorage 来同步下最新的 Cookie，因为首次请求之前，Cookie 的存储都是基于 NSHTTPCookieStorage。
         [CN] 2、当 H5 是 ajax 异步请求时，可以使用 NSHTTPCookieStorage 来同步下最新的 Cookie，虽然异步请求可以通过 JS 注入的方式让 WKWebView 保持 Cookie 最新，但是无法保证 ajax 响应的 Set-Cookie 是最新的，而这部分 Set-Cookie 是存储在 NSHTTPCookieStorage 里面的。
         [CN] 3、当 H5 是使用 document.cookie 获取 Cookie 并设置的 Cookie 请求头，此时是获取不到 HTTP Only Cookie 的，可以使用 NSHTTPCookieStorage 来同步下最新的 Cookie。

         [CN] 虽然会产生重复设置，但是这里只要认准 NSHTTPCookieStorage 是唯一读取和存储 Cookie 的仓库事实就好了。
         [CN] 唯一不能处理的是，有些 H5 会通过 document.cookie 去获取 cookie 并做一些逻辑的时候。目前可以通过 hook document.cookie.get 方法可以从 NSHTTPCookieStorage 读取最新的 Cookie 了。
         */
        if CYLJSBridgeConfig.syncsCookiesForInterceptedRequests {
            CYLWebViewCookieManager.syncRequestCookie(mutableReqeust)
        } else {
            // [EN] URLSession would add the cookies of `HTTPCookieStorage` by itself and store the response cookies
            //      there: with the step off the app's store takes no part.
            // [CN] URLSession 会自行加入 `HTTPCookieStorage` 的 cookie，并把响应 cookie 存入其中：关闭该步骤后 App 的存储不参与。
            mutableReqeust.httpShouldHandleCookies = false
        }

        // [EN] Set the body. Methods without a body are left out, the same as a native WebView does.
        // [CN] 设置 body，针对没有 body 的方法，做一道拦截，不去设置 body，保持跟原生 WebView 一致的处理
        // [EN] A preflight is recognised by its `Access-Control-Request-Method` header (an OPTIONS request the page
        //      sends itself has none and keeps its body).
        // [CN] 预检通过 `Access-Control-Request-Method` 请求头识别（页面自己发送的 OPTIONS 请求没有该头，仍保留 body）。
        isPreflight = mutableReqeust.httpMethod.uppercased() == "OPTIONS"
            && mutableReqeust.value(forHTTPHeaderField: "Access-Control-Request-Method") != nil
        let methods = ["GET"]
        if !isPreflight && !mutableReqeust.httpMethod.isEmpty && !methods.contains(mutableReqeust.httpMethod) {
            if let bodyReqeust = CYLJSBridgeXMLBodyCacheRequest.getRequestBody(requestId) {
                // [EN] Give the cached body to the request.
                // [CN] 从把缓存的 body 设置给 request
                CYLJSBridgeAjaxBodyHelper.setBodyRequest(bodyReqeust, to: mutableReqeust)
            } else if CYLJSBridgeXMLBodyCacheRequest.wasBodyDropped(requestId) {
                CYLJSBridgeConfig.reportAjaxHookEvent(.bodyMissing, info: ["url": mutableReqeust.url?.absoluteString ?? "",
                                                                          "method": mutableReqeust.httpMethod])
            }
        }

        if let manager = CYLJSBridgeConfig.ajaxDelegateManager,
           manager.responds(to: #selector(CYLJSBridgeAjaxDelegateManager.dataTask(with:callbackDelegate:))) {
            // [EN] The request itself is handed to the external network library.
            // [CN] 实际请求代理外部网络库处理
            customTask = manager.dataTask(with: mutableReqeust as URLRequest, callbackDelegate: self)
        } else if let transport = CYLJSBridgeConfig.ajaxTransport {
            customTask = transport.task(with: mutableReqeust as URLRequest, callbackDelegate: self)
        } else {
            // [EN] One shared session for every intercepted request, so its limit of connections per host holds for
            //      all of them (before: one session per request, and forty requests of a page opened forty
            //      connections at once, where WebKit itself opens six). The session calls the router, which hands
            //      each callback to the protocol object of that task.
            // [CN] 所有被拦截的请求共用一个 session，其单主机连接数上限因此对全部请求生效（此前每个请求一个 session，
            //      页面同时发出四十个请求就会同时打开四十个连接，而 WebKit 自身只打开六个）。session 回调路由对象，
            //      由它把每个回调交给对应任务的 protocol 对象。
            customTask = CYLJSBridgeAjaxSessionRouter.shared.dataTask(with: mutableReqeust as URLRequest, for: self)
        }
        customTask?.resume()
    }

    override public func stopLoading() {
        if customTask != nil {
            customTask?.cancel()
            customTask = nil
        }

        clearRequestBody()
    }

    private func clearRequestBody() {
        if isPreflight {
            return
        }
        /**
         [EN] References
         [EN] All methods
         [CN] 参考
         [CN] 全部的 method
         http://www.iana.org/assignments/http-methods/http-methods.xhtml
         https://stackoverflow.com/questions/41411152/how-many-http-verbs-are-there

         Http 1.1
         https://developer.mozilla.org/zh-CN/docs/Web/HTTP/Methods

         HTTP Extensions WebDAV
         http://www.webdav.org/specs/rfc4918.html#http.methods.for.distributed.authoring
         */

        // [EN] Clear the cache for every method. The Objective-C code cleared it only for eight named methods, while a
        //      body is attached for every method but GET, so the body of any other method (REPORT, MKCOL, custom
        //      verbs) stayed in the cache for the life of the process.
        // [CN] 对所有 method 都清除缓存。Objective-C 代码只对 8 个指定的 method 清除，而除 GET 外的 method 都会附加
        //      body，其他 method（REPORT、MKCOL、自定义方法）的 body 会在进程生命周期内一直留在缓存中。
        CYLJSBridgeXMLBodyCacheRequest.deleteRequestBody(requestId)
    }

    // MARK: - NSURLSessionDelegate

    @objc(URLSession:task:didCompleteWithError:)
    public func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        // [EN] Clear the cache.
        // [CN] 清除缓存
        clearRequestBody()

        if redirectReported {
            return
        }
        if let error = error as NSError?, error.code == NSURLErrorCancelled && error.domain == NSURLErrorDomain {
            // [CN] 被我们取消（上面已处理重定向，或 stopLoading），不再通知 client。
            // [EN] Cancelled by us (the redirect was handled above, or stopLoading): don't report it.
            return
        }
        if let error = error {
            CYLJSBridgeConfig.reportAjaxHookEvent(.requestFailed, info: ["url": request.url?.absoluteString ?? "", "error": error])
            client?.urlProtocol(self, didFailWithError: error)
        } else {
            client?.urlProtocolDidFinishLoading(self)
        }
    }

    /**
     FIX: issue #66, issue #71
     [CN] 302/301/303 重定向交给 WebView 处理：通知 client 重定向，取消当前任务。这样页面 URL、Set-Cookie 与原生 WKWebView 一致；
     [CN] 307/308 需要保留 body，仍由 session 跟随。
     [EN] Hand 301 / 302 / 303 redirects to the web view: report the redirect to the client and cancel this task, so the
     [EN] page URL and Set-Cookie behave as in a plain WKWebView. 307 / 308 keep the body and are still followed here.
     */
    @objc(URLSession:task:willPerformHTTPRedirection:newRequest:completionHandler:)
    public func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse, newRequest request: URLRequest, completionHandler: @escaping (URLRequest?) -> Void) {
        // [EN] The cookies of this hop are saved first (for every redirect status), so the next hop can carry them.
        // [CN] 先保存本跳的 cookie（所有重定向状态码），下一跳才能带上它们。
        let syncsCookies = CYLJSBridgeConfig.syncsCookiesForInterceptedRequests
        if syncsCookies {
            CYLWebViewCookieManager.storeCookies(of: response)
        }
        // [EN] The `Cookie` header was written for the URL of the first request. Left on the redirected request it
        //      would go to another host (a login cookie of site B sent to site A), and the cookies this response
        //      just set would be missing. It is taken off, and written again from the store for the new URL.
        // [CN] `Cookie` 头是按第一个请求的 URL 写入的。若留在重定向后的请求上，它会被发往另一个主机（站点 B 的登录 cookie
        //      被发给站点 A），而本响应刚设置的 cookie 却不在其中。这里先移除，再按新 URL 从存储中重新写入。
        guard let mutableRequest = (request as NSURLRequest).mutableCopy() as? NSMutableURLRequest else {
            completionHandler(request)
            return
        }
        mutableRequest.setValue(nil, forHTTPHeaderField: "Cookie")
        if response.statusCode == 307 || response.statusCode == 308 {
            if syncsCookies {
                CYLWebViewCookieManager.syncRequestCookie(mutableRequest)
            }
            completionHandler(mutableRequest as URLRequest)
            return
        }
        // [EN] The web view loads the redirected request itself: its loader reads the cookies from the store at
        //      every further hop, so no header is written here.
        // [CN] 重定向后的请求由 WebView 自己加载：其加载器在之后的每一跳都从存储读取 cookie，因此这里不写请求头。
        URLProtocol.removeProperty(forKey: cylJSBridgeNSURLProtocolKey, in: mutableRequest)
        let redirectRequest = mutableRequest as URLRequest
        redirectReported = true
        client?.urlProtocol(self, wasRedirectedTo: redirectRequest, redirectResponse: response)
        completionHandler(nil)
        // [EN] No `didFailWithError` after the redirect report: WebKit handles the two reports in different processes,
        //      and the failure can overtake the redirect, which then is never followed (seen with a local server:
        //      the XMLHttpRequest ended with status 0). The cancelled task is ignored in `didCompleteWithError`, and
        //      the client calls `stopLoading` when it starts the redirected load.
        // [CN] 重定向通知之后不再发送 `didFailWithError`：WebKit 在不同进程中处理这两个通知，失败通知可能先于重定向到达，
        //      导致重定向不被跟随（本地服务可复现：XMLHttpRequest 以 status 0 结束）。被取消的任务在
        //      `didCompleteWithError` 中被忽略，client 在开始重定向后的加载时会调用 `stopLoading`。
        task.cancel()
    }

    @objc(URLSession:dataTask:didReceiveResponse:completionHandler:)
    public func urlSession(_ session: URLSession, dataTask: URLSessionDataTask, didReceive response: URLResponse, completionHandler: @escaping (URLSession.ResponseDisposition) -> Void) {
        if redirectReported {
            completionHandler(.cancel)
            return
        }
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .allowed)
        completionHandler(.allow)
    }

    @objc(URLSession:dataTask:didReceiveData:)
    public func urlSession(_ session: URLSession, dataTask: URLSessionDataTask, didReceive data: Data) {
        if redirectReported {
            return
        }
        client?.urlProtocol(self, didLoad: data)
    }

    // MARK: - CYLJSBridgeAjaxDelegate - [EN] Handles the data from the external network library [CN] 处理来自外部网络库的数据

    @objc(JSBridgeAjax:didReceiveResponse:)
    public func jsBridgeAjax(_ ajax: CYLJSBridgeAjaxDelegate, didReceive response: URLResponse?) {
        var response = response
        if response == nil, let url = request.url {
            // [EN] The fallback.
            // [CN] 兜底处理
            response = URLResponse(url: url, mimeType: "application/octet-stream", expectedContentLength: 0, textEncodingName: "utf-8")
        }
        if let response = response {
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .allowed)
        }
    }

    @objc(JSBridgeAjax:didReceiveData:)
    public func jsBridgeAjax(_ ajax: CYLJSBridgeAjaxDelegate, didReceive data: Data) {
        client?.urlProtocol(self, didLoad: data)
    }

    @objc(JSBridgeAjax:didCompleteWithError:)
    public func jsBridgeAjax(_ ajax: CYLJSBridgeAjaxDelegate, didCompleteWithError error: Error?) {
        // [EN] Clear the cache.
        // [CN] 清除缓存
        clearRequestBody()

        if let error = error {
            CYLJSBridgeConfig.reportAjaxHookEvent(.requestFailed, info: ["url": request.url?.absoluteString ?? "", "error": error])
            client?.urlProtocol(self, didFailWithError: error)
        } else {
            client?.urlProtocolDidFinishLoading(self)
        }
    }

    // MARK: - [EN] Request id [CN] 请求id相关

    private func fetchRequestId(_ url: String) -> String? {
        return fetchMatchedText(fromUrl: url, withRegex: cylJSBridgeUrlRequestIdRegex)
    }

    private func fetchRequestIdPair(_ url: String) -> String? {
        return fetchMatchedText(fromUrl: url, withRegex: cylJSBridgeUrlRequestIdPairRegex)
    }

    private func fetchMatchedText(fromUrl url: String, withRegex regexString: String) -> String? {
        guard let regex = try? NSRegularExpression(pattern: regexString, options: .caseInsensitive) else {
            return nil
        }
        let nsUrl = url as NSString
        let matches = regex.matches(in: url, options: [], range: NSRange(location: 0, length: nsUrl.length))
        var content: String?
        for match in matches {
            for i in 0..<match.numberOfRanges {
                // [EN] The () of the regular expression split the match into its parts.
                // [CN] 以正则中的(),划分成不同的匹配部分
                let range = match.range(at: i)
                content = range.location == NSNotFound ? nil : nsUrl.substring(with: range)
                if i == 1 {
                    return content
                }
            }
        }

        return content
    }
}

/**
 [EN] The one URLSession of both Ajax hook modes and the object that hands its callbacks to the protocol object of
 [EN] each task. The session is made at the first request with `CYLJSBridgeConfig.maximumConnectionsPerHost` and
 [EN] `CYLJSBridgeConfig.sessionConfigurationHandler`.
 [CN] 两种 Ajax hook 模式共用的唯一 URLSession，以及把回调交给各任务对应 protocol 对象的路由对象。session 在第一个请求时
 [CN] 按 `CYLJSBridgeConfig.maximumConnectionsPerHost` 与 `CYLJSBridgeConfig.sessionConfigurationHandler` 创建。
 */
protocol CYLJSBridgeAjaxSessionTarget: AnyObject {
    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?)
    func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse, newRequest request: URLRequest, completionHandler: @escaping (URLRequest?) -> Void)
    func urlSession(_ session: URLSession, dataTask: URLSessionDataTask, didReceive response: URLResponse, completionHandler: @escaping (URLSession.ResponseDisposition) -> Void)
    func urlSession(_ session: URLSession, dataTask: URLSessionDataTask, didReceive data: Data)
}

extension CYLJSBridgeAjaxURLProtocol: CYLJSBridgeAjaxSessionTarget {}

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
