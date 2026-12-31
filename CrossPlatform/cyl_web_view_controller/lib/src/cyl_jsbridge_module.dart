import 'dart:async';

/// [EN] One method of a module. [params] is the `data` object of the page's call, or null when it is not an object.
///      The returned map is the answer the page's callback gets; null answers without data.
/// [CN] 模块的一个方法。[params] 是页面调用中的 `data` 对象，不是对象时为 null。返回的 map 即页面回调收到的应答；返回 null 表示无数据的应答。
typedef CYLJSBridgeMethod = FutureOr<Map<String, Object?>?> Function(Map<String, Object?>? params);

/// [EN] A JSBridge module written in Dart: the page calls `window.CYLJSBridge.call(name, method, data, callback)`.
///      It cannot answer `window.CYLJSBridge.syncCall` (the page gets null): register a native module for that.
/// [CN] 用 Dart 编写的 JSBridge 模块：页面调用 `window.CYLJSBridge.call(name, method, data, callback)`。
///      它无法应答 `window.CYLJSBridge.syncCall`（页面得到 null）：同步调用请注册原生模块。
class CYLJSBridgeModule {
  const CYLJSBridgeModule({required this.name, required this.methods, this.methodInvokeMapper = const {}});

  final String name;

  final Map<String, CYLJSBridgeMethod> methods;

  /// [EN] Sends a method of this module to another one, `{'method': 'otherModule.otherMethod'}`; the other module may
  ///      be native. One level only, applied by the native dispatcher, as on Android and iOS.
  /// [CN] 把本模块的方法映射到其他模块，`{'method': 'otherModule.otherMethod'}`；目标模块可以是原生模块。
  ///      只映射一层，由原生分发器执行，与 Android、iOS 相同。
  final Map<String, String> methodInvokeMapper;
}

/// [EN] The Dart modules of one web view, by name. Registering a name again replaces the module.
/// [CN] 一个 WebView 的全部 Dart 模块，按名称索引。同名再次注册会替换。
class CYLJSBridgeModuleRegister {
  final Map<String, CYLJSBridgeModule> _modules = {};

  void registerModule(CYLJSBridgeModule module) => _modules[module.name] = module;

  CYLJSBridgeModule? getModule(String moduleName) => _modules[moduleName];

  Iterable<CYLJSBridgeModule> get modules => _modules.values;
}
