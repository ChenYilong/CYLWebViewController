//
//  WKWebView+CYLJSBridgeEngine.swift
//  CYLJSBridge
//
//  Created by karos li on 2020/11/20.
//  Copyright © 2020 karosli. All rights reserved.
//

import ObjectiveC
import WebKit

private var cylEngineKey: UInt8 = 0

/// [EN] Lets a WKWebView reach its engine to dispatch sync calls.
/// [CN] 方便 WKWebView 获取 engine 做同步请求派发
extension WKWebView {

    /// [EN] Assigned by CYLJSBridgeEngine when it is installed. Held weakly (through CYLJSBridgeWeakProxy).
    /// [CN] CYLJSBridgeEngine 在安装的时候，会赋值。弱引用（通过 CYLJSBridgeWeakProxy）。
    @objc(cyl_engine)
    public var cylEngine: CYLJSBridgeEngine? {
        get {
            let proxy = objc_getAssociatedObject(self, &cylEngineKey) as? CYLJSBridgeWeakProxy
            return proxy?.target as? CYLJSBridgeEngine
        }
        set {
            let proxy = CYLJSBridgeWeakProxy(target: newValue)
            objc_setAssociatedObject(self, &cylEngineKey, proxy, .OBJC_ASSOCIATION_RETAIN_NONATOMIC)
        }
    }

    // MARK: - [EN] Handle the sync JS call made through prompt [CN] 处理 prompt 同步 JS 调用

    /// [EN] Handles a sync call. Returns true when the prompt is a CYLJSBridge sync call (the completion handler is
    /// [EN] then owned by this method); false when the caller has to handle the prompt itself.
    /// [EN] The handler is typed `@MainActor` so the `completionHandler` WebKit passes to
    /// [EN] `webView(_:runJavaScriptTextInputPanelWithPrompt:defaultText:initiatedByFrame:completionHandler:)` can be
    /// [EN] handed over as is.
    /// [CN] 处理同步调用。prompt 是 CYLJSBridge 的同步调用时返回 true（completion handler 由本方法负责调用）；
    /// [CN] 返回 false 时由调用方自行处理该 prompt。
    /// [CN] handler 的类型带 `@MainActor`，这样 WebKit 传给
    /// [CN] `webView(_:runJavaScriptTextInputPanelWithPrompt:defaultText:initiatedByFrame:completionHandler:)` 的
    /// [CN] `completionHandler` 可以原样传入。
    @objc(cyl_handleSyncCallWithPrompt:defaultText:completionHandler:)
    public func cylHandleSyncCall(withPrompt prompt: String?, defaultText: String?, completionHandler: (@MainActor (String?) -> Void)?) -> Bool {
        if prompt != "CYLJSBridge" {
            return false
        }

        guard let defaultText = defaultText, let engine = cylEngine else {
            completionHandler?(nil)
            return true
        }

        let jsonData = defaultText.data(using: .utf8) ?? Data()
        guard let body = (try? JSONSerialization.jsonObject(with: jsonData, options: [])) as? [String: Any] else {
            completionHandler?(nil)
            return true
        }

        let module = body["module"] as? String
        let method = body["method"] as? String
        let data = body["data"] as? [String: Any]
        engine.dispatchCall(module, method: method, data: data, callback: { responseData in
            guard let completionHandler = completionHandler else {
                return
            }

            guard let responseData = responseData, !responseData.isEmpty else {
                return completionHandler(nil)
            }

            guard let jsonData = try? JSONSerialization.data(withJSONObject: responseData, options: []) else {
                return completionHandler(nil)
            }

            let jsonString = String(data: jsonData, encoding: .utf8)
            completionHandler(jsonString)
        })

        return true
    }
}
