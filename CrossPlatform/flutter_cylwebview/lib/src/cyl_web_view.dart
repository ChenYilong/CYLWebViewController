import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'cyl_jsbridge_message_dispatcher.dart';
import 'cyl_jsbridge_module.dart';

/// [EN] The platform view type; the method channel of a view is `'$cylWebViewType/$viewId'`.
/// [CN] 平台视图类型；每个视图的 method channel 为 `'$cylWebViewType/$viewId'`。
const String cylWebViewType = 'com.cyl.webview/CYLWebView';

/// [EN] Controls one [CYLWebView]. Create it, register modules, call [loadUrl], then give it to the widget: what is
///      called before the native view exists is sent when it does, the modules first, then the page.
/// [CN] 控制一个 [CYLWebView]。创建后注册模块、调用 [loadUrl]，再交给组件：原生视图创建之前的调用会在创建后发送，先模块，后页面。
class CYLWebViewController {
  final CYLJSBridgeModuleRegister moduleRegister = CYLJSBridgeModuleRegister();
  late final CYLJSBridgeMessageDispatcher _dispatcher = CYLJSBridgeMessageDispatcher(moduleRegister);
  MethodChannel? _channel;
  int? _viewId;
  String? _pendingUrl;

  /// [EN] True after the first message of the page that is shown; false again when the next page starts to load.
  /// [CN] 收到当前页面的第一条消息后为 true；下一个页面开始加载时重新变为 false。
  bool get isBridgeReady => _isBridgeReady;
  bool _isBridgeReady = false;

  /// [EN] Called once per page, with the page's first message (the same on every platform of this library).
  /// [CN] 每个页面调用一次：收到该页面第一条消息时（本库各平台一致）。
  VoidCallback? onBridgeReady;

  /// [EN] Registers a Dart module; a Dart module of the same name is replaced. A module the host registered natively
  ///      under the same name keeps its methods, and they win over the Dart ones (the React Native package does the
  ///      same). Register before the page that calls it loads.
  /// [CN] 注册 Dart 模块；同名的 Dart 模块会被替换。宿主以同名注册的原生模块保留其方法，且优先于 Dart 方法（与 React Native 包一致）。
  ///      请在调用它的页面加载之前注册。
  void registerModule(CYLJSBridgeModule module) {
    moduleRegister.registerModule(module);
    _channel?.invokeMethod<void>('registerModule', CYLJSBridgeMessageDispatcher.encodeModule(module));
  }

  Future<void> loadUrl(String url) async {
    final channel = _channel;
    if (channel == null) {
      _pendingUrl = url;
    } else {
      await channel.invokeMethod<void>('loadUrl', {'url': url});
    }
  }

  /// [EN] Sends an event to the page. Without a native view nothing is sent. [CN] 向页面发送事件。没有原生视图时不发送。
  Future<void> dispatchEvent(String eventName, [Map<String, Object?>? data]) async {
    await _channel?.invokeMethod<void>('dispatchEvent', CYLJSBridgeMessageDispatcher.encodeEvent(eventName, data));
  }

  /// [EN] Called by [CYLWebView] when its native view exists. [CN] 原生视图创建后由 [CYLWebView] 调用。
  void attach(int viewId) {
    detach(_viewId);
    final channel = MethodChannel('$cylWebViewType/$viewId');
    channel.setMethodCallHandler(_handleMethodCall);
    _channel = channel;
    _viewId = viewId;
    _isBridgeReady = false;
    for (final module in moduleRegister.modules) {
      channel.invokeMethod<void>('registerModule', CYLJSBridgeMessageDispatcher.encodeModule(module));
    }
    final url = _pendingUrl;
    _pendingUrl = null;
    if (url != null) channel.invokeMethod<void>('loadUrl', {'url': url});
  }

  /// [EN] Called by [CYLWebView] when its native view [viewId] is gone. [CN] 原生视图 [viewId] 销毁后由 [CYLWebView] 调用。
  void detach(int? viewId) {
    if (viewId == null || viewId != _viewId) return;
    _channel?.setMethodCallHandler(null);
    _channel = null;
    _viewId = null;
  }

  Future<Object?> _handleMethodCall(MethodCall call) async {
    switch (call.method) {
      case 'call':
        return _dispatcher.handleCall(call.arguments);
      case 'pageStarted':
        _isBridgeReady = false;
        return null;
      case 'bridgeReady':
        _isBridgeReady = true;
        onBridgeReady?.call();
        return null;
      default:
        throw MissingPluginException();
    }
  }
}

/// [EN] A web view with the JSBridge (Android: the `CYLWebView` of the Android library in a platform view). The
///      [controller] belongs to one widget and is not exchanged while the widget lives. On other platforms the widget
///      shows a text: the iOS side is not written yet.
/// [CN] 带 JSBridge 的 WebView（Android：平台视图中的 Android 库 `CYLWebView`）。[controller] 属于一个组件，组件存在期间不可更换。
///      其他平台上组件只显示一段文字：iOS 侧尚未编写。
class CYLWebView extends StatefulWidget {
  const CYLWebView({super.key, required this.controller, this.allowedOriginRules, this.gestureRecognizers});

  final CYLWebViewController controller;

  /// [EN] The origins whose frames get the bridge (`CYLJSBridgeConfig.allowedOriginRules` of the Android library); null
  ///      is the library's default, every frame. Read once, when the native view is created.
  /// [CN] 可以使用桥的来源（Android 库的 `CYLJSBridgeConfig.allowedOriginRules`）；null 为库的默认值，即所有 frame。仅在创建原生视图时读取一次。
  final Set<String>? allowedOriginRules;

  /// [EN] As [AndroidView.gestureRecognizers]. [CN] 同 [AndroidView.gestureRecognizers]。
  final Set<Factory<OneSequenceGestureRecognizer>>? gestureRecognizers;

  @override
  State<CYLWebView> createState() => _CYLWebViewState();
}

class _CYLWebViewState extends State<CYLWebView> {
  int? _viewId;

  @override
  void dispose() {
    widget.controller.detach(_viewId);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (defaultTargetPlatform != TargetPlatform.android) {
      // TODO: the iOS side (docs/CrossPlatform.md, decision 4). TODO：iOS 侧（docs/CrossPlatform.md 决策 4）。
      return const Center(child: Text('CYLWebView: only Android is supported', textDirection: TextDirection.ltr));
    }
    return AndroidView(
      viewType: cylWebViewType,
      creationParams: {'allowedOriginRules': widget.allowedOriginRules?.toList()},
      creationParamsCodec: const StandardMessageCodec(),
      gestureRecognizers: widget.gestureRecognizers,
      onPlatformViewCreated: (viewId) {
        _viewId = viewId;
        widget.controller.attach(viewId);
      },
    );
  }
}
