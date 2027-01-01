import 'dart:convert';
import 'dart:io';

import 'package:cyl_web_view_controller_example/cyl_example_showcase.dart';
import 'package:flutter_test/flutter_test.dart';

/// [EN] The pure logic of the Showcase group (docs/Example-Showcase.md). [CN] 展示（Showcase）组的纯逻辑。
void main() {
  final data = (jsonDecode(File('../../../Example-Shared/catalog/cyl_webview_scenarios.json').readAsStringSync()) as Map).cast<String, Object?>();
  final demos = cylShowcaseDemos(data, 'en', androidCore: true);
  CYLShowcaseDemo demo(String id, [List<CYLShowcaseDemo>? list]) => (list ?? demos).firstWhere((d) => d.id == id);

  test('every demo of the file is listed; one that is not for this platform says so', () {
    final ids = [for (final d in (data['showcase'] as Map)['demos'] as List) (d as Map)['id']];
    expect([for (final d in demos) d.id], ids);
    expect(demo('cleartext').reason, 'for the Android example only');
    expect([for (final d in demos) if (d.reason.isNotEmpty) d.id], ['cleartext']);
  });

  test('without the Android core, local demos and demos with a switch do not run', () {
    final ios = cylShowcaseDemos(data, 'en', androidCore: false);
    expect(demo('bridge', ios).reason, contains('local web server'));
    expect(demo('githubLogin', ios).reason, contains('Android'));
    expect(demo('redirectCookie', ios).reason, isEmpty);
  });

  test('a side by side demo shown one after the other has its own words and runs by itself', () {
    final ajax = demo('ajax');
    expect(ajax.url, endsWith('/web/showcase/ajax.html?token={token}&auto=1'));
    expect('${ajax.promise} ${ajax.caption}', isNot(contains('half')));
    expect(ajax.promise, contains('once'));
    expect(demo('bridge').url, isNot(contains('auto=1')));
  });

  test('side by side is shown one after the other, and the words', () {
    expect((demo('ajax').sequential, demo('ajax').compareSwitch), (true, 'ajaxHook'));
    expect(demo('bridge').sequential, isFalse);
    expect(demo('dns').mapping, startsWith('api.cyl.test=127.0.0.1'));
    expect(demo('dns').switchesOn, ['hostMapping']);
    expect(cylShowcaseCompareLine(demo('ajax'), 'en'), 'Compare: one after the other, with a button that flips the switch and reloads.');
    expect(cylShowcaseFlipLabel(true, 'en'), 'Turn OFF and reload');
    expect(cylShowcaseStateLine('Ajax hook', false, 'en'), 'Ajax hook: OFF');
    expect(cylShowcaseStateLine('Ajax hook', true, 'zh'), 'Ajax hook：开启');
    expect(cylShowcaseWhere(demo('dns'), 'en'), 'on the phone, no internet needed');
  });
}
