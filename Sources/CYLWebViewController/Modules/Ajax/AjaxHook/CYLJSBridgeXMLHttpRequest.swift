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
    private var dataTask: URLSessionDataTask?
    private var request: NSMutableURLRequest?
    // for example: gbk, gb2312, etc.
    private var responseCharset: String?
    private var receiveData: NSMutableData?

    private var headerProperties: [String: Any]?
    private var async = false
    private var aborted = false
    private var state: CYLJSBridgeXMLHttpRequestState

    private var response: URLResponse?
    private var httpResponse: HTTPURLResponse? {
        return response as? HTTPURLResponse
    }
    private var responseText: String?

    private var responseCallback: (([String: Any]?) -> Void)?

    private let lock: DispatchSemaphore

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
        self.lock = DispatchSemaphore(value: 1)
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
        CYLWebViewCookieManager.syncRequestCookie(request)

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

        receiveData = NSMutableData()
        if let manager = CYLJSBridgeConfig.ajaxDelegateManager,
           manager.responds(to: #selector(CYLJSBridgeAjaxDelegateManager.dataTask(with:callbackDelegate:))) {
            // [EN] The request itself is handed to the external network library.
            // [CN] 实际请求代理外部网络库处理
            dataTask = manager.dataTask(with: request as URLRequest, callbackDelegate: self)
        } else {
            let sessionConfiguration = URLSessionConfiguration.default
            // [EN] A weak proxy prevents a memory leak; it is not declared as a URLSessionDelegate, hence the bit
            // [EN] cast (the Objective-C code used a plain pointer cast).
            // [CN] 防止内存泄露；弱代理没有声明遵守 URLSessionDelegate，因此按位转换（Objective-C 中是指针强转）。
            let proxy = CYLJSBridgeWeakProxy(target: self)
            let session = URLSession(configuration: sessionConfiguration, delegate: unsafeBitCast(proxy, to: URLSessionDelegate.self), delegateQueue: nil)
            dataTask = session.dataTask(with: request as URLRequest)
            // [EN] One session per request: invalidate it once its task ends, or the session and its delegate leak.
            // [CN] 每个请求一个 session，任务结束后必须失效，否则 session 与其代理永远不会释放。
            session.finishTasksAndInvalidate()
        }

        dataTask?.resume()
    }

    /**
     [EN] Sets a request header.
     [CN] 设置请求头。
     */
    @objc(setRequestHeader:headerValue:)
    public func setRequestHeader(_ headerName: String, headerValue: String?) {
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

    /**
     [EN] Aborts the request unless it is done.
     [CN] 中止请求（已完成的请求除外）。
     */
    @objc(abort)
    public func abort() {
        if !aborted && state != .done {
            aborted = true
            cancelTask()
        }
    }

    private func cancelTask() {
        if dataTask != nil {
            dataTask?.cancel()
            dataTask = nil
        }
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
        receiveData?.append(data)
        returnReadySate(.loading)
    }

    // MARK: -- NSURLSessionTaskDelegate

    @objc(URLSession:task:didCompleteWithError:)
    public func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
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
        receiveData?.append(data)
        returnReadySate(.loading)
    }

    @objc(JSBridgeAjax:didCompleteWithError:)
    public func jsBridgeAjax(_ ajax: CYLJSBridgeAjaxDelegate, didCompleteWithError error: Error?) {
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
        self.response = response
        returnReadySate(.headerReceived)
    }

    private func handleCompletion(_ responseData: Data?, error: Error?) {
        if let error = error {
            #if DEBUG
            NSLog("ajax didCompleteWithError %@ %@", request?.url?.absoluteString ?? "(null)", error.localizedDescription)
            #endif
            returnError(httpResponse?.statusCode ?? 0, statusText: error.localizedDescription, errorType: CYLJSBridgeXMLHttpRequest.errorType(of: error))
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

            let responseString = NSString(data: responseData ?? Data(), encoding: stringEncoding)
            responseText = responseString as String?
            returnReadySate(.done)
            notifyFetchComplete()
        }
    }

    // MARK: - js result handle

    // [EN] The event the page gets for a failed request, as the JavaScript hook names it (`errorType` of
    //      `setProperties`; the string changes on both sides together): `timeout`, `abort`, or `error`.
    // [CN] 请求失败时页面收到的事件，名称与 JavaScript hook 一致（`setProperties` 的 `errorType`；该字符串两端需同时修改）：
    //      `timeout`、`abort` 或 `error`。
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
        var properties = [String: Any]()
        properties["id"] = objectId
        properties["readyState"] = CYLJSBridgeXMLHttpRequestState.done.rawValue
        properties["status"] = statusCode
        properties["statusText"] = statusText
        properties["errorType"] = errorType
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
            CYLJSBridgeXMLHttpRequest.evaluateJSToSetAjaxProperties(properties, in: webView)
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
        properties["readyState"] = readyState.rawValue
        properties["status"] = status
        properties["statusText"] = statusText
        properties["ajaxType"] = 1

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
            for (key, value) in httpResponse.allHeaderFields {
                let name = (key as? String)?.lowercased()
                if name != "set-cookie" && name != "set-cookie2" {
                    pageHeaders[key] = value
                }
            }
            properties["headers"] = pageHeaders
            headerProperties = properties

            // [EN] NSURLSession saves Set-Cookie late, so the next request of the JS side may miss the latest Cookie
            // [EN] and fail; the AJAX Set-Cookie is therefore synced to NSHTTPCookieStorage here.
            // [CN] 因为 NSURLSession 会延迟保存 Set-Cookie，那么会造成 JS 侧的下一次请求可能带不上最新的 Cookie 而报错，所以这里需要主动同步 AJAX Set-Cookie 到 NSHTTPCookieStorage 里
            copyToWebViewStore(CYLWebViewCookieManager.storeCookies(of: httpResponse))
        }

        if readyState == .done {
            // [EN] The status is overridden by the response headers.
            // [CN] 状态会被响应头重写
            properties["status"] = headerProperties?["status"] ?? properties["status"]
            properties["statusText"] = headerProperties?["statusText"] ?? properties["statusText"]
            properties["responseText"] = responseText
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
            CYLJSBridgeXMLHttpRequest.evaluateJSToSetAjaxProperties(properties, in: webView)
        }

        return properties
    }

    // MARK: - CYLJSBridgeModuleXMLHttpRequestDelegate [EN] Tells the ajax module dispatcher the state of this request [CN] 通知给 ajax 模块分发者，当前请求的状态

    private func notifyFetchComplete() {
        delegate?.notifyDispatcherFetchComplete(self)
    }

    private func notifyFetchFailed() {
        delegate?.notifyDispatcherFetchFailed(self)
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
     [EN] A redirect of a request that native code sends. The cookies of the hop are saved, and the `Cookie` header
     [EN] (written for the first URL) is written again for the new URL: left alone it would go to another host and
     [EN] miss the cookies that the redirect itself set.
     [CN] 原生代码所发请求的重定向。保存本跳的 cookie，并按新 URL 重写 `Cookie` 头（它原本是按第一个 URL 写入的）：
     [CN] 不处理的话，它会被发往另一个主机，并且缺少重定向本身设置的 cookie。
     */
    @objc(URLSession:task:willPerformHTTPRedirection:newRequest:completionHandler:)
    public func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse, newRequest request: URLRequest, completionHandler: @escaping (URLRequest?) -> Void) {
        copyToWebViewStore(CYLWebViewCookieManager.storeCookies(of: response))
        guard let mutableRequest = (request as NSURLRequest).mutableCopy() as? NSMutableURLRequest else {
            completionHandler(request)
            return
        }
        mutableRequest.setValue(nil, forHTTPHeaderField: "Cookie")
        CYLWebViewCookieManager.syncRequestCookie(mutableRequest)
        completionHandler(mutableRequest as URLRequest)
    }

    /**
     [EN] Deletes the JavaScript cache of the object `objectId` in `webView`.
     [CN] 删除 `webView` 中 id 为 `objectId` 的对象在 JavaScript 侧的缓存。
     */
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
