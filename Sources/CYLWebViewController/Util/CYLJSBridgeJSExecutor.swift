//
//  CYLJSBridgeJSExecutor.swift
//  CYLJSBridge
//
//  Created by karos li on 2019/7/23.
//  Copyright © 2019 karosli. All rights reserved.
//

import Foundation
import WebKit

@objc(CYLJSBridgeJSExecutor)
public class CYLJSBridgeJSExecutor: NSObject {

    @objc(evaluateJavaScript:inWebView:completionHandler:)
    public class func evaluateJavaScript(_ javaScriptString: String, in webView: WKWebView?, completionHandler: ((Any?, Error?) -> Void)?) {
        let evaluate = { [weak webView] in
            // [EN] A nil web view is a no-op, as messaging nil was in Objective-C (the completion handler is not called).
            // [CN] webView 为 nil 时不做任何事，与 Objective-C 中向 nil 发消息一致（不会调用 completionHandler）。
            webView?.evaluateJavaScript(javaScriptString) { [weak webView] result, error in
                let strongWebView = webView
                _ = strongWebView?.title
                completionHandler?(result, error)
            }
        }
        // [EN] `main.async`, not `main.sync`: a dispatcher queue that blocks the main thread (or the main thread waiting for
        //      that queue) would deadlock. The calls keep their order.
        // [CN] 用 `main.async` 而不是 `main.sync`：阻塞主线程的 dispatcher 队列（或主线程等待该队列）会死锁。调用顺序保持不变。
        if Thread.current.isMainThread {
            evaluate()
        } else {
            DispatchQueue.main.async { evaluate() }
        }
    }

    /// [EN] Test seam: told, with `Thread.isMainThread`, each time the frame's address is read. [CN] 测试接缝：每次读取 frame 地址时被告知 `Thread.isMainThread`。
    nonisolated(unsafe) static var onFrameAddressRead: ((Bool) -> Void)?

    /// [EN] Runs `javaScriptString` in `frame` (the page world) when a frame is given, else in the main frame as `evaluateJavaScript(_:in:completionHandler:)`.
    ///      With `origin` (not opaque) the script runs only when the frame shows a document of that origin: a frame that was navigated to another
    ///      site since the call gets nothing. An answer for a frame must never be evaluated in the top page, which another site may own.
    /// [CN] 给出 frame 时在该 frame 的 page world 中执行；否则在主 frame 执行（同 `evaluateJavaScript(_:in:completionHandler:)`）。
    ///      给出 `origin`（非不透明）时，仅当该 frame 当前显示的文档属于该源才执行：调用之后已跳转到其他站点的 frame 什么也得不到。
    ///      给某个 frame 的应答绝不能在顶层页面中执行，顶层页面可能属于另一个站点。
    class func evaluateJavaScript(_ javaScriptString: String, in webView: WKWebView?, frame: WKFrameInfo?, origin: String?, completionHandler: ((Any?, Error?) -> Void)?) {
        guard let frame = frame else {
            evaluateJavaScript(javaScriptString, in: webView, completionHandler: completionHandler)
            return
        }
        // [EN] FIX: [147] The frame's address is read inside `run`, on the main thread (WebKit objects belong there; this method is also called from network callbacks).
        // [CN] FIX: [147] frame 的地址在 `run` 内读取，即在主线程（WebKit 对象属于主线程；本方法也会在网络回调中被调用）。
        let run = { [weak webView] in
            var script = javaScriptString
            if origin == "null" {
                // [EN] FIX: [162] A frame without an origin (sandboxed, `data:`) has no origin to compare: it is compared by the scheme and the host of its address. A frame
                //      that went to another site since the call gets nothing. Only `location.protocol` and `location.host`, with `===` and no method call (a page can replace
                //      `String.prototype.split`, and WebKit keeps `{ [ |` raw in `location.href` where `absoluteString` encodes them, so the whole address cannot be compared).
                //      An address that is empty, `about:` or `javascript:` (a `javascript:` frame has an empty URL, not nil) is still checked: it must be an `about:` document,
                //      or one that its `file:` parent wrote into (`document.open()`). Limit: an `about:blank` frame that a `data:` page wrote into gets no answer.
                // [CN] FIX: [162] 没有源的 frame（sandbox、`data:`）无法比较源：改为比较其地址的 scheme 与 host。调用之后已跳转到其他站点的 frame 什么也得不到。
                //      只用 `location.protocol` 与 `location.host`，用 `===`，不调用任何方法（页面可以替换 `String.prototype.split`；WebKit 在 `location.href` 中保留 `{ [ |`
                //      原样，而 `absoluteString` 会编码它们，所以不能比较整个地址）。地址为空、`about:` 或 `javascript:`（`javascript:` frame 的地址是空 URL，不是 nil）的 frame 同样检查：
                //      它必须是 `about:` 文档，或被其 `file:` 父页面写入内容（`document.open()`）的文档。限制：被 `data:` 页面写入内容的 `about:blank` frame 得不到应答。
                onFrameAddressRead?(Thread.isMainThread)
                let address = frame.request.url
                let condition = nullOriginCondition(for: address)
                script = "if (\(condition)) { \(javaScriptString) }"
            } else if let origin = origin {
                let quoted = escapeForSingleQuotedLiteral(origin)
                // [EN] A frame whose own address is `about:` (srcdoc, about:blank) has the parent's origin in WebKit's frame info, but its
                //      `location.origin` is "null": there `self.origin` is the inherited one.
                // [CN] 自身地址为 `about:` 的 frame（srcdoc、about:blank）在 WebKit 的 frame 信息中带有父页面的源，但它的 `location.origin`
                //      是 "null"：这类 frame 中 `self.origin` 才是继承来的源。
                // [EN] A `javascript:` iframe (`src="javascript:'<body></body>'"`) is the same: WebKit's frame info has no address for it.
                // [CN] `javascript:` iframe（`src="javascript:'<body></body>'"`）同理：WebKit 的 frame 信息中它没有地址。
                onFrameAddressRead?(Thread.isMainThread)
                let scheme = frame.request.url?.scheme?.lowercased()
                let condition = (scheme == nil || scheme == "about")
                    ? "(location.origin === '\(quoted)' || (location.protocol === 'about:' && self.origin === '\(quoted)'))"
                    : "location.origin === '\(quoted)'"
                script = "if (\(condition)) { \(javaScriptString) }"
            }
            webView?.evaluateJavaScript(script, in: frame, in: .page) { result in
                switch result {
                case .success(let value): completionHandler?(value, nil)
                case .failure(let error): completionHandler?(nil, error)
                }
            }
        }
        if Thread.current.isMainThread { run() } else { DispatchQueue.main.async { run() } }
    }

    /// [EN] The condition that a frame without an origin still shows the document of `address` (see FIX [162]). [CN] 没有源的 frame 仍显示 `address` 对应文档的条件（见 FIX [162]）。
    static func nullOriginCondition(for address: URL?) -> String {
        let scheme = address?.scheme?.lowercased()
        guard let address = address, let scheme = scheme, scheme != "about", scheme != "javascript" else {
            return "(location.protocol === 'about:' || location.protocol === 'file:')"
        }
        let defaultPorts = ["http": 80, "https": 443, "ws": 80, "wss": 443, "ftp": 21]
        // [EN] WebKit lowercases the host of the schemes it knows (`location.host` of `HTTP://Host/` is `host`); a custom scheme (`myapp://Host/inner`) keeps its case. [CN] WebKit 会把已知 scheme 的 host 转为小写（`HTTP://Host/` 的 `location.host` 是 `host`）；自定义 scheme（`myapp://Host/inner`）保持原样。
        var host = address.host ?? ""
        if defaultPorts[scheme] != nil { host = host.lowercased() }
        if host.contains(":") { host = "[\(host)]" }
        if let port = address.port, port != defaultPorts[scheme] { host += ":\(port)" }
        return "(location.protocol === '\(escapeForSingleQuotedLiteral(scheme)):' && location.host === '\(escapeForSingleQuotedLiteral(host))')"
    }

    /// [EN] `function(json, true)` in `frame`: the second argument tells the script that it is already in the right frame. [CN] 在 `frame` 中执行 `function(json, true)`：第二个参数告诉脚本已经在正确的 frame 中。
    class func evaluateJavaScriptFunction(_ function: String, withJson json: [String: Any]?, in webView: WKWebView?, frame: WKFrameInfo?, origin: String?, completionHandler: ((Any?, Error?) -> Void)?) {
        guard frame != nil else {
            evaluateJavaScriptFunction(function, withJson: json, in: webView, completionHandler: completionHandler)
            return
        }
        evaluateJavaScript("\(function)('\(jsSerialize(withJson: json))', true)", in: webView, frame: frame, origin: origin, completionHandler: completionHandler)
    }

    @objc(evaluateJavaScriptFunction:withJson:inWebView:completionHandler:)
    public class func evaluateJavaScriptFunction(_ function: String, withJson json: [String: Any]?, in webView: WKWebView?, completionHandler: ((Any?, Error?) -> Void)?) {
        let messageString = jsSerialize(withJson: json)
        let jsString = "\(function)('\(messageString)')"
        evaluateJavaScript(jsString, in: webView, completionHandler: completionHandler)
    }

    @objc(evaluateJavaScriptFunction:withString:inWebView:completionHandler:)
    public class func evaluateJavaScriptFunction(_ function: String, with string: String, in webView: WKWebView?, completionHandler: ((Any?, Error?) -> Void)?) {
        let jsString = "\(function)('\(escapeForSingleQuotedLiteral(string))')"
        evaluateJavaScript(jsString, in: webView, completionHandler: completionHandler)
    }

    @objc(evaluateJavaScriptFunction:withNumber:inWebView:completionHandler:)
    public class func evaluateJavaScriptFunction(_ function: String, with number: NSNumber, in webView: WKWebView?, completionHandler: ((Any?, Error?) -> Void)?) {
        let jsString = "\(function)(\(number.description))"
        evaluateJavaScript(jsString, in: webView, completionHandler: completionHandler)
    }

    // MARK: - util

    // [EN] Serializes into a string that JS can execute.
    // [CN] 序列化成 JS 可以执行的字符串
    @objc(jsSerializeWithJson:)
    public class func jsSerialize(withJson json: [String: Any]?) -> String {
        return escapeForSingleQuotedLiteral(serialize(withJson: json ?? [:], pretty: false))
    }

    /// [EN] Escapes text for a single-quoted JavaScript string literal: a quote, a backslash or a line break would end the
    ///      literal or inject script.
    /// [CN] 把文本转义为单引号 JavaScript 字符串字面量：引号、反斜杠或换行会提前结束字面量或注入脚本。
    class func escapeForSingleQuotedLiteral(_ text: String) -> String {
        var messageJSON = text
        messageJSON = messageJSON.replacingOccurrences(of: "\\", with: "\\\\")
        messageJSON = messageJSON.replacingOccurrences(of: "\"", with: "\\\"")
        messageJSON = messageJSON.replacingOccurrences(of: "'", with: "\\'")
        messageJSON = messageJSON.replacingOccurrences(of: "\n", with: "\\n")
        messageJSON = messageJSON.replacingOccurrences(of: "\r", with: "\\r")
        messageJSON = messageJSON.replacingOccurrences(of: "\u{000C}", with: "\\f")
        messageJSON = messageJSON.replacingOccurrences(of: "\u{2028}", with: "\\u2028")
        messageJSON = messageJSON.replacingOccurrences(of: "\u{2029}", with: "\\u2029")

        return messageJSON
    }

    @objc(serializeWithJson:pretty:)
    public class func serialize(withJson json: [String: Any]?, pretty: Bool) -> String {
        return serialize(withJsonObject: json, pretty: pretty)
    }

    // [EN] The Objective-C method took any `id` in practice (CYLJSBridgeLogger passes non-dictionary data); this is the
    //      untyped body shared by `serialize(withJson:pretty:)` and the logger.
    // [CN] Objective-C 方法实际上可接收任意 `id`（CYLJSBridgeLogger 会传入非字典数据）；这是
    //      `serialize(withJson:pretty:)` 与日志共用的无类型实现。
    class func serialize(withJsonObject json: Any?, pretty: Bool) -> String {
        var str: String?
        do {
            let data = try JSONSerialization.data(withJSONObject: json ?? [String: Any](), options: pretty ? [.prettyPrinted] : [])
            str = String(data: data, encoding: .utf8)
        } catch {
            #if DEBUG
            NSLog("CYLJSBridge Error: format json error %@", error.localizedDescription)
            #endif
        }

        return str ?? ""
    }
}
