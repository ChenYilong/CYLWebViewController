//
//  CYLWebView.swift
//  CYLJSBridge
//
//  Created by karos li on 2019/7/29.
//  Copyright © 2019 karosli. All rights reserved.
//

import UIKit
import WebKit

@objc public protocol CYLWebViewDelegate: WKNavigationDelegate {

}

/// [EN] A WKWebView hybrid container that manages cookies by itself.
///
/// [EN] Discussion: it solves these cookie sync problems internally.
/// [EN] 1. The cookies of the first request are synced by setting the request header (NSHTTPCookieStorage to the
/// [EN]    WKWebView cookie).
/// [EN] 2. The cookies of async Ajax requests are synced by injecting an Ajax cookie script (NSHTTPCookieStorage to
/// [EN]    the WKWebView cookie).
/// [EN] 3. Server redirects (302) and browser redirects (`a` tags, including target="_blank") get their cookies
/// [EN]    synced (NSHTTPCookieStorage to the WKWebView cookie).
/// [EN] 4. The Set-Cookie of the response headers of a link navigation is captured to keep the cookies in sync, on
/// [EN]    systems below and above iOS 11 (WKWebView cookie to NSHTTPCookieStorage).
/// [EN] 5. A manual change of document.cookie does not trigger a sync. When H5 runs
/// [EN]    document.cookie='qq=55x; domain=172.16.12.72; path=/; expires=Mon, 01 Aug 2050 06:44:35 GMT; Secure', the
/// [EN]    change only reaches the WKWebView cookie; document.cookie has to be hooked to observe the changes made by
/// [EN]    H5 and copy them to NSHTTPCookieStorage. That part is done by the cookie hook of CYLJSBridgeEngine.
///
/// [EN] Things to note:
/// [EN] 1. The Set-Cookie of an Ajax response does not make document.cookie set a cookie. Usually only login-related
/// [EN]    Ajax requests return Set-Cookie in the response. A hybrid web view takes the native login cookie as the
/// [EN]    source of truth, so the impact is small; agree on it with the front end.
/// [EN] 2. HTTPOnly cookies: once HTTPOnly is set, document.cookie cannot read the cookie, but it is still sent with
/// [EN]    requests.
/// [EN]    2.1 If the HTTPOnly cookie also comes from the native login API, the Ajax cookie script injection can still
/// [EN]        make Ajax carry and send it.
/// [EN]    2.2 If the HTTPOnly cookie is set on the H5 side by an Ajax response Set-Cookie HttpOnly, it cannot be
/// [EN]        handled, because document.cookie cannot read HTTPOnly cookies. Such cookies are better managed natively.
///
/// [EN] For note 1, turn on the Ajax hook of CYLJSBridgeEngine: every Ajax request is then sent natively, the request
/// [EN] reads its cookies from NSHTTPCookieStorage and the response Set-Cookie is stored in NSHTTPCookieStorage too.
/// [EN] For note 2, the Ajax hook of CYLJSBridgeEngine helps for the same reason: natively sent requests do not depend
/// [EN] on document.cookie.
///
/// [EN] Help:
/// [EN] 1. The python code in this link parses the binary files of the WKWebView cookie and NSHTTPCookieStorage
/// [EN]    under Library/Cookies: https://gist.github.com/sh1n0b1/4bb8b737370bfe5f5ab8
/// [EN] 2. WKWebView cookie file name: Cookie.binarycookies
/// [EN]    > Python BinaryCookieReader.py ./Cookies.binarycookies
/// [EN]    Cookie : test_token2=2; domain=172.16.12.72; path=/; expires=Mon, 01 Aug 2050;
/// [EN]    Cookie : test_token3=3; domain=172.16.12.72; path=/; expires=Mon, 01 Aug 2050; HttpOnly
/// [EN] 3. NSHTTPCookieStorage cookie file name: <appid>.binarycookies
/// [EN]    > Python BinaryCookieReader.py ./com.xxx.CYLWebView.binarycookies
/// [EN]    Cookie : test_token2=2; domain=172.16.12.72; path=/; expires=Mon, 01 Aug 2050;
/// [EN]    Cookie : test_token3=3; domain=172.16.12.72; path=/; expires=Mon, 01 Aug 2050; HttpOnly
/// [EN] 4. The parsed binarycookies files show that a session cookie (no expires) is not persisted.
///
/// [CN] WKWebView hybird 容器。并能够在容器内部自管理 cookie。
///
/// [CN] 讨论：内部解决了如下 cookie 同步的问题
/// [CN] 1、同步首次请求的 cookie，是设置请求头来保持 cookie 同步（把 NSHTTPCookieStorage 同步到 WKWebView cookie）。
/// [CN] 2、为异步 ajax 请求同步 cookie，是使用 ajax cookie js 注入去保持 cookie 同步（把 NSHTTPCookieStorage 同步到 WKWebView cookie）。
/// [CN] 3、对服务器端重定向(302)/浏览器重定向(a标签[包括 target="_blank"]) 进行同步 cookie 处理（把 NSHTTPCookieStorage 同步到 WKWebView cookie）。
/// [CN] 4、捕获链接跳转的服务器端响应头里的 Set-Cookie，来保持 cookie 同步，也兼容了 iOS 11 以下和以上（把 WKWebView cookie 同步到 NSHTTPCookieStorage）。
/// [CN] 5、处理手动修改 document.cookie 时无法触发同步的问题。当在 H5 侧执行 document.cookie='qq=55x; domain=172.16.12.72; path=/; expires=Mon, 01 Aug 2050 06:44:35 GMT; Secure' 时，cookie 的修改信息只会同步到 WKWebView cookie 里，此时就需要通过 hook document.cookie 来监听来自 H5 侧对 cookie 的修改，然后把修改后的 cookie 信息同步到 NSHTTPCookieStorage 里。而这部分的处理需要借助 CYLJSBridgeEngine 的 cookie hook 来处理了。
///
/// [CN] 注意的问题：
/// [CN] 1、处理 ajax response Set-Cookie 同步问题，此时 Set-Cookie 并不会触发 document.cookie 设置 cookie。一般只有登录相关的 ajax 请求才会在 response 里返回 Set-Cookie。好在 Hybird WebView 都是以 native 的登录 cookie 为准，这种情况影响不大，主要是需要跟前端约定好。
/// [CN] 2、处理 cookie HTTPOnly 问题，因为一旦设置了 HTTPOnly，则意味着 通过 document.cookie 是获取不到该 cookie，而实际发送请求时，还是会发送出去的。
/// [CN]    2.1、如果 HTTPOnly 类 cookie 也是在 native 上的登录接口返回的，而通过 ajax cookie js 注入去同步 cookie 时，HTTPOnly cookie 也是可以发送让 ajax 携带并发送的。
/// [CN]    2.2、如果 HTTPOnly 类 cookie 是在 H5 侧通过 ajax reposne Set-Cookie HttpOnly 设置的，这种情况处理不了，因为从 document.cookie 本身是读取不到 HTTPOnly 类 cookie 的。所以还是建议针对这类 cookie 最好是通过 native 来管理。
///
/// [CN] 针对上面注意问题 1，可以结合 CYLJSBridgeEngine 开启 ajax hook 来解决，因为开启后，所有的 ajax 都是走的 native 发送请求，request 自动从 NSHTTPCookieStorage 获取 cookie，并且 response Set-Cookie 也都会存在 NSHTTPCookieStorage 里。
/// [CN] 针对上面注意问题 2，也可以结合 CYLJSBridgeEngine 开启 ajax hook 来解决，原因同上，natvie 发送的请求时不会依赖 document.cookie 的。
///
/// [CN] 帮助：
/// [CN] 1、这个链接里的 python 代码可以解析目录 Library/Cookies 下的 WKWebView cookie 和 NSHTTPCookieStorage 的二进制文件。
/// [CN]    https://gist.github.com/sh1n0b1/4bb8b737370bfe5f5ab8。
/// [CN] 2、WKWebView cookie 文件名：Cookie.binarycookies
/// [CN]     > Python BinaryCookieReader.py ./Cookies.binarycookies
/// [CN]     Cookie : test_token2=2; domain=172.16.12.72; path=/; expires=Mon, 01 Aug 2050;
/// [CN]     Cookie : test_token3=3; domain=172.16.12.72; path=/; expires=Mon, 01 Aug 2050; HttpOnly
/// [CN] 3、NSHTTPCookieStorage cookie 文件名：<appid>.binarycookies
/// [CN]     > Python BinaryCookieReader.py ./com.xxx.CYLWebView.binarycookies
/// [CN]     Cookie : test_token2=2; domain=172.16.12.72; path=/; expires=Mon, 01 Aug 2050;
/// [CN]     Cookie : test_token3=3; domain=172.16.12.72; path=/; expires=Mon, 01 Aug 2050; HttpOnly
/// [CN] 4、从 binarycookies 文件的解析结果可以看到 Session Cookie(没有设置 expires) 是不会持久化的。
@objc(CYLWebView)
open class CYLWebView: WKWebView, WKNavigationDelegate, WKUIDelegate {

    /// A real delegate of the class.
    private weak var realNavigationDelegate: WKNavigationDelegate?
    /// The cookie script added by the last loadRequest.
    private var cookieUserScript: WKUserScript?

    // [EN] The Objective-C code replaced a nil configuration and a nil userContentController with new objects; both
    //      are non-optional in Swift, so those two checks have nothing to do here.
    // [CN] Objective-C 代码会在 configuration 或 userContentController 为 nil 时新建对象；在 Swift 中两者都不是可选值，
    //      因此这两个判断在这里无事可做。
    public override init(frame: CGRect, configuration: WKWebViewConfiguration) {
        super.init(frame: frame, configuration: configuration)

        // [EN] No shared WKProcessPool: since iOS 15 (the minimum system) all web views share one pool and the
        //      property is deprecated; cookies are shared without it.
        // [CN] 不再设置共享的 WKProcessPool：自 iOS 15（最低系统）起所有 WebView 共用进程池，该属性已废弃；Cookie 无需它即可共享。
        self.navigationDelegate = self
        self.uiDelegate = self
    }

    public required init?(coder: NSCoder) {
        super.init(coder: coder)
    }

    // MARK: - cookie

    /// [EN] [COOKIE 1] Syncs the cookies of the first request.
    /// [CN] 【COOKIE 1】同步首次请求的 cookie
    @discardableResult
    open override func load(_ request: URLRequest) -> WKNavigation? {
        if let scheme = request.url?.scheme, !scheme.isEmpty,
           let requestWithCookie = (request as NSURLRequest).mutableCopy() as? NSMutableURLRequest {
            syncAjaxCookie()
            CYLWebViewCookieManager.syncRequestCookie(requestWithCookie)
            return super.load(requestWithCookie as URLRequest)
        }

        return super.load(request)
    }

    /// [EN] [COOKIE 2] Syncs the cookies of async Ajax requests.
    /// [CN] 【COOKIE 2】为异步 ajax 请求同步 cookie
    private func syncAjaxCookie() {
        // [EN] With the Ajax hook on, NSHTTPCookieStorage takes over all cookie handling, so no script is injected.
        // [CN] 当开启 ajax hook 时，Cookie 处理都会被 NSHTTPCookieStorage 接管，这里就不用注入脚本了
        if !(cylEngine?.config.isAjaxHookActive ?? false) {
            // [EN] Adding a new script on every loadRequest piled up old cookie scripts (duplicate cookies); drop the
            // [EN] previous one first.
            // [CN] 每次 loadRequest 都追加一个新脚本会让旧的 cookie 脚本越积越多（Cookie 重复）；先移除上一次的脚本。
            let controller = configuration.userContentController
            if let cookieUserScript = cookieUserScript, controller.userScripts.contains(where: { $0 === cookieUserScript }) {
                // [EN] A real copy: `userScripts` hands out WebKit's own array, which `removeAllUserScripts` empties, so
                //      a plain `let` would be empty too and every other script (the bridge itself) would be lost.
                // [CN] 必须真正复制：`userScripts` 返回的是 WebKit 自己的数组，`removeAllUserScripts` 会把它清空，
                //      直接 `let` 得到的也会变空，其余脚本（包括 bridge 本身）都会丢失。
                let scripts = controller.userScripts.map { $0 }
                controller.removeAllUserScripts()
                for script in scripts where script !== cookieUserScript {
                    controller.addUserScript(script)
                }
            }
            let cookieScript = WKUserScript(source: CYLWebViewCookieManager.ajaxCookieScripts(), injectionTime: .atDocumentStart, forMainFrameOnly: false)
            controller.addUserScript(cookieScript)
            cookieUserScript = cookieScript
        }
    }

    // MARK: - WKNavigationDelegate

    // [EN] 1. Before the request is sent, decide whether to navigate.
    // [CN] 1、在发送请求之前，决定是否跳转
    @objc(webView:decidePolicyForNavigationAction:decisionHandler:)
    open func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction, decisionHandler: @escaping @MainActor (WKNavigationActionPolicy) -> Void) {
        prepareNavigationAction(navigationAction)
        let recordingHandler = recordingPolicyHandler(webView, navigationAction) { policy, _ in decisionHandler(policy) }
        let mainDelegate = realNavigationDelegate
        if mainDelegate?.webView?(webView, decidePolicyFor: navigationAction, decisionHandler: { recordingHandler($0, nil) }) == nil {
            recordingHandler(.allow, nil)
        }
    }

    // [EN] The variant with preferences: WebKit calls it instead of the one above whenever the delegate has it, and `CYLWebView` has it. When the app's delegate has this variant, it gets the call here, after the same
    //      work as above; its answer (also its preferences) is handed on. Otherwise this method only calls the plain one above (so a subclass that overrides it is still called, and it prepares and records) and
    //      gives the preferences back unchanged.
    // [CN] 带 preferences 的变体：delegate 有它时 WebKit 调用它而不是上面的方法，而 `CYLWebView` 有它。App 的 delegate 有这个变体时，调用在这里发给它，先做与上面相同的事；
    //      它的答复（含其 preferences）原样交回。否则本方法只调用上面的普通变体（因此重写了它的子类仍会被调用，准备与记录也在那里完成），并原样交回 preferences。
    @objc(webView:decidePolicyForNavigationAction:preferences:decisionHandler:)
    open func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction, preferences: WKWebpagePreferences,
                      decisionHandler: @escaping @MainActor (WKNavigationActionPolicy, WKWebpagePreferences) -> Void) {
        guard let mainDelegate = realNavigationDelegate,
              mainDelegate.responds(to: #selector(WKNavigationDelegate.webView(_:decidePolicyFor:preferences:decisionHandler:))) else {
            self.webView(webView, decidePolicyFor: navigationAction) { decisionHandler($0, preferences) }
            return
        }
        prepareNavigationAction(navigationAction)
        let recordingHandler = recordingPolicyHandler(webView, navigationAction) { policy, prefs in decisionHandler(policy, prefs ?? preferences) }
        mainDelegate.webView?(webView, decidePolicyFor: navigationAction, preferences: preferences, decisionHandler: { recordingHandler($0, $1) })
    }

    // [EN] The work for every navigation action, whichever variant WebKit calls. [CN] 每个导航动作都要做的事，不论 WebKit 调用哪个变体。
    private func prepareNavigationAction(_ navigationAction: WKNavigationAction) {
        // [EN] [COOKIE 3] Sync cookies for server redirects (302) and browser redirects (`a` tags, including
        //      target="_blank"). Every navigation is an NSMutableURLRequest and a 302 server redirect cannot be told
        //      apart, so cookies are synced for all of them here.
        //      `navigationAction.request` is a bridged copy in Swift; the request object itself is read through the
        //      getter's selector so the cookie is written to WebKit's own object, as in Objective-C.
        // [CN] 【COOKIE 3】对服务器端重定向(302)/浏览器重定向(a标签[包括 target="_blank"]) 进行同步 cookie 处理。
        //      由于所有的跳转都会是 NSMutableURLRequest 类型，同时也无法单独区分出 302 服务器端重定向跳转，所以这里统一对服务器端重定向(302)/浏览器重定向(a标签[包括 target="_blank"])进行同步 cookie 处理。
        //      `navigationAction.request` 在 Swift 中是桥接出来的副本；这里通过 getter 的 selector 取到请求对象本身，
        //      与 Objective-C 一样把 cookie 写到 WebKit 自己的对象上。
        let requestObject = navigationAction.perform(#selector(getter: WKNavigationAction.request))?.takeUnretainedValue()
        if let mutableRequest = requestObject as? NSMutableURLRequest {
            CYLWebViewCookieManager.syncRequestCookie(mutableRequest)
        }
    }

    // [EN] The white list / black list of the Ajax hook and of the cookie hook, for the page that is about to load. The switch acts in the page that is still on screen, so it is made only
    //      when the load really starts (the policy is neither `.cancel` nor `.download`; see `recordingPolicyHandler`), and undone when that load ends without a commit
    //      (`restorePageRulesOfTheShownPage`). Before, the rules of the new address were applied before the app's delegate was asked: a cancelled `weixin://` link, a download or a failed load
    //      left the page on screen with the hook state of an address it does not have.
    // [CN] 为即将加载的页面应用 Ajax hook 与 cookie hook 的白名单 / 黑名单。该切换作用于仍在屏幕上的页面，所以只在加载真正开始时进行（策略既不是 `.cancel` 也不是 `.download`；见
    //      `recordingPolicyHandler`），加载没有提交就结束时撤销（`restorePageRulesOfTheShownPage`）。此前新地址的规则在询问 App 的 delegate 之前就已应用：被取消的 `weixin://` 链接、
    //      下载或失败的加载，会让屏幕上的页面带着它并不拥有的地址的 hook 状态。
    private var lastCommittedURL: URL?
    private var allowedMainFrameActions = 0

    private func restorePageRulesOfTheShownPage() {
        guard let url = lastCommittedURL else { return }
        cylEngine?.config.applyPageRules(forPageURL: url)
    }

    // [EN] The answer of the app's delegate, recorded on its way to WebKit: every policy except `.cancel` and `.download` starts a load, so the HTTP method of a main frame action
    //      (a Retry of a status error page must not send a form POST again unasked) and the action handler follow it. `prefs` is nil when the app's delegate has no preferences.
    // [CN] App delegate 的答复在交给 WebKit 的途中被记录：除 `.cancel` 与 `.download` 之外的每种策略都会开始加载，因此主框架动作的 HTTP 方法
    //      （状态码错误页上的"重试"不能未经询问再次发送表单 POST）与动作回调随之记录。`prefs` 为 nil 表示 App 的 delegate 没有 preferences。
    private func recordingPolicyHandler(_ webView: WKWebView, _ navigationAction: WKNavigationAction,
                                        finish: @escaping @MainActor (WKNavigationActionPolicy, WKWebpagePreferences?) -> Void)
        -> @MainActor (WKNavigationActionPolicy, WKWebpagePreferences?) -> Void {
        let isMainFrame = navigationAction.targetFrame?.isMainFrame ?? false
        let method = navigationAction.request.httpMethod ?? "GET"
        return { [weak self] policy, prefs in
            if policy != .cancel, policy != .download, isMainFrame, let self {
                self.allowedMainFrameActions += 1
                self.cylEngine?.config.applyPageRules(forPageURL: navigationAction.request.url)
                self.lastMainFrameMethod = method
                self.lastMainFrameActionType = navigationAction.navigationType
                self.lastMainFrameActionMovedInHistory = navigationAction.navigationType == .backForward
                self.navigationActionHandler?(webView, navigationAction)
            }
            finish(policy, prefs)
        }
    }

    /// [EN] Called for every main frame navigation action that the app's delegate answered with anything but `.cancel` or `.download` (a new load, a reload, a `#fragment` change), before the load starts. [CN] 每个主框架导航动作在 App 的 delegate 答复为 `.cancel` 与 `.download` 之外的任何策略时调用（新加载、重新加载、`#fragment` 变化），在加载开始之前。
    public var navigationActionHandler: ((WKWebView, WKNavigationAction) -> Void)?

    /// [EN] The HTTP method of the last main frame navigation action that started a load (not answered with `.cancel` or `.download`; "GET" until one is). [CN] 最近一次开始加载的主框架导航动作（答复不是 `.cancel` 或 `.download`）的 HTTP 方法（在此之前为 "GET"）。
    public private(set) var lastMainFrameMethod = "GET"

    // [EN] The page of this web view answered a form POST (or another request that is not a GET) with a status of 400 or more: `CYLWebBrowserViewController` loads its address with GET on Retry. It is the page's, not the
    //      controller's, so it follows the page through tabs. Cleared when a Back or Forward commits (the last main frame action was one). [CN] 此 web view 的页面以不小于 400 的状态码应答了表单 POST（或其他非 GET 请求）：
    //      `CYLWebBrowserViewController` 在重试时以 GET 加载其地址。它属于页面而不是控制器，因此随页面在标签页之间保持。后退或前进提交时清除（最近一次主框架动作是它们之一）。
    var retryLoadsWithGET = false
    private var lastMainFrameActionMovedInHistory = false
    private var lastMainFrameActionType: WKNavigationType = .other

    // [EN] True when the last failure was a provisional one (the load never committed: the page that was on screen is still the web view's page) of a main frame action that was not a Back, a Forward
    //      or a reload. A reload that fails, and a failure after the commit, are of the page itself and a step in the history; a form POST or a link to the same address is not. Read by
    //      `CYLWebBrowserViewController` in its failure handler. [CN] 最近一次失败是 provisional 失败（加载从未提交：之前在屏幕上的页面仍是 web view 的页面），且主框架动作不是后退、前进或重新加载时为 true。
    //      失败的重新加载与提交之后的失败属于页面自己，是历史中的一步；表单 POST 或指向同一地址的链接则不是。由 `CYLWebBrowserViewController` 在其失败回调中读取。
    private(set) var provisionalFailureCoveredShownPage = false

    // [EN] The HTTP status of the answer that each history entry was loaded with (0: none, or kept by the container), so a Back or Forward to a page that was answered with 400 or more shows its error page again
    //      (the page comes from WebKit's cache without a new answer). `pendingEntryStatus` is the status of the answer on its way to the commit; a container may set it (for example to 0 for a page it keeps).
    // [CN] 每个历史条目加载时所得应答的 HTTP 状态码（0：没有，或由容器保留），因此后退或前进到曾以不小于 400 的状态码应答的页面时，再次显示其错误页（页面来自 WebKit 缓存，没有新的应答）。
    //      `pendingEntryStatus` 是正在走向提交的应答的状态码；容器可以改写它（例如对它保留的页面写 0）。
    private let entryStatuses = NSMapTable<WKBackForwardListItem, NSNumber>.weakToStrongObjects()
    var pendingEntryStatus: Int?
    var currentEntryStatus: Int {
        backForwardList.currentItem.flatMap { entryStatuses.object(forKey: $0)?.intValue } ?? 0
    }

    /// [EN] Called when a new document of the main frame commits, after the status of its history entry is stored and before `navigationRefusedHandler`. [CN] 主框架的新文档提交时调用，在其历史条目的状态码保存之后、`navigationRefusedHandler` 之前。
    var navigationCommittedHandler: ((WKWebView) -> Void)?

    // [EN] 2. After the response arrives, decide whether to navigate.
    // [CN] 2、在收到响应后，决定是否跳转
    @objc(webView:decidePolicyForNavigationResponse:decisionHandler:)
    open func webView(_ webView: WKWebView, decidePolicyFor navigationResponse: WKNavigationResponse, decisionHandler: @escaping @MainActor (WKNavigationResponsePolicy) -> Void) {
        // [EN] Since iOS 12 the response headers no longer return Set-Cookie. The package supports iOS 15+, so only
        //      the cookie store branch is left (the Objective-C code read Set-Cookie from the headers below iOS 11).
        // [CN] iOS 12 之后，响应头里 Set-Cookie 不再返回。本包只支持 iOS 15+，因此只保留 cookie store 的分支
        //      （Objective-C 代码在 iOS 11 以下从响应头读取 Set-Cookie）。
        // [EN] [COOKIE 4] Sync the WKWebView cookie to NSHTTPCookieStorage.
        // [CN] 【COOKIE 4】同步 WKWebView cookie 到 NSHTTPCookieStorage。
        CYLWebViewCookieManager.copyWKHTTPCookieStoreToNSHTTPCookieStorage(forWebViewOniOS11: webView, withCompletion: nil)

        // [EN] A container (`CYLWebBrowserViewController`) hears the answers that are shown, after the app's own delegate decided to allow them; this class does nothing with them.
        // [CN] 容器（`CYLWebBrowserViewController`）在 App 自己的 delegate 决定允许之后，得知将要显示的应答；本类自己不处理它们。
        let observer = navigationResponseHandler
        let reported: @MainActor (WKNavigationResponsePolicy) -> Void = { [weak self] policy in
            decisionHandler(policy)
            if policy == .allow {
                if navigationResponse.isForMainFrame { self?.pendingEntryStatus = (navigationResponse.response as? HTTPURLResponse)?.statusCode }
                observer?(webView, navigationResponse)
            } else if navigationResponse.isForMainFrame {
                // [EN] A download or a cancelled answer: the load ends without a commit, the page on screen stays. [CN] 下载或被取消的应答：加载没有提交就结束，屏幕上的页面保持不变。
                self?.restorePageRulesOfTheShownPage()
            }
        }
        let mainDelegate = realNavigationDelegate
        if mainDelegate?.webView?(webView, decidePolicyFor: navigationResponse, decisionHandler: reported) == nil {
            reported(.allow)
        }
    }

    /// [EN] Called with each answer of a navigation that the web view shows (after the app's delegate allowed it). A container such as `CYLWebBrowserViewController`
    ///      watches the status here, so it does not take the delegate slot. [CN] 每个将被显示的导航应答（App 的 delegate 允许之后）都会调用。`CYLWebBrowserViewController` 等容器在此监听状态码，因此不占用 delegate 位置。
    public var navigationResponseHandler: ((WKWebView, WKNavigationResponse) -> Void)?

    // [EN] The navigation that started last and the address it asked for (`webView.url` is that address while a navigation is provisional).
    // [CN] 最近开始的导航及其请求的地址（导航处于 provisional 阶段时，`webView.url` 就是该地址）。
    private var provisionalNavigation: WKNavigation?
    private var provisionalURL: URL?
    private var allowedActionsAtStart = 0

    /// [EN] Called when WebKit shows `about:blank` for an address that the navigation asked for (an address it refuses to open, such as port 9). Measured on iOS 26.5: no failure call arrives, only
    ///      `didStartProvisional` with that address, then `didCommit` and `didFinish` with `about:blank`; this handler reports it. Measured on iOS 27.2: `didFailProvisional` with error 103 (`WebKitErrorDomain`),
    ///      and the web view stays on the page before it; this handler is not called there (the normal failure path reports it). Also called for Back or Forward to the history entry kept for such an address (its `url` is `about:blank`, its `initialURL` the refused address). Never called for a navigation that asked for `about:blank` itself.
    /// [CN] 当 WebKit 对导航所请求的地址显示 `about:blank` 时调用（WebKit 拒绝打开的地址，如 9 端口）。iOS 26.5 实测：没有任何失败回调，只有带该地址的 `didStartProvisional`，
    ///      随后是 `about:blank` 的 `didCommit` 与 `didFinish`；由本回调报告。iOS 27.2 实测：`didFailProvisional`，错误 103（`WebKitErrorDomain`），web view 停留在之前的页面；
    ///      那里不会调用本回调（由正常的失败路径报告）。后退或前进到为这种地址保留的历史条目（其 `url` 是 `about:blank`，`initialURL` 是被拒绝的地址）时也会调用。导航本身请求 `about:blank` 时绝不调用。
    public var navigationRefusedHandler: ((WKWebView, URL) -> Void)?

    @objc(webView:didStartProvisionalNavigation:)
    open func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation?) {
        provisionalNavigation = navigation
        provisionalURL = webView.url
        allowedActionsAtStart = allowedMainFrameActions
        // [EN] The status of an answer that never committed (its body stalled and the load was stopped) must not reach the entry of a later navigation that gets no answer (a page from the page cache). [CN] 从未提交的应答（正文停滞、加载被停止）的状态码不能落到之后没有应答的导航（来自页面缓存的页面）的条目上。
        pendingEntryStatus = nil
        realNavigationDelegate?.webView?(webView, didStartProvisionalNavigation: navigation)
    }

    // [EN] A server redirect of the provisional navigation asks the app's delegate again (its action counts in `allowedMainFrameActions`): the count the navigation started with moves along, so a failure after the redirect
    //      still gives the page on screen its rules back (it is the same navigation; only a newer navigation changes the count behind its back).
    // [CN] 供应阶段导航的服务器重定向会再次询问 App 的 delegate（其动作计入 `allowedMainFrameActions`）：导航开始时记下的计数随之移动，因此重定向之后的失败仍会让屏幕上的页面恢复它的规则
    //      （仍是同一次导航；只有更新的导航才会在背后改变计数）。
    @objc(webView:didReceiveServerRedirectForProvisionalNavigation:)
    open func webView(_ webView: WKWebView, didReceiveServerRedirectForProvisionalNavigation navigation: WKNavigation?) {
        if navigation === provisionalNavigation { allowedActionsAtStart = allowedMainFrameActions }
        realNavigationDelegate?.webView?(webView, didReceiveServerRedirectForProvisionalNavigation: navigation)
    }

    // [EN] Called when the page content starts to arrive.
    // [CN] 页面内容开始返回时调用
    @objc(webView:didCommitNavigation:)
    open func webView(_ webView: WKWebView, didCommit navigation: WKNavigation!) {
        if let item = webView.backForwardList.currentItem {
            if let status = pendingEntryStatus {
                entryStatuses.setObject(NSNumber(value: status), forKey: item)
            } else if !lastMainFrameActionMovedInHistory {
                entryStatuses.removeObject(forKey: item)
            }
        }
        pendingEntryStatus = nil
        // [EN] The rules of the address that committed now switch the hooks of the page on screen (also for a page that returns from the page cache). [CN] 提交的地址的规则此时切换屏幕上页面的 hook（从页面缓存返回的页面也是）。
        cylEngine?.config.pageCommitted(forPageURL: webView.url)
        cylEngine?.pageCommitted()
        navigationCommittedHandler?(webView)
        // [EN] Only when the start of this very navigation was seen (a `nil` navigation must not match a `nil` start). [CN] 仅当见到这次导航自己的开始（`nil` 不能与 `nil` 的开始相等）。
        if let navigation, navigation === provisionalNavigation, webView.url?.absoluteString == "about:blank" {
            if let asked = provisionalURL, asked.scheme?.lowercased() != "about" {
                navigationRefusedHandler?(webView, asked)
            } else if lastMainFrameActionMovedInHistory, let entry = webView.backForwardList.currentItem?.initialURL, entry.scheme?.lowercased() != "about" {
                // [EN] Back or Forward to the history entry that WebKit kept for a refused address: its `url` is `about:blank`, its `initialURL` is the address that was asked for (measured on iOS 26.5).
                //      The navigation starts with `about:blank` as the address, so the check above does not see it. An entry that was `about:blank` itself has `about:blank` as `initialURL`: no report.
                // [CN] 后退或前进到 WebKit 为被拒绝地址保留的历史条目：其 `url` 是 `about:blank`，`initialURL` 是所请求的地址（iOS 26.5 实测）。导航开始时地址就是 `about:blank`，所以上面的检查看不到它。
                //      本身就是 `about:blank` 的条目，其 `initialURL` 也是 `about:blank`：不报告。
                navigationRefusedHandler?(webView, entry)
            }
        }
        provisionalNavigation = nil
        provisionalURL = nil
        lastCommittedURL = webView.url
        if lastMainFrameActionMovedInHistory {
            lastMainFrameActionMovedInHistory = false
            retryLoadsWithGET = false
        }
        // [EN] FIX: [18] `didCommit` is called for a new document (not for a `#fragment` change or `pushState`, which keep the document), and also for a page that returns from the
        //      page cache (Back or Forward): the native requests of the page that this document replaces are cancelled.
        // [CN] FIX: [18] `didCommit` 在新文档提交时调用（`#fragment` 变化与 `pushState` 保持原文档，不会调用），从页面缓存返回的页面（后退或前进）也会调用：
        //      被本文档取代的页面所发起的原生请求会被取消。
        cylEngine?.cancelAjaxRequests()
        // FIX: issue #78
        if cylNeedsClearBackForwardListOnCommit {
            cylNeedsClearBackForwardListOnCommit = false
            cylClearBackForwardListKeepingCurrentItem()
        }

        let mainDelegate = realNavigationDelegate
        mainDelegate?.webView?(webView, didCommit: navigation)
    }

    // [EN] Called with every failure of a navigation (a provisional one too), before the app's own delegate hears it. A
    //      container such as `CYLWebBrowserViewController` watches failures here, so it does not take the delegate slot.
    // [CN] 每次导航失败（包括 provisional 阶段）都会调用，先于 App 自己的 delegate。`CYLWebBrowserViewController`
    //      等容器在此监听失败，因此不占用 delegate 位置。
    @objc public var navigationFailureHandler: ((WKWebView, Error) -> Void)?

    @objc(webView:didFailProvisionalNavigation:withError:)
    open func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        // [EN] The load ended without a commit: the page on screen gets the rules of its own address again, unless a newer navigation took over (its `-999` for this one must not undo the rules of that navigation).
        // [CN] 加载没有提交就结束：屏幕上的页面重新得到它自己地址的规则，除非更新的导航已接手（它对本次导航产生的 `-999` 不能撤销那次导航的规则）。
        if navigation === provisionalNavigation, allowedActionsAtStart == allowedMainFrameActions {
            restorePageRulesOfTheShownPage()
        }
        pendingEntryStatus = nil
        provisionalFailureCoveredShownPage = lastMainFrameActionType != .backForward && lastMainFrameActionType != .reload
        navigationFailureHandler?(webView, error)
        realNavigationDelegate?.webView?(webView, didFailProvisionalNavigation: navigation, withError: error)
    }

    @objc(webView:didFailNavigation:withError:)
    open func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        pendingEntryStatus = nil
        provisionalFailureCoveredShownPage = false
        navigationFailureHandler?(webView, error)
        realNavigationDelegate?.webView?(webView, didFail: navigation, withError: error)
    }

    // [EN] 3. Called when the navigation finishes.
    // [CN] 3、页面跳转完成时调用
    @objc(webView:didFinishNavigation:)
    open func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        let mainDelegate = realNavigationDelegate

        mainDelegate?.webView?(webView, didFinish: navigation)

        // [EN] Preload the next web view.
        // [CN] 预加载下一个 WebView
        prepareNextWebViewIfNeed()
    }

    // [EN] 4. Called when the server's trust has to be checked.
    // [CN] 4、需要校验服务器可信度时调用
    @objc(webView:didReceiveAuthenticationChallenge:completionHandler:)
    open func webView(_ webView: WKWebView, didReceive challenge: URLAuthenticationChallenge, completionHandler: @escaping @MainActor (URLSession.AuthChallengeDisposition, URLCredential?) -> Void) {
        let mainDelegate = realNavigationDelegate
        if mainDelegate?.webView?(webView, didReceive: challenge, completionHandler: completionHandler) == nil {
            completionHandler(.performDefaultHandling, nil)
        }
    }

    /// [EN] The web content process ended (memory pressure, a crash, the app back from a long time in the background).
    /// [EN] The web view is marked `cylInvalid`, so the pool does not hand it out again. A real delegate that
    /// [EN] implements this method gets the call and decides; otherwise the page is loaded again, as WebKit does for
    /// [EN] a delegate without this method (a web view that waits in the pool is left alone).
    /// [CN] WebContent 进程结束（内存压力、崩溃、App 长时间后台后返回）。WebView 被标记为 `cylInvalid`，
    /// [CN] 复用池不会再次发放它。真实 delegate 实现了本方法时由它处理；否则重新加载页面，与 WebKit 对未实现本方法的
    /// [CN] delegate 的处理一致（在复用池中等待的 WebView 不做处理）。
    @objc(webViewWebContentProcessDidTerminate:)
    open func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        cylInvalid = true
        if let mainDelegate = realNavigationDelegate,
           mainDelegate.responds(to: #selector(WKNavigationDelegate.webViewWebContentProcessDidTerminate(_:))) {
            mainDelegate.webViewWebContentProcessDidTerminate?(webView)
            return
        }
        if CYLWebViewPool.sharedInstance().isWaitingInPool(webView) {
            return
        }
        if webView.url != nil {
            webView.reload()
        }
    }

    // MARK: - WKUIDelegate

    /// [EN] Decides a page's request for the camera or the microphone (`getUserMedia`). nil (the default): the system
    /// [EN] asks the user, as a web view without this delegate method does. Set it to answer in the app, for example
    /// [EN] to grant only the app's own origins.
    /// [CN] 决定页面对摄像头或麦克风的请求（`getUserMedia`）。nil（默认）：由系统询问用户，与未实现该 delegate 方法的
    /// [CN] WebView 相同。设置后由 App 作答，例如只允许自有来源。
    @objc public var mediaCapturePermissionHandler: ((WKSecurityOrigin, WKFrameInfo, WKMediaCaptureType, @escaping (WKPermissionDecision) -> Void) -> Void)?

    @objc(webView:requestMediaCapturePermissionForOrigin:initiatedByFrame:type:decisionHandler:)
    open func webView(_ webView: WKWebView, requestMediaCapturePermissionFor origin: WKSecurityOrigin, initiatedByFrame frame: WKFrameInfo, type: WKMediaCaptureType, decisionHandler: @escaping @MainActor (WKPermissionDecision) -> Void) {
        if let handler = mediaCapturePermissionHandler {
            handler(origin, frame, type) { decision in
                decisionHandler(decision)
            }
        } else {
            decisionHandler(.prompt)
        }
    }

    // [EN] Create a new web view.
    // [CN] 创建一个新的 webView
    @objc(webView:createWebViewWithConfiguration:forNavigationAction:windowFeatures:)
    open func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration, for navigationAction: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
        // [EN] Handles <a target="_blank" href="" >. Cookies are synced too, so the request carries the same cookies
        //      as one loaded with loadRequest.
        // [CN] 针对 <a target="_blank" href="" > 做处理。同时也会同步 cookie， 保持 loadRequest 加载请求携带 cookie 的一致性。
        if !(navigationAction.targetFrame?.isMainFrame ?? false) {
            webView.load(CYLWebViewCookieManager.fixRequest(navigationAction.request) as URLRequest)
        }
        return nil
    }

    // [EN] The alert panel of the web view.
    // [CN] webView 中的提示弹窗
    @objc(webView:runJavaScriptAlertPanelWithMessage:initiatedByFrame:completionHandler:)
    open func webView(_ webView: WKWebView, runJavaScriptAlertPanelWithMessage message: String, initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping @MainActor () -> Void) {
        if !canShowPanel(with: webView) {
            completionHandler()
            return
        }

        let alertController = UIAlertController(title: "", message: message, preferredStyle: .alert)
        alertController.addAction(UIAlertAction(title: "确认", style: .default, handler: { _ in
            completionHandler()
        }))

        // [EN] Without a view controller to present on, WebKit's handler must still be called (it raises when released).
        // [CN] 没有可用来弹出的 view controller 时也必须调用 WebKit 的 handler（未调用就释放会抛异常）。
        guard let topPresentedViewController = self.topPresentedViewController(), topPresentedViewController.presentingViewController == nil else {
            completionHandler()
            return
        }
        topPresentedViewController.present(alertController, animated: true, completion: nil)
    }

    // [EN] The confirm panel of the web view.
    // [CN] webView 中的确认弹窗
    @objc(webView:runJavaScriptConfirmPanelWithMessage:initiatedByFrame:completionHandler:)
    open func webView(_ webView: WKWebView, runJavaScriptConfirmPanelWithMessage message: String, initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping @MainActor (Bool) -> Void) {
        if !canShowPanel(with: webView) {
            completionHandler(false)
            return
        }

        let alertController = UIAlertController(title: "", message: message, preferredStyle: .alert)

        alertController.addAction(UIAlertAction(title: "取消", style: .cancel, handler: { _ in
            completionHandler(false)
        }))
        alertController.addAction(UIAlertAction(title: "确定", style: .default, handler: { _ in
            completionHandler(true)
        }))

        guard let topPresentedViewController = self.topPresentedViewController(), topPresentedViewController.presentingViewController == nil else {
            completionHandler(false)
            return
        }
        topPresentedViewController.present(alertController, animated: true, completion: nil)
    }

    // [EN] The text input panel of the web view.
    // [CN] webView 中的输入框
    @objc(webView:runJavaScriptTextInputPanelWithPrompt:defaultText:initiatedByFrame:completionHandler:)
    open func webView(_ webView: WKWebView, runJavaScriptTextInputPanelWithPrompt prompt: String, defaultText: String?, initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping @MainActor (String?) -> Void) {

        // FIX: issue #64
        // [EN] A sync call shows no panel, so handle it before canShowPanelWithWebView; otherwise a sync call made while the
        // [EN] holder view controller is being pushed returned null.
        // [CN] 同步调用不弹框，必须在 canShowPanelWithWebView 之前处理；否则页面在 push 动画期间发起的同步调用会返回 null。
        // [EN] Handle the sync call from CYLJSBridge.
        // [CN] 处理来自 CYLJSBridge 的同步调用
        if cylHandleSyncCall(withPrompt: prompt, defaultText: defaultText, initiatedBy: frame, completionHandler: completionHandler) {
            return
        }

        if !canShowPanel(with: webView) {
            completionHandler(nil)
            return
        }

        let hostString = webView.url?.host
        let sender = hostString ?? "(null)"

        let alertController = UIAlertController(title: prompt, message: sender, preferredStyle: .alert)

        alertController.addTextField { textField in
            textField.text = defaultText
        }
        alertController.addAction(UIAlertAction(title: "确定", style: .default, handler: { [unowned alertController] _ in
            if let textFiled = alertController.textFields?.first {
                if let text = textFiled.text, !text.isEmpty {
                    completionHandler(text)
                } else {
                    completionHandler(nil)
                }
            } else {
                completionHandler(nil)
            }
        }))
        alertController.addAction(UIAlertAction(title: "取消", style: .cancel, handler: { _ in
            completionHandler(nil)
        }))

        guard let topPresentedViewController = self.topPresentedViewController(), topPresentedViewController.presentingViewController == nil else {
            completionHandler(nil)
            return
        }
        topPresentedViewController.present(alertController, animated: true, completion: nil)
    }

    private func canShowPanel(with webView: WKWebView) -> Bool {
        if let vc = webView.cylHolderObject as? UIViewController {
            if vc.isBeingPresented || vc.isBeingDismissed || vc.isMovingToParent || vc.isMovingFromParent {
                return false
            }
        }
        return true
    }

    private func topPresentedViewController() -> UIViewController? {
        // [EN] The root of the window that holds this web view; in a scene-based app (the norm since iOS 13) the app
        //      delegate has no window. Then the key window of a foreground scene.
        // [CN] 承载该 webView 的 window 的根控制器；基于 scene 的 App（iOS 13 起为常态）的 app delegate 没有 window。
        //      其次是处于前台的 scene 的 key window。
        let keyWindow = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .filter { $0.activationState == .foregroundActive }
            .flatMap { $0.windows }
            .first { $0.isKeyWindow }
        var viewController = self.window?.rootViewController ?? keyWindow?.rootViewController ?? UIApplication.shared.delegate?.window??.rootViewController
        while let presentedViewController = viewController?.presentedViewController {
            viewController = presentedViewController
        }
        return viewController
    }

    // MARK: - [EN] When this web view finishes loading, preload the next web view instance so the next page can use it at once [CN] 当前 WebView 加载完时，先预加载下一个 WebView 实例，以备下个页面可以直接使用

    private func prepareNextWebViewIfNeed() {
        // [EN] Only when the pool holds this web view class was this web view created by the pool; only then is the
        //      next web view instance preloaded.
        // [CN] 只有当 WebViewPool 里包含 WebView class 类型，说明当前 WebView 是通过 WebViewPool 创建出来的，此时才需要预加载下一个 WebView 实例
        // [EN] `classForCoder`, not `type(of: self)`: with KVO on the web view the latter is the KVO subclass.
        // [CN] 用 `classForCoder` 而不是 `type(of: self)`：webView 被 KVO 观察时后者是 KVO 子类。
        let webViewClass: AnyClass = classForCoder
        if CYLWebViewPool.sharedInstance().containsReusableWebView(with: webViewClass) {
            CYLWebViewPool.sharedInstance().enqueueWebView(with: webViewClass)
        }
    }

    // MARK: -
    // MARK: WKNavigationDelegate Forwarder

    // [EN] The web view is always its own navigation delegate; the delegate set from outside is kept as the real
    //      delegate. It is stored before `super.navigationDelegate` is set, because WebKit asks `responds(to:)` at
    //      that moment.
    // [CN] WebView 始终是自己的 navigation delegate；外部设置的 delegate 作为真实 delegate 保存。先保存它再设置
    //      `super.navigationDelegate`，因为 WebKit 在设置时就会询问 `responds(to:)`。
    open override var navigationDelegate: WKNavigationDelegate? {
        get {
            return super.navigationDelegate
        }
        set {
            realNavigationDelegate = (newValue !== self ? newValue : nil)
            super.navigationDelegate = newValue != nil ? self : nil
        }
    }

    open override func responds(to aSelector: Selector!) -> Bool {
        return super.responds(to: aSelector) || (realNavigationDelegate?.responds(to: aSelector) ?? false)
    }

    // [EN] Replaces `methodSignatureForSelector:` / `forwardInvocation:`, which Swift cannot override: a selector this
    //      class does not implement goes to the real delegate when it responds to it.
    // [CN] 代替 Swift 无法重写的 `methodSignatureForSelector:` / `forwardInvocation:`：本类未实现的 selector，
    //      在真实 delegate 能响应时转发给它。
    open override func forwardingTarget(for aSelector: Selector!) -> Any? {
        if let delegate = realNavigationDelegate, delegate.responds(to: aSelector) {
            return delegate
        }
        return super.forwardingTarget(for: aSelector)
    }
}
