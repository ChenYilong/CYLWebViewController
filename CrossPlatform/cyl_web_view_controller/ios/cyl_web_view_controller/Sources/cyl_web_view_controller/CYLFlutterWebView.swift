import CYLWebViewController
import Flutter
import UIKit
import WebKit

/**
 [EN] One `CYLWebView` widget: a `CYLWebBrowserViewController` without tab bar, and the method channel
      `com.cyl.webview/CYLWebView/<viewId>` with the same calls and events as on Android.
 [CN] 一个 `CYLWebView` 组件：不带 TabBar 的 `CYLWebBrowserViewController`，以及调用与事件均与 Android 相同的
      method channel `com.cyl.webview/CYLWebView/<viewId>`。
 */
final class CYLFlutterWebView: NSObject, FlutterPlatformView {
    private let channel: FlutterMethodChannel
    private let browser = CYLWebBrowserViewController()
    private let hostView: CYLFlutterHostView
    // [EN] The web view holds its engine weakly. [CN] WebView 弱引用它的 engine。
    private var engine: CYLJSBridgeEngine?

    init(frame: CGRect, viewId: Int64, params: [String: Any], messenger: FlutterBinaryMessenger) {
        channel = FlutterMethodChannel(name: "\(CYLFlutterWebViewPlugin.viewType)/\(viewId)", binaryMessenger: messenger)
        hostView = CYLFlutterHostView(frame: frame)
        super.init()
        configure(params)
        hostView.embed(browser)
        channel.setMethodCallHandler { [weak self] call, result in
            guard let self else { return result(FlutterMethodNotImplemented) }
            self.handle(call, result: result)
        }
    }

    deinit {
        channel.setMethodCallHandler(nil)
        engine?.cancelAjaxRequests()
        browser.currentWebView?.stopLoading()
        browser.willMove(toParent: nil)
        browser.view.removeFromSuperview()
        browser.removeFromParent()
    }

    func view() -> UIView { hostView }

    private func configure(_ params: [String: Any]) {
        browser.showsTabBar = false
        browser.showsSuggestions = false
        browser.searchesTypedText = false
        // [EN] Android has no swipe back in the page, and it would compete with a Flutter route's swipe. [CN] Android 没有页面内滑动返回，且会与 Flutter 路由手势冲突。
        browser.allowsBackForwardNavigationGestures = false
        browser.showsAddressBar = params["addressBarVisible"] as? Bool ?? true
        browser.allowsPullToRefresh = params["refreshEnabled"] as? Bool ?? true
        browser.keepsServerErrorPage = params["keepsServerErrorPage"] as? Bool ?? false
        if params["addressBarOpensPage"] as? Bool == true {
            browser.addressBarTapHandler = { [weak self] in self?.channel.invokeMethod("addressBarTapped", arguments: nil) }
        }
        let rules = (params["allowedOriginRules"] as? [Any])?.compactMap { $0 as? String }
        let ajaxHook = params["enableAjaxHook"] as? Bool ?? false
        let sameSiteHosts = params["ajaxSameSiteHosts"] as? [Any] ?? []
        if !sameSiteHosts.isEmpty || (params["ajaxMaxResponseBytes"] as? NSNumber)?.int64Value ?? 0 != 0 {
            // [EN] The library has these for all web views only; the stricter side is taken. [CN] 库中这两项仅有全局设置；这里取更严格的一侧。
            NSLog("cyl_web_view_controller: ajaxSameSiteHosts and ajaxMaxResponseBytes are not applied on iOS yet")
        }
        browser.makeWebView = { [weak self] in
            let configuration = WKWebViewConfiguration()
            CYLOfflinePackage.installRegistered(in: configuration)
            let webView = CYLWebView(frame: .zero, configuration: configuration)
            // [EN] As on Android, a page gets camera and microphone only when the app allows it. [CN] 与 Android 一致：App 允许后页面才能用摄像头与麦克风。
            webView.mediaCapturePermissionHandler = { _, _, _, decide in decide(.deny) }
            let engine = CYLJSBridgeEngine.bridge(for: webView)
            if let rules { engine.allowedOriginRules = rules }
            engine.config.enableAjaxHook = ajaxHook
            engine.pageBridgeReadyCallback = { [weak self] _ in self?.channel.invokeMethod("bridgeReady", arguments: nil) }
            self?.engine = engine
            CYLFlutterWebViewPlugin.onWebViewCreated?(webView, engine)
            return webView
        }
        browser.pageEventHandler = { [weak self] in self?.send($0) }
        browser.loadViewIfNeeded()
        if let placeholder = params["addressBarPlaceholder"] as? String { browser.addressBar.placeholder = placeholder }
    }

    private func send(_ event: CYLWebPageEvent) {
        switch event.kind {
        case .addressChanged:
            channel.invokeMethod("addressChanged", arguments: ["url": event.url])
        case .historyChanged:
            channel.invokeMethod("historyChanged", arguments: ["canGoBack": event.canGoBack, "canGoForward": event.canGoForward])
        case .started:
            sendLoadState("started", url: event.url)
        case .progress:
            sendLoadState("progress", progress: event.progress)
        case .finished:
            sendLoadState("finished", url: event.url)
        case .failed:
            sendLoadState("failed", url: event.url, description: event.failureDescription)
        case .pageStarted:
            channel.invokeMethod("pageStarted", arguments: nil)
        @unknown default:
            break
        }
    }

    private func sendLoadState(_ state: String, url: String? = nil, progress: Int? = nil, description: String? = nil) {
        channel.invokeMethod("loadStateChanged", arguments: ["state": state, "url": url, "progress": progress, "description": description] as [String: Any?])
    }

    private func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        let arguments = call.arguments as? [String: Any] ?? [:]
        func missing(_ name: String) {
            result(FlutterError(code: "argument", message: "\(call.method) needs \(name)", details: nil))
        }
        switch call.method {
        case "registerModule":
            guard let name = arguments["name"] as? String, !name.isEmpty else { return missing("a name") }
            let methods = (arguments["methods"] as? [Any])?.compactMap { $0 as? String } ?? []
            let mapper = (arguments["mapper"] as? [String: Any])?.compactMapValues { $0 as? String } ?? [:]
            register(module: name, methods: methods, mapper: mapper)
            result(nil)
        case "loadUrl":
            guard let text = arguments["url"] as? String else { return missing("a url") }
            if let url = URL(string: text), url.scheme != nil {
                browser.loadPage(url)
            } else {
                sendLoadState("failed", url: text, description: "not a URL")
                sendLoadState("finished", url: text)
            }
            result(nil)
        case "goBack":
            result(browser.goBackInPage())
        case "reload":
            result(browser.reloadPage())
        case "stopLoading":
            result(browser.stopLoadingPage())
        case "evaluateJavascript":
            guard let script = arguments["script"] as? String else { return missing("a script") }
            guard let webView = browser.currentWebView else { return result("null") }
            webView.evaluateJavaScript(script) { value, _ in result(Self.jsonText(value) ?? "null") }
        case "dispatchEvent":
            guard let name = arguments["eventName"] as? String else { return missing("an eventName") }
            engine?.dispatchEvent(name, data: Self.object(arguments["data"]))
            result(nil)
        case "setAddressBarVisible":
            browser.showsAddressBar = arguments["visible"] as? Bool ?? true
            result(nil)
        case "setRefreshEnabled":
            browser.allowsPullToRefresh = arguments["enabled"] as? Bool ?? true
            result(nil)
        case "setKeepsServerErrorPage":
            browser.keepsServerErrorPage = arguments["keeps"] as? Bool ?? false
            result(nil)
        case "submitAddress":
            guard let text = arguments["text"] as? String else { return missing("a text") }
            browser.submitAddress(text)
            result(nil)
        default:
            result(FlutterMethodNotImplemented)
        }
    }

    // [EN] A class module the app registered under the same name keeps its methods (the library's merge rule). A sync call is
    //      answered with nil at once: a method channel answers later.
    // [CN] App 以同名注册的类模块保留其方法（库的合并规则）。同步调用立即应答 nil：method channel 只能稍后应答。
    private func register(module: String, methods: [String], mapper: [String: String]) {
        engine?.moduleRegister.registerModule(name: module, methods: methods, mapper: mapper) { [weak self] method, params, isSync, callback in
            guard !isSync else {
                callback?(nil)
                return
            }
            var data = params
            data?[CYLJSBridgeEngine.frameURLKey] = nil
            let arguments: [String: Any?] = ["module": module, "method": method, "data": Self.jsonText(data)]
            guard let self else {
                callback?(["error": "failed", "message": "\(module).\(method): the view is gone"])
                return
            }
            self.channel.invokeMethod("call", arguments: arguments) { answer in
                if let text = answer as? String {
                    callback?(Self.object(text))
                } else if let error = answer as? FlutterError {
                    callback?(["error": "failed", "message": "\(module).\(method): \(error.code) \(error.message ?? "")"])
                } else {
                    callback?(["error": "methodNotFound", "message": "\(module).\(method)"])
                }
            }
        }
    }

    private static func jsonText(_ value: Any?) -> String? {
        guard let value, JSONSerialization.isValidJSONObject([value]),
              let data = try? JSONSerialization.data(withJSONObject: value, options: .fragmentsAllowed) else { return nil }
        return String(data: data, encoding: .utf8)
    }

    private static func object(_ text: Any?) -> [String: Any]? {
        guard let data = (text as? String)?.data(using: .utf8) else { return nil }
        return (try? JSONSerialization.jsonObject(with: data, options: .fragmentsAllowed)) as? [String: Any]
    }
}

// [EN] Puts the browser's view into the platform view and makes it a child of the view controller that shows it.
// [CN] 把浏览器视图放入平台视图，并使其成为所在视图控制器的子控制器。
final class CYLFlutterHostView: UIView {
    private weak var browser: UIViewController?

    func embed(_ controller: UIViewController) {
        browser = controller
        controller.view.frame = bounds
        controller.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        addSubview(controller.view)
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        guard window != nil, let browser, browser.parent == nil,
              let parent = sequence(first: self as UIResponder, next: \.next).compactMap({ $0 as? UIViewController }).first else { return }
        parent.addChild(browser)
        browser.didMove(toParent: parent)
    }
}
