import CYLWebViewController
import Flutter
import UIKit
import WebKit

/**
 [EN] Registers the platform view `com.cyl.webview/CYLWebView` (one page of the iOS library: web view, address field,
      progress HUD, error page, pull to refresh) and the channel of the page rules of the Ajax hook.
 [CN] 注册平台视图 `com.cyl.webview/CYLWebView`（iOS 库的单个页面：WebView、地址栏、进度 HUD、错误页、下拉刷新）以及
      Ajax hook 页面规则的 channel。
 */
@objc(CYLFlutterWebViewPlugin)
public final class CYLFlutterWebViewPlugin: NSObject, FlutterPlugin {
    static let viewType = "com.cyl.webview/CYLWebView"
    static let configChannelName = "com.cyl.webview/CYLJSBridgeConfig"

    /**
     [EN] Called for the web view of every `CYLWebView` widget created afterwards, before its first load (for a prerendered
          page: when a widget shows it, after it loaded, so the hidden page has no native modules). Register native
          modules on `engine.moduleRegister` here: only they can answer a sync call, and they win over Dart methods of the
          same name. A page gets no camera and no microphone unless this sets `webView.mediaCapturePermissionHandler`.
     [CN] 之后创建的每个 `CYLWebView` 组件的 WebView 在首次加载前都会调用它（预渲染页面则在组件显示它、即加载完成之后调用，因此隐藏页面没有原生模块）。在此用 `engine.moduleRegister` 注册原生模块：
          只有原生模块能应答同步调用，且优先于同名的 Dart 方法。除非在此设置 `webView.mediaCapturePermissionHandler`，
          页面无法使用摄像头与麦克风。
     */
    public static var onWebViewCreated: ((CYLWebView, CYLJSBridgeEngine) -> Void)?

    private var configChannel: FlutterMethodChannel?
    private let localServer = CYLFlutterLocalServer()

    public static func register(with registrar: FlutterPluginRegistrar) {
        let plugin = CYLFlutterWebViewPlugin()
        let channel = FlutterMethodChannel(name: configChannelName, binaryMessenger: registrar.messenger())
        plugin.configChannel = channel
        registrar.addMethodCallDelegate(plugin, channel: channel)
        FlutterMethodChannel(name: CYLFlutterHttpDns.channelName, binaryMessenger: registrar.messenger())
            .setMethodCallHandler(CYLFlutterHttpDns.handle)
        FlutterMethodChannel(name: CYLFlutterLocalServer.channelName, binaryMessenger: registrar.messenger())
            .setMethodCallHandler(plugin.localServer.handle)
        FlutterMethodChannel(name: CYLFlutterPreloader.channelName, binaryMessenger: registrar.messenger())
            .setMethodCallHandler(CYLFlutterPreloader.handle)
        registrar.publish(plugin)
        registrar.register(CYLFlutterWebViewFactory(messenger: registrar.messenger()), withId: viewType)
    }

    // [EN] Which plugin instance set the library's one handler, so another engine's is not cleared. [CN] 记录库的唯一回调由哪个插件实例设置，避免清除其他引擎的回调。
    private static weak var eventOwner: CYLFlutterWebViewPlugin?

    private func setAjaxHookEvents(_ enabled: Bool) {
        guard enabled else {
            if Self.eventOwner === self { CYLJSBridgeConfig.ajaxHookEventHandler = nil }
            return
        }
        Self.eventOwner = self
        CYLJSBridgeConfig.ajaxHookEventHandler = { [weak channel = configChannel] event, info in
            let name: String
            switch event {
            case .requestFailed: name = "requestFailed"
            case .pageSwitchedHook: name = "pageSwitchedHook"
            case .requestFinished: name = "requestFinished"
            @unknown default: return
            }
            // [EN] A message carries plain values only. [CN] 消息只能携带基本类型。
            let values = info.mapValues { value -> Any in
                if value is String || value is NSNumber { return value }
                return (value as? URL)?.absoluteString ?? (value as? Error)?.localizedDescription ?? "\(value)"
            }
            let send = { channel?.invokeMethod("ajaxHookEvent", arguments: ["event": name, "info": values]) }
            if Thread.isMainThread { send() } else { DispatchQueue.main.async { send() } }
        }
    }

    public func detachFromEngine(for registrar: FlutterPluginRegistrar) {
        setAjaxHookEvents(false)
        localServer.close()
    }

    public func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        if call.method == "setAjaxHookEventHandlerEnabled" {
            guard let enabled = (call.arguments as? [String: Any])?["enabled"] as? Bool else {
                return result(FlutterError(code: "bad_args", message: "enabled must be a boolean", details: nil))
            }
            setAjaxHookEvents(enabled)
            return result(nil)
        }
        guard call.method == "setAjaxHookIncludedPageRules" || call.method == "setAjaxHookExcludedPageRules" else {
            return result(FlutterMethodNotImplemented)
        }
        guard let rules = (call.arguments as? [String: Any])?["rules"] as? [Any] else {
            return result(FlutterError(code: "bad_args", message: "rules must be a list", details: nil))
        }
        if call.method == "setAjaxHookIncludedPageRules" {
            CYLJSBridgeConfig.ajaxHookIncludedPageRules = rules.compactMap { $0 as? String }
        } else {
            CYLJSBridgeConfig.ajaxHookExcludedPageRules = rules.compactMap { $0 as? String }
        }
        result(nil)
    }
}

private final class CYLFlutterWebViewFactory: NSObject, FlutterPlatformViewFactory {
    private let messenger: FlutterBinaryMessenger

    init(messenger: FlutterBinaryMessenger) {
        self.messenger = messenger
        super.init()
    }

    func createArgsCodec() -> FlutterMessageCodec & NSObjectProtocol { FlutterStandardMessageCodec.sharedInstance() }

    func create(withFrame frame: CGRect, viewIdentifier viewId: Int64, arguments args: Any?) -> FlutterPlatformView {
        CYLFlutterWebView(frame: frame, viewId: viewId, params: args as? [String: Any] ?? [:], messenger: messenger)
    }
}
