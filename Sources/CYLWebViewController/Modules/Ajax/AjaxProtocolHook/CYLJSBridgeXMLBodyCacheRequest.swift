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

    // [EN] When each body was cached, oldest first. A body is removed when its request has been answered; a body
    //      whose request never reaches URLProtocol (the page left, the request was cancelled) would stay for ever,
    //      so the cache is bounded by age and by count.
    // [CN] 各 body 的缓存时间，最旧的在前。请求完成后 body 会被删除；但请求若始终没有到达 URLProtocol（页面离开、请求取消），
    //      body 会一直留在内存里，因此缓存按时间和数量设上限。
    private static var cachedAt: [(requestId: String, date: Date)] = []
    private static let cachedAtLock = NSLock()

    /**
     [EN] How long a cached body waits for its request, in seconds. Default 300. Older bodies are dropped when the
          next body is cached; their requests are then sent without a body.
     [CN] 缓存的 body 等待其请求的最长时间（秒），默认 300。缓存下一个 body 时丢弃更旧的；对应请求将不带 body 发出。
     */
    @objc public static var maximumCachedBodyAge: TimeInterval = 300

    /**
     [EN] How many bodies the cache holds. Default 256. The oldest is dropped first.
     [CN] 缓存最多保存的 body 数量，默认 256。先丢弃最旧的。
     */
    @objc public static var maximumCachedBodyCount: Int = 256

    /**
     [EN] How many bodies wait in the cache now.
     [CN] 当前缓存中等待的 body 数量。
     */
    @objc public static var cachedBodyCount: Int {
        cachedAtLock.lock()
        defer { cachedAtLock.unlock() }
        return cachedAt.count
    }

    /// [EN] Stores a body and drops the ones over the limits. `now` is a parameter for the tests.
    /// [CN] 保存一个 body，并丢弃超出上限的。`now` 作为参数供测试使用。
    static func storeRequestBody(_ params: [String: Any], requestId: String, now: Date = Date()) {
        var dropped: [String] = []
        cachedAtLock.lock()
        cachedAt.removeAll { $0.requestId == requestId }
        cachedAt.append((requestId, now))
        while let oldest = cachedAt.first, cachedAt.count > 1,
              cachedAt.count > max(1, maximumCachedBodyCount) || now.timeIntervalSince(oldest.date) > maximumCachedBodyAge {
            dropped.append(oldest.requestId)
            cachedAt.removeFirst()
        }
        droppedIds.append(contentsOf: dropped)
        if droppedIds.count > 256 {
            droppedIds.removeFirst(droppedIds.count - 256)
        }
        cachedAtLock.unlock()
        bodyCache.setObject(params, forKey: requestId as NSString)
        dropped.forEach {
            bodyCache.removeObject(forKey: $0)
            CYLJSBridgeConfig.reportAjaxHookEvent(.bodyDropped, info: ["requestId": $0])
        }
        let threshold = CYLJSBridgeConfig.ajaxHookBodySizeReportThreshold
        if threshold > 0, CYLJSBridgeConfig.ajaxHookEventHandler != nil {
            var size = 0
            if let text = params["value"] as? String {
                size = text.utf8.count
            } else if let value = params["value"], JSONSerialization.isValidJSONObject(value),
                      let data = try? JSONSerialization.data(withJSONObject: value) {
                size = data.count
            }
            if size > threshold {
                CYLJSBridgeConfig.reportAjaxHookEvent(.bodyOverThreshold, info: ["requestId": requestId,
                                                                                "url": params["requestUrl"] ?? "",
                                                                                "size": size])
            }
        }
    }

    // [EN] The ids of the last bodies the limits dropped (at most 256), so a request that arrives without its body
    //      can be reported.
    // [CN] 最近因上限被丢弃的 body 的 id（最多 256 个），用于上报到达时已没有 body 的请求。
    private static var droppedIds: [String] = []

    static func wasBodyDropped(_ requestId: String?) -> Bool {
        guard let requestId = requestId else {
            return false
        }
        cachedAtLock.lock()
        defer { cachedAtLock.unlock() }
        return droppedIds.contains(requestId)
    }

    /**
     [EN] The page asks to turn the hook of its web view off or on again: `params["enable"]`. See
     [EN] `CYLJSBridgeConfig.pageRequestedAjaxHook(_:)`.
     [CN] 页面要求关闭或重新开启所在 WebView 的 hook：`params["enable"]`。见 `CYLJSBridgeConfig.pageRequestedAjaxHook(_:)`。
     */
    @objc(setAjaxHookEnabled:params:responseCallback:)
    func setAjaxHookEnabled(_ engine: CYLJSBridgeEngine, params: [String: Any]?, responseCallback: (([String: Any]?) -> Void)?) {
        let enable = (params?["enable"] as? NSNumber)?.boolValue ?? false
        DispatchQueue.main.async {
            engine.config.pageRequestedAjaxHook(enable)
            responseCallback?(["enabled": engine.config.isAjaxHookActive])
        }
    }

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
        guard let params = params, let requestId = params["requestId"] else {
            // [EN] Answer anyway: the page sends the XMLHttpRequest only after this callback, so without an answer
            //      the request would wait forever. It is then sent without the cached body.
            // [CN] 无论如何都要回调：页面在收到回调后才发送 XMLHttpRequest，不回调请求会一直等待。此时请求不带缓存的 body。
            responseCallback?(["requestId": params?["requestId"] ?? "",
                               "requestUrl": params?["requestUrl"] ?? ""])
            return
        }
        // [EN] The key is always the string form: `getRequestBody` looks the body up by the string in the URL.
        // [CN] key 统一用字符串形式：`getRequestBody` 按 URL 中的字符串查找 body。
        CYLJSBridgeXMLBodyCacheRequest.storeRequestBody(params, requestId: "\(requestId)")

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

        cachedAtLock.lock()
        cachedAt.removeAll { $0.requestId == requestId }
        cachedAtLock.unlock()
        bodyCache.removeObject(forKey: requestId)
    }
}
