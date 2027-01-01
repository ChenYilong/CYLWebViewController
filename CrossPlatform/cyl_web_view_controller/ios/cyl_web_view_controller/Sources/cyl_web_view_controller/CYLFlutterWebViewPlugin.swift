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
     [EN] Called for the web view of every `CYLWebView` widget created afterwards, before its first load. Register native
          modules on `engine.moduleRegister` here: only they can answer a sync call, and they win over Dart methods of the
          same name. A page gets no camera and no microphone unless this sets `webView.mediaCapturePermissionHandler`.
     [CN] 之后创建的每个 `CYLWebView` 组件的 WebView 在首次加载前都会调用它。在此用 `engine.moduleRegister` 注册原生模块：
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
        registrar.publish(plugin)
        registrar.register(CYLFlutterWebViewFactory(messenger: registrar.messenger()), withId: viewType)
    }

    public func detachFromEngine(for registrar: FlutterPluginRegistrar) {
        localServer.close()
    }

    public func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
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
