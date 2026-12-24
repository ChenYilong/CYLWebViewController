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

    /// [EN] The default path of a cookie set by a page at `url` (RFC 6265 5.1.4): the path up to, not including, its
    ///      last "/"; "/" when that is empty.
    /// [CN] 位于 `url` 的页面所设置 cookie 的默认 path（RFC 6265 5.1.4）：取到最后一个 "/" 之前；为空时为 "/"。
    static func defaultCookiePath(for url: URL?) -> String {
        guard let path = url?.path, path.hasPrefix("/"), let lastSlash = path.lastIndex(of: "/"), lastSlash != path.startIndex else {
            return "/"
        }
        return String(path[..<lastSlash])
    }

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

        // [EN] The string is handed to the system's `Set-Cookie` parser, not turned into a property dictionary by hand: `HTTPCookie(properties:)`
        //      raises an Objective-C exception (the app ends) for a key such as `SameSite`, `Path` or `Port` with the wrong type of value.
        //      A cookie set from JavaScript is never HttpOnly (RFC 6265 5.3), so that segment is dropped; `max-age <= 0` is how a page
        //      deletes a cookie. The parser also stores `domain=a.example` as `.a.example` (the subdomains too, as a browser does) and
        //      gives a cookie without `path` the directory of the page (RFC 6265 5.1.4, as WebKit does for its own copy: with "/" the app held
        //      a second cookie of the same name once the web view's store was copied).
        // [CN] 字符串交给系统的 `Set-Cookie` 解析器，不再手工拼属性字典：`SameSite`、`Path`、`Port` 等 key 带有类型不对的值时，
        //      `HTTPCookie(properties:)` 会抛出 Objective-C 异常（App 退出）。由 JavaScript 设置的 cookie 不可能是 HttpOnly（RFC 6265 5.3），
        //      因此去掉该段；`max-age <= 0` 是页面删除 cookie 的方式。解析器还会把 `domain=a.example` 存为 `.a.example`（子域也适用，
        //      与浏览器一致），并为没有 `path` 的 cookie 取页面所在目录（RFC 6265 5.1.4，与 WebKit 对自己那份 cookie 的处理一致：
        //      若取 "/"，复制 WebView 的存储后 App 中会出现同名的第二个 cookie）。
        var maxAge: Int?
        var kept: [String] = []
        for (index, segment) in cookieString.components(separatedBy: ";").enumerated() {
            let trimmed = segment.trimmingCharacters(in: .whitespaces)
            let key = trimmed.split(separator: "=", maxSplits: 1, omittingEmptySubsequences: false).first.map { $0.trimmingCharacters(in: .whitespaces).lowercased() } ?? ""
            if index > 0 {
                if key == "httponly" {
                    continue
                }
                if key == "max-age", let equals = trimmed.firstIndex(of: "=") {
                    maxAge = Int(trimmed[trimmed.index(after: equals)...].trimmingCharacters(in: .whitespaces))
                }
            }
            kept.append(trimmed)
        }
        // [EN] Name and value are split at the first "=" by hand (RFC 6265: the value runs to the first ";", a comma is part of it) and the
        //      parser sees a placeholder, because it treats ", " as the start of another cookie ("lastVisit=Wed, 23 Dec ..." became "Wed").
        //      Only the attributes come from the parser; the real name and value go into the cookie built from its properties.
        // [CN] 名称与值由本方法在第一个 "=" 处手工拆分（RFC 6265：值到第一个 ";" 为止，逗号属于值），解析器只看到占位符，因为它把 ", "
        //      当作另一个 cookie 的开始（"lastVisit=Wed, 23 Dec ..." 会变成 "Wed"）。只有属性来自解析器，真正的名称与值写入用其属性重建的 cookie。
        let firstSegment = kept.first ?? ""
        let equals = firstSegment.firstIndex(of: "=")
        let realName = equals.map { String(firstSegment[..<$0]).trimmingCharacters(in: .whitespaces) } ?? ""
        let realValue = equals.map { String(firstSegment[firstSegment.index(after: $0)...]).trimmingCharacters(in: .whitespaces) } ?? firstSegment
        let header = (["cylname=cylvalue"] + kept.dropFirst()).joined(separator: "; ")

        // [EN] The frame address is set by the engine from WebKit's frame info (`CYLJSBridgeEngine.sealed`), main frame included, on the
        //      asynchronous and the synchronous path; a call without one (no frame, a sandboxed frame) sets nothing. The web view's own
        //      address is not used: it is already the pending address while a page is being left.
        // [CN] frame 地址由 engine 依据 WebKit 的 frame 信息设置（`CYLJSBridgeEngine.sealed`），主 frame 也一样，异步与同步路径都是；
        //      没有地址的调用（没有 frame、sandbox frame）不设置任何 cookie。不使用 WebView 自身的地址：离开页面时它已经是待加载的地址。
        DispatchQueue.main.async {
            // [EN] On the main thread: a native call reads the web view's address. [CN] 在主线程：原生调用会读取 WebView 的地址。
            let frameURL = Self.callerURL(params, engine: engine)
            guard let pageURL = frameURL, let pageHost = pageURL.host?.lowercased(), !pageHost.isEmpty,
                  let parsed = HTTPCookie.cookies(withResponseHeaderFields: ["Set-Cookie": header], for: pageURL).first,
                  !realName.isEmpty, var properties = parsed.properties else {
                return
            }
            properties[.name] = realName
            properties[.value] = realValue
            guard let cookie = HTTPCookie(properties: properties) else {
                return
            }
            // [EN] As a browser: a page may set a cookie for its own host or a parent domain of it, never for another site (otherwise any
            //      page with the bridge, an advertising iframe for example, could plant a session cookie that the app's own requests then
            //      send to that site). Public suffixes such as `com` are not checked (a browser has a list for that).
            // [CN] 与浏览器一致：页面只能为自己的主机或其父域设置 cookie，不能为其他站点设置（否则任何带桥的页面，例如广告 iframe，
            //      都能种下一个会话 cookie，之后 App 自己的请求会把它发给该站点）。不检查公共后缀（如 `com`，浏览器有专门的列表）。
            let domain = cookie.domain.lowercased().trimmingCharacters(in: CharacterSet(charactersIn: "."))
            guard !domain.isEmpty, pageHost == domain || pageHost.hasSuffix("." + domain) else {
                return
            }
            if let maxAge = maxAge, maxAge <= 0 {
                HTTPCookieStorage.shared.deleteCookie(cookie)
            } else {
                HTTPCookieStorage.shared.setCookie(cookie)
            }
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

        // [EN] What `document.cookie` shows in a browser: the url must be the calling frame's own host, HttpOnly cookies are never
        //      given, and Secure cookies only for https. Otherwise any script could read the session cookies of every domain in
        //      HTTPCookieStorage.
        // [CN] 与浏览器中 `document.cookie` 一致：url 必须是调用方 frame 自己的主机，不返回 HttpOnly cookie，Secure cookie 只用于
        //      https。否则任何脚本都能读取 HTTPCookieStorage 中所有域的会话 cookie。
        // [EN] Only the address of the calling frame itself (from WebKit, `CYLJSBridgeEngine.sealed`): an iframe cannot read the cookies of
        //      the top page, and a parent or child domain of the frame is not its own address.
        // [CN] 只接受调用方 frame 自身的地址（来自 WebKit，`CYLJSBridgeEngine.sealed`）：iframe 不能读取顶层页面的 cookie，frame 的父域
        //      或子域也不是它自己的地址。
        DispatchQueue.main.async {
            let frameURL = Self.callerURL(params, engine: engine)
            let frameHost = frameURL?.host?.lowercased()
            let host = cookieURL.host?.lowercased()
            guard let frameHost = frameHost, let host = host, host == frameHost else {
                responseCallback?(["cookie": ""])
                return
            }
            // [EN] The scheme is the frame's: an http frame cannot ask for Secure cookies with an https url. [CN] scheme 取 frame 的：http 的 frame 不能用 https 的 url 索取 Secure cookie。
            let isSecureURL = frameURL?.scheme?.lowercased() == "https" && cookieURL.scheme?.lowercased() == "https"
            let availableCookie = (HTTPCookieStorage.shared.cookies(for: cookieURL) ?? []).filter { cookie in
                !cookie.isHTTPOnly && (isSecureURL || !cookie.isSecure)
            }
            if !availableCookie.isEmpty {
                let reqHeader = HTTPCookie.requestHeaderFields(with: availableCookie)
                responseCallback?(["cookie": reqHeader["Cookie"] ?? ""])
            } else {
                responseCallback?(["cookie": ""])
            }
        }
    }
}

extension CYLJSBridgeModuleCookie {
    /// [EN] The address of the caller: the frame's own (from WebKit). A native `dispatchCall` has neither key and uses the web view's address
    ///      (as before); a call that came without a frame has the opaque origin and no address.
    /// [CN] 调用方地址：frame 自身的地址（来自 WebKit）。原生 `dispatchCall` 两个 key 都没有，使用 WebView 的地址（与以前一致）；
    ///      没有 frame 的调用是不透明的源，没有地址。
    static func callerURL(_ params: [String: Any]?, engine: CYLJSBridgeEngine) -> URL? {
        if let value = params?[CYLJSBridgeEngine.frameURLKey] as? String {
            return URL(string: value)
        }
        return params?[CYLJSBridgeEngine.frameOriginKey] == nil ? engine.webView?.url : nil
    }
}
