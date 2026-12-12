//
//  CYLJSBridgeXMLBodyCacheRequest.swift
//  CYLJSBridge
//
//  Created by karos li on 2020/6/20.
//  Copyright © 2020 karosli. All rights reserved.
//

import Foundation

/**
 [EN] Caches the ajax body until the request reaches URLProtocol.
 [CN] 用于缓存 ajax body
 */
@objc(CYLJSBridgeXMLBodyCacheRequest)
public class CYLJSBridgeXMLBodyCacheRequest: NSObject, CYLJSBridgeModule {
    private static let bodyCache = CYLJSBridgeSafeDictionary()

    // [EN] Stands in for `+initialize`: registers the URLProtocol class once, before the first use of this class.
    // [CN] 代替 `+initialize`：在首次使用本类之前注册一次 URLProtocol 类。
    private static let once: Void = {
        URLProtocol.registerClass(CYLJSBridgeAjaxURLProtocol.self)
        _ = bodyCache
    }()

    private let queue: OperationQueue

    /**
     [EN] The module name JavaScript calls.
     [CN] JavaScript 调用的模块名。
     */
    @objc(moduleName)
    public class func moduleName() -> String {
        _ = once
        return "ajax"
    }

    /**
     [EN] One instance serves every call.
     [CN] 单例模块。
     */
    @objc(isSingleton)
    public class func isSingleton() -> Bool {
        _ = once
        return true
    }

    /**
     [EN] The module initializer the register calls.
     [CN] 模块注册者调用的初始化方法。
     */
    @objc(initWithEngine:context:)
    public required init(engine: CYLJSBridgeEngine, context: Any?) {
        _ = CYLJSBridgeXMLBodyCacheRequest.once
        queue = OperationQueue()
        queue.maxConcurrentOperationCount = 5
        super.init()
    }

    /**
     [EN] The queue the module methods run on.
     [CN] 方法调用所在的 queue。
     */
    @objc(methodInvokeQueue)
    public func methodInvokeQueue() -> OperationQueue? {
        return queue
    }

    /**
      [EN] params:
      [EN] requestId: the unique id of the request; requestHref: the current href; requestUrl: the request URL;
      [EN] bodyType: the body type; formEnctype: the form encoding type; value: the body value.
      {
         //[CN] 请求唯一id
         requestId,
         //[CN] 当前 href url
         requestHref,
         //[CN] 请求 Url
         requestUrl,
         //[CN] body 类型
         bodyType
         //[CN] 表单编码类型
         formEnctype
         //[CN] body 具体值
         value
     }
     */
    @objc(cacheAJAXBody:params:responseCallback:)
    func cacheAJAXBody(_ engine: CYLJSBridgeEngine, params: [String: Any]?, responseCallback: (([String: Any]?) -> Void)?) {
        _ = CYLJSBridgeXMLBodyCacheRequest.once
        guard let params = params, let requestId = params["requestId"], let key = (requestId as AnyObject) as? NSCopying else {
            // [EN] Answer anyway: the page sends the XMLHttpRequest only after this callback, so without an answer
            //      the request would wait forever. It is then sent without the cached body.
            // [CN] 无论如何都要回调：页面在收到回调后才发送 XMLHttpRequest，不回调请求会一直等待。此时请求不带缓存的 body。
            responseCallback?(["requestId": params?["requestId"] ?? "",
                               "requestUrl": params?["requestUrl"] ?? ""])
            return
        }
        CYLJSBridgeXMLBodyCacheRequest.bodyCache.setObject(params, forKey: key)

        if let responseCallback = responseCallback {
            responseCallback(["requestId": requestId,
                              "requestUrl": params["requestUrl"] ?? ""])
        }
    }

    /**
     [EN] The cached body of `requestId`, or nil.
     [CN] 读取 `requestId` 对应的缓存 body，没有则为 nil。
     */
    @objc(getRequestBody:)
    public class func getRequestBody(_ requestId: String?) -> [String: Any]? {
        _ = once
        guard let requestId = requestId else {
            return nil
        }

        return bodyCache.object(forKey: requestId) as? [String: Any]
    }

    /**
     [EN] Removes the cached body of `requestId`.
     [CN] 删除 `requestId` 对应的缓存 body。
     */
    @objc(deleteRequestBody:)
    public class func deleteRequestBody(_ requestId: String?) {
        _ = once
        guard let requestId = requestId else {
            return
        }

        bodyCache.removeObject(forKey: requestId)
    }
}
