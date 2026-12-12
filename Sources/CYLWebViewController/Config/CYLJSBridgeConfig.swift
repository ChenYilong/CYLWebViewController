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

// [EN] The http / https registration with WebKit is process-wide, while `enableAjaxHook` belongs to one engine: count
//      the configs that have it on, and unregister only when none has.
// [CN] 向 WebKit 注册 http / https 是进程级的，而 `enableAjaxHook` 属于单个 engine：记录开启它的 config 数量，
//      只有全部关闭时才取消注册。
private var ajaxHookEnabledCount = 0
private let ajaxHookCountLock = NSLock()

/**
 [EN] Configures the behaviour of the JSBridge; manages the JSBridge configuration of the native side and the H5 side
 in one place.
 [CN] 配置 JSBridge 的行为，统一管理 Native 和 H5 侧对 JSBridge 的配置。
 */
@objc(CYLJSBridgeConfig)
public class CYLJSBridgeConfig: NSObject {

    private weak var engine: CYLJSBridgeEngine?
    private var storedEnableAjaxHook = false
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
        // [EN] A released config no longer counts; the schemes stay registered until a config turns the hook off.
        // [CN] 释放的 config 不再计数；scheme 保持注册，直到有 config 关闭 hook。
        ajaxHookCountLock.lock()
        if countedInAjaxHook {
            ajaxHookEnabledCount -= 1
        }
        ajaxHookCountLock.unlock()
    }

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

            ajaxHookCountLock.lock()
            if newValue && !countedInAjaxHook {
                ajaxHookEnabledCount += 1
                countedInAjaxHook = true
            } else if !newValue && countedInAjaxHook {
                ajaxHookEnabledCount -= 1
                countedInAjaxHook = false
            }
            let othersEnabled = ajaxHookEnabledCount > 0
            ajaxHookCountLock.unlock()

            if CYLJSBridgeEngine.ajaxHookMode == .protocolHook {
                if newValue {
                    URLProtocol.cylRegisterScheme("https")
                    URLProtocol.cylRegisterScheme("http")
                } else if !othersEnabled {
                    // [EN] Another engine still has the hook on: keep the schemes, or its bodies would be lost.
                    // [CN] 仍有其他 engine 开启 hook 时保留注册，否则它的 body 会丢失。
                    URLProtocol.cylUnregisterScheme("https")
                    URLProtocol.cylUnregisterScheme("http")
                }
            }

            let script = "window.CYLJSBridgeConfig.enableAjaxHook(\(newValue ? 1 : 0))"
            evaluateConfigScript(script)
        }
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
            evaluateConfigScript(script)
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
            evaluateConfigScript(script)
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
            return globalAjaxDelegateManager
        }
        set {
            globalAjaxDelegateManager = newValue
        }
    }

    // MARK: - private

    private func evaluateConfigScript(_ script: String) {
        if engine?.bridgeReady == true {
            CYLJSBridgeJSExecutor.evaluateJavaScript(script, in: engine?.webView, completionHandler: nil)
        } else {
            let userScript = WKUserScript(source: script, injectionTime: .atDocumentStart, forMainFrameOnly: false)
            engine?.webView?.configuration.userContentController.addUserScript(userScript)
        }
    }
}
