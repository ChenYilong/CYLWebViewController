import 'dart:convert';
import 'dart:io';

import 'package:cyl_web_view_controller_example/cyl_example_event_log.dart';
import 'package:cyl_web_view_controller_example/cyl_example_test_panel.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  const channel = MethodChannel('com.cyl.webview/CYLJSBridgeConfig');
  final enabled = <Object?>[];

  setUp(() {
    enabled.clear();
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    messenger.setMockMethodCallHandler(channel, (call) async {
      enabled.add((call.arguments as Map)['enabled']);
      return null;
    });
  });
  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
    messenger.setMockMethodCallHandler(channel, null);
  });

  Future<void> report(String event, Map<String, Object> info) => messenger.handlePlatformMessage(
        channel.name, channel.codec.encodeMethodCall(MethodCall('ajaxHookEvent', {'event': event, 'info': info})), (_) {});

  test('the newest twenty requests are listed; off removes the handler and the lines, and stays off', () async {
    final log = CYLExampleEventLog();
    await log.start();
    expect(log.isOn, isTrue);
    await report('requestFinished', {'method': 'GET', 'url': 'https://a.example/x', 'status': 200, 'size': 4, 'time': 12});
    await report('requestFailed', {'url': 'https://a.example/y', 'error': 'network error'});
    expect(log.lines, ['requestFailed https://a.example/y network error', 'requestFinished GET 200 4 B 12 ms https://a.example/x']);
    await report('pageSwitchedHook', {'enabled': false, 'url': 'https://a.example/z'});
    expect(log.lines.first, 'pageSwitchedHook false https://a.example/z');
    for (var i = 0; i < 25; i++) {
      await report('requestFailed', {'url': 'u$i', 'error': 'e'});
    }
    expect(log.lines.length, 20);
    expect(log.lines.first, 'requestFailed u24 e');
    await log.set(false);
    await log.start();
    expect(log.isOn, isFalse);
    expect(log.lines, isEmpty);
    expect(enabled, [true, false]);
  });

  test('the switch eventLog is live, and tapping it does not touch the other switches or the view', () async {
    final data = (jsonDecode(File('../../../Example-Shared/catalog/cyl_webview_scenarios.json').readAsStringSync()) as Map).cast<String, Object?>();
    var views = 0;
    final log = CYLExampleEventLog();
    final model = CYLExampleTestModel(
      data: data,
      setView: ({required ajaxHook, required webViewPool, required reload}) async => views++,
      load: (_, _) async => null,
      evaluate: (_) async => null,
      reloadPage: () async {},
      ajaxHook: true,
      webViewPool: true,
      events: log,
    );
    final toggle = (data['toggles'] as List).whereType<Map>().firstWhere((toggle) => toggle['id'] == 'eventLog');
    expect(model.disabledReason(toggle), isNull);
    await model.toggle(toggle);
    expect(log.isOn, isTrue);
    expect(model.on, {'ajaxHook', 'webViewPool'});
    await model.toggle(toggle);
    expect(log.isOn, isFalse);
    expect(views, 0);
  });
}
