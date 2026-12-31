//
//  CYLJSBridgeMessageDispatcher.swift
//  CYLJSBridge
//
//  Created by karos li on 2019/7/22.
//  Copyright © 2019 karosli. All rights reserved.
//

import Foundation
import ObjectiveC
import WebKit

// [EN] The Objective-C block `void (^)(NSDictionary *responseData)` handed to a module method.
// [CN] 传给模块方法的 Objective-C block `void (^)(NSDictionary *responseData)`。
private typealias CYLJSBridgeMessageCallback = @convention(block) (NSDictionary?) -> Void

/**
 [EN] The unified message dispatcher: dispatches every message coming from H5 and handles the message callbacks.
 [CN] 统一消息分发者，分发所有来自 H5 的消息，并处理消息回调
 */
@objc(CYLJSBridgeMessageDispatcher)
public class CYLJSBridgeMessageDispatcher: NSObject {

    private weak var engine: CYLJSBridgeEngine?
    private let dispatchQueue: OperationQueue

    @objc(initWithEngine:)
    public init(engine: CYLJSBridgeEngine) {
        self.engine = engine
        dispatchQueue = OperationQueue()
        dispatchQueue.maxConcurrentOperationCount = 1
        super.init()
    }

    /**
     [EN] Converts json into a message object.
     [CN] 转换 json 到 message 对象

     - Parameter json: message json
     - Returns: [EN] the message object [CN] message 对象
     */
    @objc(convertMessageFromMessageJson:)
    public func convertMessage(fromMessageJson json: [String: Any]) -> CYLJSBridgeMessage {
        let message = CYLJSBridgeMessage()
        message.module = json["module"] as? String
        message.method = json["method"] as? String
        message.data = json["data"] as? [String: Any]
        message.callbackId = json["callbackId"] as? String
        // [EN] A message that comes from H5 as JSON never carries a native callback; a native call sets `callback`
        //      on the message directly (CYLJSBridgeEngine.dispatchCall).
        // [CN] 来自 H5 的 JSON 消息不会带本地回调；本地调用会直接给 message 设置 `callback`
        //      （CYLJSBridgeEngine.dispatchCall）。
        message.callback = json["callback"] as? (([String: Any]?) -> Void)

        return message
    }

    /**
     [EN] Dispatches a callback message.
     [CN] 分发回调消息消息

     - Parameter message: [EN] the message [CN] 消息
     */
    @objc(dispatchCallbackMessage:)
    public func dispatchCallbackMessage(_ message: CYLJSBridgeMessage) {
        dispatchQueue.addOperation { [weak self] in
            self?.dispatchCallbackMessageInQueue(message)
        }
    }

    /// [EN] A message that the page posted (`WKScriptMessageHandler`). Only a message of the page means the bridge is
    ///      ready: a native call (`CYLJSBridgeEngine.dispatchCall`) may come before the page's script has run, and must
    ///      not fire `bridgeReadyCallback` or switch `CYLJSBridgeConfig` to evaluating scripts in a page without the bridge.
    /// [CN] 页面通过 `WKScriptMessageHandler` 发来的消息。只有页面的消息才表示桥已就绪：原生调用
    ///      （`CYLJSBridgeEngine.dispatchCall`）可能早于页面脚本执行，不能触发 `bridgeReadyCallback`，
    ///      也不能让 `CYLJSBridgeConfig` 改为向尚无桥的页面执行脚本。
    func dispatchPageMessage(_ message: CYLJSBridgeMessage) {
        if let engine = engine, !engine.bridgeReady {
            engine.bridgeReady = true
            engine.bridgeReadyCallback?(engine)
        }
        dispatchCallbackMessage(message)
    }

    private func dispatchCallbackMessageInQueue(_ message: CYLJSBridgeMessage) {
        var params = message.data
        // [EN] A call of a page was sealed (`CYLJSBridgeEngine.sealed`): the frame, its origin and address are taken out of the data here, for
        //      the asynchronous and the synchronous road alike, and kept on the message (its answers go to that frame). They go back into
        //      the parameters for the built-in cookie and ajax modules that really run (after the method mapping, all keys). An app's module gets
        //      exactly what the page sent for a call of the main frame: `{}` stays `{}`, no data stays nil; for a call of any other frame it also
        //      gets `CYLJSBridgeEngine.frameURLKey` (the iframe's address, or "null" when unknown), and nothing else. A call without these keys is a native call.
        // [CN] 页面的调用已被 `CYLJSBridgeEngine.sealed` 处理：frame、其源与地址在此从数据中取出（异步与同步路径相同），保存在消息上
        //      （其应答发往该 frame）。实际执行的内置 cookie 与 ajax 模块（方法映射之后）会在参数中重新得到它们（全部键）。App 自己的模块对主 frame 的调用
        //      得到页面发送的原样数据：`{}` 仍是 `{}`，没有数据仍是 nil；对其他 frame 的调用还会得到 `CYLJSBridgeEngine.frameURLKey`
        //      （iframe 的地址，未知时为 "null"），不会有其他内容。没有这些键的调用是原生调用。
        let fromPage = params?[CYLJSBridgeEngine.frameOriginKey] is String
        var frameKeys: [String: Any] = [:]
        if fromPage {
            for key in [CYLJSBridgeEngine.frameURLKey, CYLJSBridgeEngine.frameOriginKey, CYLJSBridgeEngine.frameInfoKey, CYLJSBridgeEngine.pageIsHTTPSKey] {
                if let value = params?[key] { frameKeys[key] = value }
                params?[key] = nil
            }
            message.frameOrigin = frameKeys[CYLJSBridgeEngine.frameOriginKey] as? String
            message.frameInfo = frameKeys[CYLJSBridgeEngine.frameInfoKey] as? WKFrameInfo
            if params?[CYLJSBridgeEngine.noDataKey] != nil {
                params = nil
            }
        }
        guard var moduleName = message.module, var methodName = message.method, !moduleName.isEmpty, !methodName.isEmpty else {
            #if DEBUG
            NSLog("CYLJSBridge Error: module or method is not found")
            #endif
            // [EN] A native caller (the sync call of a prompt) waits for an answer: every way out answers, with nil.
            // [CN] 原生调用方（prompt 的同步调用）在等待应答：每个出口都要应答，应答 nil。
            fail(message, "moduleNotFound", "the message names no module or no method")
            return
        }

        // [EN] A module is a class, closures, or both. The class wins: its mapper first, then its methods; the closure module's mapper and
        //      methods serve only what the class does not have. Mapping is one level.
        // [CN] 模块可以是类、闭包，或两者兼有。类优先：先用它的映射，再用它的方法；闭包模块的映射与方法只处理类没有的部分。映射只做一层。
        let register = engine?.moduleRegister
        var metaClass = register?.getModuleMetaClass(byModuleName: moduleName)
        var closureModule = register?.closureModule(named: moduleName)
        guard metaClass != nil || closureModule != nil else {
            #if DEBUG
            NSLog("CYLJSBridge Error: module %@ is not registered", moduleName)
            #endif
            fail(message, "moduleNotFound", moduleName)
            return
        }

        var mapped: String?
        if let metaClass {
            let moduleClass: AnyObject = metaClass.moduleClass
            let methodInvokeMapperSEL = NSSelectorFromString("methodInvokeMapper")
            if moduleClass.responds(to: methodInvokeMapperSEL) {
                mapped = (moduleClass.perform(methodInvokeMapperSEL)?.takeUnretainedValue() as? [String: Any])?[methodName] as? String
            }
        }
        if mapped == nil, !classModule(metaClass, has: methodName) {
            mapped = closureModule?.mapper[methodName]
        }
        if let components = mapped?.components(separatedBy: "."), components.count == 2 {
            moduleName = components[0]
            methodName = components[1]
            metaClass = register?.getModuleMetaClass(byModuleName: moduleName)
            closureModule = register?.closureModule(named: moduleName)
            guard metaClass != nil || closureModule != nil else {
                #if DEBUG
                NSLog("CYLJSBridge Error: module %@ is not registered", moduleName)
                #endif
                fail(message, "moduleNotFound", moduleName)
                return
            }
        }

        if fromPage, CYLJSBridgeEngine.modulesReadingFrameKeys.contains(moduleName) {
            var withKeys = params ?? [:]
            for (key, value) in frameKeys { withKeys[key] = value }
            params = withKeys
        } else if fromPage, let frame = message.frameInfo, !frame.isMainFrame {
            // [EN] An app's module: the address of the calling iframe is the released contract (absent for the main frame). The value is WebKit's, or "null" when unknown.
            // [CN] App 自己的模块：调用方 iframe 的地址是已发布的约定（主 frame 没有该项）。值来自 WebKit，未知时为 "null"。
            var withURL = params ?? [:]
            withURL[CYLJSBridgeEngine.frameURLKey] = (frameKeys[CYLJSBridgeEngine.frameURLKey] as? String) ?? "null"
            params = withURL
        }

        if !classModule(metaClass, has: methodName), let closureModule, closureModule.methods.contains(methodName) {
            let callback = answerCallback(for: message, module: moduleName, method: methodName)
            let isSync = message.callback != nil
            let method = methodName
            CYLJSBridgeLogger.log("Receive", module: moduleName, method: methodName, data: params)
            OperationQueue.main.addOperation {
                closureModule.handler(method, params, isSync, callback.map { block in { block($0 as NSDictionary?) } })
            }
            return
        }
        guard let metaClass else {
            fail(message, "methodNotFound", "\(moduleName).\(methodName)")
            return
        }

        /**
         [EN] Module initialization.
         [CN] 模块初始化
         */
        guard let generatedInstance = engine?.moduleRegister.generateInstance(from: metaClass) else {
            fail(message, "failed", "\(moduleName).\(methodName): the module instance cannot be made")
            return
        }
        let instance = generatedInstance as AnyObject

        /**
         [EN] Gets the method call queue.
         [CN] 获取方法调用 Queue
         */
        var methodInvokeQueue: OperationQueue?
        let methodInvokeQueueSEL = NSSelectorFromString("methodInvokeQueue")
        if instance.responds(to: methodInvokeQueueSEL) {
            methodInvokeQueue = instance.perform(methodInvokeQueueSEL)?.takeUnretainedValue() as? OperationQueue
        }
        let invokeQueue = methodInvokeQueue ?? OperationQueue.main

        /**
         [EN] Module method call and callback handling.
         [CN] 模块方法调用与回调处理
         */
        let apiMethodName = "\(methodName):params:responseCallback:"
        let apiMethodNameSEL = NSSelectorFromString(apiMethodName)

        // [EN] The actual API is called here.
        // [CN] 在调用实际 API
        if instance.responds(to: apiMethodNameSEL), let apiMethod = class_getInstanceMethod(type(of: instance), apiMethodNameSEL) {
            let callback = answerCallback(for: message, module: moduleName, method: methodName)
            let resolvedModuleName = moduleName
            let resolvedMethodName = methodName

            CYLJSBridgeLogger.log("Receive", module: moduleName, method: methodName, data: params)
            invokeQueue.addOperation {
                // [EN] Objective-C passed a nil engine on to the module; a Swift module method takes a non-optional
                //      engine, so the call is skipped once the engine is gone.
                // [CN] Objective-C 会把 nil engine 传给模块；Swift 模块方法的 engine 参数非可选，因此 engine 释放后跳过调用。
                guard let engine = self.engine else {
                    self.fail(message, "failed", "\(resolvedModuleName).\(resolvedMethodName): the engine is gone")
                    return
                }
                #if DEBUG
                let start = CFAbsoluteTimeGetCurrent()
                #endif
                typealias APIFunction = @convention(c) (AnyObject, Selector, CYLJSBridgeEngine, NSDictionary?, CYLJSBridgeMessageCallback?) -> Void
                let function = unsafeBitCast(method_getImplementation(apiMethod), to: APIFunction.self)
                function(instance, apiMethodNameSEL, engine, params as NSDictionary?, callback)
                #if DEBUG
                let end = CFAbsoluteTimeGetCurrent()
                let duration = (end - start) * 1000.0
                if duration > 16 {
                    NSLog("CYLJSBridge Warnning: %@:%@ took '%f' ms.", resolvedModuleName, resolvedMethodName, duration)
                }
                #endif
            }
        } else {
            #if DEBUG
            NSLog("CYLJSBridge Error: method %@ is not defined in module %@", methodName, moduleName)
            #endif
            fail(message, "methodNotFound", "\(moduleName).\(methodName)")
        }
    }

    private func classModule(_ metaClass: CYLJSBridgeModuleMetaClass?, has method: String) -> Bool {
        guard let metaClass else { return false }
        return class_respondsToSelector(metaClass.moduleClass, NSSelectorFromString("\(method):params:responseCallback:"))
    }

    // [EN] The block that carries a module's answer back: to the page's `callbackId`, or to a native caller; nil when nobody waits.
    // [CN] 把模块应答送回的 block：发往页面的 `callbackId`，或发给原生调用方；无人等待时为 nil。
    private func answerCallback(for message: CYLJSBridgeMessage, module: String, method: String) -> CYLJSBridgeMessageCallback? {
        if let callbackId = message.callbackId {
            // [EN] Only when a callback exists does the result need to be handed to H5.
            // [CN] 当存在 callback 时，才需要把处理结果交给 H5
            return { responseData in
                let response = responseData as? [String: Any]
                let callbackMessageResponse = CYLJSBridgeMessage()
                callbackMessageResponse.messageType = .callback
                callbackMessageResponse.callbackId = callbackId
                callbackMessageResponse.frameOrigin = message.frameOrigin
                callbackMessageResponse.frameInfo = message.frameInfo
                callbackMessageResponse.data = response
                CYLJSBridgeLogger.log("Send out", module: module, method: method, data: response)
                self.dispatchMessageResponse(callbackMessageResponse)
            }
        }
        guard let messageCallback = message.callback else { return nil }
        return { responseData in
            messageCallback(responseData as? [String: Any])
        }
    }

    /// [EN] A call that cannot be done. A native caller (`message.callback`: the synchronous call of a prompt, `CYLJSBridgeEngine.dispatchCall`) is answered with nil, as before. A call of a page with a
    ///      `callbackId` and no native callback is answered with `{"error": code, "message": text}` (docs/CrossPlatform.md, "Failures"), once, in the frame and origin that asked, so the page is not left
    ///      waiting (the answer the contract gives on every platform); a call without a callback, or with an empty one, gets no answer. Once the engine is gone no answer reaches the page: the web
    ///      view is reached through the engine. An empty module or method counts as a missing one.
    ///      [CN] 无法完成的调用。原生调用方（`message.callback`：prompt 的同步调用、`CYLJSBridgeEngine.dispatchCall`）像以前一样以 nil 应答。带 `callbackId` 且没有原生回调的页面调用，
    ///      以 `{"error": 代码, "message": 文本}` 应答（docs/CrossPlatform.md，"Failures"），只一次，发往发出调用的 frame 与源，页面因此不会一直等待（这是约定在每个平台上给出的应答）；
    ///      不带回调或回调为空的调用不应答。engine 释放之后没有应答能到达页面：web view 要经 engine 才能找到。空的模块名或方法名按缺失处理。
    private func fail(_ message: CYLJSBridgeMessage, _ error: String, _ text: String) {
        if let native = message.callback {
            native(nil)
            return
        }
        guard let callbackId = message.callbackId, !callbackId.isEmpty else { return }
        let answer = CYLJSBridgeMessage()
        answer.messageType = .callback
        answer.callbackId = callbackId
        answer.frameOrigin = message.frameOrigin
        answer.frameInfo = message.frameInfo
        answer.data = ["error": error, "message": text]
        CYLJSBridgeLogger.log("Send out", module: message.module, method: message.method, data: answer.data)
        dispatchMessageResponse(answer)
    }

    /**
     [EN] Dispatches an event message.
     [CN] 分发事件消息

     - Parameter eventName: [EN] the event name [CN] 事件名称
     - Parameter data: [EN] the actual data [CN] 实际数据
     */
    @objc(dispatchEventMessage:data:)
    public func dispatchEventMessage(_ eventName: String, data: [String: Any]?) {
        dispatchQueue.addOperation { [weak self] in
            let eventMessageResponse = CYLJSBridgeMessage()
            eventMessageResponse.messageType = .event
            eventMessageResponse.eventName = eventName
            eventMessageResponse.data = data
            CYLJSBridgeLogger.log("dispatch event", module: nil, method: eventName, data: data)
            self?.dispatchMessageResponse(eventMessageResponse)
        }
    }

    private func dispatchMessageResponse(_ message: CYLJSBridgeMessage) {
        var messageJson = [String: Any]()
        messageJson["messageType"] = message.messageType == .callback ? "callback" : "event"
        messageJson["callbackId"] = message.callbackId
        messageJson["frameOrigin"] = message.frameOrigin
        messageJson["eventName"] = message.eventName
        messageJson["data"] = message.data

        // [EN] An answer to a call of a frame is evaluated in that frame (and only if it still shows a document of the same origin); native events
        //      and answers to native callers go to the main frame.
        // [CN] 对某个 frame 的调用的应答在该 frame 中执行（且该 frame 仍显示同源文档）；原生事件与对原生调用方的应答发往主 frame。
        CYLJSBridgeJSExecutor.evaluateJavaScriptFunction("window.CYLJSBridge._handleMessageFromNative", withJson: messageJson, in: engine?.webView, frame: message.frameInfo, origin: message.frameOrigin) { _, error in
            #if DEBUG
            if let error = error {
                NSLog("CYLJSBridge Error: evaluate JavaScript error %@", error as NSError)
            }
            #endif
        }
    }
}
