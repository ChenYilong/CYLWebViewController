import 'package:cyl_web_view_controller/cyl_web_view_controller.dart';
import 'package:flutter/foundation.dart';

/// [EN] What the Test panel's switch `eventLog` shows: the newest hooked requests, from
///      `CYLJSBridgeConfig.setAjaxHookEventHandler`. On from the start, until it is switched off. It only watches, so a run
///      and a Showcase demo leave it as it is.
/// [CN] 测试面板开关 `eventLog` 显示的内容：来自 `CYLJSBridgeConfig.setAjaxHookEventHandler` 的最新被接管请求。启动即开启，
///      直到被关闭。它只做观察，因此卡片运行与展示示例不会改动它。
class CYLExampleEventLog extends ChangeNotifier {
  static final CYLExampleEventLog instance = CYLExampleEventLog();
  static const int _kept = 20;

  List<String> _lines = const [];
  bool _on = false;
  bool _turnedOff = false;

  /// [EN] The lines, newest first. [CN] 各行，最新的在前。
  List<String> get lines => _lines;
  bool get isOn => _on;

  Future<void> start() async {
    if (!_turnedOff) await set(true);
  }

  Future<void> set(bool on) async {
    _on = on;
    _turnedOff = !on;
    if (!on) _lines = const [];
    notifyListeners();
    await CYLJSBridgeConfig.setAjaxHookEventHandler(on ? _add : null);
  }

  void _add(String event, Map<String, Object?> info) {
    final line = event == 'requestFinished'
        ? '$event ${info['method']} ${info['status']} ${info['size']} B ${info['time']} ms ${info['url']}'
        : event == 'pageSwitchedHook'
            ? '$event ${info['enabled']} ${info['url']}'
            : '$event ${info['url']} ${info['error']}';
    _lines = [line, ..._lines.take(_kept - 1)];
    notifyListeners();
  }
}
