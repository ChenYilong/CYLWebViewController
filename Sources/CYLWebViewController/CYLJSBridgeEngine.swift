//
//  CYLJSBridgeEngine.swift
//  CYLJSBridge
//
//  Created by karos li on 2019/7/19.
//  Copyright © 2019 karosli. All rights reserved.
//

import Foundation
import ObjectiveC
import WebKit

private let cylJSBridgeMessageName = "CYLJSBridgeMessage"

public typealias CYLJSBridgeReadyCallback = (CYLJSBridgeEngine) -> Void

/**
 [EN] The JSBridge engine: manages the web view bridge, module registration, the JSBridge configuration and event
 dispatch in one place.
 [CN] JSBridge 引擎，统一管理 webView 桥接，模块注册，JSBridge 配置和分发事件
 */
private var cylKeptEngineKey: UInt8 = 0

@objc(CYLJSBridgeEngine)
public class CYLJSBridgeEngine: NSObject, WKScriptMessageHandler {

    /// [EN] The key under which a module finds the address of the iframe that called it; absent for the main frame. For an app's module
    ///      the value is present for every call from an iframe (`call` and `syncCall`, with and without data): the address WebKit reports for the
    ///      frame, or the text "null" when it is unknown (sandboxed, `data:`). The value never comes from the page: whatever the page sends
    ///      under this key is removed. The built-in cookie and ajax modules get the key for every frame, absent when the frame is unknown.
    ///      A synchronous call that an app forwards through the deprecated overload without a frame carries no address (as before).
    /// [CN] 模块据此 key 取得调用它的 iframe 的地址；主 frame 没有该项。对 App 自己的模块，来自 iframe 的每个调用（`call` 与 `syncCall`，
    ///      有无 data 均如此）都带有该值：WebKit 报告的 frame 地址，未知（sandbox、`data:`）时为文本 "null"。该值绝不来自页面：
    ///      页面在该 key 下发送的任何内容都会被删除。内置的 cookie 与 ajax 模块对每个 frame 都得到该 key，frame 未知时没有该项。
    ///      App 通过已弃用的重载转发、不带 frame 的同步调用没有地址（与以前相同）。
    @objc public static let frameURLKey = "cylFrameURL"

    /// [EN] The key of the calling frame's origin (`scheme://host[:port]`, "null" when it is opaque), set by `sealed(_:frame:)` from
    ///      `WKFrameInfo.securityOrigin`. It keys the Ajax requests and goes back to the page in every answer, so that a frame of
    ///      another origin neither continues nor reads a request of this frame.
    /// [CN] 调用方 frame 的源（`scheme://host[:port]`，不透明时为 "null"），由 `sealed(_:frame:)` 依据 `WKFrameInfo.securityOrigin`
    ///      设置。它用作 Ajax 请求的键，并随每个应答回到页面，使其他源的 frame 不能继续或读取本 frame 的请求。
    @objc public static let frameOriginKey = "cylFrameOrigin"

    /// [EN] The key of the calling frame itself (`WKFrameInfo`), set by `sealed(_:frame:)` and removed from anything the page sends. The answers
    ///      to the call are evaluated in this frame. [CN] 调用方 frame 本身（`WKFrameInfo`），由 `sealed(_:frame:)` 设置，页面发送的同名内容会被删除；对该调用的应答在此 frame 中执行。
    static let frameInfoKey = "cylFrameInfo"
    /// [EN] Set by `sealed` (never by the page): the frame belongs to an https page, also when it has no origin of its own (a sandboxed https frame, a `data:` frame of an https page). [CN] 由 `sealed` 设置（页面不能设置）：该 frame 属于 https 页面，即使它自己没有源（sandbox 的 https frame、https 页面中的 `data:` frame）。
    static let pageIsHTTPSKey = "cylPageIsHTTPS"

    /// [EN] Set by `sealed(_:frame:)` when the page sent no data at all; removed again before a module runs, so nil stays nil. [CN] 页面没有发送任何数据时由 `sealed(_:frame:)` 设置；模块执行前会移除，因此 nil 仍是 nil。
    static let noDataKey = "cylNoData"

    /// [EN] The modules that read the frame keys from their parameters; other modules get the page's data as it was sent. [CN] 从参数中读取 frame 键的模块；其他模块得到页面原样发送的数据。
    static let modulesReadingFrameKeys: Set<String> = ["cookie", "ajax"]

    /// [EN] The origin string of `frame`, as `location.origin` writes it ("null" when opaque). [CN] `frame` 的源字符串，写法同 `location.origin`（不透明时为 "null"）。
    static func originString(of frame: WKFrameInfo?) -> String? {
        guard let frame = frame else {
            return nil
        }
        let origin = frame.securityOrigin
        guard !origin.host.isEmpty else {
            // [EN] A page with its own scheme and no host (`myapp:///index.html`, served by the app's `WKURLSchemeHandler`) has the origin
            //      "myapp://" in the web view (`location.origin`). Sandboxed `srcdoc` and `data:` frames report an empty protocol and
            //      stay opaque; web, file, data and about pages never get this form.
            // [CN] 有自己的 scheme 且没有主机的页面（`myapp:///index.html`，由 App 的 `WKURLSchemeHandler` 提供）在 WebView 中的源是
            //      "myapp://"（`location.origin`）。sandbox 的 `srcdoc` 与 `data:` frame 的协议为空，保持不透明；
            //      web、file、data、about 页面不会得到这种形式。
            let scheme = origin.protocol.lowercased()
            if !scheme.isEmpty, !["http", "https", "file", "data", "about"].contains(scheme) {
                return "\(scheme)://"
            }
            return "null"
        }
        return "\(origin.protocol.lowercased())://\(origin.host.lowercased())" + (origin.port != 0 ? ":\(origin.port)" : "")
    }

    /// [EN] The address of `frame` as its security origin says it: the request URL when it has the same scheme and host as the origin,
    ///      else the root of the origin (`loadHTMLString`, `about:blank` and `srcdoc` frames of the same site). nil without a frame or
    ///      for an origin without a host.
    /// [CN] 按安全源给出的 `frame` 的地址：请求 URL 的 scheme 与主机和安全源相同时取请求 URL，否则取源的根地址（同站点的
    ///      `loadHTMLString`、`about:blank`、`srcdoc` frame）。没有 frame 或源没有主机时为 nil。
    static func trustedFrameURL(_ frame: WKFrameInfo?) -> String? {
        guard let frame = frame else {
            return nil
        }
        let origin = frame.securityOrigin
        // [EN] A local page (`file:`) has no host: its own address is passed on (the Ajax module keeps treating such a page as same-origin,
        //      as before: bundled local pages stay usable; the cookie module sets nothing for it). Any other origin without a host
        //      (sandboxed, `data:`) is unknown.
        // [CN] 本地页面（`file:`）没有主机：传递其自身地址（Ajax 模块仍按以前的方式把这种页面当作同源，内置本地页面可继续使用；
        //      cookie 模块不为它设置 cookie）。其他没有主机的源（sandbox、`data:`）视为未知。
        if origin.host.isEmpty {
            guard origin.protocol.lowercased() == "file" else {
                return nil
            }
            // [EN] A frame of a `file:` page that is not itself a file (`about:blank`, `srcdoc`, `blob:`) has the origin of its page: `file:///`.
            //      Sandboxed and `data:` frames report another origin and stay unknown.
            // [CN] `file:` 页面中本身不是文件的 frame（`about:blank`、`srcdoc`、`blob:`）沿用其页面的源：`file:///`。
            //      sandbox 与 `data:` frame 报告的是别的源，仍视为未知。
            if let url = frame.request.url, url.isFileURL {
                return url.absoluteString
            }
            return "file:///"
        }
        if let url = frame.request.url, url.host?.lowercased() == origin.host.lowercased(),
           url.scheme?.lowercased() == origin.protocol.lowercased() {
            return url.absoluteString
        }
        var parts = URLComponents()
        parts.scheme = origin.protocol
        parts.host = origin.host
        if origin.port != 0 {
            parts.port = origin.port
        }
        parts.path = "/"
        return parts.url?.absoluteString
    }

    /// [EN] `data` with the frame address set from WebKit's `frame` and anything the page sent under the key removed. The one place
    ///      for the asynchronous message and the synchronous (`prompt`) call.
    /// [CN] 把 `data` 中的 frame 地址设为来自 WebKit 的 `frame`，并删除页面在该 key 下发送的任何内容。异步消息与同步（`prompt`）调用共用此处。
    static func sealed(_ data: [String: Any]?, frame: WKFrameInfo?) -> [String: Any]? {
        var result = data
        result?[noDataKey] = nil
        if data == nil { result = [noDataKey: true] }
        result?[frameURLKey] = nil
        result?[frameOriginKey] = nil
        result?[frameInfoKey] = nil
        result?[pageIsHTTPSKey] = nil
        if let frame = frame, frameBelongsToHTTPSPage(frame) {
            result = result ?? [:]
            result?[pageIsHTTPSKey] = true
        }
        if let url = trustedFrameURL(frame) {
            result = result ?? [:]
            result?[frameURLKey] = url
        }
        if let frame = frame {
            result = result ?? [:]
            result?[frameInfoKey] = frame
        }
        if let origin = originString(of: frame) {
            result = result ?? [:]
            result?[frameOriginKey] = origin
        } else {
            // [EN] A call that arrived without a frame (the deprecated prompt overload) has an unknown caller: the opaque origin. A native
            //      `dispatchCall` is never sealed, so it carries neither key and keeps its old behaviour.
            // [CN] 没有 frame 的调用（已弃用的 prompt 重载）调用方未知：按不透明的源处理。原生 `dispatchCall` 不经过 sealed，
            //      因此两个 key 都没有，保持原行为。
            result = result ?? [:]
            result?[frameOriginKey] = "null"
        }
        return result
    }

    /// [EN] Whether the frame's own address is https, or (for a `data:` address only) the web view's address is: mixed content is judged by that, not by the frame's origin. A frame with no address,
    ///      `about:` (`srcdoc`) or `javascript:` is not judged by its page: WebKit lets a sandboxed `srcdoc` frame of an https page send to http. Limit: while another main frame load waits, `webView.url`
    ///      is the pending address, so a `data:` frame is judged by that one.
    /// [CN] frame 自己的地址是否为 https，或（仅当地址为 `data:`）web view 的地址是否为 https：混合内容以此判断，而不是以 frame 的源。没有地址、`about:`（`srcdoc`）或 `javascript:` 的 frame
    ///      不按其页面判断：WebKit 允许 https 页面中带 sandbox 的 `srcdoc` frame 向 http 发送。限制：另一个主框架加载在等待时，`webView.url` 是待加载的地址，`data:` frame 按它判断。
    static func frameBelongsToHTTPSPage(_ frame: WKFrameInfo) -> Bool {
        let scheme = frame.request.url?.scheme?.lowercased()
        if scheme == "https" { return true }
        if scheme == "data" { return frame.webView?.url?.scheme?.lowercased() == "https" }
        return false
    }

    /// [EN] FIX: [18] Another document replaced the page: the requests it started are cancelled (see `CYLJSBridgeModuleXMLHttpRequestDispatcher.cancelAllRequests`).
    ///      `CYLWebView` calls it from `didCommit`; an app with its own `WKWebView` calls it from `webView(_:didCommit:)` (Android: `onPageStarted`).
    /// [CN] FIX: [18] 另一个文档取代了页面：它发起的请求被取消（见 `CYLJSBridgeModuleXMLHttpRequestDispatcher.cancelAllRequests`）。
    ///      `CYLWebView` 在 `didCommit` 中调用它；使用自己 `WKWebView` 的 App 在 `webView(_:didCommit:)` 中调用（Android：`onPageStarted`）。
    @objc public func cancelAjaxRequests() {
        ajaxDispatcher?.cancelAllRequests()
    }

    var ajaxDispatcher: CYLJSBridgeModuleXMLHttpRequestDispatcher? {
        guard let meta = moduleRegister.getModuleMetaClass(byModuleName: CYLJSBridgeModuleXMLHttpRequestDispatcher.moduleName()) else { return nil }
        return moduleRegister.generateInstance(from: meta) as? CYLJSBridgeModuleXMLHttpRequestDispatcher
    }

    // [EN] The web view that belongs to the bridge.
    // [CN] 与桥接器对应的 webView
    @objc public private(set) weak var webView: WKWebView?
    // [EN] The module register.
    // [CN] 模块注册者
    @objc public private(set) lazy var moduleRegister = CYLJSBridgeModuleRegister(engine: self)
    // [EN] The message dispatcher.
    // [CN] 消息分发者
    private lazy var dispatcher = CYLJSBridgeMessageDispatcher(engine: self)
    // [EN] The jsbridge configuration.
    // [CN] jsbridge 配置
    @objc public private(set) lazy var config = CYLJSBridgeConfig(engine: self)
    // [EN] Whether the jsbridge is ready.
    // [CN] jsbridge 是否已经 ready
    @objc public var bridgeReady: Bool {
        @objc(isBridgeReady) get {
            return storedBridgeReady
        }
        set {
            storedBridgeReady = newValue
        }
    }
    private var storedBridgeReady = false
    // [EN] The jsbridge ready callback.
    // [CN] jsbridge ready callback
    @objc public var bridgeReadyCallback: CYLJSBridgeReadyCallback?

    /// [EN] `bridgeReady` for the page on screen: false again when a new document of the main frame commits (`CYLWebView` does
    ///      that), true with the first message of that page's main frame. `bridgeReady` and `bridgeReadyCallback` stay once per engine.
    /// [CN] 当前页面的 `bridgeReady`：主框架的新文档提交时重新变为 false（由 `CYLWebView` 完成），收到该页面主框架的第一条消息后为 true。
    ///      `bridgeReady` 与 `bridgeReadyCallback` 仍是每个 engine 一次。
    @objc public private(set) var isPageBridgeReady = false

    /// [EN] Called once for every page that uses the bridge (`isPageBridgeReady` becomes true). [CN] 每个使用桥的页面调用一次（`isPageBridgeReady` 变为 true）。
    @objc public var pageBridgeReadyCallback: CYLJSBridgeReadyCallback?

    private var committedDocuments = 0

    func markPageBridgeReady() {
        guard !isPageBridgeReady else { return }
        isPageBridgeReady = true
        pageBridgeReadyCallback?(self)
    }

    /// [EN] A new main frame document committed. A page that returns from the page cache does not run its scripts again, so it sends no
    ///      first message: it is asked once. A page that is still loading is left to its own first message.
    /// [CN] 主框架的新文档提交。从页面缓存返回的页面不会再次执行脚本，因此不会发送首条消息：询问它一次。仍在加载的页面由它自己的首条消息决定。
    func pageCommitted() {
        isPageBridgeReady = false
        committedDocuments += 1
        let document = committedDocuments
        webView?.evaluateJavaScript("document.readyState === 'complete' && !!window.CYLJSBridge") { [weak self] value, _ in
            guard let self, document == self.committedDocuments, value as? Bool == true else { return }
            self.markPageBridgeReady()
        }
    }

    /// [EN] The pages that may use the bridge, as origin rules: "*" (the default, every frame of every page, as before),
    ///      "https://example.com", "https://*.example.com", or a scheme alone ("https://"). A message or sync call from a
    ///      frame outside them is dropped (a sync call is answered with nil). The same rules as `allowedOriginRules` of the
    ///      Android library, so the platforms match. An app that shows pages it does not own should name its origins.
    /// [CN] 可以使用桥的页面，以来源规则表示："*"（默认，所有页面的所有 frame，与之前一致）、"https://example.com"、
    ///      "https://*.example.com"，或只有协议（"https://"）。规则之外的 frame 发来的消息会被丢弃（同步调用应答 nil）。
    ///      与 Android 库的 `allowedOriginRules` 规则相同，各平台一致。展示非自有页面的 App 应指定来源。
    @objc public var allowedOriginRules: [String] = ["*"]

    /// [EN] Whether a frame may use the bridge (`allowedOriginRules`). A call without frame information is allowed only
    ///      when the rules hold "*".
    /// [CN] frame 是否可以使用桥（`allowedOriginRules`）。没有 frame 信息的调用仅在规则含 "*" 时允许。
    @objc(isFrameAllowed:)
    public func isFrameAllowed(_ frame: WKFrameInfo?) -> Bool {
        if allowedOriginRules.contains("*") {
            return true
        }
        guard let origin = frame?.securityOrigin else {
            return false
        }
        return CYLJSBridgeOriginRules.matches(allowedOriginRules, scheme: origin.protocol, host: origin.host, port: origin.port)
    }

    deinit {
        #if DEBUG
        NSLog("CYLJSBridgeEngine dealloc")
        #endif

        // [EN] Only while no other engine has taken over the web view: the handler has one name, and removing it by name
        //      would silence the bridge of a newer engine (a second `bridge(for:)`, or a pool web view bridged again).
        //      A weak reference to this object is already nil here, so a nil `cylEngine` means nobody took over.
        // [CN] 仅在没有其他 engine 接管该 webView 时移除：handler 只有一个名字，按名字移除会让较新 engine 的桥失声
        //      （第二次 `bridge(for:)`，或再次被桥接的复用池 webView）。指向本对象的弱引用此时已为 nil，
        //      所以 `cylEngine` 为 nil 表示没有其他 engine。
        // [EN] The last reference can be dropped on a module queue (a block that captured the engine); WebKit objects
        //      are for the main thread, so the removal goes there.
        // [CN] 最后一个引用可能在模块队列上释放（捕获了 engine 的 block）；WebKit 对象只能在主线程使用，因此移除操作切到主线程。
        let webView = self.webView
        let remove = {
            if webView?.cylEngine == nil {
                webView?.configuration.userContentController.removeScriptMessageHandler(forName: cylJSBridgeMessageName)
            }
        }
        if Thread.isMainThread {
            remove()
        } else {
            DispatchQueue.main.async(execute: remove)
        }
    }

    /**
     [EN] Creates a bridge for the web view.
     [CN] 为 webView 创建一个桥接

     - Parameter webView: webView
     - Returns: [EN] a bridge instance [CN] 返回一个桥接实例
     */
    @objc(bridgeForWebView:)
    public class func bridge(for webView: WKWebView) -> CYLJSBridgeEngine {
        // [EN] A second bridge on the same web view would inject the script again (XHR, fetch and document.cookie hooked
        //      twice): the engine that is already there is returned.
        // [CN] 在同一个 webView 上再桥接一次会重复注入脚本（XHR、fetch、document.cookie 被 hook 两次）：返回已有的 engine。
        if let existing = webView.cylEngine {
            return existing
        }
        let bridge = self.init(webView: webView)
        webView.cylEngine = bridge
        return bridge
    }

    /**
     [EN] The Ajax hook in one call: bridges the web view (the hook script is added at document start, in all frames)
     [EN] and turns the hook on. Call it on the main thread before the first load. The page rules
     [EN] (`CYLJSBridgeConfig.ajaxHookIncludedPageRules` / `ajaxHookExcludedPageRules`, default: every page) still apply.
     [CN] 一次调用启用 Ajax hook：桥接 webView（hook 脚本在文档开始时注入所有 frame）并开启 hook。
     [CN] 在首次加载前于主线程调用。页面规则（默认所有页面）仍然生效。
     */
    @objc(injectAjaxHookIntoWebView:)
    @discardableResult
    public class func injectAjaxHook(into webView: WKWebView) -> CYLJSBridgeEngine {
        let engine = bridge(for: webView)
        engine.config.enableAjaxHook = true
        // [EN] The web view holds its engine weakly (`cylEngine`); this call keeps it, so the result may be ignored.
        //      The engine holds the web view weakly, so there is no retain cycle.
        // [CN] webView 弱引用 engine（`cylEngine`）；本调用持有它，因此返回值可以忽略。engine 弱引用 webView，不会循环引用。
        objc_setAssociatedObject(webView, &cylKeptEngineKey, engine, .OBJC_ASSOCIATION_RETAIN_NONATOMIC)
        return engine
    }

    /**
     [EN] Dispatches an event to H5.
     [CN] 分发一个事件到 H5

     - Parameter eventName: [EN] the event name [CN] 事件名称
     - Parameter data: [EN] the data [CN] 数据
     */
    @objc(dispatchEvent:data:)
    public func dispatchEvent(_ eventName: String, data: [String: Any]?) {
        dispatcher.dispatchEventMessage(eventName, data: data)
    }

    /**
     [EN] Dispatches a call. The call can come from H5 or from the native side.

     Discussion:
     If you use your own WKWebView instead of CYLWebView and still want to handle synchronous JSBridge calls, handle
     them as below.

     func webView(_ webView: WKWebView, runJavaScriptTextInputPanelWithPrompt prompt: String, defaultText: String?, initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping (String?) -> Void) {
         // [EN] Handle the synchronous call coming from CYLJSBridge
         // [CN] 处理来自 CYLJSBridge 的同步调用
         if webView.cylHandleSyncCall(withPrompt: prompt, defaultText: defaultText, initiatedBy: frame, completionHandler: completionHandler) {
             return
         }
     }

     [CN] 分发一个调用。这个分发可以是来自 H5，也可以是来自 Native。

     讨论：
     如果使用的不是 CYLWebView 而且自定义的 WKWebView，而又想要处理同步 JSBridge 调用，可以按上面方式来处理 JSBridge 同步调用。

     - Parameter module: [EN] the module name [CN] 模块名
     - Parameter method: [EN] the method name [CN] 方法名
     - Parameter data: [EN] the data [CN] 数据
     - Parameter callback: [EN] the callback [CN] 回调
     */
    @objc(dispatchCall:method:data:callback:)
    public func dispatchCall(_ module: String?, method: String?, data: [String: Any]?, callback: (([String: Any]?) -> Void)?) {
        let message = CYLJSBridgeMessage()
        message.module = module
        message.method = method
        message.data = data
        message.callback = callback

        dispatcher.dispatchCallbackMessage(message)
    }

    required init(webView: WKWebView) {
        self.webView = webView
        super.init()
        commonInit()
        setup()
    }

    private func commonInit() {
        _ = moduleRegister
        _ = dispatcher
        // [EN] Records the outside configuration.
        // [CN] 用于记录外部配置
        _ = config
    }

    // MARK: - [EN] setup [CN] 安装

    private func setup() {
        setupJSBridge()
        setupDefaultModuleRegister()
    }

    private func setupJSBridge() {
        // [EN] Objective-C created a `WKUserContentController` here when the configuration had none; in Swift
        //      `userContentController` is never nil, so there is nothing to create.
        // [CN] Objective-C 在 configuration 没有 `WKUserContentController` 时会在此创建；Swift 中
        //      `userContentController` 不会为 nil，无需创建。
        guard let userContentController = webView?.configuration.userContentController else {
            return
        }

        let bridgeJSName = "CYLJSBridgeAJAXHook"

        var bridgeJSString = ""
        if let url = Bundle.module.url(forResource: bridgeJSName, withExtension: "js"),
           let string = try? String(contentsOf: url, encoding: .utf8) {
            bridgeJSString = string
        } else {
            // [EN] Without the script there is no bridge and nothing else to do: say so (the resource list of Package.swift
            //      and the file names drifted apart).
            // [CN] 没有脚本就没有桥，也无法继续：明确报错（Package.swift 的资源列表与文件名不一致）。
            NSLog("CYLJSBridge Error: the script %@.js is not in the package resources", bridgeJSName)
            assertionFailure("CYLJSBridge: \(bridgeJSName).js is missing from the package resources")
        }
        let userScript = WKUserScript(source: bridgeJSString, injectionTime: .atDocumentStart, forMainFrameOnly: false)
        userContentController.removeScriptMessageHandler(forName: cylJSBridgeMessageName)
        userContentController.addUserScript(userScript)
        // [EN] Prevents a memory leak.
        // [CN] 防止内存泄露
        userContentController.add(CYLJSBridgeWeakScriptMessageDelegate(delegate: self), name: cylJSBridgeMessageName)
    }

    private func setupDefaultModuleRegister() {
        moduleRegister.registerModuleClass(CYLJSBridgeModuleXMLHttpRequestDispatcher.self)
        moduleRegister.registerModuleClass(CYLJSBridgeModuleCookie.self)
    }

    // MARK: - WKScriptMessageHandler

    public func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        if message.name == cylJSBridgeMessageName {
            guard isFrameAllowed(message.frameInfo) else {
                NSLog("CYLJSBridge Warning: a message from a frame outside allowedOriginRules was dropped")
                return
            }
            var messageJson = message.body as? [String: Any] ?? [:]
            // [EN] The address of the frame that sent the message, from WebKit (a page cannot set it): the cookie and Ajax modules
            //      take the caller's origin from it, for the main frame too.
            // [CN] 发送消息的 frame 的地址，来自 WebKit（页面无法伪造）：cookie 与 Ajax 模块据此取得调用方的源，主 frame 也一样。
            if message.frameInfo.isMainFrame { markPageBridgeReady() }
            messageJson["data"] = CYLJSBridgeEngine.sealed(messageJson["data"] as? [String: Any], frame: message.frameInfo)
            let messageInstance = dispatcher.convertMessage(fromMessageJson: messageJson)
            dispatcher.dispatchPageMessage(messageInstance)
        }
    }
}
