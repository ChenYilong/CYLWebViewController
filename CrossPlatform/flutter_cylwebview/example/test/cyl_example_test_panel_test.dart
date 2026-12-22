import 'dart:convert';
import 'dart:io';

import 'package:cyl_web_view_controller_example/cyl_example_panel_logic.dart';
import 'package:cyl_web_view_controller_example/cyl_example_test_panel.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// [EN] The probe operators, the host mapping input and the switches of the shared data file on Flutter.
/// [CN] 探针运算符、域名映射输入，以及共用数据文件中各开关在 Flutter 上的状态。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('probe operators (compared as text, as on Android)', () {
    expect(cylProbePasses('equals', 88, 88.0), isTrue);
    expect(cylProbePasses('equals', true, true), isTrue);
    expect(cylProbePasses('equals', null, null), isTrue);
    expect(cylProbePasses('contains', 'Sign in to GitHub', 'Sign in'), isTrue);
    expect(cylProbePasses('greaterThan', 88, 20), isTrue);
    expect(cylProbePasses('greaterThan', '88', 20), isTrue);
    expect(cylProbePasses('greaterThan', 'x', 20), isFalse);
    expect(cylProbePasses('containsAll', ['a', 'b'], ['a']), isTrue);
    expect(cylProbePasses('containsAll', 'a, b', ['a', 'b']), isTrue);
    expect(cylProbePasses('containsAll', ['a'], ['a', 'b']), isFalse);
    expect(cylProbePasses('unknown', 1, 1), isFalse);
  });

  test('live switches and disabled reasons of the shared file', () {
    final data = (jsonDecode(File('../../../Example-Shared/catalog/cyl_webview_scenarios.json').readAsStringSync()) as Map).cast<String, Object?>();
    final model = CYLExampleTestModel(
      data: data,
      setView: ({required ajaxHook, required webViewPool, required reload}) async {},
      load: (_) async => null,
      evaluate: (_) async => null,
      ajaxHook: false,
      webViewPool: true,
    );
    final toggles = (data['toggles'] as List).whereType<Map>();
    final live = {for (final toggle in toggles) if (model.disabledReason(toggle) == null) toggle['id']};
    expect(live, {'ajaxHook', 'webViewPool', 'hostMapping'});
    for (final toggle in toggles.where((toggle) => !live.contains(toggle['id']))) {
      expect(model.disabledReason(toggle), isNotEmpty, reason: '${toggle['id']}');
    }
  });

  // [EN] Review of #53 (run flow): a run loads about:blank first, then the case's address; a page that never ends is a timeout and
  //      not a refusal; a late result of the first load cannot turn a later run's answer around. [CN] #53 评审（运行流程）：运行先加载
  //      about:blank，再加载用例地址；一直不结束的页面是超时而不是被拒绝；第一次加载迟到的结果不会改变之后运行的结果。
  test('a run loads about:blank first, and a page that never ends is a timeout', () async {
    // [EN] The HTTPDNS channel answers (the run sets and restores the system-DNS flag, on Android). [CN] HTTPDNS channel 作答（运行会设置并恢复系统 DNS 开关，仅 Android）。
    const dns = MethodChannel('com.cyl.webview/CYLWebViewHttpDns');
    final calls = <String>[];
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(dns, (call) async {
      if (call.method == 'setFallbackToSystemDns') calls.add('${(call.arguments as Map)['fallbackToSystemDns']}');
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(dns, null));
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    final data = (jsonDecode(File('../../../Example-Shared/catalog/cyl_webview_scenarios.json').readAsStringSync()) as Map).cast<String, Object?>();
    final loaded = <String>[];
    var timeOut = true;
    final model = CYLExampleTestModel(
      data: data,
      setView: ({required ajaxHook, required webViewPool, required reload}) async {},
      load: (url) async {
        loaded.add(url);
        return url == 'about:blank' ? null : (timeOut ? cylTimeoutText : null);
      },
      evaluate: (_) async => null,
      ajaxHook: false,
      webViewPool: true,
    );
    final info = model.infos.firstWhere((card) => card.id == 'dnsBaseline');
    expect(info.automated, isTrue);
    await model.run(info);
    expect(loaded.first, 'about:blank');
    expect(loaded.length, 2);
    expect(model.runs[info.id]!.timedOut, isTrue);
    expect(model.runs[info.id]!.rows.first.ok, isFalse);
    // [EN] The next run gets its own answer: nothing of the timeout is kept. [CN] 下一次运行得到自己的结果：超时不留任何痕迹。
    timeOut = false;
    loaded.clear();
    await model.run(info);
    expect(loaded.first, 'about:blank');
    expect(model.runs[info.id]!.timedOut, isFalse);
    expect(model.runs[info.id]!.rows.first.ok, isTrue);
    // [EN] Every run sets the case's value and puts the previous one back (true for a case without the field). [CN] 每次运行设置用例的值，之后恢复之前的值（无该字段的用例为 true）。
    expect(calls, ['true', 'true', 'true', 'true']);
  });
}
