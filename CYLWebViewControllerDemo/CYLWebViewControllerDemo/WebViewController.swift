//
//  WebViewController.swift
//  CYLWebViewControllerDemo
//
//  Created by karos li on 2019/7/19.
//
//  [EN] A page with a pooled CYLWebView, the JSBridge engine, the Ajax hook and five example modules.
//  [CN] 使用复用池中的 CYLWebView、JSBridge 引擎、Ajax hook 与五个示例模块的页面。
//

import CYLWebViewController
import UIKit
import WebKit

/// [EN] Sends hooked Ajax requests with the app's own networking (here a plain URLSession; the Objective-C demo used
///      AFNetworking). Used only in `.ajaxHook` mode.
/// [CN] 用 App 自己的网络层发送被 hook 的 Ajax 请求（这里是 URLSession；Objective-C 示例使用 AFNetworking）。
///      仅在 `.ajaxHook` 模式下使用。
final class DemoAjaxDelegateManager: NSObject, CYLJSBridgeAjaxDelegateManager {
    static let shared = DemoAjaxDelegateManager()
    private let session = URLSession(configuration: .default)

    func dataTask(with request: URLRequest, callbackDelegate: NSObject & CYLJSBridgeAjaxDelegate) -> URLSessionDataTask {
        session.dataTask(with: request) { data, response, error in
            if let response {
                callbackDelegate.jsBridgeAjax(callbackDelegate, didReceive: response)
            }
            callbackDelegate.jsBridgeAjax(callbackDelegate, didReceive: data ?? Data())
            callbackDelegate.jsBridgeAjax(callbackDelegate, didCompleteWithError: data == nil ? error : nil)
        }
    }
}

final class WebViewController: UIViewController, WKNavigationDelegate {
    private let url: String?
    private var webView: CYLWebView?
    private var jsBridgeEngine: CYLJSBridgeEngine?

    /// [EN] For a parent that runs scripts in the page (the checks list). [CN] 供在页面中执行脚本的父控制器使用（检查列表）。
    var checksWebView: CYLWebView? { webView }

    /// [EN] Called once at launch: caches one web view. [CN] 启动时调用一次：预先缓存一个 WebView。
    static func prepareWebView() {
        CYLWebView.cylConfigCustomUA(withType: .append, uaString: "CYLJSBridge/1.0.0")
        DemoChecks.registerOfflinePackage()
        CYLWebViewPool.sharedInstance().makeWebViewConfiguration { configuration in
            // [EN] Must be set before the web view exists, or it has no effect. [CN] 必须前置配置，否则不生效。
            configuration.allowsInlineMediaPlayback = true
            configuration.preferences.minimumFontSize = 12
        }
        CYLWebViewPool.sharedInstance().enqueueWebView(with: CYLWebView.self)
        CYLJSBridgeConfig.ajaxDelegateManager = DemoAjaxDelegateManager.shared
    }

    init(url: String?) {
        self.url = url
        super.init(nibName: nil, bundle: nil)
        commonInit()
    }

    required init?(coder: NSCoder) {
        url = nil
        super.init(coder: coder)
        commonInit()
    }

    deinit {
        if let webView {
            CYLWebViewPool.sharedInstance().enqueueWebView(webView)
        }
    }

    private func commonInit() {
        guard let webView = CYLWebViewPool.sharedInstance().dequeueWebView(with: CYLWebView.self, webViewHolder: self) as? CYLWebView else { return }
        webView.navigationDelegate = self
        let engine = CYLJSBridgeEngine.bridge(for: webView)
        engine.config.enableAjaxHook = true
        engine.bridgeReadyCallback = { engine in
            engine.dispatchEvent("customEvent", data: ["action": "testAction", "data": true])
        }
        self.webView = webView
        jsBridgeEngine = engine

        addWebViewJavascriptBridgeScript(to: webView)
        registerModules(engine: engine, webView: webView)
        loadRequest()
    }

    /// [EN] Pages written for WebViewJavascriptBridge keep working through this compatibility script.
    /// [CN] 通过该兼容脚本，为 WebViewJavascriptBridge 编写的页面可以继续工作。
    private func addWebViewJavascriptBridgeScript(to webView: WKWebView) {
        guard let scriptURL = Bundle.main.url(forResource: "WebViewJavascriptBridge", withExtension: "js"),
              let source = try? String(contentsOf: scriptURL, encoding: .utf8) else { return }
        let script = WKUserScript(source: source, injectionTime: .atDocumentStart, forMainFrameOnly: false)
        webView.configuration.userContentController.addUserScript(script)
    }

    private func registerModules(engine: CYLJSBridgeEngine, webView: WKWebView) {
        let context = ModuleContext()
        context.viewController = self
        context.scrollView = webView.scrollView
        context.name = "context"

        engine.moduleRegister.registerModuleClass(ModuleDefault.self)
        engine.moduleRegister.registerModuleClass(ModuleA.self)
        engine.moduleRegister.registerModuleClass(ModuleB.self, withContext: context)
        engine.moduleRegister.registerModuleClass(ModuleC.self)
        engine.moduleRegister.registerModuleClass(ModuleDemo.self)
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemBackground
        navigationItem.leftBarButtonItem = UIBarButtonItem(title: "<返回", style: .done, target: self, action: #selector(onClickBack))
        guard let webView else { return }
        webView.scrollView.contentInsetAdjustmentBehavior = .never
        webView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(webView)
        NSLayoutConstraint.activate([
            webView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            webView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            webView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            webView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
        ])
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        // [EN] After the system camera (or similar) the WebContent process may be suspended and the page is white,
        //      without `webViewWebContentProcessDidTerminate` being called.
        // [CN] 调用系统相机等之后 WebContent 进程可能被挂起导致白屏，且不会回调 `webViewWebContentProcessDidTerminate`。
        if webView?.title == nil {
            webView?.reload()
        }
    }

    @objc private func onClickBack() {
        if webView?.canGoBack == true {
            webView?.goBack()
        } else {
            navigationController?.popViewController(animated: true)
        }
    }

    private func loadRequest() {
        guard let url, let requestURL = URL(string: url) else { return }
        webView?.load(URLRequest(url: requestURL))
    }

    // MARK: - WKNavigationDelegate

    func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction, decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        // [EN] Stops the iframe that WebViewJavascriptBridge uses to ask for injection.
        // [CN] 拦截 WebViewJavascriptBridge 用来请求注入的 iframe。
        if navigationAction.request.url?.absoluteString.contains("https://__bridge_loaded__") == true {
            decisionHandler(.cancel)
            return
        }
        decisionHandler(.allow)
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        navigationItem.title = webView.title
    }

    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        // [EN] The white screen after the WebContent process was killed for memory. [CN] 内存过大导致进程被杀后的白屏。
        webView.reload()
    }
}
