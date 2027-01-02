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
    private var prepare: ((CYLWebView, CYLJSBridgeEngine) -> Void)?
    private var usesPrerenderedPages = false
    // [EN] What this widget took from the pool. Kept here because the pool's holder is weak and already nil in `deinit`. [CN] 本组件从复用池取得的 WebView。复用池的持有者是弱引用，在 `deinit` 中已为 nil，因此在此记录。
    private var pooledViews: [CYLWebView] = []
    // [EN] Dart registers its modules before the page; a hidden page taken later gets them too. [CN] Dart 在页面之前注册模块；之后取到的隐藏页面同样注册。
    private struct Module {
        let name: String
        let methods: [String]
        let mapper: [String: String]
    }

    private var modules: [Module] = []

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
        // [EN] Back to the pool, which drops a web view that showed a page. [CN] 归还复用池；展示过页面的会被丢弃。
        pooledViews.forEach { CYLWebViewPool.sharedInstance().enqueueWebView($0) }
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
        let sameSiteHosts = (params["ajaxSameSiteHosts"] as? [Any])?.compactMap { $0 as? String } ?? []
        let maxResponseBytes = (params["ajaxMaxResponseBytes"] as? NSNumber)?.int64Value ?? 0
        let usesPool = params["useWebViewPool"] as? Bool ?? false
        // [EN] A hidden page was made with the default settings, so it is used only by a widget with those. [CN] 隐藏页面按默认设置创建，因此只有默认设置的组件使用它。
        usesPrerenderedPages = params["usePrerenderedPage"] as? Bool == true && rules == nil && !ajaxHook && sameSiteHosts.isEmpty && maxResponseBytes == 0
        prepare = { [weak self] webView, engine in
            // [EN] As on Android, a page gets camera and microphone only when the app allows it. [CN] 与 Android 一致：App 允许后页面才能用摄像头与麦克风。
            webView.mediaCapturePermissionHandler = { _, _, _, decide in decide(.deny) }
            if let rules { engine.allowedOriginRules = rules }
            engine.config.enableAjaxHook = ajaxHook
            if !sameSiteHosts.isEmpty { engine.config.ajaxSameSiteHosts = sameSiteHosts }
            engine.config.ajaxMaxResponseBytes = maxResponseBytes
            engine.pageBridgeReadyCallback = { [weak self] _ in self?.channel.invokeMethod("bridgeReady", arguments: nil) }
            self?.engine = engine
            CYLFlutterWebViewPlugin.onWebViewCreated?(webView, engine)
        }
        browser.makeWebView = { [weak self] in
            // [EN] The pool hands out web views made ahead; one that has shown a page is not used again. [CN] 复用池发放提前创建的 WebView；展示过页面的不再使用。
            let pooled = usesPool ? CYLWebViewPool.sharedInstance().dequeueWebView(with: CYLWebView.self, webViewHolder: self) as? CYLWebView : nil
            let webView: CYLWebView
            if let pooled {
                webView = pooled
                self?.pooledViews.append(pooled)
            } else {
                let configuration = WKWebViewConfiguration()
                CYLOfflinePackage.installRegistered(in: configuration)
                webView = CYLWebView(frame: .zero, configuration: configuration)
            }
            self?.prepare?(webView, CYLJSBridgeEngine.bridge(for: webView))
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
            modules.append(Module(name: name, methods: methods, mapper: mapper))
            register(module: name, methods: methods, mapper: mapper)
            result(nil)
        case "loadUrl":
            guard let text = arguments["url"] as? String else { return missing("a url") }
            if let url = URL(string: text), url.scheme != nil {
                if !showPrerendered(url) { browser.loadPage(url) }
            } else {
                sendLoadState("failed", url: text, description: "not a URL")
                sendLoadState("finished", url: text)
            }
            result(nil)
        default:
            handlePageCall(call.method, arguments: arguments, result: result, missing: missing)
        }
    }

    private func handlePageCall(_ method: String, arguments: [String: Any], result: @escaping FlutterResult, missing: (String) -> Void) {
        switch method {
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
        default:
            handleSettingCall(method, arguments: arguments, result: result, missing: missing)
        }
    }

    private func handleSettingCall(_ method: String, arguments: [String: Any], result: FlutterResult, missing: (String) -> Void) {
        switch method {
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

    private func showPrerendered(_ url: URL) -> Bool {
        guard usesPrerenderedPages, let (webView, hidden) = CYLFlutterPreloader.take(url, holder: self) else { return false }
        engine?.cancelAjaxRequests()
        pooledViews.append(webView)
        prepare?(webView, hidden)
        modules.forEach { register(module: $0.name, methods: $0.methods, mapper: $0.mapper) }
        browser.showLoadedPage(webView)
        // [EN] Its first message came while it was hidden. [CN] 它的首条消息在隐藏期间已到达。
        if hidden.isPageBridgeReady { channel.invokeMethod("bridgeReady", arguments: nil) }
        return true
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
