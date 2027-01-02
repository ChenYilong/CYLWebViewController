import CYLWebViewController
import Foundation

/**
 [EN] What the host app sets for every `CYLWebView` of React Native, as `CYLWebViewHost` of Android. Set it before the first view.
 [CN] 宿主 App 为 React Native 的每个 `CYLWebView` 所做的设置，对应 Android 的 `CYLWebViewHost`。在第一个视图之前设置。
 */
public enum CYLWebViewHost {
    /// [EN] nil keeps the library's default. [CN] nil 保持库的默认值。
    public static var allowedOriginRules: [String]?
    public static var enableAjaxHook = false
    public static var usesWebViewPool = false
    /// [EN] Called for the web view of every view, before its first load. Register native modules here: only they can answer a sync call, and they win
    ///      over JavaScript methods of the same name. A page gets no camera and no microphone unless this sets `webView.mediaCapturePermissionHandler`.
    /// [CN] 每个视图的 WebView 在首次加载前调用。在此注册原生模块：只有原生模块能应答同步调用，且优先于同名的 JavaScript 方法。
    ///      除非在此设置 `webView.mediaCapturePermissionHandler`，页面无法使用摄像头与麦克风。
    public static var onWebViewCreated: ((CYLWebView, CYLJSBridgeEngine) -> Void)?

    // [EN] For `evaluateJavaScript` and `setAjaxHook` of the host control. [CN] 供 host control 的 `evaluateJavaScript` 与 `setAjaxHook` 使用。
    static var liveWebViews: [() -> CYLWebView?] = []

    static var webViews: [CYLWebView] { liveWebViews.compactMap { $0() } }
}

func cylJSONText(_ value: Any?) -> String? {
    guard let value, JSONSerialization.isValidJSONObject([value]),
          let data = try? JSONSerialization.data(withJSONObject: value, options: .fragmentsAllowed) else { return nil }
    return String(data: data, encoding: .utf8)
}

func cylJSONObject(_ text: Any?) -> [String: Any]? {
    guard let data = (text as? String)?.data(using: .utf8) else { return nil }
    return (try? JSONSerialization.jsonObject(with: data, options: .fragmentsAllowed)) as? [String: Any]
}
