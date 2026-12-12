//
//  CYLJSBridgeAjaxDelegate.swift
//  CYLJSBridge
//
//  Created by karos li on 2019/7/26.
//  Copyright © 2019 karosli. All rights reserved.
//

import Foundation

/**
 [EN] The callbacks that hand the result of a request back to ajax.
 [CN] 需要回传给 ajax 的回调实现
 */
@objc public protocol CYLJSBridgeAjaxDelegate: NSObjectProtocol {
    /**
     [EN] The response arrived. A missing response is replaced by a fallback one by the receiver.
     [CN] 收到响应。缺失的响应由接收方兜底处理。
     */
    @objc(JSBridgeAjax:didReceiveResponse:)
    func jsBridgeAjax(_ ajax: CYLJSBridgeAjaxDelegate, didReceive response: URLResponse?)

    /**
     [EN] A piece of the response body arrived.
     [CN] 收到一段响应数据。
     */
    @objc(JSBridgeAjax:didReceiveData:)
    func jsBridgeAjax(_ ajax: CYLJSBridgeAjaxDelegate, didReceive data: Data)

    /**
     [EN] The request finished; `error` is nil on success.
     [CN] 请求结束；成功时 `error` 为 nil。
     */
    @objc(JSBridgeAjax:didCompleteWithError:)
    func jsBridgeAjax(_ ajax: CYLJSBridgeAjaxDelegate, didCompleteWithError error: Error?)
}

/**
 [EN] The Ajax request delegate manager: it takes over the JSBridge Ajax requests, lets an external network library
 [EN] send them, and hands the results back through the callback delegate.
 [CN] Ajax 请求代理管理者，用于统一代理 JSBridge Ajax 内部请求，交由外部网络库来处理请求，并把处理结果回传给内部

 [EN] Limit: redirects are then followed by the external library. The fix of issue #66 (301 / 302 / 303 handed back
 [EN] to the web view) only covers the built-in URLSession path, so the page sees the final response only.
 [CN] 限制：此时重定向由外部网络库跟随。issue #66 的修复（301 / 302 / 303 交还给 WebView）只覆盖内置的 URLSession
 [CN] 路径，页面只能看到最终的响应。
 */
@objc public protocol CYLJSBridgeAjaxDelegateManager: NSObjectProtocol {
    /**
     [EN] Creates the task for `request`; its results go to `callbackDelegate`.
     [CN] 为 `request` 创建任务；处理结果回传给 `callbackDelegate`。
     */
    @objc(dataTaskWithRequest:callbackDelegate:)
    func dataTask(with request: URLRequest, callbackDelegate: NSObject & CYLJSBridgeAjaxDelegate) -> URLSessionDataTask
}
