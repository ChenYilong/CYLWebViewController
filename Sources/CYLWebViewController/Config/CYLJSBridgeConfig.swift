//
//  CYLJSBridgeConfig.swift
//  CYLJSBridge
//
//  Created by karos li on 2019/7/25.
//  Copyright © 2019 karosli. All rights reserved.
//

import Foundation
import WebKit

// [EN] Objective-C kept the manager in a strong static variable (the property was only declared `weak`); the same
//      strong reference is kept here.
// [CN] Objective-C 用强引用的静态变量保存 manager（属性只是声明为 `weak`）；这里保持同样的强引用。
private var globalAjaxDelegateManager: CYLJSBridgeAjaxDelegateManager?
// [EN] The manager is read on the URL loading threads and set by the app on any thread.
// [CN] manager 在 URL 加载线程上读取，App 可能在任意线程设置。
private let globalAjaxDelegateManagerLock = NSLock()
private var globalAjaxHookEventHandler: ((CYLJSBridgeAjaxHookEvent, [String: Any]) -> Void)?

// [EN] The http / https registration with WebKit is process-wide, while `enableAjaxHook` belongs to one engine: count
//      the configs that have it on, and unregister only when none has.
// [CN] 向 WebKit 注册 http / https 是进程级的，而 `enableAjaxHook` 属于单个 engine：记录开启它的 config 数量，
//      只有全部关闭时才取消注册。
private var ajaxHookEnabledCount = 0
private var ajaxHookPauseCount = 0
private let ajaxHookCountLock = NSLock()

// [EN] http / https are registered for the whole process (WebKit has no registration per web view): while at least one
//      engine has the hook on and nobody asked for a pause.
// [CN] http / https 的注册作用于整个进程（WebKit 没有按 WebView 注册的方式）：至少一个 engine 开启 hook 且没有暂停请求时才注册。
private func cylUpdateAjaxHookSchemes() {
    guard CYLJSBridgeEngine.ajaxHookMode == .protocolHook else {
        return
    }
    ajaxHookCountLock.lock()
    let wanted = ajaxHookEnabledCount > 0 && ajaxHookPauseCount == 0
    ajaxHookCountLock.unlock()
    if wanted {
        URLProtocol.cylRegisterScheme("https")
        URLProtocol.cylRegisterScheme("http")
    } else {
        URLProtocol.cylUnregisterScheme("https")
        URLProtocol.cylUnregisterScheme("http")
    }
}

/**
 [EN] What the Ajax hook reports to `CYLJSBridgeConfig.ajaxHookEventHandler`.
 [CN] Ajax hook 向 `CYLJSBridgeConfig.ajaxHookEventHandler` 上报的事件。
 */
@objc public enum CYLJSBridgeAjaxHookEvent: Int {
    /// [EN] A request with a request id reached the app and no body was cached for it (info: "url", "method").
    /// [CN] 带请求 id 的请求到达 App，但没有为它缓存的 body（info："url"、"method"）。
    case bodyMissing
    /// [EN] A cached body was dropped by the age or count limit before its request came (info: "requestId").
    /// [CN] 缓存的 body 在请求到来前因时间或数量上限被丢弃（info："requestId"）。
    case bodyDropped
    /// [EN] A body larger than `ajaxHookBodySizeReportThreshold` was cached (info: "requestId", "url", "size").
    /// [CN] 缓存了超过 `ajaxHookBodySizeReportThreshold` 的 body（info："requestId"、"url"、"size"）。
    case bodyOverThreshold
    /// [EN] An intercepted request ended with an error (info: "url", "error").
    /// [CN] 被拦截的请求以错误结束（info："url"、"error"）。
    case requestFailed
    /// [EN] A page turned the hook of its web view off or on (info: "enabled", "url").
    /// [CN] 页面关闭或开启了所在 WebView 的 hook（info："enabled"、"url"）。
    case pageSwitchedHook
}

/**
 [EN] Configures the behaviour of the JSBridge; manages the JSBridge configuration of the native side and the H5 side
 in one place.
 [CN] 配置 JSBridge 的行为，统一管理 Native 和 H5 侧对 JSBridge 的配置。
 */
@objc(CYLJSBridgeConfig)
public class CYLJSBridgeConfig: NSObject {

    private weak var engine: CYLJSBridgeEngine?
    private var storedEnableAjaxHook = false
    // [EN] A page of this web view turned the hook off (`window.CYLJSBridgeConfig.enableAjaxHook(0)`).
    // [CN] 本 WebView 中的页面关闭了 hook（`window.CYLJSBridgeConfig.enableAjaxHook(0)`）。
    private var pageTurnedAjaxHookOff = false
    // [EN] The page shown now is outside `ajaxHookIncludedPageRules` or inside `ajaxHookExcludedPageRules`.
    // [CN] 当前页面不在 `ajaxHookIncludedPageRules` 之内，或在 `ajaxHookExcludedPageRules` 之内。
    private var ajaxHookExcludedForPage = false
    private var cookieHookExcludedForPage = false
    private var storedAjaxHookActive = false
    // [EN] Whether this config is counted in `ajaxHookEnabledCount`.
    // [CN] 该 config 是否计入 `ajaxHookEnabledCount`。
    private var countedInAjaxHook = false
    private var storedEnableCookieSetHook = true
    private var storedEnableCookieGetHook = true

    @objc(initWithEngine:)
    public init(engine: CYLJSBridgeEngine) {
        self.engine = engine
        super.init()
    }

    deinit {
        ajaxHookCountLock.lock()
        let counted = countedInAjaxHook
        if counted {
            ajaxHookEnabledCount -= 1
        }
        ajaxHookCountLock.unlock()
        // [EN] A released config no longer counts. When it was the last hooked one, nothing is left that restores
        //      bodies, so the schemes go too (before, they stayed registered and every later page lost its bodies).
        // [CN] 释放的 config 不再计数。若它是最后一个开启 hook 的，已没有恢复 body 的一方，注册也随之取消
        //      （此前注册会保留，之后的每个页面都会丢失 body）。
        if counted {
            cylUpdateAjaxHookSchemes()
        }
    }

    /**
     [EN] Pages that must not be hooked. The registration of http / https is for the whole process, so while a hooked
     [EN] web view is alive, the requests of every other web view pass the app too, and those pages have no script
     [EN] that keeps the body: their POST bodies would be lost. Call this when such a page comes to the front (a plain
     [EN] `WKWebView`, a web view of another SDK) and `resumeAjaxHookInterception()` when it leaves; calls are counted.
     [EN] While paused, a hooked web view behind it also loads without interception: a request it sends in that time
     [EN] goes out without its body.
     [EN] A `CYLWebView` whose hook is off does both calls itself while it is in a window
     [EN] (`pausesAjaxHookForShownUnhookedWebView`).

     [CN] 不应被 hook 的页面。http / https 的注册作用于整个进程，因此只要有一个被 hook 的 WebView 存活，其他所有 WebView
     [CN] 的请求也会经过 App，而这些页面没有保留 body 的脚本：它们的 POST body 会丢失。这类页面（普通 `WKWebView`、
     [CN] 其他 SDK 的 WebView）来到前台时调用本方法，离开时调用 `resumeAjaxHookInterception()`；调用按次数计。
     [CN] 暂停期间，位于其后的被 hook 的 WebView 也不经过拦截：它在此期间发出的请求不带 body。
     [CN] hook 关闭的 `CYLWebView` 在 window 中显示期间会自动完成这两次调用（`pausesAjaxHookForShownUnhookedWebView`）。
     */
    @objc public class func pauseAjaxHookInterception() {
        ajaxHookCountLock.lock()
        ajaxHookPauseCount += 1
        ajaxHookCountLock.unlock()
        cylUpdateAjaxHookSchemes()
    }

    /// [EN] Ends one `pauseAjaxHookInterception()`. [CN] 结束一次 `pauseAjaxHookInterception()`。
    @objc public class func resumeAjaxHookInterception() {
        ajaxHookCountLock.lock()
        if ajaxHookPauseCount > 0 {
            ajaxHookPauseCount -= 1
        }
        ajaxHookCountLock.unlock()
        cylUpdateAjaxHookSchemes()
    }

    /// [EN] Whether a `CYLWebView` whose hook is off pauses the interception while it is in a window. Default true.
    /// [CN] hook 关闭的 `CYLWebView` 在 window 中显示期间是否暂停拦截。默认 true。
    @objc public static var pausesAjaxHookForShownUnhookedWebView: Bool = true

    // MARK: - [EN] records the outside settings [CN] 用于记录外部设置

    /**
     [EN] Whether the ajax hook is on. Off by default.

     Discussion:
     1. When the ajax hook has to be turned off, also unregister http/https from WKWebView, so that a serious
        incompatibility caused by the ajax hook in some scenario is avoided.
     2. A blacklist is worth considering: the server sends a blacklist that turns this switch off for some pages.
        Better to give up offline package support than to leave a page unusable.

     [CN] 是否开启 ajax hook，默认是不开启的

     讨论：
     1、当需要关闭 ajax hook 时，建议联动取消 WKWebView 对 http/https 的注册，这样可以避免有些场景下 ajax hook 引起了严重不兼容的问题。
     2、同时建议可以考虑建立黑名单机制，让服务器端下发黑名单对部分页面关闭该开关，宁可关闭对离线包的支持，也不能让这个页面不可用。
     */
    @objc public var enableAjaxHook: Bool {
        @objc(isEnableAjaxHook) get {
            return storedEnableAjaxHook
        }
        set {
            storedEnableAjaxHook = newValue
            // [EN] The app's value replaces a switch-off made by a page. [CN] App 设置的值会取代页面所做的关闭。
            pageTurnedAjaxHookOff = false
            applyAjaxHookState()
        }
    }

    /// [EN] Whether the hook works for the page shown now: `enableAjaxHook` is on, no page turned it off, and the
    /// [EN] page is not excluded by the page rules.
    /// [CN] hook 对当前页面是否生效：`enableAjaxHook` 开启、没有页面将其关闭、且页面未被页面规则排除。
    @objc public var isAjaxHookActive: Bool {
        return storedAjaxHookActive
    }

    private func applyAjaxHookState() {
        let wasActive = storedAjaxHookActive
        let active = storedEnableAjaxHook && !pageTurnedAjaxHookOff && !ajaxHookExcludedForPage
        storedAjaxHookActive = active
        ajaxHookCountLock.lock()
        if active && !countedInAjaxHook {
            ajaxHookEnabledCount += 1
            countedInAjaxHook = true
        } else if !active && countedInAjaxHook {
            ajaxHookEnabledCount -= 1
            countedInAjaxHook = false
        }
        ajaxHookCountLock.unlock()
        // [EN] Another engine may still have the hook on: the schemes then stay, or its bodies would be lost.
        // [CN] 可能仍有其他 engine 开启 hook：此时保留注册，否则它的 body 会丢失。
        cylUpdateAjaxHookSchemes()
        (engine?.webView as? CYLWebView)?.cylUpdateAjaxHookPause()
        // [EN] While the hook was on, the cookies of this web view's requests were kept in NSHTTPCookieStorage
        //      only. From now on WebKit loads with its own store, so they are copied there once (asynchronous: a
        //      page that is loaded at once may still miss them).
        // [CN] hook 开启期间，本 WebView 请求的 cookie 只保存在 NSHTTPCookieStorage。此后由 WebKit 用自己的存储加载，
        //      因此在此处复制一次（异步：立即加载的页面仍可能拿不到）。
        if wasActive && !active && CYLJSBridgeEngine.ajaxHookMode == .protocolHook, let webView = engine?.webView {
            CYLWebViewCookieManager.copyNSHTTPCookieStorageToWKHTTPCookieStore(forWebViewOniOS11: webView, withCompletion: nil)
        }
        // [EN] The second argument tells the page script that the value comes from the app (a call made by the page
        //      has one argument and is sent to the app first, see `pageRequestedAjaxHook`).
        // [CN] 第二个参数告诉页面脚本该值来自 App（页面自己的调用只有一个参数，会先发给 App，见 `pageRequestedAjaxHook`）。
        let script = "window.CYLJSBridgeConfig.enableAjaxHook(\(active ? 1 : 0), 1)"
        evaluateConfigScript(script, key: "ajaxHook")
    }

    /**
     [EN] The page asked for the hook to be turned off or on again (`window.CYLJSBridgeConfig.enableAjaxHook(0 / 1)`
     [EN] called by the page, the "fallback plan 1" of the Ajax hook notes). Off: this web view is no longer
     [EN] intercepted, until the page turns it on again or the app sets `enableAjaxHook`; the page keeps its hook
     [EN] until this method has answered, so a request sent in between keeps its body. On: only gives back what the
     [EN] page turned off; a page cannot turn on a hook that the app has off. Main thread.
     [CN] 页面要求关闭或重新开启 hook（页面调用 `window.CYLJSBridgeConfig.enableAjaxHook(0 / 1)`，即 Ajax hook 笔记中的
     [CN] “兜底方案一”）。关闭：本 WebView 不再被拦截，直到页面重新开启或 App 设置 `enableAjaxHook`；在本方法应答之前
     [CN] 页面仍保持 hook，因此期间发出的请求仍保留 body。开启：只能恢复页面自己关闭的 hook；App 关闭的 hook
     [CN] 页面无法开启。主线程调用。
     */
    @objc(pageRequestedAjaxHook:)
    public func pageRequestedAjaxHook(_ enable: Bool) {
        let report = { [weak self] in
            guard let self = self else {
                return
            }
            CYLJSBridgeConfig.reportAjaxHookEvent(.pageSwitchedHook, info: ["enabled": self.storedAjaxHookActive,
                                                                           "url": self.engine?.webView?.url?.absoluteString ?? ""])
        }
        if enable || !storedAjaxHookActive || CYLJSBridgeEngine.ajaxHookMode != .protocolHook {
            pageTurnedAjaxHookOff = !enable
            applyAjaxHookState()
            report()
            return
        }
        // [EN] Off, in two steps. First the page stops hooking new requests. A request whose body it has already
        //      handed over is still on its way and carries a request id in its URL: the interception ends only when
        //      those bodies have been taken (or after two seconds), so no such request reaches a server with the id
        //      and without passing the app.
        // [CN] 关闭分两步。先让页面不再 hook 新的请求。已交出 body 的请求仍在途中，其 URL 带有请求 id：等这些 body 被取走
        //      （或两秒之后）才结束拦截，这样不会有带着 id、又未经过 App 的请求到达服务端。
        let deadline = Date(timeIntervalSinceNow: 2)
        let finish: () -> Void = { [weak self] in
            guard let self = self else {
                return
            }
            self.pageTurnedAjaxHookOff = true
            self.applyAjaxHookState()
            report()
        }
        func waitForBodies() {
            if CYLJSBridgeXMLBodyCacheRequest.cachedBodyCount == 0 || deadline.timeIntervalSinceNow <= 0 {
                finish()
            } else {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { waitForBodies() }
            }
        }
        guard let webView = engine?.webView else {
            finish()
            return
        }
        CYLJSBridgeJSExecutor.evaluateJavaScript("window.CYLJSBridgeConfig.enableAjaxHook(0, 1)", in: webView) { _, _ in
            DispatchQueue.main.async { waitForBodies() }
        }
    }

    // MARK: - [EN] page rules [CN] 页面规则

    /// [EN] The pages the Ajax hook works for, as origin rules ("*", "https://example.com", "https://*.example.com",
    /// [EN] "https://": the syntax of `allowedOriginRules`). Default ["*"]. Together with
    /// [EN] `ajaxHookExcludedPageRules` this is the white list / black list of the Ajax hook notes; an app can set
    /// [EN] both from a list its server sends. They are read when a `CYLWebView` starts a main frame navigation (other
    /// [EN] web views: call `applyPageRules(forPageURL:)` from `decidePolicyFor navigationAction`).
    /// [CN] Ajax hook 生效的页面，以来源规则表示（"*"、"https://example.com"、"https://*.example.com"、"https://"：
    /// [CN] 与 `allowedOriginRules` 语法相同）。默认 ["*"]。它与 `ajaxHookExcludedPageRules` 即 Ajax hook 笔记中的
    /// [CN] 白名单 / 黑名单；App 可以用服务端下发的名单设置二者。`CYLWebView` 开始主 frame 导航时读取
    /// [CN] （其他 WebView：在 `decidePolicyFor navigationAction` 中调用 `applyPageRules(forPageURL:)`）。
    @objc public static var ajaxHookIncludedPageRules: [String] = ["*"]

    /// [EN] The pages the Ajax hook is off for, whatever `ajaxHookIncludedPageRules` says. Default empty.
    /// [CN] 无论 `ajaxHookIncludedPageRules` 如何，Ajax hook 都关闭的页面。默认为空。
    @objc public static var ajaxHookExcludedPageRules: [String] = []

    /// [EN] The pages whose `document.cookie` is not hooked (third-party pages that must not read or write the app's
    /// [EN] cookie store). Default empty. The cookies of these hosts are also left out when the web view's cookies
    /// [EN] are copied to `HTTPCookieStorage`.
    /// [CN] 不 hook `document.cookie` 的页面（不应读写 App cookie 存储的第三方页面）。默认为空。
    /// [CN] 把 WebView 的 cookie 复制到 `HTTPCookieStorage` 时，这些主机的 cookie 也会被跳过。
    @objc public static var cookieHookExcludedPageRules: [String] = []

    /// [EN] Applies the page rules for the page that is about to be shown. `CYLWebView` calls it for every main frame
    /// [EN] navigation.
    /// [CN] 为即将展示的页面应用页面规则。`CYLWebView` 在每次主 frame 导航时调用。
    @objc(applyPageRulesForPageURL:)
    public func applyPageRules(forPageURL url: URL?) {
        func matches(_ rules: [String]) -> Bool {
            guard let url = url, let scheme = url.scheme, let host = url.host else {
                return rules.contains("*")
            }
            return CYLJSBridgeOriginRules.matches(rules, scheme: scheme, host: host, port: url.port ?? 0)
        }
        let ajaxExcluded = !matches(CYLJSBridgeConfig.ajaxHookIncludedPageRules) || (!CYLJSBridgeConfig.ajaxHookExcludedPageRules.isEmpty && matches(CYLJSBridgeConfig.ajaxHookExcludedPageRules))
        let cookieExcluded = !CYLJSBridgeConfig.cookieHookExcludedPageRules.isEmpty && matches(CYLJSBridgeConfig.cookieHookExcludedPageRules)
        if ajaxExcluded != ajaxHookExcludedForPage {
            ajaxHookExcludedForPage = ajaxExcluded
            applyAjaxHookState()
        }
        if cookieExcluded != cookieHookExcludedForPage {
            cookieHookExcludedForPage = cookieExcluded
            applyCookieHookState()
        }
    }

    private func applyCookieHookState() {
        let set = storedEnableCookieSetHook && !cookieHookExcludedForPage
        let get = storedEnableCookieGetHook && !cookieHookExcludedForPage
        evaluateConfigScript("window.CYLJSBridgeConfig.enableCookieSetHook(\(set ? 1 : 0))", key: "cookieSetHook")
        evaluateConfigScript("window.CYLJSBridgeConfig.enableCookieGetHook(\(get ? 1 : 0))", key: "cookieGetHook")
    }

    // MARK: - [EN] reporting [CN] 上报

    /**
     [EN] Receives what the Ajax hook reports (the "exception report / tracking" of the Ajax hook notes): a request
     [EN] without its cached body, a body dropped by a limit, a body over the size threshold, a failed request, a
     [EN] switch made by a page. Called on the thread where the event happens; keep it short. Default nil.
     [CN] 接收 Ajax hook 的上报（Ajax hook 笔记中的“异常上报 / 埋点”）：缺少缓存 body 的请求、因上限被丢弃的 body、
     [CN] 超过大小阈值的 body、失败的请求、页面所做的开关。在事件发生的线程上调用，应尽快返回。默认 nil。
     */
    @objc public class var ajaxHookEventHandler: ((CYLJSBridgeAjaxHookEvent, [String: Any]) -> Void)? {
        get {
            globalAjaxDelegateManagerLock.lock()
            defer { globalAjaxDelegateManagerLock.unlock() }
            return globalAjaxHookEventHandler
        }
        set {
            globalAjaxDelegateManagerLock.lock()
            globalAjaxHookEventHandler = newValue
            globalAjaxDelegateManagerLock.unlock()
        }
    }

    /// [EN] A cached body larger than this many bytes (of its JSON form) is reported as `.bodyOverThreshold`. An app
    /// [EN] can change it at run time (for example from a value its server sends). Default 1 MB; 0 turns it off.
    /// [CN] 缓存的 body（按其 JSON 形式）超过该字节数时以 `.bodyOverThreshold` 上报。App 可在运行期修改
    /// [CN] （例如使用服务端下发的值）。默认 1 MB；0 表示关闭。
    @objc public static var ajaxHookBodySizeReportThreshold: Int = 1024 * 1024

    /// [EN] Whether an intercepted request gets its `Cookie` header from `HTTPCookieStorage` and its response cookies
    /// [EN] are stored there at once (the dashed "read / store cookie" boxes of the notes' flow chart). Default true.
    /// [EN] With false the app's store takes no part: the request goes out with the header WebKit gave it, and its
    /// [EN] response cookies are not stored there.
    /// [CN] 被拦截的请求是否从 `HTTPCookieStorage` 取得 `Cookie` 头、响应 cookie 是否立即存入其中
    /// [CN] （笔记流程图中虚线的“取 / 存 cookie”）。默认 true。为 false 时 App 的存储不参与：请求带着 WebKit 给出的
    /// [CN] 请求头发出，响应 cookie 也不会存入其中。
    /// [EN] It covers the requests the library sends itself (those with a request id: a body, or an absolute
    /// [EN] address). A request without an id is loaded by the app process's default loader, which uses
    /// [EN] `HTTPCookieStorage` in every case.
    /// [CN] 只作用于本库自己发出的请求（带请求 id：有 body 或使用绝对地址）。没有 id 的请求由 App 进程的默认加载器加载，
    /// [CN] 它在任何情况下都使用 `HTTPCookieStorage`。
    @objc public static var syncsCookiesForInterceptedRequests: Bool = true

    /// [EN] How many connections to one host the intercepted requests of all web views use together. Default 6, the
    /// [EN] number WebKit itself uses for HTTP/1.1. Read once, when the first request is intercepted.
    /// [CN] 所有 WebView 被拦截的请求对同一主机合计使用的连接数。默认 6，与 WebKit 自身对 HTTP/1.1 的取值相同。
    /// [CN] 只在拦截第一个请求时读取一次。
    @objc public static var maximumConnectionsPerHost: Int = 6

    /**
     [EN] Called once with the configuration of the shared `URLSession` that sends the intercepted requests, before
     [EN] that session is made (at the first intercepted request, after `maximumConnectionsPerHost` is set). The app
     [EN] adjusts it here (protocol classes, timeouts). Cronet cannot be installed into a session configuration any more
     [EN] (CYLCURLNetworking removed `install(into:)`); for HTTPDNS of web pages use `CYLWebHostMapping`.
     [EN] Unlike `ajaxDelegateManager`, the requests stay on the built-in path, so its redirect handling (issue #66),
     [EN] cookie sync and connection limit still apply. Set it before the first intercepted request; a later change is
     [EN] not read. Not used for requests handed to `ajaxDelegateManager`. Default nil.
     [CN] 以发送被拦截请求的共享 `URLSession` 的配置调用一次，时机在该 session 创建之前（拦截第一个请求时，设置
     [CN] `maximumConnectionsPerHost` 之后）。App 在这里调整它（协议类、超时）。Cronet 已不能装入 session 配置
     [CN]（CYLCURLNetworking 删除了 `install(into:)`）；网页的 HTTPDNS 请用 `CYLWebHostMapping`。
     [CN] 与 `ajaxDelegateManager` 不同，请求仍走内置路径，其重定向处理（issue #66）、Cookie 同步与连接数上限仍然生效。
     [CN] 需在拦截第一个请求之前设置，之后的修改不会被读取。交给 `ajaxDelegateManager` 的请求不使用它。默认 nil。
     */
    @objc public static var sessionConfigurationHandler: ((URLSessionConfiguration) -> Void)?

    /**
     [EN] The network stack that sends the intercepted requests instead of the built-in `URLSession` (for example Cronet,
          `CYLJSBridgeCronet.install()`). Checked after `ajaxDelegateManager`. Default nil: the built-in path.
     [CN] 代替内置 `URLSession` 发送被拦截请求的网络栈（例如 Cronet，`CYLJSBridgeCronet.install()`）。在
          `ajaxDelegateManager` 之后检查。默认 nil：内置路径。
     */
    public static var ajaxTransport: CYLJSBridgeAjaxTransport?

    static func reportAjaxHookEvent(_ event: CYLJSBridgeAjaxHookEvent, info: [String: Any]) {
        ajaxHookEventHandler?(event, info)
    }

    /**
     [EN] Whether the cookie set hook is on. On by default.

     Discussion:
     1. With the cookie set hook on, a change of document.cookie is saved to NSHTTPCookieStorage through an
        asynchronous JSBridge call.
     2. Keeping it on is recommended, because in every scenario a manually set cookie has to be synced to
        NSHTTPCookieStorage.

     How Cookie management is understood:
     NSHTTPCookieStorage is the only store Cookies are read from and written to. The WKWebView Cookie then does not
     have to be the latest; only NSHTTPCookieStorage has to be, and every request reads its Cookie from
     NSHTTPCookieStorage. Since the requests are proxied anyway, the Cookies stored in NSHTTPCookieStorage should be
     used throughout, which avoids the problem of the WKWebView Cookie not being the latest.

     [CN] 是否开启 cookie set hook，默认是开启的

     讨论：
     1、当开启 cookie set hook 时，document.cookie 的修改会通过异步 JSBridge 调用保存到 NSHTTPCookieStorage。
     2、建议是开启的，因为任何场景下都是需要把手动设置的 cookie 同步给 NSHTTPCookieStorage。

     Cookie 管理的理解：
     NSHTTPCookieStorage 是唯一读取和存储 Cookie 的仓库，此时是可以不用保证 WKWebView Cookie 是否是最新的，只需要保证 NSHTTPCookieStorage 是最新的，并且每个请求从 NSHTTPCookieStorage 读取 Cookie 即可。因为既然已经代理了请求，就应该全权使用 NSHTTPCookieStorage 存储的 Cookie，来避免 WKWebView 的 Cookie 不是最新的问题。
    */
    @objc public var enableCookieSetHook: Bool {
        @objc(isEnableCookieSetHook) get {
            return storedEnableCookieSetHook
        }
        set {
            storedEnableCookieSetHook = newValue

            let script = "window.CYLJSBridgeConfig.enableCookieSetHook(\(newValue ? 1 : 0))"
            evaluateConfigScript(script, key: "cookieSetHook")
        }
    }

    /**
     [EN] Whether the cookie get hook is on. On by default.

     Discussion:
     1. Only with both the ajax hook and the cookie get hook on does reading document.cookie have to go through a
        synchronous JSBridge call that reads the cookie from NSHTTPCookieStorage. Without the ajax hook the scenario is
        pure WKWebView: the Set-Cookie of an ajax response header is stored only in WKCookie, so the cookie can only
        be read directly from WKCookie.
     2. The cookie get hook is a separate switch because not every H5 project reads the latest cookie through
        document.cookie and makes business decisions on it; in that case the cookie get method need not be hooked.
        Decide by your own project whether the cookie get hook is needed.

     [CN] 是否开启 cookie get hook，默认是开启的

     讨论：
     1、当同时开启了 ajax hook 和 cookie get hook，才需要把 document.cookie 的读取通过同步 JSBridge 调用从 NSHTTPCookieStorage 中读取 cookie。因为当非 ajax hook 情况下，说明是纯 WKWebView 的场景，那么 ajax 响应头里 Set-Cookie 只会存储在 WKCookie 里，所以此时是只能直接从 WKCookie 里读取 cookie 的。
     2、这里单独把 cookie get hook 作为开关，是因为并不是所有的 H5 项目都是通过 document.cookie 去读取最新的 cookie，并做一些业务判断的，所以在这个情况下，是可以不用 hook cookie get 方法的。建议根据自己项目实际情况来决定是否需要开启 cookie get hook。
     */
    @objc public var enableCookieGetHook: Bool {
        @objc(isEnableCookieGetHook) get {
            return storedEnableCookieGetHook
        }
        set {
            storedEnableCookieGetHook = newValue

            let script = "window.CYLJSBridgeConfig.enableCookieGetHook(\(newValue ? 1 : 0))"
            evaluateConfigScript(script, key: "cookieGetHook")
        }
    }

    // MARK: - public static

    /**
     [EN] The ajax request callback manager. Once set, the JSBridge engine does not send requests itself but hands the
     control of sending requests to this delegate. The ajax hook must be on first.

     One request delegate per JSBridge is not needed: all JSBridges share one.

     [CN] ajax 请求回调管理器，一旦指定，JSBridge 引擎内部不会发送请求，而是把发送请求控制权交给该代理。前提是必须先开启 ajax hook。

     请求代理没有必要一个 JSBridge 对应一个，而是所有 JSBridge 共用一个
     */
    @objc public class var ajaxDelegateManager: CYLJSBridgeAjaxDelegateManager? {
        get {
            globalAjaxDelegateManagerLock.lock()
            defer { globalAjaxDelegateManagerLock.unlock() }
            return globalAjaxDelegateManager
        }
        set {
            globalAjaxDelegateManagerLock.lock()
            globalAjaxDelegateManager = newValue
            globalAjaxDelegateManagerLock.unlock()
        }
    }

    // MARK: - private

    // [EN] The user script of each setting that is in the controller now. [CN] 各项设置当前在 controller 中的用户脚本。
    private var configUserScripts = [String: WKUserScript]()

    // [EN] A setting holds for the page that is shown (the script is evaluated in it) and for every page after it
    //      (a user script at document start; the one of the last value is replaced). Before, a value set after the
    //      first page was ready reached only that page: the next page ran the user script of the old value.
    // [CN] 设置对当前页面生效（在其中执行脚本），也对之后的每个页面生效（document start 时的用户脚本；替换上一个值的脚本）。
    //      此前，在第一个页面就绪后设置的值只作用于该页面：下一个页面执行的仍是旧值的用户脚本。
    private func evaluateConfigScript(_ script: String, key: String) {
        if engine?.bridgeReady == true {
            CYLJSBridgeJSExecutor.evaluateJavaScript(script, in: engine?.webView, completionHandler: nil)
        }
        guard let controller = engine?.webView?.configuration.userContentController else {
            return
        }
        if let old = configUserScripts[key], controller.userScripts.contains(where: { $0 === old }) {
            // [EN] A real copy: `userScripts` hands out WebKit's own array, which `removeAllUserScripts` empties, so
            //      a plain `let` would be empty too and every other script (the bridge itself) would be lost.
            // [CN] 必须真正复制：`userScripts` 返回的是 WebKit 自己的数组，`removeAllUserScripts` 会把它清空，
            //      直接 `let` 得到的也会变空，其余脚本（包括 bridge 本身）都会丢失。
            let scripts = controller.userScripts.map { $0 }
            controller.removeAllUserScripts()
            for userScript in scripts where userScript !== old {
                controller.addUserScript(userScript)
            }
        }
        let userScript = WKUserScript(source: script, injectionTime: .atDocumentStart, forMainFrameOnly: false)
        controller.addUserScript(userScript)
        configUserScripts[key] = userScript
    }
}
