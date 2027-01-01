//
//  DemoModules.swift
//  CYLWebViewControllerDemo
//
//  [EN] Example JSBridge modules. JavaScript calls `window.CYLJSBridge.call('<module>', '<method>', data, callback)`;
//       the engine finds the method by the selector `<method>:params:responseCallback:`, so every callable method
//       needs that exact `@objc` name.
//  [CN] JSBridge 模块示例。JavaScript 调用 `window.CYLJSBridge.call('<module>', '<method>', data, callback)`；
//       引擎通过 selector `<method>:params:responseCallback:` 查找方法，因此每个可调用方法都需要这个 `@objc` 名称。
//

import CYLWebViewController
import UIKit

/// [EN] What a module gets at registration time. [CN] 模块在注册时拿到的上下文。
final class ModuleContext: NSObject {
    weak var viewController: UIViewController?
    weak var scrollView: UIScrollView?
    var name = ""
}

/// [EN] Module "a": a new instance per call. [CN] 模块 "a"：每次调用创建新实例。
@objc(ModuleA)
final class ModuleA: NSObject, CYLJSBridgeModule {
    static func moduleName() -> String { "a" }

    @objc(callToAddOneForA:params:responseCallback:)
    func callToAddOneForA(_ engine: CYLJSBridgeEngine, params: [String: Any]?, responseCallback: (([String: Any]?) -> Void)?) {
        let value = (params?["a"] as? NSNumber)?.intValue ?? 0
        responseCallback?(["a": value + 1])
    }
}

/// [EN] Module "b": a singleton created with a context. [CN] 模块 "b"：带上下文创建的单例。
@objc(ModuleB)
final class ModuleB: NSObject, CYLJSBridgeModule {
    private weak var context: ModuleContext?

    static func moduleName() -> String { "b" }

    static func isSingleton() -> Bool { true }

    @objc(initWithEngine:context:)
    init(engine: CYLJSBridgeEngine, context: Any?) {
        self.context = context as? ModuleContext
        super.init()
        NSLog("ModuleB created with context %@", self.context?.name ?? "")
    }

    @objc(callToGetVCTitle:params:responseCallback:)
    func callToGetVCTitle(_ engine: CYLJSBridgeEngine, params: [String: Any]?, responseCallback: (([String: Any]?) -> Void)?) {
        responseCallback?(["title": context?.viewController?.navigationItem.title ?? ""])
    }
}

/// [EN] Module "c". [CN] 模块 "c"。
@objc(ModuleC)
final class ModuleC: NSObject, CYLJSBridgeModule {
    static func moduleName() -> String { "c" }

    @objc(method:params:responseCallback:)
    func method(_ engine: CYLJSBridgeEngine, params: [String: Any]?, responseCallback: (([String: Any]?) -> Void)?) {
        responseCallback?(["desc": "我是c模块"])
    }
}

/// [EN] The default module: used when JavaScript names no module. [CN] 默认模块：JavaScript 未指定模块时使用。
@objc(ModuleDefault)
final class ModuleDefault: NSObject, CYLJSBridgeModule {
    static func moduleName() -> String { "default" }

    /// [EN] Forwards `default.method` to `c.method`. [CN] 把 `default.method` 转发到 `c.method`。
    static func methodInvokeMapper() -> [String: String] {
        ["method": "c.method"]
    }

    @objc(callToTriggerEvent:params:responseCallback:)
    func callToTriggerEvent(_ engine: CYLJSBridgeEngine, params: [String: Any]?, responseCallback: (([String: Any]?) -> Void)?) {
        engine.dispatchEvent("triggerEvent", data: ["eventData": "dddd"])
    }

    @objc(method:params:responseCallback:)
    func method(_ engine: CYLJSBridgeEngine, params: [String: Any]?, responseCallback: (([String: Any]?) -> Void)?) {
        responseCallback?(["desc": "我是默认模块"])
    }
}

extension Notification.Name {
    /// [EN] The page's self-check results arrived: the object is the web view, `userInfo["results"]` is `[String: Bool]`.
    /// [CN] 页面自检结果到达：object 为 WebView，`userInfo["results"]` 为 `[String: Bool]`。
    static let demoSelfCheckReport = Notification.Name("CYLDemoSelfCheckReport")
}

/// [EN] Module "demo": what the shared pages `web/index.html` (self-check) and `bridge.html` (Showcase) call, as the
///      Android example has it. [CN] 模块 "demo"：共享页面 `web/index.html`（自检）与 `bridge.html`（展示）调用的模块，与 Android 示例一致。
@objc(ModuleDemo)
final class ModuleDemo: NSObject, CYLJSBridgeModule {
    static func moduleName() -> String { "demo" }

    @objc(echo:params:responseCallback:)
    func echo(_ engine: CYLJSBridgeEngine, params: [String: Any]?, responseCallback: (([String: Any]?) -> Void)?) {
        // [EN] Without the frame keys the bridge adds. [CN] 去掉桥接附加的 frame 字段。
        responseCallback?(params?.filter { !$0.key.hasPrefix("cyl") })
    }

    /// [EN] The page skips its non-iOS checks when `platform` starts with "ios". [CN] `platform` 以 "ios" 开头时页面跳过非 iOS 检查。
    @objc(deviceInfo:params:responseCallback:)
    func deviceInfo(_ engine: CYLJSBridgeEngine, params: [String: Any]?, responseCallback: (([String: Any]?) -> Void)?) {
        responseCallback?(["platform": "ios", "model": UIDevice.current.model, "system": UIDevice.current.systemVersion])
    }

    @objc(sendEvent:params:responseCallback:)
    func sendEvent(_ engine: CYLJSBridgeEngine, params: [String: Any]?, responseCallback: (([String: Any]?) -> Void)?) {
        engine.dispatchEvent(params?["name"] as? String ?? "demoEvent", data: ["from": "native"])
    }

    /// [EN] The page's self-check results. [CN] 页面的自检结果。
    @objc(report:params:responseCallback:)
    func report(_ engine: CYLJSBridgeEngine, params: [String: Any]?, responseCallback: (([String: Any]?) -> Void)?) {
        let results = (params ?? [:]).mapValues { ($0 as? NSNumber)?.boolValue == true }
        NSLog("CYLWebViewDemo report %@", results.sorted { $0.key < $1.key }.map { "\($0.key)=\($0.value)" }.joined(separator: " "))
        NotificationCenter.default.post(name: .demoSelfCheckReport, object: engine.webView, userInfo: ["results": results])
    }
}
