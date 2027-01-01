//
//  CYLJSBridgeConfig.swift
//  CYLJSBridge
//
//  Created by karos li on 2019/7/25.
//  Copyright © 2019 karosli. All rights reserved.
//

import Foundation
import os
import WebKit

// [EN] Objective-C kept the manager in a strong static variable (the property was only declared `weak`); the same
//      strong reference is kept here.
// [CN] Objective-C 用强引用的静态变量保存 manager（属性只是声明为 `weak`）；这里保持同样的强引用。
private var globalAjaxDelegateManager: CYLJSBridgeAjaxDelegateManager?
// [EN] The manager is read on the URL loading threads and set by the app on any thread.
// [CN] manager 在 URL 加载线程上读取，App 可能在任意线程设置。
private let globalAjaxDelegateManagerLock = NSLock()
private var globalAjaxHookEventHandler: ((CYLJSBridgeAjaxHookEvent, [String: Any]) -> Void)?

/**
 [EN] What the Ajax hook reports to `CYLJSBridgeConfig.ajaxHookEventHandler`.
 [CN] Ajax hook 向 `CYLJSBridgeConfig.ajaxHookEventHandler` 上报的事件。
 */
@objc public enum CYLJSBridgeAjaxHookEvent: Int {
    /// [EN] An intercepted request ended with an error (info: "url", "error").
    /// [CN] 被拦截的请求以错误结束（info："url"、"error"）。
    case requestFailed
    /// [EN] A page turned the hook of its web view off or on (info: "enabled", "url").
    /// [CN] 页面关闭或开启了所在 WebView 的 hook（info："enabled"、"url"）。
    case pageSwitchedHook
    /// [EN] An intercepted request ended with an answer (info: "method" upper case, "url" the final address after redirects, "status" Int, "size" Int: the bytes of the body given to the page after decompression,
    ///      "time" Int: milliseconds from the start to the end, redirects included). A status of 400 or more is an answer too. A request ends in exactly one of this and `requestFailed`; one the page aborted
    ///      reports nothing. The handler is called on the main thread for this event. No headers, cookies or body are in it.
    /// [CN] 被拦截的请求以应答结束（info："method" 大写、"url" 重定向之后的最终地址、"status" Int、"size" Int：解压之后交给页面的 body 字节数、"time" Int：从开始到结束的毫秒数，含重定向）。
    ///      状态码不小于 400 也是应答。一个请求恰好以本事件与 `requestFailed` 之一结束；被页面中止的请求不上报。本事件在主线程调用 handler。其中没有请求头、cookie 或 body。
    case requestFinished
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
    // [EN] The same two decisions for the NEXT document: made when a navigation starts (`applyPageRules`), they only go into the scripts that run at the start of that document. The two above
    //      are for the page on screen and change when a page has committed (`pageCommitted`). [CN] 针对下一个文档的同样两个判定：导航开始时作出（`applyPageRules`），只写入该文档开始时运行的脚本。
    //      上面两个针对屏幕上的页面，在页面提交之后才改变（`pageCommitted`）。
    private var nextAjaxHookExcluded = false
    private var nextCookieHookExcluded = false
    private var storedAjaxHookActive = false
    private var storedEnableCookieSetHook = true
    private var storedEnableCookieGetHook = true

    @objc(initWithEngine:)
    public init(engine: CYLJSBridgeEngine) {
        self.engine = engine
        super.init()
    }

    // MARK: - [EN] records the outside settings [CN] 用于记录外部设置

    /**
     [EN] Whether the ajax hook is on. Off by default.

     Discussion:
     A blacklist is worth considering: the server sends a blacklist that turns this switch off for some pages
     (`ajaxHookExcludedPageRules`). Better to give up the hook than to leave a page unusable.

     [CN] 是否开启 ajax hook，默认是不开启的

     讨论：建议可以考虑建立黑名单机制（`ajaxHookExcludedPageRules`），让服务器端下发黑名单对部分页面关闭该开关，宁可不用 hook，也不能让这个页面不可用。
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

    /// [EN] `ajaxSameSiteHosts` of this web view only; nil (default) takes the static value of all web views. An empty
    /// [EN] array means no hosts for this web view.
    /// [CN] 仅本 WebView 的 `ajaxSameSiteHosts`；nil（默认）使用全部 WebView 的静态值。空数组表示本 WebView 不设任何主机。
    @objc public var ajaxSameSiteHosts: [String]?

    /// [EN] `ajaxMaxResponseBytes` of this web view only; 0 (default) or less takes the static value of all web views.
    /// [CN] 仅本 WebView 的 `ajaxMaxResponseBytes`；0（默认）或更小时使用全部 WebView 的静态值。
    @objc public var ajaxMaxResponseBytes: Int64 = 0

    /// [EN] Whether the hook works for the page shown now: `enableAjaxHook` is on, no page turned it off, and the
    /// [EN] page is not excluded by the page rules.
    /// [CN] hook 对当前页面是否生效：`enableAjaxHook` 开启、没有页面将其关闭、且页面未被页面规则排除。
    @objc public var isAjaxHookActive: Bool {
        return storedAjaxHookActive
    }

    /// [EN] Whether the cookie hooks work for the page shown now (the app's switches, and the page is not in `cookieHookExcludedPageRules`). Read by the tests. [CN] cookie hook 对当前页面是否生效（App 的开关，且页面不在 `cookieHookExcludedPageRules` 中）。供测试读取。
    var isCookieHookActiveForThePage: Bool { (storedEnableCookieSetHook || storedEnableCookieGetHook) && !cookieHookExcludedForPage }

    // [EN] `live`: also tell the page on screen (when the bridge is ready); the script for the next document is always written, from the decision for the next document.
    // [CN] `live`：同时通知屏幕上的页面（桥就绪时）；给下一个文档的脚本总是写入，取自针对下一个文档的判定。
    private func applyAjaxHookState(live: Bool = true) {
        let active = storedEnableAjaxHook && !pageTurnedAjaxHookOff && !ajaxHookExcludedForPage
        if live { storedAjaxHookActive = active }
        // [EN] The second argument tells the page script that the value comes from the app (a call made by the page
        //      has one argument and is sent to the app first, see `pageRequestedAjaxHook`).
        // [CN] 第二个参数告诉页面脚本该值来自 App（页面自己的调用只有一个参数，会先发给 App，见 `pageRequestedAjaxHook`）。
        func script(_ on: Bool) -> String { "window.CYLJSBridgeConfig.enableAjaxHook(\(on ? 1 : 0), 1)" }
        let nextActive = storedEnableAjaxHook && !pageTurnedAjaxHookOff && !nextAjaxHookExcluded
        evaluateConfigScript(script(active), forNextDocument: script(nextActive), live: live, key: "ajaxHook")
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
        pageTurnedAjaxHookOff = !enable
        applyAjaxHookState()
        report()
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

    /// [EN] Hosts that count as one site for the SameSite rule of the Ajax hook. A request to another origin with `withCredentials`
    /// [EN] does not carry a cookie marked Strict or Lax (a browser holds it back), unless the two hosts are equal or one is a
    /// [EN] subdomain of the other, the cookie's domain also covers the calling frame's host, or both the target host and the
    /// [EN] calling frame's host are listed here. Cookies without a SameSite mark are sent as before. Default empty.
    /// [CN] Ajax hook 的 SameSite 规则中视为同一站点的主机。带 `withCredentials` 发往其他源的请求不携带标为 Strict 或 Lax 的 cookie
    /// [CN] （浏览器会扣留它），除非两个主机相同或互为子域、cookie 的 domain 也覆盖调用方 frame 的主机，或目标主机与调用方 frame 的
    /// [CN] 主机都在此列表中。没有 SameSite 标记的 cookie 照旧发送。默认为空。
    @objc public static var ajaxSameSiteHosts: [String] = []

    /// [EN] The largest answer body (bytes, counted after decompression) that the Ajax hook passes to the page, for asynchronous and synchronous requests on every
    /// [EN] transport (the built-in session, libcurl, Cronet). A larger answer ends the request with status 0 and an error. 0 (default): a sixteenth of the memory the app
    /// [EN] can still use (`os_proc_available_memory()`; a quarter of the physical memory where that is unknown), the counterpart of Android's "a sixteenth of the largest heap".
    /// [EN] With Cronet the answer is received whole first and then refused (the transport has no streaming call): the memory is used before the limit applies.
    /// [CN] Ajax hook 交给页面的应答体的最大字节数（解压之后计数），对异步与同步请求、对所有传输层（内置会话、libcurl、Cronet）都有效。更大的应答以状态 0 和错误结束请求。
    /// [CN] 0（默认）：App 仍可使用内存的十六分之一（`os_proc_available_memory()`；未知时取物理内存的四分之一），对应 Android 的"最大堆内存的十六分之一"。
    /// [CN] 使用 Cronet 时，应答先被完整接收再被拒绝（该传输层没有流式接口）：内存在上限生效之前已被占用。
    @objc public static var ajaxMaxResponseBytes: Int64 = 0

    /// [EN] The limit in force: `ajaxMaxResponseBytes`, or the default when that is 0 or less. [CN] 实际生效的上限：`ajaxMaxResponseBytes`，其值不大于 0 时取默认值。
    static var effectiveAjaxMaxResponseBytes: Int64 {
        if ajaxMaxResponseBytes > 0 { return ajaxMaxResponseBytes }
        let available = Int64(os_proc_available_memory())
        let base = available > 0 ? available : Int64(ProcessInfo.processInfo.physicalMemory / 4)
        return max(base / 16, 1)
    }

    /// [EN] The pages whose `document.cookie` is not hooked (third-party pages that must not read or write the app's
    /// [EN] cookie store). Default empty. The cookies of these hosts are also left out when the web view's cookies
    /// [EN] are copied to `HTTPCookieStorage`.
    /// [CN] 不 hook `document.cookie` 的页面（不应读写 App cookie 存储的第三方页面）。默认为空。
    /// [CN] 把 WebView 的 cookie 复制到 `HTTPCookieStorage` 时，这些主机的 cookie 也会被跳过。
    @objc public static var cookieHookExcludedPageRules: [String] = []

    /// [EN] Prepares the page rules for the page that is about to load: only the scripts that run at the start of the next document change; the page on screen keeps its hook state until a page commits
    /// [EN] (`pageCommitted(forPageURL:)`, which switches the hooks by the committed address). `CYLWebView` calls it when a main frame navigation starts, and with the address of the page on screen when
    /// [EN] such a navigation ends without a commit. The rules are the white and black lists above and `cookieHookExcludedPageRules`.
    /// [CN] 为即将加载的页面准备页面规则：只改变下一个文档开始时运行的脚本；在页面提交（`pageCommitted(forPageURL:)`，按提交的地址切换 hook）之前，屏幕上的页面保持它的 hook 状态。
    ///      `CYLWebView` 在主 frame 导航开始时调用，这样的导航没有提交就结束时，以屏幕上页面的地址再调用一次。规则是上面的白名单、黑名单与 `cookieHookExcludedPageRules`。
    @objc(applyPageRulesForPageURL:)
    public func applyPageRules(forPageURL url: URL?) {
        let (ajaxExcluded, cookieExcluded) = pageRuleDecisions(forPageURL: url)
        guard ajaxExcluded != nextAjaxHookExcluded || cookieExcluded != nextCookieHookExcluded else { return }
        nextAjaxHookExcluded = ajaxExcluded
        nextCookieHookExcluded = cookieExcluded
        // [EN] Only the scripts of the next document: the page on screen keeps what it has until a page commits (the load may be cancelled, fail or be a download). [CN] 只写给下一个文档的脚本：
        //      在页面提交之前，屏幕上的页面保持它现有的状态（加载可能被取消、失败或是下载）。
        applyAjaxHookState(live: false)
        applyCookieHookState(live: false)
    }

    /// [EN] A page committed (`CYLWebView` calls it from `didCommit`; an app with its own web view: from `webView(_:didCommit:)`, also for a page that returns from the page cache, which runs no start-of-document script):
    ///      the rules of the address that is now on screen switch the hooks of that page. `applyPageRules(forPageURL:)` alone only prepares the next document.
    /// [CN] 页面已提交（`CYLWebView` 在 `didCommit` 中调用；使用自己 web view 的 App：在 `webView(_:didCommit:)` 中调用，从页面缓存返回、不会运行文档开始脚本的页面也是）：现在屏幕上的地址的规则切换该页面的 hook。
    ///      单独的 `applyPageRules(forPageURL:)` 只为下一个文档做准备。
    @objc(pageCommittedForPageURL:)
    public func pageCommitted(forPageURL url: URL?) {
        let (ajaxExcluded, cookieExcluded) = pageRuleDecisions(forPageURL: url)
        nextAjaxHookExcluded = ajaxExcluded
        nextCookieHookExcluded = cookieExcluded
        if ajaxExcluded != ajaxHookExcludedForPage {
            ajaxHookExcludedForPage = ajaxExcluded
            applyAjaxHookState()
        } else {
            applyAjaxHookState(live: false)
        }
        if cookieExcluded != cookieHookExcludedForPage {
            cookieHookExcludedForPage = cookieExcluded
            applyCookieHookState()
        } else {
            applyCookieHookState(live: false)
        }
    }

    private func pageRuleDecisions(forPageURL url: URL?) -> (ajaxExcluded: Bool, cookieExcluded: Bool) {
        // [EN] The same decision as the other platforms (the case table `cyl_ajax_page_rules_cases.json`): an IPv6 host is written with its brackets, as a rule writes it
        //      (`URL.host` gives `::1`); an address without a host (`file:///a.html`, `myapp:///index.html`) is matched by a rule that is only its scheme (`file://`) and by "*";
        //      an address without a scheme (an opaque origin) only by "*"; a `blob:` address is judged by the address inside it (`blob:https://a.example/<id>` by `https://a.example`).
        //      Only these page rules change: `allowedOriginRules` is checked by `CYLJSBridgeEngine` as before.
        // [CN] 与其他平台相同的判定（用例表 `cyl_ajax_page_rules_cases.json`）：IPv6 主机带方括号，与规则的写法一致（`URL.host` 给出 `::1`）；没有主机的地址
        //      （`file:///a.html`、`myapp:///index.html`）由只有协议的规则（`file://`）与 "*" 匹配；没有协议的地址（不透明的源）只由 "*" 匹配；`blob:` 地址按其中的地址判断
        //      （`blob:https://a.example/<id>` 按 `https://a.example`）。只有这些页面规则改变：`allowedOriginRules` 仍由 `CYLJSBridgeEngine` 照旧检查。
        var url = url
        if let text = url?.absoluteString, text.lowercased().hasPrefix("blob:") {
            url = URL(string: String(text.dropFirst("blob:".count)))
        }
        func matches(_ rules: [String]) -> Bool {
            guard let url = url, let scheme = url.scheme else {
                return rules.contains("*")
            }
            var host = url.host ?? ""
            if host.contains(":"), !host.hasPrefix("[") {
                host = "[\(host)]"
            }
            return CYLJSBridgeOriginRules.matches(rules, scheme: scheme, host: host, port: url.port ?? 0)
        }
        let ajaxExcluded = !matches(CYLJSBridgeConfig.ajaxHookIncludedPageRules) || (!CYLJSBridgeConfig.ajaxHookExcludedPageRules.isEmpty && matches(CYLJSBridgeConfig.ajaxHookExcludedPageRules))
        let cookieExcluded = !CYLJSBridgeConfig.cookieHookExcludedPageRules.isEmpty && matches(CYLJSBridgeConfig.cookieHookExcludedPageRules)
        return (ajaxExcluded, cookieExcluded)
    }

    private func applyCookieHookState(live: Bool = true) {
        let set = storedEnableCookieSetHook && !cookieHookExcludedForPage
        let get = storedEnableCookieGetHook && !cookieHookExcludedForPage
        let nextSet = storedEnableCookieSetHook && !nextCookieHookExcluded
        let nextGet = storedEnableCookieGetHook && !nextCookieHookExcluded
        evaluateConfigScript("window.CYLJSBridgeConfig.enableCookieSetHook(\(set ? 1 : 0))", forNextDocument: "window.CYLJSBridgeConfig.enableCookieSetHook(\(nextSet ? 1 : 0))", live: live, key: "cookieSetHook")
        evaluateConfigScript("window.CYLJSBridgeConfig.enableCookieGetHook(\(get ? 1 : 0))", forNextDocument: "window.CYLJSBridgeConfig.enableCookieGetHook(\(nextGet ? 1 : 0))", live: live, key: "cookieGetHook")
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


    /// [EN] How many connections to one host the intercepted requests of all web views use together. Default 6, the
    /// [EN] number WebKit itself uses for HTTP/1.1. Read for each new session: at the first intercepted request, and again when the local proxy of `CYLWebHostMapping` or its table changes.
    /// [CN] 所有 WebView 被拦截的请求对同一主机合计使用的连接数。默认 6，与 WebKit 自身对 HTTP/1.1 的取值相同。
    /// [CN] 每个新 session 创建时读取：拦截第一个请求时，以及 `CYLWebHostMapping` 的本地代理或映射表变化之后。
    @objc public static var maximumConnectionsPerHost: Int = 6

    /**
     [EN] Called with the configuration of the shared `URLSession` that sends the intercepted requests, before
     [EN] that session is made: at the first intercepted request (after `maximumConnectionsPerHost` is set) and for each new session after that
     [EN] (the local proxy or the table of `CYLWebHostMapping` changed), so it can run more than once. It runs on the queue of the request, not under a lock of the library. The app
     [EN] adjusts it here (protocol classes, timeouts). Cronet cannot be installed into a session configuration any more
     [EN] (CYLCURLNetworking removed `install(into:)`); for HTTPDNS of web pages use `CYLWebHostMapping`.
     [EN] Unlike `ajaxDelegateManager`, the requests stay on the built-in path, so its redirect handling (issue #66),
     [EN] cookie sync and connection limit still apply. Set it before the first intercepted request; a change after that is
     [EN] read when the next session is made. Not used for requests handed to `ajaxDelegateManager`. Default nil.
     [CN] 以发送被拦截请求的共享 `URLSession` 的配置调用，时机在该 session 创建之前：拦截第一个请求时（设置
     [CN] `maximumConnectionsPerHost` 之后），以及之后每个新 session（`CYLWebHostMapping` 的本地代理或映射表变化），因此可能运行不止一次。它在请求所在的队列上运行，不持有本库的锁。App 在这里调整它（协议类、超时）。Cronet 已不能装入 session 配置
     [CN]（CYLCURLNetworking 删除了 `install(into:)`）；网页的 HTTPDNS 请用 `CYLWebHostMapping`。
     [CN] 与 `ajaxDelegateManager` 不同，请求仍走内置路径，其重定向处理（issue #66）、Cookie 同步与连接数上限仍然生效。
     [CN] 需在拦截第一个请求之前设置，之后的修改在下一个 session 创建时读取。交给 `ajaxDelegateManager` 的请求不使用它。默认 nil。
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
            // [EN] FIX: [140] Through the shared method: a page of `cookieHookExcludedPageRules` keeps the hook off. [CN] 经由共用方法：`cookieHookExcludedPageRules` 中的页面保持关闭 hook。
            applyCookieHookState()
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
            // [EN] FIX: [140] As the set hook above. [CN] 同上面的 set hook。
            applyCookieHookState()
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
    private func evaluateConfigScript(_ script: String, forNextDocument next: String, live: Bool, key: String) {
        if live, engine?.bridgeReady == true {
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
        let userScript = WKUserScript(source: next, injectionTime: .atDocumentStart, forMainFrameOnly: false)
        controller.addUserScript(userScript)
        configUserScripts[key] = userScript
    }
}
