import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'cyl_jsbridge_message_dispatcher.dart';
import 'cyl_jsbridge_module.dart';

/// [EN] The platform view type; the method channel of a view is `'$cylWebViewType/$viewId'`.
/// [CN] 平台视图类型；每个视图的 method channel 为 `'$cylWebViewType/$viewId'`。
const String cylWebViewType = 'com.cyl.webview/CYLWebView';

/// [EN] Where the load of a page is ([CYLWebViewLoadState.phase]).
/// [CN] 页面加载所处的阶段（[CYLWebViewLoadState.phase]）。
enum CYLWebViewLoadPhase {
  /// [EN] A page starts to load (a reload too). [CN] 页面开始加载（刷新也是）。
  started,

  /// [EN] The progress changed ([CYLWebViewLoadState.progress]). [CN] 进度变化（[CYLWebViewLoadState.progress]）。
  progress,

  /// [EN] The load ended; Android also sends it after [failed]. [CN] 加载结束；Android 在 [failed] 之后也会发送。
  finished,

  /// [EN] The main frame could not be loaded: the native error page is shown. [CN] 主 frame 加载失败：显示原生错误页。
  failed,
}

/// [EN] One step of a page load, as the native container reports it (`loadStateChanged` of the method channel).
/// [CN] 原生容器报告的一次加载状态（method channel 的 `loadStateChanged`）。
@immutable
class CYLWebViewLoadState {
  const CYLWebViewLoadState({required this.phase, this.url, this.progress, this.description});

  final CYLWebViewLoadPhase phase;

  /// [EN] The address of the page; null with [CYLWebViewLoadPhase.progress]. [CN] 页面地址；[CYLWebViewLoadPhase.progress] 时为 null。
  final String? url;

  /// [EN] 0 to 100, with [CYLWebViewLoadPhase.progress] only. [CN] 0 到 100，仅 [CYLWebViewLoadPhase.progress] 时有值。
  final int? progress;

  /// [EN] What failed (`net::ERR_…` or `HTTP 404`), with [CYLWebViewLoadPhase.failed] only. [CN] 失败原因，仅 [CYLWebViewLoadPhase.failed] 时有值。
  final String? description;

  /// [EN] Reads the arguments of `loadStateChanged`; null when they are not a map with a known `state`.
  /// [CN] 解析 `loadStateChanged` 的参数；不是带有已知 `state` 的 map 时返回 null。
  static CYLWebViewLoadState? fromArguments(Object? arguments) {
    if (arguments is! Map) return null;
    final state = arguments['state'];
    final phase = CYLWebViewLoadPhase.values.where((value) => value.name == state).firstOrNull;
    if (phase == null) return null;
    final url = arguments['url'];
    final progress = arguments['progress'];
    final description = arguments['description'];
    return CYLWebViewLoadState(
      phase: phase,
      url: url is String ? url : null,
      progress: progress is int ? progress : null,
      description: description is String ? description : null,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is CYLWebViewLoadState &&
      other.phase == phase &&
      other.url == url &&
      other.progress == progress &&
      other.description == description;

  @override
  int get hashCode => Object.hash(phase, url, progress, description);

  @override
  String toString() => 'CYLWebViewLoadState(${phase.name}, url: $url, progress: $progress, description: $description)';
}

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

  /// [EN] The address the native address field shows: the page that loads or is shown (it follows navigation, redirects
  ///      and Back). Null before the first page.
  /// [CN] 原生地址栏显示的地址：正在加载或已展示的页面（随导航、重定向与后退变化）。第一个页面之前为 null。
  String? get address => _address;
  String? _address;

  /// [EN] Called when [address] changes. [CN] [address] 变化时调用。
  ValueChanged<String?>? onAddressChanged;

  /// [EN] Whether [goBack] and a step forward can go anywhere, for the system Back key. Also called when nothing changed.
  /// [CN] [goBack] 与前进是否有页面可去，用于系统返回键。即使没有变化也会调用。
  void Function(bool canGoBack, bool canGoForward)? onHistoryChanged;

  bool _canGoBack = false;
  bool _canGoForward = false;

  /// [EN] The last value reported; false before the first report. [CN] 最近一次上报的值；首次上报前为 false。
  bool get canGoBack => _canGoBack;

  /// [EN] As [canGoBack], for a step forward. [CN] 同 [canGoBack]，针对前进。
  bool get canGoForward => _canGoForward;

  /// [EN] The last step of the page load the native container reported; null before the first page.
  /// [CN] 原生容器最近一次报告的加载状态；第一个页面之前为 null。
  CYLWebViewLoadState? get loadState => _loadState;
  CYLWebViewLoadState? _loadState;

  /// [EN] Called with every step of a page load (started, progress, finished, failed). [CN] 页面加载的每一步都会调用（开始、进度、结束、失败）。
  ValueChanged<CYLWebViewLoadState>? onLoadStateChanged;

  /// [EN] Called when the native address field is tapped while the widget's `addressBarOpensPage` is true: the field
  ///      does not edit, so open a page of your own (for example CYLSearch's search page with recent and popular
  ///      addresses) and hand what was chosen there to [submitAddress].
  /// [CN] 组件的 `addressBarOpensPage` 为 true 时，点击原生地址栏会调用它：地址栏不进入编辑，请打开自己的页面
  ///      （例如带最近与热门地址的 CYLSearch 搜索页），再把在那里选定的内容交给 [submitAddress]。
  VoidCallback? onAddressBarTap;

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

  /// [EN] Loads what a person typed or chose, as Go in the native address field does: a text without a scheme gets one,
  ///      the field shows the address, the page loads. An empty text does nothing. Without a native view nothing is sent.
  /// [CN] 加载用户输入或选择的内容，与在原生地址栏中按“前往”相同：没有协议的文本自动补上，地址栏显示该地址，页面开始加载。
  ///      空文本不做任何事。没有原生视图时不发送。
  Future<void> submitAddress(String text) async {
    await _channel?.invokeMethod<void>('submitAddress', {'text': text});
  }

  /// [EN] Goes back in the page's history. False when there is no page to go back to (the app then leaves), and
  ///      without a native view (before the widget is built, and on platforms other than Android).
  /// [CN] 在网页历史中后退。没有可后退的页面时返回 false（由 App 决定离开）；没有原生视图时（组件构建之前，以及 Android 以外的平台）也返回 false。
  Future<bool> goBack() => _invokeLoadCommand('goBack');

  /// [EN] Loads the page again; while the error page is shown, the address that failed. False without a native view.
  /// [CN] 重新加载页面；错误页展示时加载失败的那个地址。没有原生视图时返回 false。
  Future<bool> reload() => _invokeLoadCommand('reload');

  /// [EN] Stops the load, as the stop button of the address field does. False without a native view.
  /// [CN] 停止加载，与地址栏的停止按钮相同。没有原生视图时返回 false。
  Future<bool> stopLoading() => _invokeLoadCommand('stopLoading');

  Future<bool> _invokeLoadCommand(String method) async => await _channel?.invokeMethod<bool>(method) ?? false;

  /// [EN] Runs [script] in the shown page and returns the result as JSON text (Android: `WebView.evaluateJavascript`;
  ///      `jsonDecode` turns it into a value). Null without a native view.
  /// [CN] 在当前页面中执行 [script]，以 JSON 文本返回结果（Android：`WebView.evaluateJavascript`；用 `jsonDecode` 转成值）。
  ///      没有原生视图时返回 null。
  Future<String?> evaluateJavascript(String script) async => _channel?.invokeMethod<String>('evaluateJavascript', {'script': script});

  /// [EN] Sends an event to the page. Without a native view nothing is sent. [CN] 向页面发送事件。没有原生视图时不发送。
  Future<void> dispatchEvent(String eventName, [Map<String, Object?>? data]) async {
    await _channel?.invokeMethod<void>('dispatchEvent', CYLJSBridgeMessageDispatcher.encodeEvent(eventName, data));
  }

  /// [EN] Called by [CYLWebView] when its `addressBarVisible` changes. [CN] [CYLWebView] 的 `addressBarVisible` 变化时由其调用。
  void setAddressBarVisible(bool visible) {
    _channel?.invokeMethod<void>('setAddressBarVisible', {'visible': visible});
  }

  /// [EN] Called by [CYLWebView] when its `refreshEnabled` changes. [CN] [CYLWebView] 的 `refreshEnabled` 变化时由其调用。
  void setRefreshEnabled(bool enabled) {
    _channel?.invokeMethod<void>('setRefreshEnabled', {'enabled': enabled});
  }

  /// [EN] Called by [CYLWebView] when its `keepsServerErrorPage` changes. [CN] [CYLWebView] 的 `keepsServerErrorPage` 变化时由其调用。
  void setKeepsServerErrorPage(bool keeps) {
    _channel?.invokeMethod<void>('setKeepsServerErrorPage', {'keeps': keeps});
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
    // [EN] No callback: this runs inside `dispose`. [CN] 不回调：本方法在 `dispose` 中执行。
    _canGoBack = false;
    _canGoForward = false;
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
      case 'addressChanged':
        final arguments = call.arguments;
        final url = arguments is Map ? arguments['url'] : null;
        final address = url is String ? url : null;
        if (address != _address) {
          _address = address;
          onAddressChanged?.call(address);
        }
        return null;
      case 'historyChanged':
        final arguments = call.arguments;
        if (arguments is Map) {
          _canGoBack = arguments['canGoBack'] == true;
          _canGoForward = arguments['canGoForward'] == true;
          onHistoryChanged?.call(_canGoBack, _canGoForward);
        }
        return null;
      case 'addressBarTapped':
        onAddressBarTap?.call();
        return null;
      case 'loadStateChanged':
        final state = CYLWebViewLoadState.fromArguments(call.arguments);
        if (state != null) {
          _loadState = state;
          onLoadStateChanged?.call(state);
        }
        return null;
      default:
        throw MissingPluginException();
    }
  }
}

/// [EN] Settings of the Android library for all web views: the pages the Ajax hook works for, with the names, syntax and
///      default of iOS. No effect on other platforms.
/// [CN] Android 库对所有 WebView 的设置：Ajax hook 生效的页面，名称、语法与默认值与 iOS 相同。其他平台无效果。
class CYLJSBridgeConfig {
  CYLJSBridgeConfig._();

  static const MethodChannel _channel = MethodChannel('com.cyl.webview/CYLJSBridgeConfig');

  /// [EN] The pages the Ajax hook works for, as origin rules ("*", "https://example.com", a "*." host, "https://").
  ///      Default `*`. Each frame is matched by its own origin. A change holds from the load after it: a page that is loading meanwhile may keep the old script until a reload.
  /// [CN] Ajax hook 生效的页面，以来源规则表示。默认 `*`。每个 frame 按自身的源匹配。修改自之后发起的加载起生效：修改时正在加载的页面可能沿用旧脚本，直到刷新。
  static Future<void> setAjaxHookIncludedPageRules(Set<String> rules) => _set('setAjaxHookIncludedPageRules', rules);

  /// [EN] The pages the Ajax hook is off for, whatever the included rules say. Default empty.
  /// [CN] 无论包含规则如何都关闭 hook 的页面。默认为空。
  static Future<void> setAjaxHookExcludedPageRules(Set<String> rules) => _set('setAjaxHookExcludedPageRules', rules);

  static void Function(String event, Map<String, Object?> info)? _ajaxHookEventHandler;

  /// [EN] Told about hooked requests, for the app's own log, with the names, fields and `(event, info)` shape of
  ///      `ajaxHookEventHandler` of iOS; null stops it. Each hooked request ends in one of `requestFinished` (`method`,
  ///      the final `url`, `status`, `size` in bytes of the body handed to the page, `time` in milliseconds; also for a
  ///      status of 400 or more) and `requestFailed` (`url`, `error`); a request the page aborted in neither.
  ///      `pageSwitchedHook` (`enabled`, `url`): a page switched its own hook. No headers, no cookies and no bodies.
  /// [CN] 向 App 自己的日志报告被接管的请求，事件名、字段与 `(event, info)` 形式同 iOS 的 `ajaxHookEventHandler`；null 表示停止。
  ///      每个被接管的请求以 `requestFinished`（`method`、最终 `url`、`status`、交给页面的 body 字节数 `size`、毫秒 `time`；
  ///      状态码 400 及以上也算）或 `requestFailed`（`url`、`error`）之一结束；页面中止的请求两者都不上报。
  ///      `pageSwitchedHook`（`enabled`、`url`）：页面切换了自己的 hook。不含请求头、Cookie 与 body。
  static Future<void> setAjaxHookEventHandler(void Function(String event, Map<String, Object?> info)? handler) async {
    if (defaultTargetPlatform != TargetPlatform.android && defaultTargetPlatform != TargetPlatform.iOS) return;
    _ajaxHookEventHandler = handler;
    _channel.setMethodCallHandler(handler == null ? null : _onNativeCall);
    await _channel.invokeMethod<void>('setAjaxHookEventHandlerEnabled', {'enabled': handler != null});
  }

  static Future<void> _onNativeCall(MethodCall call) async {
    final arguments = call.arguments;
    if (call.method != 'ajaxHookEvent' || arguments is! Map) return;
    final event = arguments['event'];
    final info = arguments['info'];
    if (event is String && info is Map) _ajaxHookEventHandler?.call(event, info.cast<String, Object?>());
  }

  static Future<void> _set(String method, Set<String> rules) async {
    if (defaultTargetPlatform != TargetPlatform.android && defaultTargetPlatform != TargetPlatform.iOS) return;
    await _channel.invokeMethod<void>(method, {'rules': rules.toList()});
  }
}

/// [EN] A web view with the JSBridge (iOS: one page of `CYLWebBrowserViewController` without tab bar; `usePrerenderedPage` only without
///      origin rules, Ajax hook and Ajax values. Android: the container of the Android library in a platform view: its `CYLWebView`
///      with the native address field, progress HUD, error page with Retry and pull to refresh). The
///      [controller] belongs to one widget and is not exchanged while the widget lives. On other platforms the widget
///      shows a text.
/// [CN] 带 JSBridge 的 WebView（iOS：`CYLWebBrowserViewController` 的单个页面，不带 TabBar；
///      `usePrerenderedPage` 仅在未设置来源规则、Ajax hook 与 Ajax 值时生效。Android：平台视图中的 Android 库容器：`CYLWebView` 加上原生地址栏、进度 HUD、带“重试”的错误页与下拉刷新）。[controller] 属于一个组件，组件存在期间不可更换。
///      其他平台上组件只显示一段文字。
class CYLWebView extends StatefulWidget {
  const CYLWebView({
    super.key,
    required this.controller,
    this.allowedOriginRules,
    this.enableAjaxHook = false,
    this.ajaxSameSiteHosts = const <String>{},
    this.ajaxMaxResponseBytes = 0,
    this.useWebViewPool = false,
    this.usePrerenderedPage = false,
    this.gestureRecognizers,
    this.addressBarVisible = true,
    this.addressBarPlaceholder,
    this.addressBarOpensPage = false,
    this.refreshEnabled = true,
    this.keepsServerErrorPage = false,
  });

  final CYLWebViewController controller;

  /// [EN] The origins whose frames get the bridge (`CYLJSBridgeConfig.allowedOriginRules` of the Android library); null
  ///      is the library's default, every frame. Read once, when the native view is created.
  /// [CN] 可以使用桥的来源（Android 库的 `CYLJSBridgeConfig.allowedOriginRules`）；null 为库的默认值，即所有 frame。仅在创建原生视图时读取一次。
  final Set<String>? allowedOriginRules;

  /// [EN] true: the page's `XMLHttpRequest` and `fetch` are sent by native code (`CYLJSBridgeConfig.enableAjaxHook` of the
  ///      Android library, the module `ajax`). Native code applies the browser's origin rules itself: cookies go to another origin
  ///      only with `withCredentials`, a non-simple request there needs a preflight, and an answer of another origin reaches the page
  ///      only when its CORS headers allow it. The app sends the request, so use it only for pages the app trusts.
  ///      Read once, when the native view is created.
  /// [CN] 为 true 时，页面的 `XMLHttpRequest` 与 `fetch` 由原生代码发送（Android 库的 `CYLJSBridgeConfig.enableAjaxHook`，即 `ajax` 模块）。
  ///      原生代码自己执行浏览器的源规则：仅在 `withCredentials` 时向其他源发送 Cookie，
  ///      发往其他源的非简单请求需要预检，其他源的应答只有在 CORS 头允许时才交给页面。请求由 App 发出，因此只用于 App 信任的页面。仅在创建原生视图时读取一次。
  final bool enableAjaxHook;

  /// [EN] Hosts (ASCII, as in an address) that count as one site for the Ajax hook, for example `www.example.com` and
  ///      `api.example.org` (`CYLJSBridgeConfig.ajaxSameSiteHosts` of the Android library): a `withCredentials` request
  ///      between two of them carries the cookies of a same-site request. Read once, when the native view is created.
  /// [CN] Ajax hook 视为同一站点的主机（地址中的 ASCII 形式，Android 库的 `CYLJSBridgeConfig.ajaxSameSiteHosts`）：其中两个主机之间的
  ///      `withCredentials` 请求按同站携带 Cookie。仅在创建原生视图时读取一次。
  final Set<String> ajaxSameSiteHosts;

  /// [EN] The largest answer body the Ajax hook passes to the page (`CYLJSBridgeConfig.ajaxMaxResponseBytes`); 0: the
  ///      library's default. Read once, when the native view is created.
  /// [CN] Ajax hook 传给页面的应答 body 上限（`CYLJSBridgeConfig.ajaxMaxResponseBytes`）；0 为库的默认值。仅在创建原生视图时读取一次。
  final int ajaxMaxResponseBytes;

  /// [EN] true: the native web view is taken from the Android library's `CYLWebViewPool` and given back when the widget
  ///      is disposed; the core keeps a spare web view ready by itself (`CYLWebViewPool.refillsWhenIdle`), and
  ///      `CYLWebViewPool.prepare` in the host app only makes the very first widget faster too. The pool is used only when [allowedOriginRules], [ajaxSameSiteHosts] and [ajaxMaxResponseBytes], and on
  ///      the Android side `requiresOriginScoping` and `ajaxConnectionFactory`, are those of the pool's
  ///      configuration; otherwise a web view is made as usual. Read once, when the native view is created.
  /// [CN] 为 true 时，原生 WebView 取自 Android 库的 `CYLWebViewPool`，组件销毁时归还；核心会自行准备一个备用 WebView
  ///      （`CYLWebViewPool.refillsWhenIdle`），宿主 App 调用 `CYLWebViewPool.prepare` 只会让第一个组件也更快。仅当 [allowedOriginRules]、[ajaxSameSiteHosts]、[ajaxMaxResponseBytes] 与复用池配置相同时才使用复用池，
  ///      否则照常新建。仅在创建原生视图时读取一次。
  final bool useWebViewPool;

  /// [EN] true: when [CYLWebViewController.loadUrl] names an address that [CYLWebViewPreloader.prerender] holds, the
  ///      web view that already loaded it is shown and the page is not requested again. Modules are registered on it
  ///      when it is shown, after the page loaded. Used only when [allowedOriginRules], [enableAjaxHook],
  ///      [ajaxSameSiteHosts] and [ajaxMaxResponseBytes] are those
  ///      of the pool's configuration (the hidden web view was made with it). Read once, when the native view is created.
  /// [CN] 为 true 时，若 [CYLWebViewController.loadUrl] 的地址已由 [CYLWebViewPreloader.prerender] 预渲染，则直接显示那个已加载好的
  ///      WebView，不会再次请求页面。模块在显示时（页面加载之后）注册到它上面。仅当 [allowedOriginRules]、[enableAjaxHook]、
  ///      [ajaxSameSiteHosts]、[ajaxMaxResponseBytes] 和复用池配置相同时才使用（隐藏的 WebView 按该配置创建）。仅在创建原生视图时读取一次。
  final bool usePrerenderedPage;

  /// [EN] Whether the native address field (CYLSearch's `CYLSearchBarView`) is shown above the page. May change while the widget lives.
  /// [CN] 是否在网页上方显示原生地址栏（CYLSearch 的 `CYLSearchBarView`）。组件存在期间可以更改。
  final bool addressBarVisible;

  /// [EN] The text the native address field shows while it is empty; null is the field's own. Read once, when the native view is created.
  /// [CN] 原生地址栏为空时显示的占位文字；null 使用地址栏自己的。仅在创建原生视图时读取一次。
  final String? addressBarPlaceholder;

  /// [EN] True uses the native address field as a button: a tap does not edit it and calls
  ///      [CYLWebViewController.onAddressBarTap]; its back, forward and stop buttons work as before. Read once, when the
  ///      native view is created.
  /// [CN] 为 true 时把原生地址栏当作按钮：点击不进入编辑，而是调用 [CYLWebViewController.onAddressBarTap]；
  ///      其后退、前进与停止按钮照常工作。仅在创建原生视图时读取一次。
  final bool addressBarOpensPage;

  /// [EN] Whether a pull at the top of the page reloads it. May change while the widget lives.
  /// [CN] 在页面顶部下拉是否重新加载。组件存在期间可以更改。
  final bool refreshEnabled;

  /// [EN] true keeps the page the server sent with a main frame answer of 401, 403 or 404: it counts as loaded. Default false: every status of 400 or more shows the error page. An answer with `Content-Length: 0` shows the error page. A change counts for the next answer. An empty answer without a `Content-Length` shows WebView's own error page and counts as loaded.
  /// [CN] 为 true 时保留主 frame 的 401、403、404 应答中服务器发来的页面，视为加载成功。默认 false：任何不小于 400 的状态码都显示错误页。`Content-Length: 0` 的应答仍显示错误页。修改从下一个应答起生效。没有 `Content-Length` 的空应答显示 WebView 自带的错误页，并视为加载成功。
  final bool keepsServerErrorPage;

  /// [EN] As [AndroidView.gestureRecognizers]. [CN] 同 [AndroidView.gestureRecognizers]。
  final Set<Factory<OneSequenceGestureRecognizer>>? gestureRecognizers;

  @override
  State<CYLWebView> createState() => _CYLWebViewState();
}

class _CYLWebViewState extends State<CYLWebView> {
  int? _viewId;

  @override
  void didUpdateWidget(CYLWebView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.addressBarVisible != widget.addressBarVisible) widget.controller.setAddressBarVisible(widget.addressBarVisible);
    if (oldWidget.refreshEnabled != widget.refreshEnabled) widget.controller.setRefreshEnabled(widget.refreshEnabled);
    if (oldWidget.keepsServerErrorPage != widget.keepsServerErrorPage) widget.controller.setKeepsServerErrorPage(widget.keepsServerErrorPage);
  }

  @override
  void dispose() {
    widget.controller.detach(_viewId);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final platform = defaultTargetPlatform;
    if (platform != TargetPlatform.android && platform != TargetPlatform.iOS) {
      return const Center(child: Text('CYLWebView: only Android and iOS are supported', textDirection: TextDirection.ltr));
    }
    final creationParams = <String, Object?>{
        'allowedOriginRules': widget.allowedOriginRules?.toList(),
        'enableAjaxHook': widget.enableAjaxHook,
        'ajaxSameSiteHosts': widget.ajaxSameSiteHosts.toList(),
        'ajaxMaxResponseBytes': widget.ajaxMaxResponseBytes,
        'useWebViewPool': widget.useWebViewPool,
        'usePrerenderedPage': widget.usePrerenderedPage,
        'addressBarVisible': widget.addressBarVisible,
        'addressBarPlaceholder': widget.addressBarPlaceholder,
        'addressBarOpensPage': widget.addressBarOpensPage,
        'refreshEnabled': widget.refreshEnabled,
      'keepsServerErrorPage': widget.keepsServerErrorPage,
    };
    void created(int viewId) {
      _viewId = viewId;
      widget.controller.attach(viewId);
    }

    if (platform == TargetPlatform.iOS) {
      return UiKitView(
        viewType: cylWebViewType,
        creationParams: creationParams,
        creationParamsCodec: const StandardMessageCodec(),
        gestureRecognizers: widget.gestureRecognizers,
        onPlatformViewCreated: created,
      );
    }
    return AndroidView(
      viewType: cylWebViewType,
      creationParams: creationParams,
      creationParamsCodec: const StandardMessageCodec(),
      gestureRecognizers: widget.gestureRecognizers,
      onPlatformViewCreated: created,
    );
  }
}

/// [EN] Off-screen prerender (Android: `CYLWebViewPreloader` of the Android library). [prerender] loads a page in a
///      hidden web view of the library's pool; a [CYLWebView] with `usePrerenderedPage: true` whose controller loads
///      the same address shows it at once. The page's scripts run while it is hidden. On other platforms the calls
///      do nothing and return false.
/// [CN] 离屏预渲染（Android：Android 库的 `CYLWebViewPreloader`）。[prerender] 在取自复用池的隐藏 WebView 中加载页面；
///      设置了 `usePrerenderedPage: true` 的 [CYLWebView] 在其 controller 加载同一地址时直接显示它。页面脚本在隐藏期间就会运行。
///      Android 与 iOS 之外的平台上这些调用不做任何事并返回 false。
class CYLWebViewPreloader {
  CYLWebViewPreloader._();

  static bool get _hasPreloader => defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS;

  static const MethodChannel _channel = MethodChannel('com.cyl.webview/CYLWebViewPreloader');

  /// [EN] Starts to load [url] off screen. False when it is prerendered already. [CN] 开始离屏加载 [url]；已在预渲染时返回 false。
  static Future<bool> prerender(String url) async {
    if (!_hasPreloader) return false;
    return await _channel.invokeMethod<bool>('prerender', {'url': url}) ?? false;
  }

  /// [EN] True when the hidden page of [url] has finished loading. [CN] [url] 的隐藏页面加载完成后为 true。
  static Future<bool> hasFinishedPrerendering(String url) async {
    if (!_hasPreloader) return false;
    return await _channel.invokeMethod<bool>('hasFinishedPrerendering', {'url': url}) ?? false;
  }

  /// [EN] Gives every page that was not shown back to the pool. [CN] 把所有未被显示的预渲染页面归还复用池。
  static Future<void> discardPrerenderedPages() async {
    if (!_hasPreloader) return;
    await _channel.invokeMethod<void>('discardPrerenderedPages');
  }
}

/// [EN] Opt-in HTTPDNS / IP direct connection (Android: `CYLWebViewHttpDns` of the Android library, see
///      docs/HTTPDNS-Android.md). Nothing starts until [enable] is called. The app supplies the HTTPDNS answers as IP
///      literals; a host without a mapping uses the system DNS. On iOS it is `CYLWebHostMapping`; on iOS 17.5 a plain http
///      request does not reach its proxy, so a mapping covers https only there. On other platforms the calls do nothing and [enable] and [isEnabled] return false.
/// [CN] iOS 上为 `CYLWebHostMapping`；iOS 17.5 上普通 http 请求不经过其代理，映射在那里只覆盖 https。
/// [CN] 可选启用的 HTTPDNS / IP 直连（Android：Android 库的 `CYLWebViewHttpDns`，见 docs/HTTPDNS-Android.md）。
///      调用 [enable] 前什么都不启动。HTTPDNS 的结果由 App 以 IP 字面量传入；没有映射的域名使用系统 DNS。
///      其他平台上这些调用不做任何事，[enable] 与 [isEnabled] 返回 false。
class CYLWebViewHttpDns {
  CYLWebViewHttpDns._();

  static bool get _hasHttpDns => defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS;

  static const MethodChannel _channel = MethodChannel('com.cyl.webview/CYLWebViewHttpDns');

  /// [EN] The native value (Android, iOS), so a value set in Kotlin or before a hot restart is seen; true on other platforms. A caller
  ///      that changes the flag for a while reads it first and puts it back afterwards (the example panel does).
  /// [CN] 原生侧的值（Android、iOS），因此能读到在 Kotlin 中或热重启前设置的值；其他平台为 true。临时修改该开关的调用方先读取，之后恢复（示例面板就是这样做的）。
  static Future<bool> get fallbackToSystemDns async {
    if (!_hasHttpDns) return true;
    try {
      return await _channel.invokeMethod<bool>('getFallbackToSystemDns') ?? true;
    } on MissingPluginException {
      return true;
    }
  }

  /// [EN] Starts the proxy for every web view of the process. [hostMappings]: host name to IP literal. False when
  ///      this web view has no proxy override (nothing starts). Calling it again only replaces the mappings.
  /// [CN] 为本进程所有 WebView 启动代理。[hostMappings]：域名到 IP 字面量。当前 WebView 不支持代理覆盖时返回 false（不启动任何东西）。
  ///      再次调用只替换映射。
  ///      [fallbackToSystemDns]: optional, see [setFallbackToSystemDns]; null leaves it as it is (default true).
  /// [CN] [fallbackToSystemDns]：可选，见 [setFallbackToSystemDns]；null 表示保持现状（默认 true）。
  static Future<bool> enable(Map<String, String> hostMappings, {bool? fallbackToSystemDns}) async {
    if (!_hasHttpDns) return false;
    return await _channel.invokeMethod<bool>('enable', {
          'hostMappings': hostMappings,
          // [EN] `?value` (null-aware element) needs Dart 3.8; pubspec.yaml requires ^3.13.7. [CN] `?value`（空感知元素）需要 Dart 3.8；pubspec.yaml 要求 ^3.13.7。
          'fallbackToSystemDns': ?fallbackToSystemDns,
        }) ??
        false;
  }

  /// [EN] Whether a mapped host whose IPs all fail is looked up with the system DNS (default true). Set false when a wrong mapping
  ///      must fail visibly instead of being hidden by the system DNS (DNS case B of docs/Example-DNS-Pollution.md). A host without
  ///      a mapping is resolved by the system DNS either way. It reaches the running proxy and one started later, and stays after [disable] and [enable].
  ///      Android: `CYLWebViewHttpDns.fallbackToSystemDns`; no effect on platforms other than Android and iOS.
  /// [CN] 有映射且 IP 全部失败的域名，是否改用系统 DNS 解析（默认 true）。需要让错误的映射明确失败、而不被系统 DNS 掩盖时设为 false
  ///      （docs/Example-DNS-Pollution.md 的 DNS 用例 B）。没有映射的域名无论如何都由系统 DNS 解析。立即作用于正在运行的代理，也作用于之后启动的代理，[disable] 与 [enable] 之后保持不变。
  ///      Android：`CYLWebViewHttpDns.fallbackToSystemDns`；Android 与 iOS 之外的平台无效果。
  static Future<void> setFallbackToSystemDns(bool value) async {
    if (!_hasHttpDns) return;
    await _channel.invokeMethod<void>('setFallbackToSystemDns', {'fallbackToSystemDns': value});
  }

  /// [EN] Replaces the mappings when the HTTPDNS answers change; no effect while disabled. [CN] HTTPDNS 结果变化时替换映射；未启用时无效。
  static Future<void> setHostMappings(Map<String, String> hostMappings) async {
    if (!_hasHttpDns) return;
    await _channel.invokeMethod<void>('setHostMappings', {'hostMappings': hostMappings});
  }

  /// [EN] Several IP literals per host, in order of preference: the next is tried when a connection fails. Replaces the
  ///      mappings; no effect while disabled. Android: `CYLWebViewHttpDns.setHostAddresses`.
  /// [CN] 每个域名的多个 IP 字面量（按优先顺序）：连接失败时尝试下一个。会替换映射；未启用时无效。
  ///      Android：`CYLWebViewHttpDns.setHostAddresses`。
  static Future<void> setHostAddresses(Map<String, List<String>> hostAddresses) async {
    if (!_hasHttpDns) return;
    await _channel.invokeMethod<void>('setHostAddresses', {'hostAddresses': hostAddresses});
  }

  /// [EN] How long the proxy waits for a connection, in milliseconds; null is the default of the core (10000). It reaches
  ///      the running proxy and one started later. Android: `CYLWebViewHttpDns.connectTimeoutMillis`; no effect on platforms other than Android and iOS.
  /// [CN] 代理建立连接的超时（毫秒）；null 为核心默认值（10000）。作用于正在运行的代理以及之后启动的代理。
  ///      Android：`CYLWebViewHttpDns.connectTimeoutMillis`；Android 与 iOS 之外的平台无效果。
  static Future<void> setConnectTimeoutMillis(int? value) async {
    if (!_hasHttpDns) return;
    await _channel.invokeMethod<void>('setConnectTimeoutMillis', {'connectTimeoutMillis': value});
  }

  /// [EN] Stops the proxy and restores the default routing. [CN] 停止代理并恢复默认路由。
  static Future<void> disable() async {
    if (!_hasHttpDns) return;
    await _channel.invokeMethod<void>('disable');
  }

  /// [EN] True while web views go through the proxy. [CN] WebView 的流量正经由代理时为 true。
  static Future<bool> isEnabled() async {
    if (!_hasHttpDns) return false;
    return await _channel.invokeMethod<bool>('isEnabled') ?? false;
  }
}

/// [EN] The web server on the phone (`CYLLocalServer` of the Android and iOS libraries, see docs/Local-Server.md): loopback only, on a port the
///      system picks. One server per Flutter engine; it stops with the engine. On platforms other than Android and iOS there is none: [start] returns null.
///      The app needs a Network Security Config that allows cleartext to `127.0.0.1` / `localhost`.
/// [CN] 手机上的 Web 服务（Android 与 iOS 库的 `CYLLocalServer`，见 docs/Local-Server.md）：只绑回环，端口由系统分配。每个 Flutter 引擎一个服务，
///      随引擎停止。Android 与 iOS 之外的平台没有：[start] 返回 null。App 需要 Network Security Config 允许对 `127.0.0.1` / `localhost` 的明文流量。
class CYLLocalServer {
  CYLLocalServer._(this.port, this.token);

  static bool get _hasServer => defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS;

  static const MethodChannel _channel = MethodChannel('com.cyl.webview/CYLLocalServer');

  /// [EN] The port the server listens on. [CN] 服务监听的端口。
  final int port;

  /// [EN] The token every request must carry (`?token=` or the `x-cyl-token` header); null for a server without one.
  /// [CN] 每个请求必须带上的令牌（`?token=` 或 `x-cyl-token` 头）；没有令牌的服务为 null。
  final String? token;

  /// [EN] `http://<host>:<port>`; `127.0.0.1` and `localhost` are two origins of one server. [CN] `http://<host>:<port>`；`127.0.0.1` 与 `localhost` 是同一服务的两个来源。
  String origin({String host = '127.0.0.1'}) => 'http://$host:$port';

  /// [EN] Starts the server, or returns the running one when [token], [exampleRoutes] and [allowedHosts] are the same; with other ones it
  ///      throws. [exampleRoutes] (off by default): the built-in endpoints (`/echo`, `/sso/*`, `/status/<n>`, `/slow`, `/cookie`, `/dns`) and,
  ///      under `/web/`, the app's Android assets folder `web` (iOS: the folder `web` of the app bundle); without them every path answers 404. They always want a token: without a
  ///      [token] one is made and returned as `token`. An empty token is refused. Only the Host names `127.0.0.1`, `localhost`, `[::1]` and
  ///      [allowedHosts] are answered. After a hot restart the old server still runs; call [stop] first when the token is made anew.
  /// [CN] 启动服务；[token]、[exampleRoutes] 与 [allowedHosts] 相同时返回正在运行的服务，不同时抛出异常。[exampleRoutes]（默认关闭）：内置接口
  ///      （`/echo`、`/sso/*`、`/status/<n>`、`/slow`、`/cookie`、`/dns`），以及在 `/web/` 下提供 App 的 Android assets 目录 `web`（iOS：App 包内的 `web` 文件夹）；不启用时
  ///      任何路径都返回 404。这些接口总是需要令牌：未给 [token] 时生成一个并在 `token` 中返回。空令牌会被拒绝。只应答 Host 为 `127.0.0.1`、
  ///      `localhost`、`[::1]` 与 [allowedHosts] 的请求。热重启后旧服务仍在运行；重新生成令牌时请先调用 [stop]。
  static Future<CYLLocalServer?> start({String? token, bool exampleRoutes = false, List<String> allowedHosts = const []}) async {
    if (!_hasServer) return null;
    final started = await _channel
        .invokeMapMethod<String, Object?>('start', {'token': token, 'exampleRoutes': exampleRoutes, 'allowedHosts': allowedHosts});
    return started == null ? null : CYLLocalServer._(started['port']! as int, started['token'] as String?);
  }

  /// [EN] Stops the server; also one whose [start] has not answered yet. [CN] 停止服务；也包括 [start] 尚未返回的服务。
  static Future<void> stop() async {
    if (!_hasServer) return;
    await _channel.invokeMethod<void>('stop');
  }

  /// [EN] True while the server listens. [CN] 服务监听中时为 true。
  static Future<bool> isRunning() async {
    if (!_hasServer) return false;
    return await _channel.invokeMethod<bool>('isRunning') ?? false;
  }
}
