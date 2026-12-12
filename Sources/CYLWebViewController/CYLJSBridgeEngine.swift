//
//  CYLJSBridgeEngine.swift
//  CYLJSBridge
//
//  Created by karos li on 2019/7/19.
//  Copyright © 2019 karosli. All rights reserved.
//

import Foundation
import WebKit

private let cylJSBridgeMessageName = "CYLJSBridgeMessage"

public typealias CYLJSBridgeReadyCallback = (CYLJSBridgeEngine) -> Void

/**
 [EN] Which Ajax hook the engine installs. In Objective-C this was the compile-time macro `CYLAjaxProtocolHook`
 (a CocoaPods subspec): the `#ifdef` branch is `.protocolHook`, the `#else` branch is `.ajaxHook`.
 [CN] 引擎安装哪一种 Ajax hook。在 Objective-C 中这是编译期宏 `CYLAjaxProtocolHook`（CocoaPods subspec）：
 `#ifdef` 分支对应 `.protocolHook`，`#else` 分支对应 `.ajaxHook`。
 */
@objc public enum CYLJSBridgeAjaxHookMode: Int {
    case protocolHook
    case ajaxHook
}

/**
 [EN] The JSBridge engine: manages the web view bridge, module registration, the JSBridge configuration and event
 dispatch in one place.
 [CN] JSBridge 引擎，统一管理 webView 桥接，模块注册，JSBridge 配置和分发事件
 */
@objc(CYLJSBridgeEngine)
public class CYLJSBridgeEngine: NSObject, WKScriptMessageHandler {

    /// [EN] The Ajax hook mode, read when an engine is created and when `config.enableAjaxHook` is set. Set it before
    /// creating the first engine.
    /// [CN] Ajax hook 模式，在创建引擎以及设置 `config.enableAjaxHook` 时读取。请在创建第一个引擎之前设置。
    @objc public static var ajaxHookMode: CYLJSBridgeAjaxHookMode = .protocolHook

    // [EN] The web view that belongs to the bridge.
    // [CN] 与桥接器对应的 webView
    @objc public private(set) weak var webView: WKWebView?
    // [EN] The module register.
    // [CN] 模块注册者
    @objc public private(set) lazy var moduleRegister = CYLJSBridgeModuleRegister(engine: self)
    // [EN] The message dispatcher.
    // [CN] 消息分发者
    private lazy var dispatcher = CYLJSBridgeMessageDispatcher(engine: self)
    // [EN] The jsbridge configuration.
    // [CN] jsbridge 配置
    @objc public private(set) lazy var config = CYLJSBridgeConfig(engine: self)
    // [EN] Whether the jsbridge is ready.
    // [CN] jsbridge 是否已经 ready
    @objc public var bridgeReady: Bool {
        @objc(isBridgeReady) get {
            return storedBridgeReady
        }
        set {
            storedBridgeReady = newValue
        }
    }
    private var storedBridgeReady = false
    // [EN] The jsbridge ready callback.
    // [CN] jsbridge ready callback
    @objc public var bridgeReadyCallback: CYLJSBridgeReadyCallback?

    deinit {
        #if DEBUG
        NSLog("CYLJSBridgeEngine dealloc")
        #endif

        webView?.configuration.userContentController.removeScriptMessageHandler(forName: cylJSBridgeMessageName)
    }

    /**
     [EN] Creates a bridge for the web view.
     [CN] 为 webView 创建一个桥接

     - Parameter webView: webView
     - Returns: [EN] a bridge instance [CN] 返回一个桥接实例
     */
    @objc(bridgeForWebView:)
    public class func bridge(for webView: WKWebView) -> CYLJSBridgeEngine {
        let bridge = self.init(webView: webView)
        webView.cylEngine = bridge
        return bridge
    }

    /**
     [EN] Dispatches an event to H5.
     [CN] 分发一个事件到 H5

     - Parameter eventName: [EN] the event name [CN] 事件名称
     - Parameter data: [EN] the data [CN] 数据
     */
    @objc(dispatchEvent:data:)
    public func dispatchEvent(_ eventName: String, data: [String: Any]?) {
        dispatcher.dispatchEventMessage(eventName, data: data)
    }

    /**
     [EN] Dispatches a call. The call can come from H5 or from the native side.

     Discussion:
     If you use your own WKWebView instead of CYLWebView and still want to handle synchronous JSBridge calls, handle
     them as below.

     func webView(_ webView: WKWebView, runJavaScriptTextInputPanelWithPrompt prompt: String, defaultText: String?, initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping (String?) -> Void) {
         // [EN] Handle the synchronous call coming from CYLJSBridge
         // [CN] 处理来自 CYLJSBridge 的同步调用
         if webView.cylHandleSyncCall(withPrompt: prompt, defaultText: defaultText, completionHandler: completionHandler) {
             return
         }
     }

     [CN] 分发一个调用。这个分发可以是来自 H5，也可以是来自 Native。

     讨论：
     如果使用的不是 CYLWebView 而且自定义的 WKWebView，而又想要处理同步 JSBridge 调用，可以按上面方式来处理 JSBridge 同步调用。

     - Parameter module: [EN] the module name [CN] 模块名
     - Parameter method: [EN] the method name [CN] 方法名
     - Parameter data: [EN] the data [CN] 数据
     - Parameter callback: [EN] the callback [CN] 回调
     */
    @objc(dispatchCall:method:data:callback:)
    public func dispatchCall(_ module: String?, method: String?, data: [String: Any]?, callback: (([String: Any]?) -> Void)?) {
        let message = CYLJSBridgeMessage()
        message.module = module
        message.method = method
        message.data = data
        message.callback = callback

        dispatcher.dispatchCallbackMessage(message)
    }

    required init(webView: WKWebView) {
        self.webView = webView
        super.init()
        commonInit()
        setup()
    }

    private func commonInit() {
        _ = moduleRegister
        _ = dispatcher
        // [EN] Records the outside configuration.
        // [CN] 用于记录外部配置
        _ = config
    }

    // MARK: - [EN] setup [CN] 安装

    private func setup() {
        setupJSBridge()
        setupDefaultModuleRegister()
    }

    private func setupJSBridge() {
        // [EN] Objective-C created a `WKUserContentController` here when the configuration had none; in Swift
        //      `userContentController` is never nil, so there is nothing to create.
        // [CN] Objective-C 在 configuration 没有 `WKUserContentController` 时会在此创建；Swift 中
        //      `userContentController` 不会为 nil，无需创建。
        guard let userContentController = webView?.configuration.userContentController else {
            return
        }

        let bridgeJSName: String
        switch CYLJSBridgeEngine.ajaxHookMode {
        case .protocolHook:
            bridgeJSName = "CYLJSBridgeAJAXProtocolHook"
        case .ajaxHook:
            bridgeJSName = "CYLJSBridgeAJAXHook"
        }

        var bridgeJSString = ""
        if let url = Bundle.module.url(forResource: bridgeJSName, withExtension: "js"),
           let string = try? String(contentsOf: url, encoding: .utf8) {
            bridgeJSString = string
        }
        let userScript = WKUserScript(source: bridgeJSString, injectionTime: .atDocumentStart, forMainFrameOnly: false)
        userContentController.removeScriptMessageHandler(forName: cylJSBridgeMessageName)
        userContentController.addUserScript(userScript)
        // [EN] Prevents a memory leak.
        // [CN] 防止内存泄露
        userContentController.add(CYLJSBridgeWeakScriptMessageDelegate(delegate: self), name: cylJSBridgeMessageName)
    }

    private func setupDefaultModuleRegister() {
        switch CYLJSBridgeEngine.ajaxHookMode {
        case .protocolHook:
            moduleRegister.registerModuleClass(CYLJSBridgeXMLBodyCacheRequest.self)
        case .ajaxHook:
            moduleRegister.registerModuleClass(CYLJSBridgeModuleXMLHttpRequestDispatcher.self)
        }
        moduleRegister.registerModuleClass(CYLJSBridgeModuleCookie.self)
    }

    // MARK: - WKScriptMessageHandler

    public func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        if message.name == cylJSBridgeMessageName {
            let messageJson = message.body as? [String: Any] ?? [:]
            let messageInstance = dispatcher.convertMessage(fromMessageJson: messageJson)
            dispatcher.dispatchCallbackMessage(messageInstance)
        }
    }
}
