//
//  CYLJSBridgeXMLHttpRequest.swift
//  CYLJSBridge
//
//  Created by karos li on 2019/7/23.
//  Copyright © 2019 karosli. All rights reserved.
//

import CoreFoundation
import Foundation
import WebKit

/**
 https://developer.mozilla.org/zh-CN/docs/Web/API/XMLHttpRequest

 readyState:0 status:200 statusText:
 readyState:1 status:200 statusText:
 readyState:2 status:200 statusText:OK
 readyState:3 status:200 statusText:OK
 readyState:4 status:200 statusText:OK
 **/

private enum CYLJSBridgeXMLHttpRequestState: Int {
    // [EN] Created, but open() was not called yet.
    // [CN] 初始化，但尚未调用 open() 方法
    case unset = 0
    // [EN] open() was called.
    // [CN] open() 方法已经被调用
    case opened
    // [EN] send() was called, and the headers and the status are available.
    // [CN] send() 方法已经被调用，并且头部和状态已经可获得
    case headerReceived
    // [EN] Downloading; responseText already holds part of the data.
    // [CN] 下载中； responseText 属性已经包含部分数据
    case loading
    // [EN] The download finished.
    // [CN] 下载操作已完成
    case done
}

// [EN] CYLJSBridgeXMLHttpRequestStatus: every case is 200, and a Swift enum cannot repeat a raw value, so these are constants.
// [CN] CYLJSBridgeXMLHttpRequestStatus：所有取值都是 200，Swift 枚举不允许重复的原始值，因此写成常量。
private let cylJSBridgeXMLHttpRequestStatusUnset = 200
private let cylJSBridgeXMLHttpRequestStatusOpened = 200
private let cylJSBridgeXMLHttpRequestStatusHeaderReceived = 200
private let cylJSBridgeXMLHttpRequestStatusLoading = 200
private let cylJSBridgeXMLHttpRequestStatusDone = 200

private let cylJSBridgeXMLHttpRequestStatusTextInit = ""
private let cylJSBridgeXMLHttpRequestStatusTextOK = "OK"

/**
 [EN] Tells the ajax module dispatcher the state of a request.
 [CN] 通知给 ajax 模块分发者，当前请求的状态
 */
@objc public protocol CYLJSBridgeModuleXMLHttpRequestDelegate: NSObjectProtocol {
    /**
     [EN] The request finished.
     [CN] 请求完成。
     */
    @objc(notifyDispatcherFetchComplete:)
    func notifyDispatcherFetchComplete(_ xmlHttpRequest: CYLJSBridgeXMLHttpRequest)

    /**
     [EN] The request failed.
     [CN] 请求失败。
     */
    @objc(notifyDispatcherFetchFailed:)
    func notifyDispatcherFetchFailed(_ xmlHttpRequest: CYLJSBridgeXMLHttpRequest)
}

/**
 [EN] The actual request object created by the ajax module dispatcher.
 [CN] 由 ajax 模块分发者创建的实际请求对象
 */
@objc(CYLJSBridgeXMLHttpRequest)
public class CYLJSBridgeXMLHttpRequest: NSObject, URLSessionDataDelegate, CYLJSBridgeAjaxDelegate {
    /**
     [EN] The web view the request belongs to.
     [CN] 请求所属的 webView。
     */
    @objc public private(set) weak var webView: WKWebView?

    /**
     [EN] The id of the JavaScript XMLHttpRequest object.
     [CN] JavaScript 侧 XMLHttpRequest 对象的 id。
     */
    @objc public private(set) var objectId: NSNumber?

    /**
     [EN] Receives the end of the request.
     [CN] 接收请求结束的通知。
     */
    @objc public weak var delegate: CYLJSBridgeModuleXMLHttpRequestDelegate?

    private weak var engine: CYLJSBridgeEngine?
    // [EN] `aborted`, `pendingHop`, `dataTask` and `preflightTask` are touched by the module's queue (abort) and the session's queue (hops):
    //      each access goes through `stateLock` (compound steps hold it explicitly). Nothing is cancelled, resumed or called back while it is held.
    // [CN] `aborted`、`pendingHop`、`dataTask`、`preflightTask` 会被模块队列（abort）与会话队列（重定向跳）同时访问：每次访问都经过
    //      `stateLock`（组合步骤显式持有）。持有锁期间不 cancel、不 resume、不回调。
    private var storedDataTask: CYLJSBridgeAjaxTask?
    private var dataTask: CYLJSBridgeAjaxTask? {
        get { stateLock.lock(); defer { stateLock.unlock() }; return storedDataTask }
        set { stateLock.lock(); storedDataTask = newValue; stateLock.unlock() }
    }
    var request: NSMutableURLRequest?
    // for example: gbk, gb2312, etc.
    private var responseCharset: String?
    // [EN] The origin rules of a browser (docs/AjaxHook.md): the page's origin ("scheme://host:port"), the same as an
    //      `Origin` header, `xhr.withCredentials`, and the `responseType` that asks for bytes.
    // [CN] 浏览器的源规则（docs/AjaxHook.md）：页面的源（"scheme://host:port"）、对应的 `Origin` 请求头、
    //      `xhr.withCredentials`，以及要求字节的 `responseType`。
    private var pageOrigin: String?
    private var originHeader: String?
    private var callerHost: String?
    // [EN] The page is https: it gets no http address (as a browser blocks mixed content), loopback excepted. [CN] 页面是 https：得不到 http 地址（与浏览器拦截混合内容一致），回环地址除外。
    private var pageIsHTTPS = false
    /// [EN] Set by the dispatcher from `sealed`: the calling frame belongs to an https page though it has no origin of its own. [CN] 由 dispatcher 依据 `sealed` 设置：调用方 frame 属于 https 页面，尽管它自己没有源。
    var pageIsHTTPSHint = false
    private var withCredentials = false
    private var responseType = ""
    private var responseBase64: String?
    // [EN] Read by the session's delegate queue, written by the module queue and (`cancelWithoutAnswer`) the main thread: every access goes through `stateLock`.
    // [CN] 由 session 的代理队列读取，由模块队列与（`cancelWithoutAnswer`）主线程写入：每次访问都经过 `stateLock`。
    private var storedBlockedByCors = false
    var blockedByCors: Bool {
        get { stateLock.lock(); defer { stateLock.unlock() }; return storedBlockedByCors }
        set { stateLock.lock(); storedBlockedByCors = newValue; stateLock.unlock() }
    }
    /// [EN] A `fetch` with `keepalive: true`: it outlives its page, so a new document does not cancel it (the page script sends it with `open`). [CN] `keepalive: true` 的 `fetch`：它比页面活得更久，新文档不会取消它（页面脚本随 `open` 发送）。
    var keepalive = false
    /// [EN] The origin of the frame that owns this request (set by the dispatcher from WebKit); every state sent to the page carries it. [CN] 拥有该请求的 frame 的源（由 dispatcher 依据 WebKit 设置）；发给页面的每个状态都带着它。
    var frameOrigin: String?
    /// [EN] The calling frame (from WebKit): every answer to the page is evaluated in it. nil for a native caller (the main frame). [CN] 调用方 frame（来自 WebKit）：给页面的每个应答都在其中执行。原生调用方为 nil（主 frame）。
    var frameInfo: WKFrameInfo?
    /// [EN] What the Referer of every hop is computed from: the `referer` the page claimed and the calling frame's address. [CN] 每一跳的 Referer 的计算依据：页面声明的 `referer` 与调用方 frame 的地址。
    var refererClaim: String?
    var refererFrame: String?
    // [EN] The next request of a redirect, until the old task has ended. [CN] 重定向的下一个请求，直到旧任务结束。
    private var storedPendingHop: NSMutableURLRequest?
    var pendingHop: NSMutableURLRequest? {
        get { stateLock.lock(); defer { stateLock.unlock() }; return storedPendingHop }
        set { stateLock.lock(); storedPendingHop = newValue; stateLock.unlock() }
    }
    private var hops = 0
    // [EN] FIX: [14] Set when the request, or any hop of its redirect chain, was at an address outside the page's origin; it stays set until
    //      the request ends. A foreign server can redirect back to the page's own site: that hop is still cross-origin (no cookies without
    //      `withCredentials`, an `Origin` header, a preflight when not simple, and the CORS check of the answer). Read through `isCrossOrigin`.
    // [CN] FIX: [14] 请求本身或重定向链中任一跳位于页面源之外的地址时置位，直到请求结束都保持。其他源的服务器可以把请求重定向回页面自己的站点：
    //      该跳仍然是跨源（没有 `withCredentials` 就不带 Cookie、带 `Origin` 请求头、非简单请求要预检、应答要过 CORS 检查）。通过 `isCrossOrigin` 读取。
    private var leftPageOrigin = false
    // [EN] FIX: [14] Set when a foreign origin redirected to a different origin (as the Fetch standard's tainted origin): from then on the request's origin is
    //      the text "null": `Origin` says "null" and the answers (also a preflight's) must allow "null" (or `*`), as on Android and HarmonyOS.
    // [CN] FIX: [14] 其他源重定向到另一个源后置位（即 Fetch 标准的 tainted origin）：此后请求的源为文本 "null"：`Origin` 写 "null"，
    //      应答（包括预检的应答）必须允许 "null"（或 `*`），与 Android、HarmonyOS 一致。
    private var opaqueOrigin = false
    private var corsOrigin: String? { opaqueOrigin && pageOrigin != nil ? "null" : pageOrigin }
    private var requestOriginHeader: String? { opaqueOrigin && originHeader != nil ? "null" : originHeader }
    // [EN] The headers the page set on the first request (for the preflight of a later hop). [CN] 页面在第一个请求上设置的请求头（供后续跳的预检使用）。
    var pageRequestHeaders: [String: String] = [:]
    private var storedPreflightTask: CYLJSBridgeAjaxTask?
    private var preflightTask: CYLJSBridgeAjaxTask? {
        get { stateLock.lock(); defer { stateLock.unlock() }; return storedPreflightTask }
        set { stateLock.lock(); storedPreflightTask = newValue; stateLock.unlock() }
    }
    private var receiveData: NSMutableData?
    // [EN] Holds the adapter of a preflight sent through the transport (a transport keeps its delegate weakly). [CN] 持有经传输层发送的预检的适配对象（传输层只弱引用其 delegate）。
    private var preflightAdapter: AnyObject?

    var headerProperties: [String: Any]?
    private var async = false
    private var storedAborted = false
    private var aborted: Bool {
        get { stateLock.lock(); defer { stateLock.unlock() }; return storedAborted }
        set { stateLock.lock(); storedAborted = newValue; stateLock.unlock() }
    }
    private var state: CYLJSBridgeXMLHttpRequestState

    private var response: URLResponse?
    private var httpResponse: HTTPURLResponse? {
        return response as? HTTPURLResponse
    }
    private var responseText: String?

    private var responseCallback: (([String: Any]?) -> Void)?

    private let stateLock = NSLock()

    /**
     [EN] Creates the request object for the JavaScript object `objectId` of the engine's web view.
     [CN] 为 engine 的 webView 中 id 为 `objectId` 的 JavaScript 对象创建请求对象。
     */
    @objc(initWithObjectId:engine:)
    public init(objectId: NSNumber?, engine: CYLJSBridgeEngine) {
        self.objectId = objectId
        self.engine = engine
        self.webView = engine.webView
        self.state = .unset
        super.init()
    }

    deinit {
        abort()
    }

    private func createHttpRequest(withMethod method: String?, url: String?) {
        if let method = method {
            let request = NSMutableURLRequest()
            request.url = url.flatMap { URL(string: $0) }
            request.cachePolicy = .useProtocolCachePolicy
            request.timeoutInterval = 30
            self.request = request
            if method.caseInsensitiveCompare("GET") == .orderedSame {
                request.httpMethod = "GET"
            } else if method.caseInsensitiveCompare("POST") == .orderedSame {
                request.httpMethod = "POST"
            } else if method.caseInsensitiveCompare("HEAD") == .orderedSame {
                // [EN] Gets the header meta information of a resource.
                // [CN] 获取资源的首部元信息
                request.httpMethod = "HEAD"
            } else if method.caseInsensitiveCompare("OPTIONS") == .orderedSame {
                // [EN] Usually the cross-origin preflight.
                // [CN] 一般用于跨域预检查
                request.httpMethod = "OPTIONS"
            } else if method.caseInsensitiveCompare("DELETE") == .orderedSame {
                // [EN] Deletes the given resource.
                // [CN] 删除指定资源
                request.httpMethod = "DELETE"
            } else if method.caseInsensitiveCompare("PUT") == .orderedSame {
                // [EN] Uploads a resource.
                // [CN] 上传资源
                request.httpMethod = "PUT"
            } else if method.caseInsensitiveCompare("PATCH") == .orderedSame {
                request.httpMethod = "PATCH"
            } else if method.caseInsensitiveCompare("LOCK") == .orderedSame {
                request.httpMethod = "LOCK"
            } else if method.caseInsensitiveCompare("PROPFIND") == .orderedSame {
                request.httpMethod = "PROPFIND"
            } else if method.caseInsensitiveCompare("PROPPATCH") == .orderedSame {
                request.httpMethod = "PROPPATCH"
            } else if method.caseInsensitiveCompare("SEARCH") == .orderedSame {
                request.httpMethod = "SEARCH"
            } else {
                returnError(405, statusText: "Method Not Allowed", errorType: "error")
                notifyFetchFailed()
            }
        } else {
            returnError(405, statusText: "Method Not Allowed", errorType: "error")
            notifyFetchFailed()
        }

        // [EN] The UNSET state is not reported to H5.
        // [CN] UNSET 状态不用回调给 H5
    }

    // MARK: - ajax method

    /**
     * The reason that userAgent and referer are not set in the constructor is
     * that XMLHttpRequest.constructor in the JS layer may be called only once,
     * while XMLHttpRequest.open may be called multiple times. In this case, we
     * still have to create a brand new XMLHttpRequest object internally in the
     * Java layer, in which case we have no way of acquiring userAgent of the
     * browser and referer of the current request, but JS#XMLHttpRequest.open
     * can send them to us here.
     *
     * @param method    - GET/POST/HEAD
     * @param url       - the url to request
     * @param userAgent - User-Agent of the browser(currently WebView)
     * @param referer   - referer of the current request
     * @param async   -  async
     */
    @objc(open:url:userAgent:referer:async:)
    public func open(_ method: String?, url: String?, userAgent: String?, referer: String?, async: Bool) {
        open(method, url: url, userAgent: userAgent, referer: referer, async: async, pageUrl: nil, withCredentials: false)
    }

    /**
     [EN] `open` with the origin rules of a browser. `pageUrl` is the page's own URL (`location.href`): a request to
     [EN] another origin carries no cookies unless `withCredentials` is set, a non-simple one is first allowed by an
     [EN] OPTIONS preflight, and its answer reaches the page only when the server allows it by CORS. A nil `pageUrl`
     [EN] keeps the request same-origin (the five-argument `open`).
     [CN] 带浏览器源规则的 `open`。`pageUrl` 为页面自身的 URL（`location.href`）：发往其他源的请求只在 `withCredentials`
     [CN] 为 true 时携带 Cookie，非简单请求先由 OPTIONS 预检允许，且只有服务端以 CORS 允许时应答才会交给页面。
     [CN] `pageUrl` 为 nil 时按同源处理（五个参数的 `open`）。
     */
    @objc(open:url:userAgent:referer:async:pageUrl:withCredentials:)
    public func open(_ method: String?, url: String?, userAgent: String?, referer: String?, async: Bool, pageUrl: String?, withCredentials: Bool) {
        let page = pageUrl.flatMap { URL(string: $0) }
        // [EN] A `pageUrl` without a host ("null:", about:blank) is an opaque origin: every request is cross-origin. Only a nil `pageUrl`
        //      (the five-parameter `open`) means "same origin as everything".
        // [CN] 没有主机的 `pageUrl`（"null:"、about:blank）是不透明的源：所有请求都是跨源。只有 `pageUrl` 为 nil（五参数的 `open`）才表示"全部同源"。
        // [EN] A `file:` page keeps its old rule (same-origin as everything): bundled local pages stay usable. A known limit (CHANGELOG).
        // [CN] `file:` 页面保持原规则（与所有地址同源）：内置本地页面仍可使用。这是已知限制（见 CHANGELOG）。
        pageOrigin = (pageUrl == nil || page?.isFileURL == true) ? nil : (CYLJSBridgeXMLHttpRequest.originOf(page) ?? "null")
        callerHost = page?.host
        pageIsHTTPS = page?.scheme?.lowercased() == "https" || pageIsHTTPSHint
        originHeader = CYLJSBridgeXMLHttpRequest.originHeaderOf(page) ?? (pageUrl == nil ? nil : "null")
        self.withCredentials = withCredentials
        createHttpRequest(withMethod: method, url: url)
        if let request = request {
            self.async = async
            request.setValue(userAgent, forHTTPHeaderField: "User-Agent")
            if let referer = referer {
                request.setValue(referer, forHTTPHeaderField: "Referer")
            }

            returnReadySate(.opened)
        }
    }

    /**
     * for GET and HEAD start data transmission(sending the request and reading
     * the response)
     */
    @objc(send:responseCallback:)
    public func send(_ body: [String: Any]?, responseCallback: (([String: Any]?) -> Void)?) {
        // open() must be called before calling send()
        guard let request = request else {
            return
        }

        /// [EN] Used by a synchronous ajax call.
        /// [CN] 用于 ajax 同步调用
        self.responseCallback = responseCallback

        aborted = false
        startedAt = Date()
        stateLock.lock(); endReported = false; stateLock.unlock()
        lastErrorText = "error"

        // [EN] FIX: [mixed content] An https page does not get an http address, as in a browser (loopback is exempt): the request never goes out (no preflight either).
        // [CN] FIX: [混合内容] https 页面得不到 http 地址，与浏览器一致（回环地址例外）：请求不会发出（预检也不发）。
        if pageIsHTTPS, CYLJSBridgeXMLHttpRequest.isInsecureHTTP(request.url) {
            NSLog("CYLJSBridge Warning: an https page asked for an http address; it was blocked")
            reportFailed("blocked: an https page cannot request an http address")
            blockedByCors = true
            aborted = true
            returnError(0, statusText: "blocked: an https page cannot request an http address", errorType: "error")
            notifyFetchFailed()
            return
        }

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
        // [EN] As a browser: cookies go with a same-origin request, and with another origin only for `withCredentials`.
        //      `httpShouldHandleCookies` stops URLSession from adding (and saving) them by itself.
        // [CN] 与浏览器一致：同源请求携带 Cookie，跨源请求仅在 `withCredentials` 时携带。
        //      `httpShouldHandleCookies` 阻止 URLSession 自行添加（和保存）Cookie。
        leftPageOrigin = false
        opaqueOrigin = false
        prepareCookiesAndOrigin(of: request)

        responseType = (body?["responseType"] as? String)?.lowercased() ?? ""
        responseBase64 = nil
        blockedByCors = false
        pendingHop = nil
        hops = 0
        pageRequestHeaders = request.allHTTPHeaderFields ?? [:]

        if let body = body {
            CYLJSBridgeAjaxBodyHelper.setBodyRequest(body, to: request)
        }
        // [EN] `xhr.timeout` of the page, in milliseconds. The JavaScript hook fires the `timeout` event itself (the
        //      value counts the whole request); here the request only must not give up before it.
        // [CN] 页面的 `xhr.timeout`（毫秒）。`timeout` 事件由 JavaScript hook 自己触发（该值计的是整个请求的时间）；
        //      这里只需保证请求不会更早放弃。
        if let timeout = body?["timeout"] as? NSNumber, timeout.doubleValue > 0 {
            request.timeoutInterval = max(timeout.doubleValue / 1000, 1)
        }

        // [EN] As a browser: a request to another origin that is not "simple" is first allowed by an OPTIONS preflight.
        // [CN] 与浏览器一致：发往其他源的非"简单"请求，先由 OPTIONS 预检允许。
        if isCrossOrigin(request.url) {
            let method = request.httpMethod.uppercased()
            let unsafeHeaders = CYLJSBridgeXMLHttpRequest.unsafeHeaderNames(request.allHTTPHeaderFields ?? [:])
            if !CYLJSBridgeXMLHttpRequest.simpleMethods.contains(method) || !unsafeHeaders.isEmpty {
                preflight(request, method: method, unsafeHeaders: unsafeHeaders)
                return
            }
        }
        start(request)
    }

    // [EN] Sends the request itself (after its preflight, if any).
    // [CN] 发送请求本身（如有预检，则在预检之后）。
    private func start(_ request: NSMutableURLRequest) {
        receiveData = NSMutableData()
        var task: CYLJSBridgeAjaxTask?
        if let manager = CYLJSBridgeConfig.ajaxDelegateManager,
           manager.responds(to: #selector(CYLJSBridgeAjaxDelegateManager.dataTask(with:callbackDelegate:))) {
            // [EN] The request itself is handed to the external network library.
            // [CN] 实际请求代理外部网络库处理
            task = manager.dataTask(with: request as URLRequest, callbackDelegate: self)
        } else if let transport = CYLJSBridgeConfig.ajaxTransport {
            task = transport.task(with: request as URLRequest, callbackDelegate: self)
        } else {
            // [EN] The shared session of the library, so the limit of connections per host holds for all requests
            //      (see `CYLJSBridgeAjaxSessionRouter`; before: one session per request, without a limit).
            // [CN] 使用库内共享的 session，单主机连接数上限因此对全部请求生效（见 `CYLJSBridgeAjaxSessionRouter`；
            //      此前每个请求一个 session，没有上限）。
            task = CYLJSBridgeAjaxSessionRouter.shared.dataTask(with: request as URLRequest, for: self)
        }

        // [EN] Stored and checked in one locked step; an `abort()` that came meanwhile still stops this request. [CN] 在同一次加锁中保存并检查；期间到来的 `abort()` 仍会停止本请求。
        stateLock.lock()
        let abortedMeanwhile = storedAborted
        if !abortedMeanwhile { storedDataTask = task }
        stateLock.unlock()
        if abortedMeanwhile {
            task?.cancel()
            return
        }
        task?.resume()
    }

    /**
     [EN] Sets a request header.
     [CN] 设置请求头。
     */
    @objc(setRequestHeader:headerValue:)
    public func setRequestHeader(_ headerName: String, headerValue: String?) {
        // [EN] A page cannot set the headers a browser forbids to scripts (Fetch standard, "forbidden request-header"): the bridge writes
        //      `Cookie`, `Origin` and `Referer` itself, by its own rules, and the others belong to the network stack.
        // [CN] 页面不能设置浏览器禁止脚本设置的请求头（Fetch 标准的 "forbidden request-header"）：`Cookie`、`Origin`、`Referer` 由桥按自己的
        //      规则写入，其余属于网络栈。
        // [EN] A native caller keeps the old behaviour (only the forbidden list; a nil value removes the header). The rule for a page is
        //      `acceptedHeader`, applied by the dispatcher.
        // [CN] 原生调用保持原行为（只检查禁用列表；值为 nil 则移除该头）。页面适用的规则是 `acceptedHeader`，由 dispatcher 应用。
        if CYLJSBridgeXMLHttpRequest.isForbiddenRequestHeader(headerName) {
            return
        }
        request?.setValue(headerValue, forHTTPHeaderField: headerName)
    }

    // "text/html;charset=gbk", "gbk" will be extracted, others will be ignored.
    private func readCharset(_ mimeType: String) {
        let arr = mimeType.components(separatedBy: CharacterSet(charactersIn: ";="))
        for i in 0..<arr.count {
            let s = arr[i].trimmingCharacters(in: .whitespaces)

            if s.caseInsensitiveCompare("charset") == .orderedSame {
                if i + 1 < arr.count {
                    responseCharset = arr[i + 1]
                }
                break
            }
        }
    }

    /**
     [EN] Overrides the mimeType of the contentType the server returned; only the charset part is used.
     [CN] 重写服务器响应头返回的 contentType 中的 mimeType；只处理字符编码部分。
     */
    @objc(overrideMimeType:)
    public func overrideMimeType(_ mimeType: String) {
        /**
         [EN] As the name says, the browser uses this method to override the mimeType of the contentType in the
         [EN] response headers of the server (for example: text/html;charset=utf-8).

         [EN] Judging by the result of running ajax in the Chrome console at
         [EN] https://developer.mozilla.org/en-US/docs/Web/API/XMLHttpRequest :
         [EN] 1. The Content-Type of the response headers is always the value of the server (text/html;charset=utf-8).
         [EN] 2. Of the mimeType set for the ajax request (image/jpeg;charset=ASCII), the media type has no effect;
         [EN]    only the charset part has.

         [EN] Summary:
         [EN] 1. overrideMimeType is only needed when the server cannot return the Content-Type, and modern servers
         [EN]    nearly always return it.
         [EN] 2. For overrideMimeType the native code only has to handle the charset part.

         [EN] Test demo: see the code below. The results after running it:
         [EN] with charset=utf-8 the title reads "MDN Web 文档"; with charset=ASCII it reads "MDN Web æ–‡æ¡£".

         [CN] 顾名思义，该方法用于浏览器重写服务器响应头返回的 contentType 中的 mimeType (例如:text/html;charset=utf-8)

         [CN] 根据在 chrome 里 https://developer.mozilla.org/en-US/docs/Web/API/XMLHttpRequest 链接下的控制台上的 ajax 运行结果来看。
         [CN] 1、响应头里 Content-Type 始终返回的是服务器的值（text/html;charset=utf-8）。
         [CN] 2、ajax 请求时设置的 mimeType (image/jpeg;charset=ASCII)，媒体类型是不起作用的，只有编码部分是起作用的。

         [CN] 总结：
         [CN] 1、只有在服务器无法返回 Content-Type 数据类型时，才使用 overrideMimeType 方法，而现代服务器基本上都会返回 Content-Type。
         [CN] 2、针对这个 overrideMimeType，端上的代码目前只需要处理字符编码部分的逻辑。

         [CN] 测试demo：
         var xhr = new XMLHttpRequest(),
         method = "GET",
         url = "https://developer.mozilla.org/";
         xhr.overrideMimeType("image/jpeg;charset=ASCII");
         xhr.open(method, url, true);
         xhr.onreadystatechange = function () {
            if(xhr.readyState === 4 && xhr.status === 200) {
                console.log(xhr.responseText);
            }
         };
         xhr.send();

         [CN] 执行后返回的结果如下：
         xhr.overrideMimeType("image/jpeg;charset=utf-8");
         <title>MDN Web 文档</title>

         xhr.overrideMimeType("image/jpeg;charset=ASCII");
         <title>MDN Web æ–‡æ¡£</title>

         */
        readCharset(mimeType)
    }

    /**
     [EN] Whether open() was called and nothing later happened.
     [CN] 是否处于 open() 已调用的状态。
     */
    @objc(isOpened)
    public func isOpened() -> Bool {
        return state == .opened
    }

    /// [EN] Cancels the request and drops what the cancelled task reports: nothing goes to the page (it is gone). [CN] 取消请求并丢弃被取消任务的回报：不向页面发送任何内容（页面已不存在）。
    func cancelWithoutAnswer() {
        // [EN] Both flags in one locked step: no thread sees "aborted" without "blocked". [CN] 两个标志在同一次加锁中设置：任何线程都不会看到"已 abort"而没有"已拦截"。
        stateLock.lock()
        storedBlockedByCors = true
        let shouldCancel = !storedAborted && state != .done
        if shouldCancel { storedAborted = true }
        stateLock.unlock()
        if shouldCancel {
            cancelTask()
        }
    }

    /**
     [EN] Aborts the request unless it is done.
     [CN] 中止请求（已完成的请求除外）。
     */
    @objc(abort)
    public func abort() {
        abort(timedOut: false)
    }

    /// [EN] `timedOut`: the page's `xhr.timeout` ran out, so the end is reported once as a failure (a plain abort reports nothing). [CN] `timedOut`：页面的 `xhr.timeout` 已到，结束作为失败上报一次（普通 abort 不上报）。
    func abort(timedOut: Bool) {
        stateLock.lock()
        let shouldCancel = !storedAborted && state != .done
        if shouldCancel { storedAborted = true }
        stateLock.unlock()
        if shouldCancel {
            // [EN] Decided by the same locked step that decides the cancel: a timeout that lost the race to an abort or to the end reports nothing. [CN] 与决定取消的是同一次加锁：在竞争中输给 abort 或请求结束的超时不上报。
            if timedOut { reportFailed("The request timed out.") }
            cancelTask()
        }
    }

    private func cancelTask() {
        // [EN] Both tasks are taken out under the lock and cancelled after it is released. [CN] 在锁内取出两个任务，释放锁之后再取消。
        stateLock.lock()
        let preflight = storedPreflightTask
        let data = storedDataTask
        storedPreflightTask = nil
        storedDataTask = nil
        stateLock.unlock()
        preflight?.cancel()
        data?.cancel()
    }

    // MARK: - [EN] Handles the data from the component's own network code [CN] 处理来自组件内网络逻辑的数据
    // MARK: - NSURLSessionDelegate

    @objc(URLSession:didBecomeInvalidWithError:)
    public func urlSession(_ session: URLSession, didBecomeInvalidWithError error: Error?) {
        #if DEBUG
        NSLog("ajax didBecomeInvalidWithError %@", error?.localizedDescription ?? "(null)")
        #endif
    }

    // MARK: -- NSURLSessionDataDelegate

    @objc(URLSession:dataTask:didReceiveResponse:completionHandler:)
    public func urlSession(_ session: URLSession, dataTask: URLSessionDataTask, didReceive response: URLResponse, completionHandler: @escaping (URLSession.ResponseDisposition) -> Void) {
        completionHandler(.allow)
        handleReceivedResponse(response)
    }

    @objc(URLSession:dataTask:didReceiveData:)
    public func urlSession(_ session: URLSession, dataTask: URLSessionDataTask, didReceive data: Data) {
        if blockedByCors || pendingHop != nil {
            return
        }
        if answerExceedsLimit(adding: data.count) {
            return
        }
        receiveData?.append(data)
        returnReadySate(.loading)
    }

    // MARK: -- NSURLSessionTaskDelegate

    @objc(URLSession:task:didCompleteWithError:)
    public func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        if continueHop() {
            return
        }
        var data: Data?
        if error == nil, let receiveData = receiveData {
            data = receiveData.copy() as? Data
            // [EN] No longer used: dropping the reference frees some memory.
            // [CN] 如果不使用了，可以释放引用，这样会释放些内存
            self.receiveData = nil
        }
        handleCompletion(data, error: error)
    }

    // MARK: - CYLJSBridgeAjaxDelegate - [EN] Handles the data from the external network library [CN] 处理来自外部网络库的数据

    @objc(JSBridgeAjax:didReceiveResponse:)
    public func jsBridgeAjax(_ ajax: CYLJSBridgeAjaxDelegate, didReceive response: URLResponse?) {
        handleReceivedResponse(response)
    }

    @objc(JSBridgeAjax:didReceiveData:)
    public func jsBridgeAjax(_ ajax: CYLJSBridgeAjaxDelegate, didReceive data: Data) {
        if blockedByCors || pendingHop != nil {
            return
        }
        if answerExceedsLimit(adding: data.count) {
            return
        }
        receiveData?.append(data)
        returnReadySate(.loading)
    }

    @objc(JSBridgeAjax:didCompleteWithError:)
    public func jsBridgeAjax(_ ajax: CYLJSBridgeAjaxDelegate, didCompleteWithError error: Error?) {
        if continueHop() {
            return
        }
        var data: Data?
        if error == nil, let receiveData = receiveData {
            data = receiveData.copy() as? Data
            // [EN] No longer used: dropping the reference frees some memory.
            // [CN] 如果不使用了，可以释放引用，这样会释放些内存
            self.receiveData = nil
        }
        handleCompletion(data, error: error)
    }

    // MARK: - [EN] Handles the response headers and the returned data in one place [CN] 统一处理请求头和回来的数据

    private func handleReceivedResponse(_ response: URLResponse?) {
        if pendingHop != nil {
            return
        }
        // [EN] The request already ended with an error (a refused redirect hop): the 3xx answer the task delivers now is not for the page.
        // [CN] 请求已因错误结束（被拒绝的重定向跳）：任务此刻交付的 3xx 应答不属于页面。
        if blockedByCors {
            return
        }
        // [EN] A redirect answer whose `Location` is not an http(s) address that the transport left unfollowed (CYLCURLNetworking 1.101.2 delivers it as the answer;
        //      before, it ended the request with an error) is a network error as for a hop that was refused: a `file:` target never gives the page a 302.
        // [CN] `Location` 不是 http(s) 地址、传输层未跟随的重定向应答（CYLCURLNetworking 1.101.2 把它作为应答交付；此前它以错误结束请求）和被拒绝的一跳一样是网络错误：
        //      指向 `file:` 的目标绝不会给页面一个 302。
        if let http = response as? HTTPURLResponse, [301, 302, 303, 307, 308].contains(http.statusCode),
           let location = http.value(forHTTPHeaderField: "Location"),
           let target = URL(string: location, relativeTo: http.url),
           let scheme = target.scheme?.lowercased(), scheme != "http", scheme != "https" {
            NSLog("CYLJSBridge Warning: a redirect to a non-http URL (%@) was refused", scheme)
            blockedByCors = true
            aborted = true
            returnError(0, statusText: "blocked: redirect to a non-http URL", errorType: "error")
            notifyFetchFailed()
            return
        }
        // [EN] As a browser: the answer of another origin reaches the page only when its `Access-Control-Allow-Origin`
        //      allows the page; nothing of it (not even its headers) goes to the page otherwise.
        // [CN] 与浏览器一致：其他源的应答只有在其 `Access-Control-Allow-Origin` 允许本页面时才交给页面；
        //      否则它的任何内容（包括响应头）都不会交给页面。
        // [EN] An answer that is not HTTP (a `file:` or `data:` load that the session did after a redirect) never reaches a page whose
        //      origin is known: it has no CORS headers to check.
        // [CN] 不是 HTTP 的应答（重定向后会话完成的 `file:` 或 `data:` 加载）绝不交给已知源的页面：它没有可检查的 CORS 头。
        // [EN] A missing response (`nil`, allowed by the protocol) goes on only for an address of the page's own origin: it has no CORS headers.
        // [CN] 没有 response（`nil`，协议允许）时只有页面自己源的地址才继续：它没有 CORS 头可检查。
        let missingResponseIsRefused = response == nil && isCrossOrigin(request?.url)
        if pageOrigin != nil, (response != nil && !(response is HTTPURLResponse)) || missingResponseIsRefused {
            blockedByCors = true
            NSLog("CYLJSBridge Warning: a non-HTTP answer (%@) was refused", response?.url?.scheme ?? "none")
            returnError(0, statusText: "blocked: not an HTTP answer", errorType: "error")
            aborted = true
            notifyFetchFailed()
            return
        }
        if let http = response as? HTTPURLResponse,
           isCrossOrigin(http.url),
           !CYLJSBridgeXMLHttpRequest.corsAllows(http.allHeaderFields, pageOrigin: corsOrigin, withCredentials: withCredentials) {
            blockedByCors = true
            // [EN] The address goes to the native log only: a page can wrap `setProperties`, and the address of a redirect target can hold a one-time code.
            // [CN] 地址只写入原生日志：页面可以包装 `setProperties`，而重定向目标的地址可能带有一次性 code。
            NSLog("CYLJSBridge Warning: blocked by CORS: %@", http.url?.absoluteString ?? "")
            returnError(0, statusText: "blocked by CORS", errorType: "error")
            // [EN] Later data and the completion of the cancelled task are dropped.
            // [CN] 之后的数据与被取消任务的完成回调都被丢弃。
            aborted = true
            notifyFetchFailed()
            return
        }
        self.response = response
        returnReadySate(.headerReceived)
    }

    // [EN] FIX: [19] The answer body is counted as it arrives (after decompression). Past `CYLJSBridgeConfig.ajaxMaxResponseBytes` the request ends with status 0 and an error,
    //      the task is cancelled and later data is dropped. True when it ended the request.
    // [CN] FIX: [19] 应答体边到达边计数（解压之后）。超过 `CYLJSBridgeConfig.ajaxMaxResponseBytes` 时请求以状态 0 和错误结束，任务被取消，之后的数据丢弃。结束了请求时返回 true。
    private func answerExceedsLimit(adding count: Int) -> Bool {
        let own = engine?.config.ajaxMaxResponseBytes ?? 0
        let limit = own > 0 ? own : CYLJSBridgeConfig.effectiveAjaxMaxResponseBytes
        guard Int64(receiveData?.length ?? 0) + Int64(count) > limit else { return false }
        NSLog("CYLJSBridge Warning: an answer larger than %lld bytes was refused", limit)
        receiveData = nil
        blockedByCors = true
        reportFailed("the answer is larger than \(limit) bytes")
        returnError(0, statusText: "the answer is larger than \(limit) bytes", errorType: "error")
        aborted = true
        cancelTask()
        notifyFetchFailed()
        return true
    }

    private func handleCompletion(_ responseData: Data?, error: Error?) {
        // [EN] A request the page aborted, or that ended with an error already, reports nothing more (the cancelled task still calls back). [CN] 被页面中止的请求，或已因错误结束的请求，不再上报任何内容（被取消的任务仍会回调）。
        if blockedByCors { return }
        if aborted {
            // [EN] The page aborted: no report, no answer, but the object is freed (the dispatcher keeps it until the end of the request). [CN] 页面已 abort：不上报、不应答，但要释放对象（调度器在请求结束前一直持有它）。
            delegate?.notifyDispatcherFetchFailed(self)
            return
        }
        if let error = error {
            #if DEBUG
            NSLog("ajax didCompleteWithError %@ %@", request?.url?.absoluteString ?? "(null)", error.localizedDescription)
            #endif
            reportFailed(error.localizedDescription)
            returnError(httpResponse?.statusCode ?? 0, statusText: CYLJSBridgeXMLHttpRequest.pageStatusText(of: error), errorType: CYLJSBridgeXMLHttpRequest.errorType(of: error))
            notifyFetchFailed()
        } else if response == nil && (responseData?.isEmpty ?? true) {
            // [EN] A task that ended without any answer (a refused redirect, a 3xx without `Location`) is a network error, not an empty 200.
            // [CN] 没有任何应答就结束的任务（被拒绝的重定向、没有 `Location` 的 3xx）是网络错误，不是空的 200。
            reportFailed("no response")
            returnError(0, statusText: "no response", errorType: "error")
            notifyFetchFailed()
        } else {
            // [EN] Work out the encoding of the response.
            // [CN] 处理响应编码方式
            let textEncodingName = responseCharset ?? response?.textEncodingName
            var stringEncoding = String.Encoding.utf8.rawValue
            if let textEncodingName = textEncodingName {
                let encoding = CFStringConvertIANACharSetNameToEncoding(textEncodingName as CFString)
                if encoding != kCFStringEncodingInvalidId {
                    stringEncoding = CFStringConvertEncodingToNSStringEncoding(encoding)
                }
            }

            if responseType == "arraybuffer" || responseType == "blob" {
                // [EN] Binary answers stay bytes: the page turns `responseBase64` into an ArrayBuffer or a Blob.
                // [CN] 二进制应答保持为字节：页面把 `responseBase64` 转为 ArrayBuffer 或 Blob。
                responseText = ""
                responseBase64 = (responseData ?? Data()).base64EncodedString()
            } else {
                responseText = CYLJSBridgeXMLHttpRequest.text(of: responseData ?? Data(), encoding: stringEncoding)
            }
            reportFinished(bodySize: responseData?.count ?? 0)
            returnReadySate(.done)
            notifyFetchComplete()
        }
    }

    // MARK: - [EN] the end of a request, for the app [CN] 请求的结束，上报给 App

    private var startedAt = Date()
    private var endReported = false
    private var lastErrorText = "error"

    /// [EN] True once for each request: a request ends in exactly one of `requestFinished` and `requestFailed`. [CN] 每个请求只有一次为 true：请求恰好以 `requestFinished` 与 `requestFailed` 之一结束。
    private func claimTheEndReport() -> Bool {
        stateLock.lock()
        defer { stateLock.unlock() }
        if endReported { return false }
        endReported = true
        return true
    }

    /// [EN] `url`: the address that failed when it is not the request's own (a hop of a redirect, the preflight). [CN] `url`：失败的地址，不是请求自己的地址时给出（重定向的某一跳、预检）。
    private func reportFailed(_ error: String, url: URL? = nil) {
        guard claimTheEndReport() else { return }
        let info: [String: Any] = ["url": (url ?? request?.url)?.absoluteString ?? "", "error": error]
        // [EN] Both end events reach the handler on the main thread, so one handler needs no locking of its own for them. [CN] 两个结束事件都在主线程到达 handler，同一个 handler 处理它们不需要自己加锁。
        if Thread.isMainThread {
            CYLJSBridgeConfig.reportAjaxHookEvent(.requestFailed, info: info)
        } else {
            DispatchQueue.main.async { CYLJSBridgeConfig.reportAjaxHookEvent(.requestFailed, info: info) }
        }
    }

    private func reportFinished(bodySize: Int) {
        guard claimTheEndReport() else { return }
        let info: [String: Any] = [
            "method": (request?.httpMethod ?? "GET").uppercased(),
            "url": (httpResponse?.url ?? response?.url ?? request?.url)?.absoluteString ?? "",
            "status": httpResponse?.statusCode ?? 0,
            "size": bodySize,
            "time": Int(Date().timeIntervalSince(startedAt) * 1000)
        ]
        if Thread.isMainThread {
            CYLJSBridgeConfig.reportAjaxHookEvent(.requestFinished, info: info)
        } else {
            DispatchQueue.main.async { CYLJSBridgeConfig.reportAjaxHookEvent(.requestFinished, info: info) }
        }
    }

    /// [EN] The text of an answer. A body that is not valid in its encoding gives no `NSString`; when the encoding is UTF-8 (the charset says so, or says nothing: the default of a browser) the page still gets the text,
    ///      with U+FFFD for the bytes that do not decode and a leading BOM taken off, as a browser reads it. Another charset that fails keeps giving nil (the page gets no text), as before.
    /// [CN] 应答的文本。在其编码中不合法的 body 得不到 `NSString`；编码是 UTF-8（charset 这样说，或没有说：浏览器的默认）时，页面仍得到文本，无法解码的字节显示为 U+FFFD，开头的 BOM 被去掉，与浏览器的读法一致。
    ///      其他 charset 解码失败时仍然是 nil（页面得不到文本），与之前一致。
    static func text(of data: Data, encoding: UInt) -> String? {
        if let string = NSString(data: data, encoding: encoding) {
            return string as String
        }
        guard encoding == String.Encoding.utf8.rawValue else {
            return nil
        }
        var bytes = data
        if bytes.starts(with: [0xEF, 0xBB, 0xBF]) {
            bytes = bytes.dropFirst(3)
        }
        // swiftlint:disable:next optional_data_string_conversion - [EN] the lossy decode is intended. [CN] 有意使用有损解码。
        return String(decoding: bytes, as: UTF8.self)
    }

    // MARK: - js result handle

    // [EN] The event the page gets for a failed request, as the JavaScript hook names it (`errorType` of
    //      `setProperties`; the string changes on both sides together): `timeout`, `abort`, or `error`.
    // [CN] 请求失败时页面收到的事件，名称与 JavaScript hook 一致（`setProperties` 的 `errorType`；该字符串两端需同时修改）：
    //      `timeout`、`abort` 或 `error`。
    // [EN] FIX: [173] What the page is told about a failed request: a fixed text. The system message can name the host of a redirect target; the full error goes to
    //      the app's own log (`ajaxHookEventHandler`, key "error"), never to the page.
    // [CN] FIX: [173] 页面得知的请求失败信息：固定文本。系统消息可能带出重定向目标的主机；完整错误只交给 App 自己的日志（`ajaxHookEventHandler`，键 "error"），不给页面。
    static func pageStatusText(of error: Error) -> String {
        switch errorType(of: error) {
        case "abort": return "aborted"
        case "timeout": return "timeout"
        default: return "network error"
        }
    }

    static func errorType(of error: Error) -> String {
        let nsError = error as NSError
        if nsError.domain == NSURLErrorDomain {
            if nsError.code == NSURLErrorTimedOut {
                return "timeout"
            }
            if nsError.code == NSURLErrorCancelled {
                return "abort"
            }
        }
        return "error"
    }

    private func returnError(_ statusCode: Int, statusText: String, errorType: String) {
        lastErrorText = statusText
        var properties = [String: Any]()
        properties["id"] = objectId
        properties["frameOrigin"] = frameOrigin
        properties["readyState"] = CYLJSBridgeXMLHttpRequestState.done.rawValue
        properties["status"] = statusCode
        properties["statusText"] = statusText
        properties["errorType"] = errorType
        // [EN] No answer reached the page: its `responseURL` is empty. [CN] 页面没有得到应答：其 `responseURL` 为空。
        properties["responseURL"] = ""
        // [EN] The page passes a message on to its iframes only when it holds `ajaxType`: without it a failed request
        //      of an iframe never ended.
        // [CN] 页面只把含有 `ajaxType` 的消息转发给 iframe：缺少它时 iframe 内失败的请求永远不会结束。
        properties["ajaxType"] = 1

        state = .done

        // [EN] The properties go to the page once: in the callback of a synchronous request, or by script for an
        //      asynchronous one (the Objective-C code also sent them by script first, so an asynchronous failure
        //      reached the page twice).
        // [CN] 属性只发给页面一次：同步请求通过回调，异步请求通过脚本（Objective-C 代码还会先用脚本发送一次，
        //      异步请求失败时页面会收到两次）。
        if !async, let responseCallback = responseCallback {
            // [EN] The callback of a synchronous ajax.
            // [CN] 同步 ajax 回调
            responseCallback(properties)
            self.responseCallback = nil
        } else {
            // [EN] The callback of an asynchronous ajax.
            // [CN] 异步 ajax 回调
            CYLJSBridgeXMLHttpRequest.evaluateJSToSetAjaxProperties(properties, in: webView, frame: frameInfo, origin: frameOrigin)
        }

        cancelTask()
    }

    @discardableResult
    private func returnReadySate(_ readyState: CYLJSBridgeXMLHttpRequestState) -> [String: Any]? {
        if aborted {
            return nil
        }

        var status = cylJSBridgeXMLHttpRequestStatusUnset
        var statusText = cylJSBridgeXMLHttpRequestStatusTextInit
        // [EN] Set the default state.
        // [CN] 设置默认状态
        switch readyState {
        case .unset:
            status = cylJSBridgeXMLHttpRequestStatusUnset
            statusText = cylJSBridgeXMLHttpRequestStatusTextInit
        case .opened:
            status = cylJSBridgeXMLHttpRequestStatusOpened
            statusText = cylJSBridgeXMLHttpRequestStatusTextInit
        case .headerReceived:
            status = cylJSBridgeXMLHttpRequestStatusHeaderReceived
            statusText = cylJSBridgeXMLHttpRequestStatusTextOK
        case .loading:
            status = cylJSBridgeXMLHttpRequestStatusLoading
            statusText = cylJSBridgeXMLHttpRequestStatusTextOK
        case .done:
            status = cylJSBridgeXMLHttpRequestStatusDone
            statusText = cylJSBridgeXMLHttpRequestStatusTextOK
        }

        var properties = [String: Any]()
        properties["id"] = objectId
        properties["frameOrigin"] = frameOrigin
        properties["readyState"] = readyState.rawValue
        properties["status"] = status
        properties["statusText"] = statusText
        properties["ajaxType"] = 1

        // [EN] The `responseURL` of the page: the address after the redirects, without fragment and user info, in every state from 2 on (as a browser,
        //      the streamed answer has it in its first state). A request that ends in an error or is aborted sends "" (see `returnError`).
        // [CN] 页面的 `responseURL`：重定向之后的地址，不含 fragment 与用户信息，从状态 2 起每个状态都带（与浏览器一致，流式应答在第一个状态就有）。
        //      以错误结束或被 abort 的请求发送 ""（见 `returnError`）。
        // [EN] Native half: the page script reads the field at states 2 and 3 with the new script bundle (the other platform's change); the bundle before it reads `responseURL` at state 4 only. [CN] 原生一侧：页面脚本在新的脚本包中才在状态 2、3 读取该字段（另一平台的改动）；此前的脚本包只在状态 4 读取 `responseURL`。
        if readyState == .headerReceived || readyState == .loading || readyState == .done,
           let finalURL = httpResponse?.url ?? response?.url {
            properties["responseURL"] = CYLJSBridgeModuleXMLHttpRequestDispatcher.withoutFragmentAndUserInfo(finalURL).absoluteString
        }

        if readyState == .headerReceived && headerProperties == nil, let httpResponse = httpResponse {
            // [EN] The response headers were not saved yet: parse and save them.
            // [CN] 如果响应头没有保存过，那么需要解析响应头，并进行保存
            if let contentType = httpResponse.allHeaderFields["Content-Type"] as? String, !contentType.isEmpty {
                readCharset(contentType)
            }

            let status = httpResponse.statusCode
            let statusText = HTTPURLResponse.localizedString(forStatusCode: status)

            // [EN] The status is overridden by the response headers.
            // [CN] 状态会被响应头重写
            properties["status"] = status
            properties["statusText"] = statusText
            // [EN] `Set-Cookie` / `Set-Cookie2` are never shown to page scripts, as in a browser: they carry HttpOnly
            //      cookies. The cookies are stored natively below.
            // [CN] 与浏览器一样，`Set-Cookie` / `Set-Cookie2` 不提供给页面脚本：其中有 HttpOnly cookie。
            //      cookie 在下面由原生代码保存。
            var pageHeaders = [AnyHashable: Any]()
            // [EN] FIX: [168] As a browser: an answer that needed CORS (the request is cross-origin) shows the page only the safelisted response
            //      headers and those named in `Access-Control-Expose-Headers` (`*` only without credentials), the same list as on Android and HarmonyOS.
            // [CN] FIX: [168] 与浏览器一致：需要 CORS 的应答（请求为跨源）只把 CORS 安全名单内的响应头和 `Access-Control-Expose-Headers` 列出的响应头
            //      交给页面（`*` 仅在不带凭据时有效），与 Android、HarmonyOS 使用同一份名单。
            let restricted = isCrossOrigin(httpResponse.url)
            for (key, value) in httpResponse.allHeaderFields {
                let name = (key as? String)?.lowercased()
                if name != "set-cookie" && name != "set-cookie2",
                   !restricted || CYLJSBridgeXMLHttpRequest.isExposedHeader(key as? String ?? "", in: httpResponse.allHeaderFields, withCredentials: withCredentials) {
                    pageHeaders[key] = value
                }
            }
            properties["headers"] = pageHeaders
            headerProperties = properties

            // [EN] NSURLSession saves Set-Cookie late, so the next request of the JS side may miss the latest Cookie
            // [EN] and fail; the AJAX Set-Cookie is therefore synced to NSHTTPCookieStorage here.
            // [CN] 因为 NSURLSession 会延迟保存 Set-Cookie，那么会造成 JS 侧的下一次请求可能带不上最新的 Cookie 而报错，所以这里需要主动同步 AJAX Set-Cookie 到 NSHTTPCookieStorage 里
            // [EN] Only where the request may carry cookies (same origin, or `withCredentials`), as a browser; kept in the
            //      web view's own store too, so the next page load sends them.
            // [CN] 只在请求可以携带 cookie 时保存（同源或 `withCredentials`），与浏览器一致；同时写入 WebView 自己的存储，
            //      下一次页面加载才会带上。
            if sendsCookies(to: httpResponse.url) {
                copyToWebViewStore(CYLWebViewCookieManager.storeCookies(of: httpResponse))
            }
        }

        if readyState == .done {
            // [EN] The status is overridden by the response headers.
            // [CN] 状态会被响应头重写
            properties["status"] = headerProperties?["status"] ?? properties["status"]
            properties["statusText"] = headerProperties?["statusText"] ?? properties["statusText"]
            properties["responseText"] = responseText
            if let responseBase64 = responseBase64 {
                properties["responseBase64"] = responseBase64
            }
            properties["headers"] = headerProperties?["headers"]
            CYLJSBridgeLogger.log("Ajax Callback", module: "_XHR", method: "setProperties", data: properties)
        }

        state = readyState

        if !async, let responseCallback = responseCallback {
            // [EN] The callback of a synchronous ajax.
            // [CN] 同步 ajax 回调
            if readyState == .done {
                responseCallback(properties)
                self.responseCallback = nil
            }
        } else {
            // [EN] The callback of an asynchronous ajax.
            // [CN] 异步 ajax 回调
            CYLJSBridgeXMLHttpRequest.evaluateJSToSetAjaxProperties(properties, in: webView, frame: frameInfo, origin: frameOrigin)
        }

        return properties
    }

    // MARK: - CYLJSBridgeModuleXMLHttpRequestDelegate [EN] Tells the ajax module dispatcher the state of this request [CN] 通知给 ajax 模块分发者，当前请求的状态

    private func notifyFetchComplete() {
        delegate?.notifyDispatcherFetchComplete(self)
    }

    private func notifyFetchFailed() {
        // [EN] An end that no site above reported (a refusal by CORS, a non-HTTP answer) still counts as failed, once. [CN] 上面各处都没有上报的结束（被 CORS 拒绝、非 HTTP 应答）同样算失败，且只一次。
        reportFailed(lastErrorText)
        delegate?.notifyDispatcherFetchFailed(self)
    }

    // MARK: - [EN] Origin rules [CN] 源规则

    private var usesAjaxDelegateManager: Bool {
        guard let manager = CYLJSBridgeConfig.ajaxDelegateManager else { return false }
        return manager.responds(to: #selector(CYLJSBridgeAjaxDelegateManager.dataTask(with:callbackDelegate:)))
    }

    // [EN] Whether `url` counts as another origin for this request: it is not of the page's origin, or the chain was already outside it.
    //      Looking at a foreign address sets the flag, so every later hop is cross-origin too.
    // [CN] `url` 对本请求是否算其他源：它不属于页面的源，或链条此前已在页面的源之外。看到一个外源地址就置位，之后的每一跳都是跨源。
    func isCrossOrigin(_ url: URL?) -> Bool {
        if !CYLJSBridgeXMLHttpRequest.isSameOrigin(url, pageOrigin: pageOrigin) {
            leftPageOrigin = true
        }
        return leftPageOrigin
    }

    private func sendsCookies(to url: URL?) -> Bool {
        return withCredentials || !isCrossOrigin(url)
    }

    private func prepareCookiesAndOrigin(of request: NSMutableURLRequest) {
        if sendsCookies(to: request.url) {
            // [EN] The bridge writes the whole `Cookie` header itself (`syncRequestCookie`: no Secure cookie over http) and saves the
            //      answer's cookies (`storeCookies`): URLSession must not add cookies of its own on top, since iOS 27 it hands Secure
            //      cookies to `http://localhost` and `http://127.0.0.1`.
            // [CN] 桥自己写完整的 `Cookie` 请求头（`syncRequestCookie`：Secure cookie 不走 http）并保存应答的 cookie（`storeCookies`）：
            //      URLSession 不能再自行添加 cookie，因为 iOS 27 起它会把 Secure cookie 交给 `http://localhost` 与 `http://127.0.0.1`。
            // [EN] An app's own network library (`ajaxDelegateManager`) follows redirects itself: it keeps the cookie handling of URLSession.
            // [CN] App 自己的网络库（`ajaxDelegateManager`）自行跟随重定向：保留 URLSession 的 cookie 处理。
            // [EN] SameSite: a page's request carries Strict / Lax cookies to another site only by the rule of `ajaxSameSiteHosts`.
            // [CN] SameSite：页面的请求只按 `ajaxSameSiteHosts` 的规则把 Strict / Lax cookie 带到其他站点。
            // [EN] Kept on only when the bridge held no cookie back: else URLSession would add the held-back ones again. [CN] 只有桥没有扣留任何 cookie 时才保持开启，否则 URLSession 会把被扣留的 cookie 再加上。
            let heldBack = CYLWebViewCookieManager.syncRequestCookie(request, callerHost: pageOrigin == nil ? nil : (callerHost ?? ""), sameSiteHosts: engine?.config.ajaxSameSiteHosts ?? CYLJSBridgeConfig.ajaxSameSiteHosts)
            request.httpShouldHandleCookies = usesAjaxDelegateManager && !heldBack
        } else {
            request.httpShouldHandleCookies = false
            request.setValue(nil, forHTTPHeaderField: "Cookie")
        }
        // [EN] Another origin learns who asks. [CN] 让其他源知道请求来自哪个源。
        let crossOrigin = isCrossOrigin(request.url)
        request.setValue(crossOrigin ? requestOriginHeader : nil, forHTTPHeaderField: "Origin")
    }

    /**
     [EN] A redirect hop is never continued by the task that got it: this request keeps the next request in `pendingHop`, tells the task
          not to follow (`completionHandler(nil)`: the 3xx answer, its body and the end of the old task are ignored), and starts the
          next hop when the old task ends, through the same steps as `send` (cookies and `Origin` decided again, a preflight when the
          next URL is another origin and the request is not simple). So it does not matter which task an end belongs to, and the
          cancel error that the engine's old task may report (-999) does no harm. Before the next hop it checks, as a browser does: the
          page has not aborted, at most 20 hops, only http(s) (a redirect to `file:` or `data:` would be answered by the session's own
          loaders, without any header to check), and a cross-origin 3xx must itself pass the CORS check (the page learns nothing, not even
          the target address). The method follows the browser rule (301 / 302 POST and 303 anything but GET / HEAD become GET, and the
          body and its headers go; 307 / 308 keep method and body, rebuilt from the page's body, because a stream was already read);
          the cookies the hop set are saved (also in the web view's store) where the request may carry cookies; `Authorization` is not
          sent on to another origin. A request handed to `CYLJSBridgeConfig.ajaxDelegateManager` follows that library's redirects: only the
          first hop and the CORS check of the answer apply there.
     [CN] 收到重定向的任务不会自己继续该跳：本请求把下一个请求保存在 `pendingHop`，通知任务不要跟随（`completionHandler(nil)`：3xx 应答、
          它的内容和旧任务的结束都被忽略），并在旧任务结束时通过与 `send` 相同的步骤发起下一跳（重新决定 Cookie 与 `Origin`；下一个 URL 是
          其他源且请求不"简单"时先预检）。因此不必关心某次结束属于哪个任务，引擎旧任务可能报告的取消错误（-999）也无害。发起下一跳之前
          与浏览器一样检查：页面没有 abort、至多 20 跳、只跟随 http(s)（重定向到 `file:` 或 `data:` 会由会话自带的加载器应答，没有任何头
          可检查）、跨源的 3xx 本身必须通过 CORS 检查（页面什么也得不到，包括目标地址）。方法遵循浏览器规则（301 / 302 的 POST 与 303 的
          非 GET / HEAD 变为 GET，请求体及其头被去掉；307 / 308 保留方法与请求体，由页面的请求体重新构建，因为流已被读取）；请求可以携带
          cookie 时保存本跳设置的 cookie（同时写入 WebView 的存储）；`Authorization` 不会被带到其他源。交给
          `CYLJSBridgeConfig.ajaxDelegateManager` 的请求由该库处理重定向：那里只适用第一跳与应答的 CORS 检查。
     */
    @objc(URLSession:task:willPerformHTTPRedirection:newRequest:completionHandler:)
    public func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse, newRequest request: URLRequest, completionHandler: @escaping (URLRequest?) -> Void) {
        if aborted || blockedByCors || pendingHop != nil {
            completionHandler(nil)
            return
        }
        hops += 1
        if hops > CYLJSBridgeXMLHttpRequest.maximumRedirects {
            refuseRedirect(statusText: "too many redirects", completionHandler: completionHandler)
            return
        }
        let nextScheme = request.url?.scheme?.lowercased()
        if nextScheme != "http" && nextScheme != "https" {
            NSLog("CYLJSBridge Warning: a redirect to a non-http URL (%@) was refused", nextScheme ?? "none")
            refuseRedirect(statusText: "blocked: redirect to a non-http URL", completionHandler: completionHandler)
            return
        }
        if pageIsHTTPS, CYLJSBridgeXMLHttpRequest.isInsecureHTTP(request.url) {
            // [EN] Same rule at each hop: a 307 that carries a body never sends it to an http address. [CN] 每一跳同一规则：带请求体的 307 绝不会把请求体发往 http 地址。
            NSLog("CYLJSBridge Warning: a redirect of an https page to an http address was blocked")
            reportFailed("blocked: an https page cannot request an http address", url: request.url)
            refuseRedirect(statusText: "blocked: an https page cannot request an http address", completionHandler: completionHandler)
            return
        }
        if isCrossOrigin(response.url),
           !CYLJSBridgeXMLHttpRequest.corsAllows(response.allHeaderFields, pageOrigin: corsOrigin, withCredentials: withCredentials) {
            NSLog("CYLJSBridge Warning: blocked by CORS: %@", response.url?.absoluteString ?? "")
            refuseRedirect(statusText: "blocked by CORS", completionHandler: completionHandler)
            return
        }
        // [EN] FIX: [164] As the Fetch standard: a redirect to an address that holds a user name or password ends in a network error when the target is
        //      another origin than the page's, or the chain has already left the page's origin (the page learns nothing of the address, and `responseURL`
        //      never shows it). A request without a page origin counts everything as same-origin. The user info is asked first: `isCrossOrigin` marks the
        //      chain, and asked first on a plain hop it would drop the cookies of the page's own 3xx answer. `isEmpty`: Foundation gives "" for `http://@b.test/`.
        // [CN] FIX: [164] 与 Fetch 标准一致：重定向到含用户名或密码的地址时，若目标与页面不同源、或链条此前已离开页面的源，则以网络错误结束
        //      （页面得不到该地址，`responseURL` 也不会显示它）。没有页面源的请求视为全部同源。先检查用户信息：`isCrossOrigin` 会给链条打标记，
        //      对普通的一跳先问它，会丢掉页面自己 3xx 应答的 cookie。`isEmpty`：Foundation 对 `http://@b.test/` 给出 ""。
        if !(request.url?.user ?? "").isEmpty || !(request.url?.password ?? "").isEmpty, isCrossOrigin(request.url) {
            NSLog("CYLJSBridge Warning: a cross-origin redirect to an address with credentials was refused")
            refuseRedirect(statusText: "blocked: redirect to an address with credentials", completionHandler: completionHandler)
            return
        }
        if sendsCookies(to: response.url) {
            copyToWebViewStore(CYLWebViewCookieManager.storeCookies(of: response))
        }
        guard let next = (request as NSURLRequest).mutableCopy() as? NSMutableURLRequest else {
            refuseRedirect(statusText: "redirect failed", completionHandler: completionHandler)
            return
        }
        // [EN] The method of the request that got the redirect (URLSession's new request already says GET after a 303 to a HEAD).
        // [CN] 收到重定向的那个请求的方法（303 后 URLSession 的新请求对 HEAD 已写成 GET）。
        let previous = self.request
        let method = (previous?.httpMethod ?? request.httpMethod ?? "GET").uppercased()
        let status = response.statusCode
        if ((status == 301 || status == 302) && method == "POST") || (status == 303 && method != "GET" && method != "HEAD") {
            next.httpMethod = "GET"
            next.httpBody = nil
            next.httpBodyStream = nil
            for name in ["Content-Type", "Content-Length", "Content-Encoding", "Content-Language", "Content-Location"] {
                next.setValue(nil, forHTTPHeaderField: name)
                pageRequestHeaders = pageRequestHeaders.filter { $0.key.caseInsensitiveCompare(name) != .orderedSame }
            }
        } else if method != "GET" && method != "HEAD" {
            // [EN] 307 / 308 (and any other method that stays): the body of the page again. The stream is set first and the body last
            //      (setting one clears the other); a streamed body (FormData) is copied unread. When nothing can be sent again the
            //      request ends with an error, never with an empty body.
            // [CN] 307 / 308（以及其他保留的方法）：重新使用页面的请求体。先设流、后设 body（设置其中一个会清除另一个）；流式请求体（FormData）
            //      复制为未读状态。没有任何内容可以重发时以错误结束，绝不发送空请求体。
            next.httpBodyStream = nil
            next.httpBody = nil
            if let body = previous?.httpBody {
                next.httpBody = body
            } else if let stream = previous?.httpBodyStream {
                guard let copy = (stream as? NSCopying)?.copy(with: nil) as? InputStream else {
                    refuseRedirect(statusText: "redirect failed: the body cannot be sent again", completionHandler: completionHandler)
                    return
                }
                next.httpBodyStream = copy
            }
        }
        if method == "HEAD" || method == "GET" { next.httpMethod = method }
        if CYLJSBridgeXMLHttpRequest.originOf(response.url) != CYLJSBridgeXMLHttpRequest.originOf(request.url) {
            // [EN] FIX: [14] A foreign origin redirects to a different origin (also back to the page's own): the origin is "null" from here on.
            // [CN] FIX: [14] 其他源重定向到另一个源（包括回到页面自己的源）：从这里起源为 "null"。
            if !CYLJSBridgeXMLHttpRequest.isSameOrigin(response.url, pageOrigin: pageOrigin) { opaqueOrigin = true }
            next.setValue(nil, forHTTPHeaderField: "Authorization")
            pageRequestHeaders = pageRequestHeaders.filter { $0.key.caseInsensitiveCompare("Authorization") != .orderedSame }
        }
        next.setValue(nil, forHTTPHeaderField: "Cookie")
        // [EN] The Referer is decided again for every target, without fragment and user info. [CN] 每个目标重新决定 Referer，不含 fragment 与用户信息。
        if let frame = refererFrame {
            next.setValue(CYLJSBridgeModuleXMLHttpRequestDispatcher.referer(claimed: refererClaim, frameURL: frame, target: next.url?.absoluteString), forHTTPHeaderField: "Referer")
        }
        prepareCookiesAndOrigin(of: next)
        pendingHop = next
        completionHandler(nil)
        // [EN] The old task does not wait for the rest of the 3xx answer (a slow or open body): `continueHop` accepts its cancel error.
        // [CN] 旧任务不再等待 3xx 应答的剩余内容（缓慢或未结束的 body）：`continueHop` 接受它的取消错误。
        task.cancel()
    }

    static let maximumRedirects = 20

    // [EN] The old task has ended: start the hop that its redirect asked for (the same steps as `send`, from the cookies on).
    // [CN] 旧任务已结束：发起它的重定向所要求的那一跳（与 `send` 相同的步骤）。
    private func continueHop() -> Bool {
        guard let next = pendingHop else {
            return false
        }
        pendingHop = nil
        if blockedByCors {
            return true
        }
        if aborted {
            // [EN] The page aborted during the hop: nothing is reported, the object is freed (`handleCompletion`). [CN] 页面在这一跳期间 abort：不上报，释放对象（`handleCompletion`）。
            handleCompletion(nil, error: NSError(domain: NSURLErrorDomain, code: NSURLErrorCancelled))
            return true
        }
        request = next
        if isCrossOrigin(next.url) {
            let method = next.httpMethod.uppercased()
            let unsafeHeaders = CYLJSBridgeXMLHttpRequest.unsafeHeaderNames(pageRequestHeaders)
            if !CYLJSBridgeXMLHttpRequest.simpleMethods.contains(method) || !unsafeHeaders.isEmpty {
                preflight(next, method: method, unsafeHeaders: unsafeHeaders)
                return true
            }
        }
        start(next)
        return true
    }

    // [EN] Ends the request with a network error at a redirect hop that must not be followed, and tells the task not to follow it.
    // [CN] 在不能跟随的重定向跳上以网络错误结束请求，并通知任务不要跟随。
    private func refuseRedirect(statusText: String, completionHandler: @escaping (URLRequest?) -> Void) {
        blockedByCors = true
        aborted = true
        returnError(0, statusText: statusText, errorType: "error")
        notifyFetchFailed()
        completionHandler(nil)
    }

    // [EN] The OPTIONS preflight of `request`; the request itself starts only when the server allows it.
    // [CN] `request` 的 OPTIONS 预检；服务端允许时才发送请求本身。
    private func preflight(_ request: NSMutableURLRequest, method: String, unsafeHeaders: [String]) {
        guard let url = request.url else {
            return
        }
        var options = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: request.timeoutInterval)
        options.httpMethod = "OPTIONS"
        // [EN] No cookies and no page headers: only what the preflight asks for.
        // [CN] 不带 Cookie 和页面的请求头：只带预检所需的内容。
        options.httpShouldHandleCookies = false
        options.setValue(requestOriginHeader, forHTTPHeaderField: "Origin")
        options.setValue(method, forHTTPHeaderField: "Access-Control-Request-Method")
        if !unsafeHeaders.isEmpty {
            options.setValue(unsafeHeaders.joined(separator: ","), forHTTPHeaderField: "Access-Control-Request-Headers")
        }
        options.setValue(request.value(forHTTPHeaderField: "User-Agent"), forHTTPHeaderField: "User-Agent")
        let finish: (URLResponse?, Error?) -> Void = { [weak self] response, error in
            guard let self = self else {
                return
            }
            self.preflightTask = nil
            self.preflightAdapter = nil
            if self.aborted {
                // [EN] The page aborted (or left) during the preflight: nothing is reported or answered, the object is freed. [CN] 页面在预检期间 abort（或离开）：不上报、不应答，只释放对象。
                self.delegate?.notifyDispatcherFetchFailed(self)
                return
            }
            if let error = error {
                // [EN] FIX: [173] Same for the preflight: the full error goes to the app's log, the page gets the fixed text. [CN] FIX: [173] 预检同样：完整错误写入 App 日志，页面得到固定文本。
                reportFailed(error.localizedDescription, url: request.url)
                self.returnError(0, statusText: CYLJSBridgeXMLHttpRequest.pageStatusText(of: error), errorType: CYLJSBridgeXMLHttpRequest.errorType(of: error))
                self.notifyFetchFailed()
                return
            }
            guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode),
                  CYLJSBridgeXMLHttpRequest.preflightAllows(http.allHeaderFields, pageOrigin: self.corsOrigin, withCredentials: self.withCredentials, method: method, unsafeHeaders: unsafeHeaders) else {
                // [EN] The address goes to the native log only (a redirect target can hold a one-time code). [CN] 地址只写入原生日志（重定向目标可能带有一次性 code）。
                NSLog("CYLJSBridge Warning: blocked by CORS preflight: %@", url.absoluteString)
                self.returnError(0, statusText: "blocked by CORS preflight", errorType: "error")
                self.notifyFetchFailed()
                return
            }
            self.start(request)
        }
        // [EN] With an engine set as `CYLJSBridgeConfig.ajaxTransport` (libcurl, Cronet) the preflight goes through it, so the mapping given to that engine applies to the OPTIONS request too; redirects are refused
        //      (an engine that follows them itself, as Cronet, cannot refuse: the answer of the final address is checked then) and no cookies are sent. Otherwise a session of its own is used.
        // [CN] 设置了 `CYLJSBridgeConfig.ajaxTransport` 的引擎（libcurl、Cronet）时，预检经它发送，因此给该引擎的映射同样适用于 OPTIONS 请求；重定向被拒绝
        //      （像 Cronet 那样自行跟随的引擎无法拒绝：此时检查最终地址的应答），且不发送 cookie。否则使用它自己的 session。
        if CYLJSBridgeConfig.ajaxDelegateManager == nil, let transport = CYLJSBridgeConfig.ajaxTransport {
            let adapter = CYLJSBridgePreflightAdapter(finish: finish)
            preflightAdapter = adapter
            let task = transport.task(with: options, callbackDelegate: adapter)
            preflightTask = task
            task.resume()
            return
        }
        let session = Self.makePreflightSession()
        let task = session.dataTask(with: options) { _, response, error in finish(response, error) }
        preflightTask = task
        session.finishTasksAndInvalidate()
        task.resume()
    }

    static let forbiddenRequestHeaders: Set<String> = [
        "accept-charset", "accept-encoding", "access-control-request-headers", "access-control-request-method", "connection", "content-length",
        "cookie", "cookie2", "date", "dnt", "expect", "host", "keep-alive", "origin", "referer", "set-cookie", "te", "trailer",
        "transfer-encoding", "upgrade", "via", "x-cylcurl-config-id",
    ]

    // [EN] What a page may set: the name must be an HTTP token (so "Cookie: sid=x; y" is no name), the value is stripped of space, tab, CR
    //      and LF at both ends (as a browser does) and is dropped when a CR, LF or NUL is left inside; then the forbidden list is checked.
    // [CN] 页面可以设置的头：名称必须是 HTTP token（因此 "Cookie: sid=x; y" 不是名称）；值先去掉两端的空格、制表符、CR、LF（与浏览器一致），
    //      中间仍有 CR、LF 或 NUL 则忽略该头；然后检查禁用列表。
    static func acceptedHeader(name: String, value: String?) -> (name: String, value: String)? {
        guard isHTTPToken(name), !isForbiddenRequestHeader(name) else { return nil }
        let stripped = (value ?? "").trimmingCharacters(in: CharacterSet(charactersIn: " \t\r\n"))
        guard !hasLineBreakOrNUL(stripped) else { return nil }
        // [EN] FIX: [167] As a browser: a method override header that names CONNECT, TRACE or TRACK is dropped (a server that honours it would run the forbidden method).
        // [CN] FIX: [167] 与浏览器一致：值含 CONNECT、TRACE、TRACK 的方法覆盖头被丢弃（遵循它的服务端会执行被禁止的方法）。
        if methodOverrideHeaderNames.contains(name.lowercased()),
           stripped.split(separator: ",").contains(where: { forbiddenMethods.contains($0.trimmingCharacters(in: .whitespaces).uppercased()) }) {
            return nil
        }
        return (name, stripped)
    }

    static let methodOverrideHeaderNames: Set<String> = ["x-http-method", "x-http-method-override", "x-method-override"]
    static let forbiddenMethods: Set<String> = ["CONNECT", "TRACE", "TRACK"]

    static func isHTTPToken(_ name: String) -> Bool {
        let allowed = CharacterSet(charactersIn: "!#$%&'*+-.^_`|~0123456789abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ")
        return !name.isEmpty && name.unicodeScalars.allSatisfy { allowed.contains($0) }
    }

    static func hasLineBreakOrNUL(_ value: String) -> Bool {
        value.unicodeScalars.contains { $0 == "\r" || $0 == "\n" || $0 == "\0" }
    }

    static func isForbiddenRequestHeader(_ name: String) -> Bool {
        let lower = name.trimmingCharacters(in: .whitespaces).lowercased()
        return forbiddenRequestHeaders.contains(lower) || lower.hasPrefix("proxy-") || lower.hasPrefix("sec-")
    }

    static let simpleMethods: Set<String> = ["GET", "HEAD", "POST"]
    static let simpleContentTypes: Set<String> = ["application/x-www-form-urlencoded", "multipart/form-data", "text/plain"]

    // [EN] An `http://` address whose host is not loopback (`localhost`, `::1`, `127.x.x.x`). [CN] 主机不是回环地址（`localhost`、`::1`、`127.x.x.x`）的 `http://` 地址。
    static func isInsecureHTTP(_ url: URL?) -> Bool {
        guard let url = url, url.scheme?.lowercased() == "http" else { return false }
        // [EN] `http:/host/x` and `http:host/x`: Foundation sees no host, URLSession still connects to one, so no host counts as not loopback. [CN] `http:/host/x` 与 `http:host/x`：Foundation 看不到主机，URLSession 仍会连接某个主机，所以没有主机按"非回环"处理。
        guard let host = url.host?.lowercased(), !host.isEmpty else { return true }
        if host == "localhost" || host == "::1" || host == "[::1]" { return false }
        let octets = host.split(separator: ".", omittingEmptySubsequences: false)
        if octets.count == 4, octets[0] == "127", octets.allSatisfy({ !$0.isEmpty && $0.count <= 3 && $0.allSatisfy(\.isNumber) }) { return false }
        return true
    }

    // [EN] "scheme://host:port" with the default port made explicit; nil for a URL without a host.
    // [CN] "scheme://host:port"，默认端口写明；没有主机的 URL 返回 nil。
    static func originOf(_ url: URL?) -> String? {
        guard let url = url, let scheme = url.scheme?.lowercased(), let host = url.host?.lowercased(), !host.isEmpty else {
            return nil
        }
        let port = url.port ?? (scheme == "http" ? 80 : (scheme == "https" ? 443 : -1))
        return "\(scheme)://\(host):\(port)"
    }

    // [EN] The origin as the `Origin` header writes it: the port only when it is not the default.
    // [CN] `Origin` 请求头的写法：端口仅在非默认时写出。
    static func originHeaderOf(_ url: URL?) -> String? {
        guard let url = url, let scheme = url.scheme?.lowercased(), let host = url.host?.lowercased(), !host.isEmpty else {
            return nil
        }
        if let port = url.port, !(scheme == "http" && port == 80), !(scheme == "https" && port == 443) {
            return "\(scheme)://\(host):\(port)"
        }
        return "\(scheme)://\(host)"
    }

    // [EN] No page origin is known: the request counts as same-origin, as before.
    // [CN] 不知道页面的源时按同源处理（与之前一致）。
    static func isSameOrigin(_ url: URL?, pageOrigin: String?) -> Bool {
        return pageOrigin == nil || originOf(url) == pageOrigin
    }

    private static func headerValues(_ name: String, in headers: [AnyHashable: Any]) -> [String] {
        var values = [String]()
        for (key, value) in headers {
            if let key = key as? String, key.caseInsensitiveCompare(name) == .orderedSame, let value = value as? String {
                values.append(value.trimmingCharacters(in: .whitespaces))
            }
        }
        return values
    }

    static let safeResponseHeaders: Set<String> = ["cache-control", "content-language", "content-length", "content-type", "expires", "last-modified", "pragma"]

    // [EN] Whether the page may read the header `name` of an answer that needed CORS: the safelisted response headers and those of
    //      `Access-Control-Expose-Headers`, where `*` counts only without credentials.
    // [CN] 页面能否读取需要 CORS 的应答中的响应头 `name`：CORS 安全名单内的响应头，以及 `Access-Control-Expose-Headers` 列出的响应头；
    //      `*` 仅在不带凭据时有效。
    static func isExposedHeader(_ name: String, in headers: [AnyHashable: Any], withCredentials: Bool) -> Bool {
        let lower = name.lowercased()
        if safeResponseHeaders.contains(lower) {
            return true
        }
        let exposed = headerValues("Access-Control-Expose-Headers", in: headers)
            .flatMap { $0.split(separator: ",") }
            .map { $0.trimmingCharacters(in: .whitespaces).lowercased() }
        return exposed.contains(lower) || (!withCredentials && exposed.contains("*"))
    }

    static func corsAllows(_ headers: [AnyHashable: Any], pageOrigin: String?, withCredentials: Bool) -> Bool {
        guard let allowed = headerValues("Access-Control-Allow-Origin", in: headers).first else {
            return false
        }
        if allowed == "*" {
            return !withCredentials
        }
        // [EN] An opaque page ("null") is allowed by the text "null", as in a browser. [CN] 不透明的页面（"null"）由文本 "null" 允许，与浏览器一致。
        if pageOrigin == "null" ? allowed != "null" : originOf(URL(string: allowed)) != pageOrigin {
            return false
        }
        return !withCredentials || headerValues("Access-Control-Allow-Credentials", in: headers).first?.lowercased() == "true"
    }

    // [EN] The lowercase names of the request's headers that are not CORS-safelisted, sorted, as a browser lists them
    //      in `Access-Control-Request-Headers`. `User-Agent` and `Referer` are set by the bridge, not the page (a page
    //      cannot set them), so they never ask for a preflight.
    // [CN] 请求头中不在 CORS 安全名单内的名称（小写、排序），与浏览器在 `Access-Control-Request-Headers` 中的写法一致。
    //      `User-Agent` 与 `Referer` 由桥设置而非页面设置（页面不能设置它们），因此不会触发预检。
    static func unsafeHeaderNames(_ headers: [String: String]) -> [String] {
        var names = Set<String>()
        for (name, value) in headers {
            let lower = name.lowercased()
            switch lower {
            case "user-agent", "referer", "cookie", "origin", "host", "content-length", "connection":
                continue
            case "accept", "accept-language", "content-language":
                if value.count > 128 {
                    names.insert(lower)
                }
            case "content-type":
                let essence = (value.components(separatedBy: ";").first ?? "").trimmingCharacters(in: .whitespaces).lowercased()
                if !simpleContentTypes.contains(essence) {
                    names.insert(lower)
                }
            default:
                names.insert(lower)
            }
        }
        return names.sorted()
    }

    // [EN] The answer of a preflight allows the origin (as `corsAllows`), the method and every header; `*` never
    //      covers `Authorization`, nor anything of a credentialed request.
    // [CN] 预检的应答允许该源（同 `corsAllows`）、该方法和每一个请求头；`*` 不包括 `Authorization`，也不适用于携带凭据的请求。
    static func preflightAllows(_ headers: [AnyHashable: Any], pageOrigin: String?, withCredentials: Bool, method: String, unsafeHeaders: [String]) -> Bool {
        if !corsAllows(headers, pageOrigin: pageOrigin, withCredentials: withCredentials) {
            return false
        }
        func list(_ name: String) -> [String] {
            return headerValues(name, in: headers).flatMap { $0.components(separatedBy: ",") }
                .map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        }
        let methods = list("Access-Control-Allow-Methods")
        if !(simpleMethods.contains(method) || methods.contains(method) || (!withCredentials && methods.contains("*"))) {
            return false
        }
        let allowedHeaders = Set(list("Access-Control-Allow-Headers").map { $0.lowercased() })
        return unsafeHeaders.allSatisfy { allowedHeaders.contains($0) || (!withCredentials && allowedHeaders.contains("*") && $0 != "authorization") }
    }

    /// [EN] The session of one CORS preflight: no cache, no cookies, and the local proxy of `CYLWebHostMapping` when it is active (a mapped name is not known to the system DNS). [CN] 一次 CORS 预检的 session：
    ///      无缓存、无 cookie，`CYLWebHostMapping` 生效时带本地代理（系统 DNS 不认识映射的域名）。
    static func makePreflightSession() -> URLSession {
        URLSession(configuration: CYLJSBridgeAjaxSessionRouter.proxied(.ephemeral), delegate: CYLJSBridgePreflightDelegate(), delegateQueue: nil)
    }

    // MARK: - util

    // [EN] In this mode the web view loads pages itself, with its own cookie store: a cookie that a native request
    //      received (a login sent by XMLHttpRequest) must be put there too, or the next page load goes out without it.
    // [CN] 此模式下页面由 WebView 自己加载，使用它自己的 cookie 存储：原生请求收到的 cookie（例如用 XMLHttpRequest
    //      发送的登录）也必须写入其中，否则下一次页面加载不会带上它。
    private func copyToWebViewStore(_ cookies: [HTTPCookie]) {
        guard !cookies.isEmpty else {
            return
        }
        DispatchQueue.main.async { [weak webView] in
            guard let store = webView?.configuration.websiteDataStore.httpCookieStore else {
                return
            }
            for cookie in cookies {
                store.setCookie(cookie, completionHandler: nil)
            }
        }
    }

    /**
     [EN] Deletes the JavaScript cache of the object `objectId` in `webView`.
     [CN] 删除 `webView` 中 id 为 `objectId` 的对象在 JavaScript 侧的缓存。
     */
    class func evaluateJSToDeleteAjaxCache(_ objectId: NSNumber, in webView: WKWebView?, frame: WKFrameInfo?, origin: String?) {
        guard let webView = webView else {
            return
        }
        guard frame != nil else {
            evaluateJSToDeleteAjaxCache(objectId, in: webView)
            return
        }
        CYLJSBridgeJSExecutor.evaluateJavaScript("window._CYLJSBridgeXHR.deleteObject(\(objectId.description))", in: webView, frame: frame, origin: origin, completionHandler: nil)
    }

    class func evaluateJSToSetAjaxProperties(_ json: [String: Any], in webView: WKWebView?, frame: WKFrameInfo?, origin: String?) {
        guard let webView = webView else {
            return
        }
        CYLJSBridgeJSExecutor.evaluateJavaScriptFunction("window._CYLJSBridgeXHR.setProperties", withJson: json, in: webView, frame: frame, origin: origin, completionHandler: nil)
    }

    @objc(evaluateJSToDeleteAjaxCache:inWebView:)
    public class func evaluateJSToDeleteAjaxCache(_ objectId: NSNumber, in webView: WKWebView?) {
        guard let webView = webView else {
            return
        }
        CYLJSBridgeJSExecutor.evaluateJavaScriptFunction("window._CYLJSBridgeXHR.deleteObject", with: objectId, in: webView, completionHandler: nil)
    }

    /**
     [EN] Sets the properties `json` on the JavaScript XMLHttpRequest object in `webView`.
     [CN] 把 `json` 中的属性设置到 `webView` 中的 JavaScript XMLHttpRequest 对象上。
     */
    @objc(evaluateJSToSetAjaxProperties:inWebView:)
    public class func evaluateJSToSetAjaxProperties(_ json: [String: Any], in webView: WKWebView?) {
        guard let webView = webView else {
            return
        }
        CYLJSBridgeJSExecutor.evaluateJavaScriptFunction("window._CYLJSBridgeXHR.setProperties", withJson: json, in: webView, completionHandler: nil)
    }
}

extension CYLJSBridgeXMLHttpRequest: CYLJSBridgeAjaxSessionTarget {}

/**
 [EN] Receives the answer of a preflight that went through the transport: the response and the end of the request, once. A redirect is refused (a preflight does not follow it).
 [CN] 接收经传输层发送的预检的应答：响应与请求结束，只一次。重定向被拒绝（预检不跟随重定向）。
 */
private final class CYLJSBridgePreflightAdapter: NSObject, CYLJSBridgeAjaxDelegate, URLSessionTaskDelegate, @unchecked Sendable {
    private let lock = NSLock()
    private var response: URLResponse?
    private var finished = false
    private let finish: (URLResponse?, Error?) -> Void

    init(finish: @escaping (URLResponse?, Error?) -> Void) {
        self.finish = finish
        super.init()
    }

    func jsBridgeAjax(_ ajax: CYLJSBridgeAjaxDelegate, didReceive response: URLResponse?) {
        lock.lock(); self.response = response; lock.unlock()
    }

    func jsBridgeAjax(_ ajax: CYLJSBridgeAjaxDelegate, didReceive data: Data) {}

    func jsBridgeAjax(_ ajax: CYLJSBridgeAjaxDelegate, didCompleteWithError error: Error?) {
        lock.lock()
        let already = finished
        finished = true
        let answer = response
        lock.unlock()
        if !already { finish(answer, error) }
    }

    @objc(URLSession:task:willPerformHTTPRedirection:newRequest:completionHandler:)
    func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse, newRequest request: URLRequest, completionHandler: @escaping (URLRequest?) -> Void) {
        completionHandler(nil)
    }
}

/**
 [EN] The delegate of a preflight session: a preflight does not follow redirects (a browser fails it), so the 3xx
 [EN] answer itself refuses the request.
 [CN] 预检 session 的代理：预检不跟随重定向（浏览器会使其失败），因此 3xx 应答本身即拒绝该请求。
 */
private final class CYLJSBridgePreflightDelegate: NSObject, URLSessionTaskDelegate {
    @objc(URLSession:task:willPerformHTTPRedirection:newRequest:completionHandler:)
    func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse, newRequest request: URLRequest, completionHandler: @escaping (URLRequest?) -> Void) {
        completionHandler(nil)
    }
}
