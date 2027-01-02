import CYLWebViewController
import CYLWebViewReactNativeComponent
import UIKit
import WebKit

/**
 [EN] One `CYLWebView` of React Native: a `CYLWebBrowserViewController` without tab bar, with the props, commands and events of the Android view.
 [CN] React Native 的一个 `CYLWebView`：不带 TabBar 的 `CYLWebBrowserViewController`，属性、命令与事件同 Android 视图。
 */
@objc(CYLRNHostView)
final class CYLRNHostView: NSObject, CYLRNHostViewProtocol {
    private static let answerTimeout: TimeInterval = 30

    private let browser = CYLWebBrowserViewController()
    private let hostView = CYLRNContainerView()
    var view: UIView { hostView }
    var onEvent: CYLRNEventBlock?

    // [EN] The web view holds its engine weakly. [CN] WebView 弱引用它的 engine。
    private var engine: CYLJSBridgeEngine?
    private var pooledViews: [CYLWebView] = []
    private var created = false
    private var source: [String] = ["", "", ""]
    private var moduleMethods: [String] = []
    private var moduleNames: Set<String> = []
    private var pending: [String: ([String: Any]?) -> Void] = [:]
    private var lastCallbackId = 0

    // [EN] The page is made with the first props, so the app's `onWebViewCreated` runs before the first load. [CN] 页面随首批属性创建，使 App 的 `onWebViewCreated` 在首次加载前运行。
    private func createIfNeeded() {
        guard !created else { return }
        created = true
        browser.showsTabBar = false
        browser.showsSuggestions = false
        browser.searchesTypedText = false
        browser.allowsBackForwardNavigationGestures = false
        let usesPool = CYLWebViewHost.usesWebViewPool
        browser.makeWebView = { [weak self] in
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
            // [EN] As on Android, a page gets camera and microphone only when the app allows it. [CN] 与 Android 一致：App 允许后页面才能用摄像头与麦克风。
            webView.mediaCapturePermissionHandler = { _, _, _, decide in decide(.deny) }
            let engine = CYLJSBridgeEngine.bridge(for: webView)
            if let rules = CYLWebViewHost.allowedOriginRules { engine.allowedOriginRules = rules }
            engine.config.enableAjaxHook = CYLWebViewHost.enableAjaxHook
            engine.pageBridgeReadyCallback = { [weak self] _ in self?.send("bridgeReady") }
            self?.engine = engine
            CYLWebViewHost.liveWebViews.removeAll { $0() == nil }
            CYLWebViewHost.liveWebViews.append({ [weak webView] in webView })
            CYLWebViewHost.onWebViewCreated?(webView, engine)
            return webView
        }
        browser.pageEventHandler = { [weak self] in self?.report($0) }
        browser.loadViewIfNeeded()
        hostView.embed(browser)
    }

    func applyProps(_ props: [AnyHashable: Any]) {
        createIfNeeded()
        browser.showsAddressBar = props["addressBarVisible"] as? Bool ?? true
        browser.allowsPullToRefresh = props["refreshEnabled"] as? Bool ?? true
        browser.keepsServerErrorPage = props["keepsServerErrorPage"] as? Bool ?? false
        if props["addressBarEditable"] as? Bool ?? true {
            browser.addressBarTapHandler = nil
        } else {
            browser.addressBarTapHandler = { [weak self] in self?.send("addressBarPress") }
        }
        let hosts = props["ajaxSameSiteHosts"] as? [String] ?? []
        engine?.config.ajaxSameSiteHosts = hosts.isEmpty ? nil : hosts
        engine?.config.ajaxMaxResponseBytes = (props["ajaxMaxResponseBytes"] as? NSNumber)?.int64Value ?? 0
        let methods = props["moduleMethods"] as? [String] ?? []
        if methods != moduleMethods {
            moduleMethods = methods
            registerModules()
        }
        let next = ["uri", "html", "baseUrl"].map { props[$0] as? String ?? "" }
        if next != source {
            source = next
            load()
        }
    }

    private func load() {
        let (uri, html, baseUrl) = (source[0], source[1], source[2])
        if !html.isEmpty {
            _ = browser.currentWebView?.loadHTMLString(html, baseURL: URL(string: baseUrl))
        } else if !uri.isEmpty {
            load(uri)
        }
    }

    private func load(_ text: String) {
        if let url = URL(string: text), url.scheme != nil {
            browser.loadPage(url)
        } else {
            sendLoadState("failed", url: text, description: "not a URL")
            sendLoadState("finished", url: text)
        }
    }

    // [EN] One closure module per name in "module.method". A class module of the app with the same name keeps its methods. [CN] 按 "module.method" 中的名称各注册一个闭包模块；App 的同名类模块保留其方法。
    private func registerModules() {
        var byModule: [String: [String]] = [:]
        for name in moduleMethods {
            let parts = name.split(separator: ".", maxSplits: 1, omittingEmptySubsequences: false).map(String.init)
            guard parts.count == 2, !parts[0].isEmpty, !parts[1].isEmpty else { continue }
            byModule[parts[0], default: []].append(parts[1])
        }
        for gone in moduleNames.subtracting(byModule.keys) { engine?.moduleRegister.unregisterClosureModule(name: gone) }
        moduleNames = Set(byModule.keys)
        for (module, methods) in byModule {
            engine?.moduleRegister.registerModule(name: module, methods: methods, mapper: nil) { [weak self] method, params, isSync, callback in
                // [EN] JavaScript answers later, so a sync call gets nil. [CN] JavaScript 只能稍后应答，所以同步调用得到 nil。
                guard !isSync, let self else {
                    callback?(nil)
                    return
                }
                self.forward(module, method, params, callback)
            }
        }
    }

    private func forward(_ module: String, _ method: String, _ params: [String: Any]?, _ callback: (([String: Any]?) -> Void)?) {
        var callbackId: String?
        if let callback {
            lastCallbackId += 1
            let id = "rn_\(lastCallbackId)"
            callbackId = id
            pending[id] = callback
            DispatchQueue.main.asyncAfter(deadline: .now() + Self.answerTimeout) { [weak self] in
                self?.pending.removeValue(forKey: id)?(["error": "failed", "message": "\(module).\(method): no answer from JavaScript"])
            }
        }
        var data = params
        data?[CYLJSBridgeEngine.frameURLKey] = nil
        let message: [String: Any] = ["module": module, "method": method, "data": data ?? NSNull(), "callbackId": callbackId ?? NSNull()]
        if let text = cylJSONText(message) { send("bridgeMessage", ["message": text]) }
    }

    func command(_ name: String, args: [Any]) {
        createIfNeeded()
        let first = args.first as? String
        let second = args.count > 1 ? args[1] as? String : nil
        switch name {
        case "loadUrl": if let first { load(first) }
        case "loadAddress": if let first { browser.submitAddress(first) }
        case "goBack": browser.goBackInPage()
        case "reload": browser.reloadPage()
        case "stopLoading": browser.stopLoadingPage()
        default: message(name, first, cylJSONObject(second))
        }
    }

    // [EN] The commands that carry data to the page. [CN] 向页面传递数据的命令。
    private func message(_ name: String, _ first: String?, _ data: [String: Any]?) {
        guard let first else { return }
        switch name {
        case "dispatchEvent": engine?.dispatchEvent(first, data: data)
        case "respond": pending.removeValue(forKey: first)?(data)
        default: break
        }
    }

    private func report(_ event: CYLWebPageEvent) {
        switch event.kind {
        case .addressChanged: send("addressChange", ["url": event.url ?? ""])
        case .historyChanged: send("historyChange", ["canGoBack": event.canGoBack, "canGoForward": event.canGoForward])
        case .started: sendLoadState("started", url: event.url)
        case .progress: sendLoadState("progress", progress: event.progress)
        case .finished: sendLoadState("finished", url: event.url)
        case .failed: sendLoadState("failed", url: event.url, description: event.failureDescription)
        // [EN] Calls of the page that is gone are not answered. [CN] 已离开页面的调用不再应答。
        case .pageStarted: pending.removeAll()
        @unknown default: break
        }
    }

    private func sendLoadState(_ state: String, url: String? = nil, progress: Int = 0, description: String? = nil) {
        send("loadStateChange", ["state": state, "url": url ?? "", "progress": progress, "description": description ?? ""])
    }

    private func send(_ name: String, _ body: [String: Any] = [:]) {
        onEvent?(name, body)
    }

    func invalidate() {
        onEvent = nil
        pending.removeAll()
        engine?.cancelAjaxRequests()
        browser.currentWebView?.stopLoading()
        pooledViews.forEach { CYLWebViewPool.sharedInstance().enqueueWebView($0) }
        pooledViews.removeAll()
        browser.willMove(toParent: nil)
        browser.view.removeFromSuperview()
        browser.removeFromParent()
        engine = nil
    }
}

// [EN] Puts the browser's view into the component and makes it a child of the view controller that shows it. [CN] 把浏览器视图放入组件，并使其成为所在视图控制器的子控制器。
final class CYLRNContainerView: UIView {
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
