//
//  CYLJSBridgeModuleXMLHttpRequestDispatcher.swift
//  CYLJSBridge
//
//  Created by karos li on 2019/7/21.
//  Copyright © 2019 karosli. All rights reserved.
//

import Foundation
import WebKit

/**
 [EN] The ajax module dispatcher: every ajax request is dispatched here.
 [CN] ajax 模块分发者，所有 ajax 请求统一会在这里分发
 */
@objc(CYLJSBridgeModuleXMLHttpRequestDispatcher)
public class CYLJSBridgeModuleXMLHttpRequestDispatcher: NSObject, CYLJSBridgeModule, CYLJSBridgeModuleXMLHttpRequestDelegate {
    private let xhrMap: CYLJSBridgeSafeDictionary
    private let queue: OperationQueue

    /**
     [EN] The module name JavaScript calls.
     [CN] JavaScript 调用的模块名。
     */
    @objc(moduleName)
    public class func moduleName() -> String {
        return "ajax"
    }

    /**
     [EN] One instance serves every call.
     [CN] 单例模块。
     */
    @objc(isSingleton)
    public class func isSingleton() -> Bool {
        return true
    }

    /**
     [EN] The module initializer the register calls.
     [CN] 模块注册者调用的初始化方法。
     */
    @objc(initWithEngine:context:)
    public required init(engine: CYLJSBridgeEngine, context: Any?) {
        xhrMap = CYLJSBridgeSafeDictionary()
        queue = OperationQueue()
        queue.maxConcurrentOperationCount = 1
        super.init()
    }

    /**
     [EN] The queue the module methods run on.
     [CN] 方法调用所在的 queue。
     */
    @objc(methodInvokeQueue)
    public func methodInvokeQueue() -> OperationQueue? {
        return queue
    }

    @objc(create:params:responseCallback:)
    func create(_ engine: CYLJSBridgeEngine, params: [String: Any]?, responseCallback: (([String: Any]?) -> Void)?) {
        let objectId = params?["id"] as? NSNumber
        generateXHR(engine, objectId: objectId, origin: params?[CYLJSBridgeEngine.frameOriginKey] as? String, frame: params?[CYLJSBridgeEngine.frameInfoKey] as? WKFrameInfo, responseCallback: responseCallback)
    }

    @objc(open:params:responseCallback:)
    func open(_ engine: CYLJSBridgeEngine, params: [String: Any]?, responseCallback: (([String: Any]?) -> Void)?) {
        let objectId = params?["id"] as? NSNumber
        let xhr = getXHR(engine.webView, objectId: objectId, origin: params?[CYLJSBridgeEngine.frameOriginKey] as? String) ?? generateXHR(engine, objectId: objectId, origin: params?[CYLJSBridgeEngine.frameOriginKey] as? String, frame: params?[CYLJSBridgeEngine.frameInfoKey] as? WKFrameInfo, responseCallback: responseCallback,
                                                keepalive: boolValue(params?["keepalive"]), pageIsHTTPSHint: params?[CYLJSBridgeEngine.pageIsHTTPSKey] as? Bool == true)
        let method = params?["method"] as? String
        var url = params?["url"] as? String
        // [EN] A user agent or referer with CR, LF or NUL is ignored (the default agent / the frame's own address is used).
        // [CN] 含 CR、LF、NUL 的 user agent 或 referer 被忽略（改用默认值 / frame 自己的地址）。
        var userAgent = params?["useragent"] as? String ?? "iOS"
        if CYLJSBridgeXMLHttpRequest.hasLineBreakOrNUL(userAgent) { userAgent = "iOS" }
        var referer = params?["referer"] as? String
        if let claimed = referer, CYLJSBridgeXMLHttpRequest.hasLineBreakOrNUL(claimed) { referer = nil }
        let scheme = params?["scheme"] as? String
        let host = params?["host"] as? String
        let port = params?["port"] as? String ?? ""
        let href = params?["href"] as? String
        let async = boolValue(params?["async"])

        // [EN] NSURL, not URL: the test below needs the nil `pathComponents` of NSURL.
        // [CN] 使用 NSURL 而不是 URL：下面的判断依赖 NSURL 的 `pathComponents` 可为 nil。
        let nativeURL = url.flatMap { NSURL(string: $0) }
        if nativeURL?.scheme == nil {
            if let nativeURL = nativeURL, let currentUrl = url, nativeURL.pathComponents != nil {
                if nativeURL.host != nil {
                    url = "\(formatted(scheme))\(currentUrl)"
                } else {
                    if currentUrl.hasPrefix("/") {
                        // [EN] Handles the 【/】 case.
                        // [CN] 处理 【/】情况
                        let tmpPath = currentUrl
                        let tmpPort = !port.isEmpty ? ":\(port)" : ""
                        url = "\(formatted(scheme))//\(formatted(host))\(tmpPort)\(tmpPath)"
                    } else {
                        // [EN] Handles 【./】 【../】 【../../】 and a URL without a prefix.
                        // [CN] 处理 【./】 【../】 【../../】和前面没有前缀的情况
                        let newUrl = NSURL(string: currentUrl, relativeTo: href.flatMap { URL(string: $0) })
                        url = newUrl?.absoluteString
                    }
                }
            } else {
                url = href
            }
        }

        // [EN] The address of the calling frame (from WebKit, `CYLJSBridgeEngine.sealed`) and `xhr.withCredentials` decide the origin
        //      rules (cookies, CORS, preflight). The `href` the page sends only resolves relative addresses above: a page cannot choose
        //      its own origin. Without a frame address the origin is opaque ("null"), never the same origin.
        // [CN] 调用方 frame 的地址（来自 WebKit，`CYLJSBridgeEngine.sealed`）与 `xhr.withCredentials` 决定源规则（Cookie、CORS、预检）。
        //      页面发送的 `href` 只用于上面解析相对地址：页面不能自己选择源。没有 frame 地址时源是不透明的（"null"），绝不当作同源。
        let frameURL = params?[CYLJSBridgeEngine.frameURLKey] as? String
        // [EN] The `Referer` as a browser sends it: the page's own address only (a `referer` of another origin that the page sends is ignored),
        //      cut to the origin with a slash for another origin, and none from https to http.
        // [CN] 按浏览器的方式发送 `Referer`：只有页面自己的地址（页面发来的其他源的 `referer` 被忽略），发往其他源时只保留"源 + 斜杠"，
        //      从 https 到 http 不发送。
        let safeReferer = CYLJSBridgeModuleXMLHttpRequestDispatcher.referer(claimed: referer, frameURL: frameURL, target: url)
        // [EN] Also for a request object that already existed (`create` made it): the values of this `open`. A new object has them already (set before it went into `xhrMap`). [CN] 对已存在的请求对象（由 `create` 创建）同样设置本次 `open` 的值；新对象在放入 `xhrMap` 之前已经有了它们。
        xhr.keepalive = boolValue(params?["keepalive"])
        xhr.pageIsHTTPSHint = params?[CYLJSBridgeEngine.pageIsHTTPSKey] as? Bool == true
        xhr.refererClaim = referer
        xhr.refererFrame = frameURL
        xhr.open(method, url: url, userAgent: userAgent, referer: safeReferer, async: async, pageUrl: frameURL ?? (params?[CYLJSBridgeEngine.frameOriginKey] == nil ? nil : "null:"), withCredentials: boolValue(params?["withCredentials"]))
    }

    @objc(send:params:responseCallback:)
    func send(_ engine: CYLJSBridgeEngine, params: [String: Any]?, responseCallback: (([String: Any]?) -> Void)?) {
        let objectId = params?["id"] as? NSNumber
        if let xhr = getXHR(engine.webView, objectId: objectId, origin: params?[CYLJSBridgeEngine.frameOriginKey] as? String) {
            xhr.send(params, responseCallback: responseCallback)
        }
    }

    @objc(setRequestHeader:params:responseCallback:)
    func setRequestHeader(_ engine: CYLJSBridgeEngine, params: [String: Any]?, responseCallback: (([String: Any]?) -> Void)?) {
        let objectId = params?["id"] as? NSNumber
        if let xhr = getXHR(engine.webView, objectId: objectId, origin: params?[CYLJSBridgeEngine.frameOriginKey] as? String), let headerName = params?["headerName"] as? String {
            let headerValue = params?["headerValue"]
            var headerValueString = ""
            if let headerValue = headerValue as? String {
                headerValueString = headerValue
            } else if let headerValue = headerValue as? NSNumber {
                headerValueString = headerValue.stringValue
            }
            guard let header = CYLJSBridgeXMLHttpRequest.acceptedHeader(name: headerName, value: headerValueString) else { return }
            xhr.setRequestHeader(header.name, headerValue: header.value)
        }
    }

    @objc(overrideMimeType:params:responseCallback:)
    func overrideMimeType(_ engine: CYLJSBridgeEngine, params: [String: Any]?, responseCallback: (([String: Any]?) -> Void)?) {
        let objectId = params?["id"] as? NSNumber
        if let xhr = getXHR(engine.webView, objectId: objectId, origin: params?[CYLJSBridgeEngine.frameOriginKey] as? String), let mimeType = params?["mimetype"] as? String {
            xhr.overrideMimeType(mimeType)
        }
    }

    /**
     [EN] The page asks to turn the hook of its web view off or on again: `params["enable"]`. See
     [EN] `CYLJSBridgeConfig.pageRequestedAjaxHook(_:)`.
     [CN] 页面要求关闭或重新开启所在 WebView 的 hook：`params["enable"]`。见 `CYLJSBridgeConfig.pageRequestedAjaxHook(_:)`。
     */
    @objc(setAjaxHookEnabled:params:responseCallback:)
    func setAjaxHookEnabled(_ engine: CYLJSBridgeEngine, params: [String: Any]?, responseCallback: (([String: Any]?) -> Void)?) {
        let enable = (params?["enable"] as? NSNumber)?.boolValue ?? false
        DispatchQueue.main.async {
            engine.config.pageRequestedAjaxHook(enable)
            responseCallback?(["enabled": engine.config.isAjaxHookActive])
        }
    }

    @objc(abort:params:responseCallback:)
    func abort(_ engine: CYLJSBridgeEngine, params: [String: Any]?, responseCallback: (([String: Any]?) -> Void)?) {
        let objectId = params?["id"] as? NSNumber
        if let xhr = getXHR(engine.webView, objectId: objectId, origin: params?[CYLJSBridgeEngine.frameOriginKey] as? String) {
            xhr.abort(timedOut: (params?["timedOut"] as? Bool) == true)
        }
    }

    // MARK: - CYLJSBridgeXMLHttpRequestDelegate

    /// [EN] The requests of this web view that have not ended. [CN] 此 WebView 中尚未结束的请求个数。
    var pendingRequestCount: Int { xhrMap.count }

    /// [EN] FIX: [18] Cancels every request of this web view that has not ended, without an answer: the page that asked is gone (another document replaced it). The libcurl and
    ///      Cronet transports stop at once. A `keepalive` request (`fetch(url, {keepalive: true})`; the page script sends it with `open`) is spared, as a browser lets it outlive
    ///      its page. A request of another web view that shares the content controller (a popup) is spared too. `didCommit` also comes for a page that returns from the page cache
    ///      (Back / Forward): the requests that were cancelled when it was left get their end from the page script (`pageshow`, native half: nothing to answer here).
    /// [CN] FIX: [18] 取消本 web view 中所有尚未结束的请求，不给任何应答：发起请求的页面已不存在（被另一个文档取代）。libcurl 与 Cronet 传输层会立即停止。
    ///      `keepalive` 请求（`fetch(url, {keepalive: true})`；页面脚本随 `open` 发送）不取消，与浏览器一致：它可以比页面活得更久。共用 content controller 的其他 web view（弹出窗口）的请求
    ///      同样不取消。从页面缓存返回的页面（后退 / 前进）也会触发 `didCommit`：离开它时被取消的请求，由页面脚本（`pageshow`）给出结束（原生一侧：这里没有可应答的内容）。
    func cancelAllRequests() {
        for key in xhrMap.keyEnumerator() {
            guard let xhr = xhrMap.object(forKey: key) as? CYLJSBridgeXMLHttpRequest else {
                xhrMap.removeObject(forKey: key)
                continue
            }
            if xhr.keepalive { continue }
            if let owner = xhr.frameInfo?.webView, let own = xhr.webView, owner !== own { continue }
            xhr.cancelWithoutAnswer()
            xhrMap.removeObject(forKey: key)
        }
    }

    /**
     [EN] The request finished: free its object.
     [CN] 请求完成：释放对应的对象。
     */
    @objc(notifyDispatcherFetchComplete:)
    public func notifyDispatcherFetchComplete(_ xmlHttpRequest: CYLJSBridgeXMLHttpRequest) {
        freeXMLHttpRequestObject(xmlHttpRequest.webView, objectId: xmlHttpRequest.objectId, origin: xmlHttpRequest.frameOrigin, frame: xmlHttpRequest.frameInfo)
    }

    /**
     [EN] The request failed: free its object.
     [CN] 请求失败：释放对应的对象。
     */
    @objc(notifyDispatcherFetchFailed:)
    public func notifyDispatcherFetchFailed(_ xmlHttpRequest: CYLJSBridgeXMLHttpRequest) {
        freeXMLHttpRequestObject(xmlHttpRequest.webView, objectId: xmlHttpRequest.objectId, origin: xmlHttpRequest.frameOrigin, frame: xmlHttpRequest.frameInfo)
    }

    // MARK: - util

    static func withoutFragmentAndUserInfo(_ url: URL) -> URL {
        guard var parts = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return url }
        parts.fragment = nil
        parts.user = nil
        parts.password = nil
        return parts.url ?? url
    }

    static func referer(claimed: String?, frameURL: String?, target: String?) -> String? {
        // [EN] An empty claim means the page's referrer policy sends none (`no-referrer`, or `same-origin` to another origin): no `Referer` header,
        //      also after a redirect. No claim (`nil`: an older script or another caller) keeps the rule below; a claim of another origin never counts.
        // [CN] 空的声明表示页面的 referrer 策略不发送 Referer（`no-referrer`，或发往其他源的 `same-origin`）：不带 `Referer` 头，重定向之后也不带。
        //      没有声明（`nil`：旧脚本或其他调用方）仍按下面的规则；其他源的声明永远无效。
        // [EN] This is the native half: the page script that sends "" arrives with the script bundle (the other platform's change); the bundle of this commit never sends it. [CN] 这是原生一侧：发送 "" 的页面脚本随脚本包到达（另一平台的改动）；本提交时的脚本包不会发送它。
        if claimed == "" {
            return nil
        }
        guard let frame = frameURL.flatMap({ URL(string: $0) }), let frameOrigin = CYLJSBridgeXMLHttpRequest.originOf(frame) else {
            return nil
        }
        // [EN] The claimed value counts only when it belongs to the calling frame's origin; otherwise the frame's own address is used. [CN] 声明的值只有属于调用方 frame 的源时才有效，否则使用 frame 自己的地址。
        var page = CYLJSBridgeModuleXMLHttpRequestDispatcher.withoutFragmentAndUserInfo(frame)
        if let claimed = claimed.flatMap({ URL(string: $0) }), CYLJSBridgeXMLHttpRequest.originOf(claimed) == frameOrigin {
            page = CYLJSBridgeModuleXMLHttpRequestDispatcher.withoutFragmentAndUserInfo(claimed)
        }
        guard let targetURL = target.flatMap({ URL(string: $0) }) else {
            return page.absoluteString
        }
        if page.scheme?.lowercased() == "https" && targetURL.scheme?.lowercased() == "http" {
            return nil
        }
        if CYLJSBridgeXMLHttpRequest.originOf(targetURL) != frameOrigin {
            return (CYLJSBridgeXMLHttpRequest.originHeaderOf(frame) ?? frameOrigin) + "/"
        }
        return page.absoluteString
    }

    @discardableResult
    private func generateXHR(_ engine: CYLJSBridgeEngine, objectId: NSNumber?, origin: String?, frame: WKFrameInfo?, responseCallback: (([String: Any]?) -> Void)?,
                             keepalive: Bool = false, pageIsHTTPSHint: Bool = false) -> CYLJSBridgeXMLHttpRequest {
        let xhr = CYLJSBridgeXMLHttpRequest(objectId: objectId, engine: engine)
        xhr.delegate = self
        xhr.frameOrigin = origin
        xhr.frameInfo = frame
        // [EN] Before the request is in `xhrMap`: `cancelAllRequests` may run on another thread at once and must see `keepalive`. [CN] 在请求放入 `xhrMap` 之前：`cancelAllRequests` 可能立即在另一个线程运行，必须看到 `keepalive`。
        xhr.keepalive = keepalive
        xhr.pageIsHTTPSHint = pageIsHTTPSHint

        xhrMap.setObject(xhr, forKey: uniqueId(with: engine.webView, objectId: objectId, origin: origin) as NSString)

        return xhr
    }

    // [EN] Keyed by the calling frame's origin and the id: a frame of another origin cannot continue, abort or read a request of this frame.
    // [CN] 以调用方 frame 的源和 id 为键：其他源的 frame 不能继续、abort 或读取本 frame 的请求。
    // [EN] Frames without an origin (sandboxed, `data:`) share the origin part of the key; there only the random start of each document's id keeps their requests apart.
    // [CN] 没有源的 frame（sandbox、`data:`）共用键中的源部分；在那里只有每个文档 id 的随机起点把它们的请求分开。
    private func getXHR(_ webView: WKWebView?, objectId: NSNumber?, origin: String?) -> CYLJSBridgeXMLHttpRequest? {
        let xhr = xhrMap.object(forKey: uniqueId(with: webView, objectId: objectId, origin: origin)) as? CYLJSBridgeXMLHttpRequest

        return xhr
    }

    private func freeXMLHttpRequestObject(_ webView: WKWebView?, objectId: NSNumber?, origin: String?, frame: WKFrameInfo? = nil) {
        if let objectId = objectId {
            let uniqueString = uniqueId(with: webView, objectId: objectId, origin: origin)
            CYLJSBridgeXMLHttpRequest.evaluateJSToDeleteAjaxCache(objectId, in: webView, frame: frame, origin: origin)
            xhrMap.removeObject(forKey: uniqueString)
        }
    }

    private func uniqueId(with webView: WKWebView?, objectId: NSNumber?, origin: String?) -> String {
        // [EN] A `:` between the two parts, so "12" + "3" and "1" + "23" are different keys.
        // [CN] 两部分之间加 `:`，使 "12" + "3" 与 "1" + "23" 成为不同的 key。
        return "\(UInt(bitPattern: webView?.hash ?? 0)):\(origin ?? "(none)"):\(objectId?.stringValue ?? "(null)")"
    }

    // [EN] What `%@` prints for a string that may be nil.
    // [CN] `%@` 对可能为 nil 的字符串的输出。
    private func formatted(_ string: String?) -> String {
        return string ?? "(null)"
    }

    // [EN] `-boolValue` of a JSON value: a number or a string.
    // [CN] JSON 值（数字或字符串）的 `-boolValue`。
    private func boolValue(_ value: Any?) -> Bool {
        if let number = value as? NSNumber {
            return number.boolValue
        }
        if let string = value as? NSString {
            return string.boolValue
        }
        return false
    }
}
