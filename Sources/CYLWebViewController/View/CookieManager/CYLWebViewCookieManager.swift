//
//  CYLWebViewCookieManager.swift
//  CYLJSBridge
//
//  Created by karos li on 2019/7/29.
//  Copyright © 2019 karosli. All rights reserved.
//

import Foundation
import WebKit

@objc(CYLWebViewCookieManager)
public class CYLWebViewCookieManager: NSObject {

    /// [EN] Syncs the cookies of the first (page) request.
    /// [CN] 用于同步首个同步请求的 cookie
    @objc(syncRequestCookie:)
    public class func syncRequestCookie(_ request: NSMutableURLRequest) {
        guard let url = request.url else {
            return
        }

        let availableCookie = HTTPCookieStorage.shared.cookies(for: url) ?? []
        if !availableCookie.isEmpty {
            let reqHeader = HTTPCookie.requestHeaderFields(with: availableCookie)
            let cookieStr = reqHeader["Cookie"]
            request.setValue(cookieStr, forHTTPHeaderField: "Cookie")
        }
    }

    /// [EN] Syncs only the HttpOnly cookies of a request.
    /// [CN] 仅用于用于同步请求的 htp only cookie
    @objc(onlySyncRequestHttpOnlyCookie:)
    public class func onlySyncRequestHttpOnlyCookie(_ request: NSMutableURLRequest) {
        guard let url = request.url else {
            return
        }

        let availableCookie = HTTPCookieStorage.shared.cookies(for: url) ?? []
        if !availableCookie.isEmpty {
            // [EN] Joined with "; " and without a name that the header already holds (`a=1b=2;` corrupted both cookies).
            // [CN] 用 "; " 连接，且不重复添加请求头中已有的名称（`a=1b=2;` 会破坏两个 cookie）。
            var pairs = (request.value(forHTTPHeaderField: "Cookie") ?? "")
                .components(separatedBy: ";")
                .map { $0.trimmingCharacters(in: .whitespaces) }
                .filter { !$0.isEmpty }
            let names = Set(pairs.map { $0.components(separatedBy: "=").first ?? "" })
            for cookie in availableCookie where cookie.isHTTPOnly && !names.contains(cookie.name) {
                pairs.append("\(cookie.name)=\(cookie.value)")
            }
            request.setValue(pairs.joined(separator: "; "), forHTTPHeaderField: "Cookie")
        }
    }

    /// [EN] The script that syncs the cookies of Ajax requests.
    /// [CN] 用于同步 ajax 请求的 cookie
    @objc(ajaxCookieScripts)
    public class func ajaxCookieScripts() -> String {
        var cookieScript = ""
        for cookie in HTTPCookieStorage.shared.cookies ?? [] {
            // Skip cookies that will break our script
            if cookie.value.contains("'") {
                continue
            }
            // Create a line that appends this cookie to the web view's document's cookies
            cookieScript += "document.cookie='\(cookie.name)=\(cookie.value);"
            // [EN] `domain` and `path` are never nil in Swift, so both are always written (the Objective-C checks
            //      `cookie.domain || …` and `cookie.path || …` only skipped nil).
            // [CN] Swift 中 `domain` 与 `path` 不会为 nil，因此总是写入（Objective-C 的 `cookie.domain || …`、
            //      `cookie.path || …` 判断只跳过 nil）。
            cookieScript += "domain=\(cookie.domain);"
            cookieScript += "path=\(cookie.path);"
            if let expiresDate = cookie.expiresDate {
                cookieScript += "expires=\(cookieDateFormatter().string(from: expiresDate));"
            }
            if cookie.isSecure {
                // [EN] Only https requests can carry this cookie.
                // [CN] 只有 https 请求才能携带该 cookie
                cookieScript += "Secure;"
            }
            if cookie.isHTTPOnly {
                // [EN] Keeps the native cookie complete; with HTTPOnly the cookie cannot be read through document.cookie.
                // [CN] 保持 native 的 cookie 完整性，当 HTTPOnly 时，不能通过 document.cookie 来读取该 cookie。
                cookieScript += "HTTPOnly;"
            }
            cookieScript += "'\n"
        }

        return cookieScript
    }

    /// [EN] Syncs the cookies of a redirected request. Returns a mutable copy with the `Cookie` header set (a Swift
    /// [EN] `URLRequest` is a value, so the request passed in is not changed in place).
    /// [CN] 用于同步重定向请求的 cookie。返回设置了 `Cookie` 请求头的可变副本（Swift 的 `URLRequest` 是值类型，
    /// [CN] 因此不会原地修改传入的请求）。
    @objc(fixRequest:)
    public class func fixRequest(_ request: URLRequest) -> NSMutableURLRequest {
        // [EN] The copy of an NSURLRequest cannot fail in practice; if it did, the request is rebuilt from its parts
        //      instead of becoming a request to nothing.
        // [CN] NSURLRequest 的拷贝实际上不会失败；万一失败，用请求的各部分重建，而不是变成一个没有 URL 的请求。
        guard let fixedRequest = (request as NSURLRequest).mutableCopy() as? NSMutableURLRequest else {
            let rebuilt = NSMutableURLRequest()
            rebuilt.url = request.url
            rebuilt.httpMethod = request.httpMethod ?? "GET"
            rebuilt.allHTTPHeaderFields = request.allHTTPHeaderFields
            rebuilt.httpBody = request.httpBody
            return rebuilt
        }

        var array: [String] = []
        let cookies = request.url.flatMap { HTTPCookieStorage.shared.cookies(for: $0) } ?? []
        for cookie in cookies {
            let value = "\(cookie.name)=\(cookie.value)"
            array.append(value)
        }

        let cookie = array.joined(separator: ";")
        fixedRequest.setValue(cookie, forHTTPHeaderField: "Cookie")
        return fixedRequest
    }

    @objc(copyNSHTTPCookieStorageToWKHTTPCookieStoreForWebViewOniOS11:withCompletion:)
    public class func copyNSHTTPCookieStorageToWKHTTPCookieStore(forWebViewOniOS11 webView: WKWebView, withCompletion completion: (() -> Void)?) {
        let cookies = HTTPCookieStorage.shared.cookies ?? []
        let cookieStroe = webView.configuration.websiteDataStore.httpCookieStore
        if cookies.isEmpty {
            completion?()
            return
        }
        for cookie in cookies {
            cookieStroe.setCookie(cookie) {
                if cookies.last == cookie {
                    completion?()
                    return
                }
            }
        }
    }

    /// [EN] When true, copying the web view's cookies to NSHTTPCookieStorage also removes the cookies of the page's URL
    /// [EN] that the web view no longer has, so a Set-Cookie that deletes a cookie in the WebContent process is mirrored
    /// [EN] in the app. Default false: with the Ajax hook on, cookies set by intercepted responses live only in
    /// [EN] NSHTTPCookieStorage and would be removed too.
    /// [CN] 为 true 时，把 WebView 的 cookie 同步到 NSHTTPCookieStorage 的同时，删除该页面 URL 下 WebView 已不存在的 cookie，
    /// [CN] 使 WebContent 进程中由 Set-Cookie 删除的 cookie 在 App 侧也被删除。默认 false：开启 Ajax hook 时，被拦截的响应设置的
    /// [CN] cookie 只存在于 NSHTTPCookieStorage，会被一并删除。
    @objc public static var removesCookiesMissingInWebView: Bool = false

    @objc(copyWKHTTPCookieStoreToNSHTTPCookieStorageForWebViewOniOS11:withCompletion:)
    public class func copyWKHTTPCookieStoreToNSHTTPCookieStorage(forWebViewOniOS11 webView: WKWebView, withCompletion completion: (() -> Void)?) {
        let cookieStroe = webView.configuration.websiteDataStore.httpCookieStore
        let pageURL = webView.url
        cookieStroe.getAllCookies { cookies in
            if CYLWebViewCookieManager.removesCookiesMissingInWebView, let pageURL = pageURL {
                let storage = HTTPCookieStorage.shared
                for stored in storage.cookies(for: pageURL) ?? [] {
                    var found = false
                    for cookie in cookies {
                        if cookie.name == stored.name && cookie.domain == stored.domain && cookie.path == stored.path {
                            found = true
                            break
                        }
                    }
                    if !found {
                        storage.deleteCookie(stored)
                    }
                }
            }
            if cookies.isEmpty {
                completion?()
                return
            }
            for cookie in cookies {
                HTTPCookieStorage.shared.setCookie(cookie)
                if cookies.last == cookie {
                    completion?()
                    return
                }
            }
        }
    }

    private static let formatter: DateFormatter = {
        // expires=Mon, 01 Aug 2050 06:44:35 GMT
        let formatter = DateFormatter()
        // [EN] A fixed locale: on a zh_CN device "EEE" / "MMM" would give "周一" / "8月" and the cookie date could not be parsed.
        // [CN] 固定 locale：在 zh_CN 设备上 "EEE" / "MMM" 会得到 "周一" / "8月"，cookie 的日期无法解析。
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(abbreviation: "UTC")
        formatter.dateFormat = "EEE, dd MMM yyyy HH:mm:ss zzz"
        return formatter
    }()

    @objc(cookieDateFormatter)
    public class func cookieDateFormatter() -> DateFormatter {
        return formatter
    }
}
