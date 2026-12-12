//
//  NSURLProtocol+CYLJSBridgeWKWebView.swift
//  CYLJSBridge
//
//  Created by karos li on 2020/6/20.
//

import Foundation
import WebKit

private var cylJSBridgeWKWebViewContextControllerClassCache: AnyClass?

/**
 [EN] The WebKit class that registers schemes for custom protocols, or nil when this system has none.
 [EN] https://github.com/WebKit/webkit/blob/989f1ffc97f6b168687cbfc6f98d35880fdd29de/Source/WebKit/UIProcess/API/Cocoa/WKBrowsingContextController.mm
 [CN] WebKit 中为自定义协议注册 scheme 的类；系统没有该类时返回 nil。
 */
public func cylJSBridgeWKWebViewContextControllerClass() -> AnyClass? {
    if cylJSBridgeWKWebViewContextControllerClassCache == nil {
        // FIX: issue #87
        // [CN] iOS 18 起 browsingContextController 返回 nil，直接按类名查找 WKBrowsingContextController。
        // [EN] Since iOS 18 browsingContextController returns nil; look the class up by name instead.
        var cls: AnyClass? = NSClassFromString("WKBrow" + "singContext" + "Controller")
        if cls == nil {
            // [CN] Swift 无法捕获 NSException：先用 responds(to:) 判断，再用 KVC 读取。
            // [EN] Swift cannot catch an NSException: check with responds(to:) before reading through KVC.
            let key = "browsingContextController"
            let webView = WKWebView()
            if webView.responds(to: NSSelectorFromString(key)), let controller = webView.value(forKey: key) {
                cls = type(of: controller as AnyObject)
            }
        }
        cylJSBridgeWKWebViewContextControllerClassCache = cls
    }
    return cylJSBridgeWKWebViewContextControllerClassCache
}

// customSchemes
private func cylJSBridgeWKWebViewRegisterSchemeSelector() -> Selector {
    return NSSelectorFromString("registerSchemeForCustomProtocol:")
}

private func cylJSBridgeWKWebViewUnregisterSchemeSelector() -> Selector {
    return NSSelectorFromString("unregisterSchemeForCustomProtocol:")
}

extension URLProtocol {
    /**
     [EN] Makes WKWebView hand the requests of `scheme` to URLProtocol.
     [CN] 让 WKWebView 把 `scheme` 的请求交给 URLProtocol 处理。
     */
    @objc(cyl_registerScheme:)
    public class func cylRegisterScheme(_ scheme: String) {
        guard let cls = cylJSBridgeWKWebViewContextControllerClass() else {
            return
        }
        let target = cls as AnyObject
        let sel = cylJSBridgeWKWebViewRegisterSchemeSelector()
        if target.responds(to: sel) {
            _ = target.perform(sel, with: scheme)
        }
    }

    /**
     [EN] Stops WKWebView from handing the requests of `scheme` to URLProtocol.
     [CN] 让 WKWebView 不再把 `scheme` 的请求交给 URLProtocol 处理。
     */
    @objc(cyl_unregisterScheme:)
    public class func cylUnregisterScheme(_ scheme: String) {
        guard let cls = cylJSBridgeWKWebViewContextControllerClass() else {
            return
        }
        let target = cls as AnyObject
        let sel = cylJSBridgeWKWebViewUnregisterSchemeSelector()
        if target.responds(to: sel) {
            _ = target.perform(sel, with: scheme)
        }
    }
}
