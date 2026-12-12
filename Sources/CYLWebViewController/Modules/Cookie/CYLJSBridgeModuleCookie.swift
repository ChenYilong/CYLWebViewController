//
//  CYLJSBridgeModuleCookie.swift
//  CYLJSBridge
//
//  Created by karos li on 2019/8/1.
//  Copyright © 2019 karosli. All rights reserved.
//

import Foundation

@objc(CYLJSBridgeModuleCookie)
public class CYLJSBridgeModuleCookie: NSObject, CYLJSBridgeModule {

    private let queue: OperationQueue

    @objc public class func moduleName() -> String {
        return "cookie"
    }

    @objc public class func isSingleton() -> Bool {
        return true
    }

    @objc(initWithEngine:context:)
    public required init(engine: CYLJSBridgeEngine, context: Any?) {
        queue = OperationQueue()
        super.init()
    }

    @objc public func methodInvokeQueue() -> OperationQueue? {
        return queue
    }

    // [EN] Used to make sure the jsbridge is ready.
    // [CN] 用于确定 jsbridge 已经准备好了
    @objc(bridgeReady:params:responseCallback:)
    func bridgeReady(_ engine: CYLJSBridgeEngine, params: [String: Any]?, responseCallback: (([String: Any]?) -> Void)?) {
        // nothing
    }

    /**
     [EN] Hooks cookie changes and syncs the WKWebView cookie to NSHTTPCookieStorage.

     For example:
     run the statement below in the H5 console
     > document.cookie='qq=55x; domain=172.16.12.72; path=/; expires=Mon, 01 Aug 2050 06:44:35 GMT; Secure'

     and the method below is called. After it has run, the result of the cookie sync can be checked:
     > Python BinaryCookieReader.py ./Cookies.binarycookies
     Cookie : qq=55 x; domain=172.16.12.72; path=/; expires=Mon, 01 Aug 2050; Secure

     > Python BinaryCookieReader.py ./com.xxx.CYLWebview.binarycookies
     Cookie : qq=55 x; domain=172.16.12.72; path=/; expires=Mon, 01 Aug 2050; Secure

     [CN] Hook cookie 修改操作，把 WKWebView cookie 同步给 NSHTTPCookieStorage

     比如：
     H5 控制台执行如下语句
     > document.cookie='qq=55x; domain=172.16.12.72; path=/; expires=Mon, 01 Aug 2050 06:44:35 GMT; Secure'

     就会触发下方方法的调用。执行完方法后，可以去查看 cookie 同步的结果：
     > Python BinaryCookieReader.py ./Cookies.binarycookies
     Cookie : qq=55 x; domain=172.16.12.72; path=/; expires=Mon, 01 Aug 2050; Secure

     > Python BinaryCookieReader.py ./com.xxx.CYLWebview.binarycookies
     Cookie : qq=55 x; domain=172.16.12.72; path=/; expires=Mon, 01 Aug 2050; Secure

     */
    @objc(setCookie:params:responseCallback:)
    func setCookie(_ engine: CYLJSBridgeEngine, params: [String: Any]?, responseCallback: (([String: Any]?) -> Void)?) {
        guard let cookieString = params?["cookie"] as? String, !cookieString.isEmpty else {
            return
        }

        var properties = [HTTPCookiePropertyKey: Any](minimumCapacity: 6)
        let segements = cookieString.components(separatedBy: ";")
        for (i, seg) in segements.enumerated() {
            let trimSeg = seg.trimmingCharacters(in: .whitespaces)
            let keyWithValues = trimSeg.components(separatedBy: "=")
            if keyWithValues.count == 2 && !keyWithValues[0].isEmpty {
                let trimKey = keyWithValues[0].trimmingCharacters(in: .whitespaces)
                let trimValue = keyWithValues[1].trimmingCharacters(in: .whitespaces)

                if i == 0 {
                    properties[.name] = trimKey
                    properties[.value] = trimValue
                } else if trimKey == "domain" {
                    properties[.domain] = trimValue
                } else if trimKey == "path" {
                    properties[.path] = trimValue
                } else if trimKey == "expires" && !trimValue.isEmpty {
                    properties[.expires] = CYLWebViewCookieManager.cookieDateFormatter().date(from: trimValue)
                } else {
                    // [EN] Setting it may have no effect, but this is the fallback: only constants such as
                    //      NSHTTPCookieName used as keys are recognized by NSHTTPCookie.
                    // [CN] 虽然设置可能也不会生效，但是在这里做个兜底。因为必须设置 NSHTTPCookieName 这样的常量作为键，NSHTTPCookie 才能识别。
                    properties[HTTPCookiePropertyKey(trimKey)] = trimValue
                }
            } else if keyWithValues.count == 1 && !keyWithValues[0].isEmpty {
                // [EN] This is an attribute with a single key.
                // [CN] 说明是单个 key 的属性
                let trimKey = keyWithValues[0].trimmingCharacters(in: .whitespaces)
                if trimKey == "Secure" {
                    properties[.secure] = true
                } else {
                    // [EN] NSHTTPCookie does not support setting the HTTPOnly attribute; it is still set as a
                    //      fallback, although it may have no effect.
                    // [CN] 虽然 NSHTTPCookie 不支持 HTTPOnly 属性设置，还是做个兜底设置，虽然可能也不会生效。
                    properties[HTTPCookiePropertyKey(trimKey)] = true
                }
            }
        }

        if !properties.isEmpty, let cookieObject = HTTPCookie(properties: properties) {
            HTTPCookieStorage.shared.setCookie(cookieObject)
        }
    }

    /**
     [EN] Hooks cookie reads and returns the NSHTTPCookieStorage cookie to H5.

     For example:
     run the statement below in the H5 console
     > document.cookie
     > qq=55x; name=66y;

     [CN] Hook cookie 读取操作，把 NSHTTPCookieStorage cookie 返回给 H5

     比如：
     H5 控制台执行如下语句
     > document.cookie
     > qq=55x; name=66y;

    */
    @objc(cookie:params:responseCallback:)
    func cookie(_ engine: CYLJSBridgeEngine, params: [String: Any]?, responseCallback: (([String: Any]?) -> Void)?) {
        // FIX: issue #75
        // [CN] url 可能不是字符串，或含中文/空格导致 URLWithString 返回 nil，cookiesForURL:nil 会崩溃。
        // [EN] The url may not be a string, or contain characters (Chinese, spaces) that make URLWithString return nil;
        // [EN] cookiesForURL: crashes on nil.
        let url = params?["url"] as? String
        var cookieURL = url.flatMap { URL(string: $0) }
        if cookieURL == nil, let url = url,
           let encodedURL = url.addingPercentEncoding(withAllowedCharacters: .urlFragmentAllowed) {
            cookieURL = URL(string: encodedURL)
        }
        guard let cookieURL = cookieURL else {
            responseCallback?(["cookie": ""])
            return
        }

        let availableCookie = HTTPCookieStorage.shared.cookies(for: cookieURL) ?? []
        if !availableCookie.isEmpty {
            let reqHeader = HTTPCookie.requestHeaderFields(with: availableCookie)
            let cookieStr = reqHeader["Cookie"]
            responseCallback?(["cookie": cookieStr ?? ""])
        } else {
            responseCallback?(["cookie": ""])
        }
    }
}
