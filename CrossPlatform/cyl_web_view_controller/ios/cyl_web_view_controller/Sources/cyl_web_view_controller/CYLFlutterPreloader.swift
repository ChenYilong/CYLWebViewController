import CYLWebViewController
import Flutter
import WebKit

/**
 [EN] The channel of Dart's `CYLWebViewPreloader`, on the library's preloader. A hidden page gets its bridge before it loads; the engine is kept here,
      because the web view holds it weakly.
 [CN] Dart `CYLWebViewPreloader` 的 channel，基于库的预加载器。隐藏页面在加载前建立桥接；engine 保存在这里，因为 WebView 弱引用它。
 */
enum CYLFlutterPreloader {
    static let channelName = "com.cyl.webview/CYLWebViewPreloader"

    private static var engines: [String: CYLJSBridgeEngine] = [:]

    static func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        let url = ((call.arguments as? [String: Any])?["url"] as? String).flatMap { $0.isEmpty ? nil : URL(string: $0) }
        switch call.method {
        case "prerender":
            guard let url else { return result(FlutterError(code: "argument", message: "prerender needs a url", details: nil)) }
            result(CYLWebViewPreloader.shared.prerender(URLRequest(url: url), webViewClass: CYLWebView.self) { webView in
                guard let webView = webView as? CYLWebView else { return }
                webView.mediaCapturePermissionHandler = { _, _, _, decide in decide(.deny) }
                let engine = CYLJSBridgeEngine.bridge(for: webView)
                engines[url.absoluteString] = engine
                // [EN] A page nobody takes expires; its engine goes with it. [CN] 无人取走的页面会过期；其 engine 一并释放。
                DispatchQueue.main.asyncAfter(deadline: .now() + CYLWebViewPreloader.shared.prerenderLifetime) { [weak engine] in
                    if let engine, engines[url.absoluteString] === engine { engines[url.absoluteString] = nil }
                }
            })
        case "hasFinishedPrerendering":
            result(url.map(CYLWebViewPreloader.shared.hasFinishedPrerendering) ?? false)
        case "discardPrerenderedPages":
            CYLWebViewPreloader.shared.discardPrerenderedPages()
            engines.removeAll()
            result(nil)
        default:
            result(FlutterMethodNotImplemented)
        }
    }

    // [EN] The hidden page of `url` with its engine, once. [CN] `url` 的隐藏页面及其 engine，只发放一次。
    static func take(_ url: URL, holder: NSObject) -> (CYLWebView, CYLJSBridgeEngine)? {
        guard let engine = engines.removeValue(forKey: url.absoluteString),
              let webView = CYLWebViewPreloader.shared.takePrerenderedWebView(for: url, holder: holder) as? CYLWebView else { return nil }
        return (webView, engine)
    }
}
