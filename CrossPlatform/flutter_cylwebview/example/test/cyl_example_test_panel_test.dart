import 'dart:convert';
import 'dart:io';

import 'package:cyl_web_view_controller_example/cyl_example_test_panel.dart';
import 'package:flutter_test/flutter_test.dart';

/// [EN] The probe operators, the host mapping input and the switches of the shared data file on Flutter.
/// [CN] 探针运算符、域名映射输入，以及共用数据文件中各开关在 Flutter 上的状态。
void main() {
  test('probe operators', () {
    expect(cylProbePasses('equals', 88, 88.0), isTrue);
    expect(cylProbePasses('equals', true, true), isTrue);
    expect(cylProbePasses('contains', 'Sign in to GitHub', 'Sign in'), isTrue);
    expect(cylProbePasses('greaterThan', 88, 20), isTrue);
    expect(cylProbePasses('greaterThan', 'x', 20), isFalse);
    expect(cylProbePasses('containsAll', ['a', 'b'], ['a']), isTrue);
    expect(cylProbePasses('containsAll', ['a'], ['a', 'b']), isFalse);
    expect(cylProbePasses('unknown', 1, 1), isFalse);
  });

  test('host mapping input', () {
    expect(cylParseHostMappings('github.com=140.82.112.3, a.b=1.2.3.4;bad c.d=5.6.7.8'), {
      'github.com': '140.82.112.3',
      'a.b': '1.2.3.4',
      'c.d': '5.6.7.8',
    });
    expect(cylParseHostMappings(''), isEmpty);
  });

  test('live switches and disabled reasons of the shared file', () {
    final data = (jsonDecode(File('../../../Example-Shared/catalog/cyl_webview_scenarios.json').readAsStringSync()) as Map).cast<String, Object?>();
    final model = CYLExampleTestModel(
      data: data,
      setView: ({required ajaxHook, required webViewPool, required reload}) async {},
      load: (_) async => true,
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
}
