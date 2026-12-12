import 'dart:convert';

import 'cyl_jsbridge_module.dart';

/// [EN] The Dart end of the method channel of one web view: decodes the calls the native dispatcher forwards and
///      encodes what Dart sends. It uses no platform class, so it is tested without a device. The native dispatcher
///      (CYLJSBridgeMessageDispatcher of the Android library) keeps the callback ids, applies the method mapper and
///      talks to the page; this class only looks the method up by its exact name.
/// [CN] 一个 WebView 的 method channel 的 Dart 端：解码原生分发器转发的调用，编码 Dart 发出的内容。不依赖平台类，可脱离设备测试。
///      原生分发器（Android 库的 CYLJSBridgeMessageDispatcher）保存回调 id、应用方法映射并与页面通信；本类只按精确名称查找方法。
class CYLJSBridgeMessageDispatcher {
  CYLJSBridgeMessageDispatcher(this.moduleRegister);

  final CYLJSBridgeModuleRegister moduleRegister;

  /// [EN] A page call forwarded by native code: `{module, method, data}`, `data` being JSON text or null. Returns the
  ///      answer as JSON text (`"null"` when the method returns null), or null when there is no such module or method:
  ///      then native code answers the page with the error `methodNotFound`. A method that throws makes the channel
  ///      call fail, and native code answers the page with the error `failed`.
  /// [CN] 原生转发的页面调用：`{module, method, data}`，`data` 为 JSON 文本或 null。返回 JSON 文本形式的应答（方法返回 null 时为 `"null"`）；
  ///      没有该模块或方法时返回 null：此时原生以错误 `methodNotFound` 应答页面。方法抛出异常时通道调用失败，原生以错误 `failed` 应答页面。
  Future<String?> handleCall(Object? arguments) async {
    if (arguments is! Map) return null;
    final module = arguments['module'];
    final method = arguments['method'];
    if (module is! String || method is! String) return null;
    final target = moduleRegister.getModule(module)?.methods[method];
    if (target == null) return null;
    return jsonEncode(await target(decodeData(arguments['data'])));
  }

  /// [EN] The `data` of a message: an object, or null for anything else (as `optJSONObject` on Android).
  /// [CN] 消息中的 `data`：对象；其他情况均为 null（与 Android 的 `optJSONObject` 相同）。
  static Map<String, Object?>? decodeData(Object? text) {
    if (text is! String) return null;
    try {
      final value = jsonDecode(text);
      return value is Map<String, dynamic> ? value : null;
    } on FormatException {
      return null;
    }
  }

  /// [EN] What native code needs to stand in for a Dart module. [CN] 原生侧为 Dart 模块建立替身所需的内容。
  static Map<String, Object?> encodeModule(CYLJSBridgeModule module) => {
        'name': module.name,
        'methods': module.methods.keys.toList(),
        'mapper': module.methodInvokeMapper,
      };

  /// [EN] An event for the page: `window.CYLJSBridge.on(eventName, callback)`. [CN] 发给页面的事件。
  static Map<String, Object?> encodeEvent(String eventName, Map<String, Object?>? data) => {
        'eventName': eventName,
        'data': data == null ? null : jsonEncode(data),
      };
}
