import CYLLocalServerKit
import CYLWebViewController
import Foundation
import React

// [EN] The classes are public so that the method tables of the .mm file can link to them. [CN] 类为 public，使 .mm 中的方法表可以链接到它们。
// [EN] The native modules, with the names and contracts of the Android ones. Their method tables are in the .mm file. [CN] 原生模块，名称与约定同 Android；导出方法表在 .mm 文件中。

private func mainQueue(_ work: @escaping () -> Void) { DispatchQueue.main.async(execute: work) }

@objc(CYLRNHttpDns)
public final class CYLRNHttpDns: NSObject {
    @objc public static func requiresMainQueueSetup() -> Bool { false }

    private func mappings(_ value: NSDictionary?) -> [String: String] {
        (value as? [String: Any] ?? [:]).compactMapValues { $0 as? String }
    }

    @objc(enable:resolver:rejecter:)
    func enable(_ hostMappings: NSDictionary?, resolver resolve: @escaping RCTPromiseResolveBlock, rejecter reject: @escaping RCTPromiseRejectBlock) {
        mainQueue { CYLWebHostMapping.setHostMappings(self.mappings(hostMappings)) { resolve($0) } }
    }

    @objc(setFallbackToSystemDns:resolver:rejecter:)
    func setFallbackToSystemDns(_ value: Bool, resolver resolve: @escaping RCTPromiseResolveBlock, rejecter reject: @escaping RCTPromiseRejectBlock) {
        mainQueue {
            CYLWebHostMapping.fallbackToSystemDns = value
            resolve(nil)
        }
    }

    @objc(getFallbackToSystemDns:rejecter:)
    func getFallbackToSystemDns(_ resolve: @escaping RCTPromiseResolveBlock, rejecter reject: @escaping RCTPromiseRejectBlock) {
        mainQueue { resolve(CYLWebHostMapping.fallbackToSystemDns) }
    }

    // [EN] On iOS a table also starts the proxy, so nothing is set while disabled, as on Android. [CN] iOS 上设置映射会启动代理，因此未启用时不设置，与 Android 一致。
    @objc(setHostMappings:resolver:rejecter:)
    func setHostMappings(_ hostMappings: NSDictionary?, resolver resolve: @escaping RCTPromiseResolveBlock, rejecter reject: @escaping RCTPromiseRejectBlock) {
        mainQueue {
            if CYLWebHostMapping.isActive { CYLWebHostMapping.setHostMappings(self.mappings(hostMappings)) }
            resolve(nil)
        }
    }

    @objc(setHostAddresses:resolver:rejecter:)
    func setHostAddresses(_ hostAddresses: NSDictionary?, resolver resolve: @escaping RCTPromiseResolveBlock, rejecter reject: @escaping RCTPromiseRejectBlock) {
        mainQueue {
            if CYLWebHostMapping.isActive {
                let addresses = (hostAddresses as? [String: Any] ?? [:]).compactMapValues { ($0 as? [Any])?.compactMap { $0 as? String } }
                CYLWebHostMapping.setHostAddresses(addresses)
            }
            resolve(nil)
        }
    }

    @objc(setConnectTimeoutMillis:resolver:rejecter:)
    func setConnectTimeoutMillis(_ options: NSDictionary?, resolver resolve: @escaping RCTPromiseResolveBlock, rejecter reject: @escaping RCTPromiseRejectBlock) {
        let value = options?["connectTimeoutMillis"]
        mainQueue {
            if value is NSNull {
                CYLWebHostMapping.connectTimeout = 10
            } else if let number = value as? NSNumber, number.doubleValue == Double(number.int32Value), number.int32Value >= 1 {
                CYLWebHostMapping.connectTimeout = number.doubleValue / 1000
            } else {
                return reject("E_HTTPDNS", "connectTimeoutMillis must be null or a whole number from 1 to 2147483647", nil)
            }
            resolve(nil)
        }
    }

    @objc(disable:rejecter:)
    func disable(_ resolve: @escaping RCTPromiseResolveBlock, rejecter reject: @escaping RCTPromiseRejectBlock) {
        mainQueue {
            CYLWebHostMapping.stop()
            resolve(nil)
        }
    }

    @objc(isEnabled:rejecter:)
    func isEnabled(_ resolve: @escaping RCTPromiseResolveBlock, rejecter reject: @escaping RCTPromiseRejectBlock) {
        mainQueue { resolve(CYLWebHostMapping.isActive) }
    }
}

@objc(CYLRNLocalServer)
public final class CYLRNLocalServer: NSObject {
    @objc public static func requiresMainQueueSetup() -> Bool { false }

    // [EN] Starting waits for the listener. [CN] 启动需要等待监听器。
    private let queue = DispatchQueue(label: "com.cyl.webview.reactnative.localserver")
    private let host = CYLLocalServerHost()

    @objc(start:resolver:rejecter:)
    func start(_ options: NSDictionary, resolver resolve: @escaping RCTPromiseResolveBlock, rejecter reject: @escaping RCTPromiseRejectBlock) {
        let token = options["token"].flatMap { $0 is NSNull ? nil : $0 }
        let hosts = options["allowedHosts"].flatMap { $0 is NSNull ? nil : $0 } ?? [String]()
        guard token == nil || token is String, let exampleRoutes = options["exampleRoutes"] as? Bool, let names = hosts as? [String] else {
            return reject("E_LOCALSERVER", "token must be null or a string, exampleRoutes a boolean, allowedHosts a list of strings", nil)
        }
        queue.async {
            do {
                let started = try self.host.start(token: token as? String, exampleRoutes: exampleRoutes, allowedHosts: names)
                let token: Any = started.token.map { $0 as Any } ?? NSNull()
                let answer: [String: Any] = ["port": Int(started.port), "token": token]
                resolve(answer)
            } catch {
                reject("E_LOCALSERVER", "\(error)", error)
            }
        }
    }

    @objc(stop:rejecter:)
    func stop(_ resolve: @escaping RCTPromiseResolveBlock, rejecter reject: @escaping RCTPromiseRejectBlock) {
        queue.async {
            self.host.stop()
            resolve(nil)
        }
    }

    @objc(isRunning:rejecter:)
    func isRunning(_ resolve: @escaping RCTPromiseResolveBlock, rejecter reject: @escaping RCTPromiseRejectBlock) {
        queue.async { resolve(self.host.isRunning) }
    }
}

@objc(CYLRNHostControl)
public final class CYLRNHostControl: RCTEventEmitter {
    private static let eventName = "CYLAjaxHookEvent"
    private static weak var eventOwner: CYLRNHostControl?
    private var listening = false

    override public static func requiresMainQueueSetup() -> Bool { false }
    override public func supportedEvents() -> [String] { [Self.eventName] }

    override public func invalidate() {
        mainQueue { [self] in setEvents(false) }
        super.invalidate()
    }

    private func setEvents(_ enabled: Bool) {
        guard enabled else {
            if Self.eventOwner === self { CYLJSBridgeConfig.ajaxHookEventHandler = nil }
            return
        }
        // [EN] The emitter drops events without a listener; JavaScript listens on `DeviceEventEmitter`, which does not count here. [CN] 没有监听者时发射器会丢弃事件；JavaScript 监听的是 `DeviceEventEmitter`，不在此计数。
        if !listening {
            listening = true
            addListener(Self.eventName)
        }
        Self.eventOwner = self
        CYLJSBridgeConfig.ajaxHookEventHandler = { [weak self] event, info in
            let name: String
            switch event {
            case .requestFailed: name = "requestFailed"
            case .pageSwitchedHook: name = "pageSwitchedHook"
            case .requestFinished: name = "requestFinished"
            @unknown default: return
            }
            var body: [String: Any] = info.mapValues { value in
                if value is String || value is NSNumber { return value }
                return (value as? URL)?.absoluteString ?? (value as? Error)?.localizedDescription ?? "\(value)"
            }
            body["event"] = name
            mainQueue { self?.sendEvent(withName: Self.eventName, body: body) }
        }
    }

    @objc(getState:rejecter:)
    func getState(_ resolve: @escaping RCTPromiseResolveBlock, rejecter reject: @escaping RCTPromiseRejectBlock) {
        mainQueue { resolve(["ajaxHook": CYLWebViewHost.enableAjaxHook, "webViewPool": CYLWebViewHost.usesWebViewPool]) }
    }

    @objc(getAllowedOriginRules:rejecter:)
    func getAllowedOriginRules(_ resolve: @escaping RCTPromiseResolveBlock, rejecter reject: @escaping RCTPromiseRejectBlock) {
        mainQueue { resolve(CYLWebViewHost.allowedOriginRules ?? CYLWebViewHost.webViews.first?.cylEngine?.allowedOriginRules ?? ["*"]) }
    }

    @objc(setAjaxHookIncludedPageRules:resolver:rejecter:)
    func setAjaxHookIncludedPageRules(_ rules: NSArray, resolver resolve: @escaping RCTPromiseResolveBlock, rejecter reject: @escaping RCTPromiseRejectBlock) {
        mainQueue {
            CYLJSBridgeConfig.ajaxHookIncludedPageRules = rules.compactMap { $0 as? String }
            resolve(nil)
        }
    }

    @objc(setAjaxHookExcludedPageRules:resolver:rejecter:)
    func setAjaxHookExcludedPageRules(_ rules: NSArray, resolver resolve: @escaping RCTPromiseResolveBlock, rejecter reject: @escaping RCTPromiseRejectBlock) {
        mainQueue {
            CYLJSBridgeConfig.ajaxHookExcludedPageRules = rules.compactMap { $0 as? String }
            resolve(nil)
        }
    }

    @objc(setAjaxHook:resolver:rejecter:)
    func setAjaxHook(_ enabled: Bool, resolver resolve: @escaping RCTPromiseResolveBlock, rejecter reject: @escaping RCTPromiseRejectBlock) {
        mainQueue {
            CYLWebViewHost.enableAjaxHook = enabled
            CYLWebViewHost.webViews.forEach { $0.cylEngine?.config.enableAjaxHook = enabled }
            resolve(nil)
        }
    }

    @objc(setAjaxHookEventHandlerEnabled:resolver:rejecter:)
    func setAjaxHookEventHandlerEnabled(_ enabled: Bool, resolver resolve: @escaping RCTPromiseResolveBlock, rejecter reject: @escaping RCTPromiseRejectBlock) {
        mainQueue { [self] in
            setEvents(enabled)
            resolve(nil)
        }
    }

    @objc(setUsesWebViewPool:resolver:rejecter:)
    func setUsesWebViewPool(_ enabled: Bool, resolver resolve: @escaping RCTPromiseResolveBlock, rejecter reject: @escaping RCTPromiseRejectBlock) {
        mainQueue {
            CYLWebViewHost.usesWebViewPool = enabled
            resolve(nil)
        }
    }

    @objc(evaluateJavaScript:script:resolver:rejecter:)
    func evaluateJavaScript(_ urlPrefix: String, script: String, resolver resolve: @escaping RCTPromiseResolveBlock, rejecter reject: @escaping RCTPromiseRejectBlock) {
        mainQueue {
            guard let webView = CYLWebViewHost.webViews.first(where: { $0.url?.absoluteString.hasPrefix(urlPrefix) == true }) else {
                return reject("E_NO_WEB_VIEW", "no web view shows an address starting with \(urlPrefix)", nil)
            }
            // [EN] As Android: the result as JSON text. [CN] 与 Android 一致：结果为 JSON 文本。
            webView.evaluateJavaScript(script) { value, _ in resolve(cylJSONText(value) ?? "null") }
        }
    }
}
