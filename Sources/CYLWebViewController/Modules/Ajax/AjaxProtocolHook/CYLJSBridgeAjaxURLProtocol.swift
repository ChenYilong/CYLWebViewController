//
//  CYLJSBridgeAjaxURLProtocol.swift
//  CYLJSBridge
//
//  Created by karos li on 2020/6/20.
//

import CFNetwork
import CoreFoundation
import Foundation

private typealias CYLJSBridgeURLResponseGetHTTPResponse = @convention(c) (UnsafeRawPointer) -> UnsafeRawPointer?

private let cylJSBridgeNSURLProtocolKey = "kCYLJSBridgeNSURLProtocolKey"
private let cylJSBridgeRequestId = "CYLJSBridge-RequestId"
private let cylJSBridgeUrlRequestIdRegex = "^.*?[&|\\?|%3f]?CYLJSBridge-RequestId[=|%3d](\\d+).*?$"
private let cylJSBridgeUrlRequestIdPairRegex = "^.*?([&|\\?|%3f]?CYLJSBridge-RequestId[=|%3d]\\d+).*?$"
private let cylJSBridgeOpenUrlRequestIdRegex = "^.*#%5E%5E%5E%5E(\\d+)%5E%5E%5E%5E$"
private let cylJSBridgeOpenUrlRequestIdPairRegex = "^.*(#%5E%5E%5E%5E\\d+%5E%5E%5E%5E)$"
private let cylJSBridgeAjaxRequestHeaderAC = "Access-Control-Request-Headers"
private let cylJSBridgeAjaxResponseHeaderAC = "Access-Control-Allow-Headers"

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
    private var customTask: URLSessionDataTask?
    private var requestId: String?
    private var requestHTTPMethod: String?
    // [EN] Set once a redirect was reported to the client: every later callback of the cancelled task is dropped.
    //      Read and written only on the session's serial delegate queue.
    // [CN] 向 client 报告重定向后置位：被取消任务之后的所有回调都被丢弃。只在 session 的串行 delegate 队列上读写。
    private var redirectReported = false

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

        return false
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
        guard let mutableReqeust = (request as NSURLRequest).mutableCopy() as? NSMutableURLRequest else {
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
        self.requestHTTPMethod = mutableReqeust.httpMethod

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
        CYLWebViewCookieManager.syncRequestCookie(mutableReqeust)

        // [EN] Set the body. Methods without a body are left out, the same as a native WebView does.
        // [CN] 设置 body，针对没有 body 的方法，做一道拦截，不去设置 body，保持跟原生 WebView 一致的处理
        let methods = ["GET"]
        if !mutableReqeust.httpMethod.isEmpty && !methods.contains(mutableReqeust.httpMethod) {
            if let bodyReqeust = CYLJSBridgeXMLBodyCacheRequest.getRequestBody(requestId) {
                // [EN] Give the cached body to the request.
                // [CN] 从把缓存的 body 设置给 request
                CYLJSBridgeAjaxBodyHelper.setBodyRequest(bodyReqeust, to: mutableReqeust)
            }
        }

        if let manager = CYLJSBridgeConfig.ajaxDelegateManager,
           manager.responds(to: #selector(CYLJSBridgeAjaxDelegateManager.dataTask(with:callbackDelegate:))) {
            // [EN] The request itself is handed to the external network library.
            // [CN] 实际请求代理外部网络库处理
            customTask = manager.dataTask(with: mutableReqeust as URLRequest, callbackDelegate: self)
        } else {
            // [EN] The session keeps its delegate alive, so it gets a weak proxy; the proxy is not declared as a
            // [EN] URLSessionDelegate, hence the bit cast (the Objective-C code used a plain pointer cast).
            // [CN] session 会强持有代理，所以传入弱代理；弱代理没有声明遵守 URLSessionDelegate，因此按位转换（Objective-C 中是指针强转）。
            let proxy = CYLJSBridgeWeakProxy(target: self)
            let session = URLSession(configuration: URLSessionConfiguration.default, delegate: unsafeBitCast(proxy, to: URLSessionDelegate.self), delegateQueue: nil)
            customTask = session.dataTask(with: mutableReqeust as URLRequest)
            // [CN] 每个请求一个 session，任务结束后必须失效，否则 session 与其代理永远不会释放。
            // [EN] One session per request: invalidate it once its task ends, or the session and its delegate leak.
            session.finishTasksAndInvalidate()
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

        // [EN] Clear the cache.
        // [EN] Only methods with a body need their body cache cleared.
        // [CN] 清除缓存
        // [CN] 针对有 body 的 method，才需要清除 body 缓存
        let methods = ["POST", "PUT", "DELETE", "PATCH", "LOCK", "PROPFIND", "PROPPATCH", "SEARCH"]
        if let requestHTTPMethod = requestHTTPMethod, !requestHTTPMethod.isEmpty, methods.contains(requestHTTPMethod) {
            CYLJSBridgeXMLBodyCacheRequest.deleteRequestBody(requestId)
        }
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
            // [CN] 被取消（重定向或 stopLoading），client 已收到通知。
            // [EN] Cancelled (a redirect or stopLoading): the client was already told.
            return
        }
        if let error = error {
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
        if response.statusCode == 307 || response.statusCode == 308 {
            completionHandler(request)
            return
        }
        if let url = response.url {
            var headerFields = [String: String]()
            for (key, value) in response.allHeaderFields {
                if let key = key as? String, let value = value as? String {
                    headerFields[key] = value
                }
            }
            let cookies = HTTPCookie.cookies(withResponseHeaderFields: headerFields, for: url)
            for cookie in cookies {
                HTTPCookieStorage.shared.setCookie(cookie)
            }
        }
        var redirectRequest = request
        if let mutableRequest = (request as NSURLRequest).mutableCopy() as? NSMutableURLRequest {
            URLProtocol.removeProperty(forKey: cylJSBridgeNSURLProtocolKey, in: mutableRequest)
            redirectRequest = mutableRequest as URLRequest
        }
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

    private class func validateRequestId(_ url: String, withRegex regexString: String) -> Bool {
        let predicate = NSPredicate(format: "SELF MATCHES %@", regexString)
        return predicate.evaluate(with: url)
    }

    // MARK: - [EN] Private methods [CN] 私有方法

    private func appendRequestIdToResponseHeader(_ response: URLResponse) -> URLResponse {
        guard let res = response as? HTTPURLResponse, let url = res.url else {
            return response
        }
        var headers = [String: String]()
        for (key, value) in res.allHeaderFields {
            if let key = key as? String, let value = value as? String {
                headers[key] = value
            }
        }

        if let string = headers[cylJSBridgeAjaxResponseHeaderAC] {
            headers[cylJSBridgeAjaxResponseHeaderAC] = string + "," + cylJSBridgeRequestId
        } else {
            headers[cylJSBridgeAjaxResponseHeaderAC] = cylJSBridgeRequestId
        }
        headers["Access-Control-Allow-Credentials"] = "true"
        headers["Access-Control-Allow-Origin"] = "*"
        headers["Access-Control-Allow-Methods"] = "OPTIONS,GET,POST,PUT,DELETE"

        guard let updateRes = HTTPURLResponse(url: url, statusCode: res.statusCode, httpVersion: getHttpVersion(from: res), headerFields: headers) else {
            return response
        }
        return updateRes
    }

    private func getHttpVersion(from response: URLResponse) -> String {
        var version: String?
        // [EN] Get the implementation of the function CFURLResponseGetHTTPResponse.
        // [CN] 获取CFURLResponseGetHTTPResponse的函数实现
        let funName = "CFURLResponseGetHTTPResponse"
        // [EN] RTLD_DEFAULT is a macro Swift does not import: ((void *) -2).
        // [CN] RTLD_DEFAULT 是 Swift 不导入的宏：((void *) -2)。
        let symbol = dlsym(UnsafeMutableRawPointer(bitPattern: -2), funName)

        let theSelector = NSSelectorFromString("_CFURLResponse")
        if response.responds(to: theSelector), let symbol = symbol {
            let originURLResponseGetHTTPResponse = unsafeBitCast(symbol, to: CYLJSBridgeURLResponseGetHTTPResponse.self)
            // [EN] Get the _CFURLResponse of the NSURLResponse.
            // [CN] 获取NSURLResponse的_CFURLResponse
            if let cfResponse = response.perform(theSelector)?.takeUnretainedValue() {
                // [EN] Convert the CFURLResponseRef to a CFHTTPMessageRef.
                // [CN] 将CFURLResponseRef转化为CFHTTPMessageRef
                if let messagePointer = originURLResponseGetHTTPResponse(UnsafeRawPointer(Unmanaged.passUnretained(cfResponse).toOpaque())) {
                    let message = Unmanaged<CFHTTPMessage>.fromOpaque(messagePointer).takeUnretainedValue()
                    // [EN] Get the version of the http protocol.
                    // [CN] 获取http协议版本
                    version = CFHTTPMessageCopyVersion(message).takeRetainedValue() as String
                }
            }
        }

        // [EN] Use a default value when it could not be read.
        // [CN] 获取失败的话则设置一个默认值
        guard let result = version, !result.isEmpty else {
            return "HTTP/1.1"
        }

        return result
    }
}
