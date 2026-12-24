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
                // [EN] FIX: [162] A frame without an origin (sandboxed, `data:`) has no origin to compare: it is compared by its address. A frame that went to another
                //      site since the call (its `location.href` differs from the address WebKit gave) gets nothing. A frame whose own address is `about:` (or none, a
                //      `javascript:` frame) is still checked: it must still be an `about:` document.
                // [CN] FIX: [162] 没有源的 frame（sandbox、`data:`）无法比较源：改为比较其地址。调用之后已跳转到其他站点的 frame（其 `location.href` 与 WebKit 给出的地址
                //      不同）什么也得不到。自身地址为 `about:`（或没有地址，如 `javascript:` frame）的 frame 同样检查：它必须仍是 `about:` 文档。
                onFrameAddressRead?(Thread.isMainThread)
                let address = frame.request.url
                let condition: String
                if let address = address, address.scheme?.lowercased() != "about", address.scheme?.lowercased() != "javascript" {
                    // [EN] Without the fragment: a `#` change keeps the document. [CN] 不含 fragment：`#` 的变化不换文档。
                    let withoutFragment = address.absoluteString.components(separatedBy: "#")[0]
                    condition = "location.href.split('#')[0] === '\(escapeForSingleQuotedLiteral(withoutFragment))'"
                } else {
                    // [EN] `file:` too: an `about:blank` frame that its `file:` parent wrote into (`document.open()`) has the parent's address as its `location`.
                    // [CN] 也接受 `file:`：被 `file:` 父页面写入内容（`document.open()`）的 `about:blank` frame，其 `location` 是父页面的地址。
                    condition = "(location.protocol === 'about:' || location.protocol === 'file:')"
                }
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
