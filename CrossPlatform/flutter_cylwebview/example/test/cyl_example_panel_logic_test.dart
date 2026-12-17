import 'dart:convert';
import 'dart:io';

import 'package:cyl_web_view_controller_example/cyl_example_panel_logic.dart';
import 'package:flutter_test/flutter_test.dart';

/// [EN] The pure logic of the Test panel v2: locale pick, cards of the shared file, verdicts, ON vs OFF summary.
/// [CN] 测试面板 v2 的纯逻辑：语言选择、共用文件的卡片、结论、开/关对照。
void main() {
  final data = jsonDecode(File('../../../Example-Shared/catalog/cyl_webview_scenarios.json').readAsStringSync()) as Map;

  CYLRunResult run(Map<String, bool> probes) => CYLRunResult([for (final e in probes.entries) CYLProbeOutcome(e.key, passed: e.value)]);

  test('locale pick', () {
    expect(cylPickText({'en': 'Hello', 'cn': '你好'}, 'zh'), '你好');
    expect(cylPickText({'en': 'Hello', 'cn': '你好'}, 'en'), 'Hello');
    expect(cylPickText({'en': 'Hello'}, 'zh'), 'Hello');
    expect(cylPickText('plain', 'zh'), 'plain');
    expect(cylPickText(null, 'en'), '');
  });

  test('cards of the shared file and their kinds', () {
    final infos = {for (final i in cylScenarioInfos(data, 'en')) i.id: i};
    expect(infos['githubLogin']!.kind, CYLKind.automated);
    expect(infos['githubLogin']!.keySwitch, 'ajaxHook');
    expect(infos['githubLoginPost']!.kind, CYLKind.notPorted);
    expect(infos['localSelfCheck']!.kind, CYLKind.unavailable);
    expect(infos['dnsBaseline']!.kind, CYLKind.automated);
    expect(infos['dnsBaseline']!.keySwitch, 'hostMapping');
    expect(infos['dnsInvalidSystemDns']!.kind, CYLKind.manual);
    expect(infos['dnsIspSpecific']!.kind, CYLKind.notPorted);
    expect(infos['dnsFailoverNextIp']!.kind, CYLKind.unavailable);
    expect(infos['dnsBurst']!.reason, cylNeedsLocalServer);
    expect(infos['dnsCorrectIp']!.mappingText, 'github.com=<real IP>');
    expect(cylNeedsRealIp(infos['dnsCorrectIp']!.mappingText), isTrue);
    expect(infos['dnsPollutedLoopback']!.mappingText, 'github.com=127.0.0.1');
    expect(infos['dnsBaseline']!.title, startsWith('A.'));
    expect(cylScenarioInfos(data, 'zh').first.title, isNotEmpty);
    for (final info in infos.values) {
      expect(info.title, isNotEmpty, reason: info.id);
      if (info.isDns && info.kind == CYLKind.automated) expect(cylDnsPageOpens.containsKey(info.id), isTrue, reason: info.id);
    }
  });

  test('status model and counts', () {
    expect(cylStatusOf(CYLKind.automated), CYLStatus.notRun);
    expect(cylStatusOf(CYLKind.automated, run: run({'a': true})), CYLStatus.passed);
    expect(cylStatusOf(CYLKind.automated, run: run({'a': true, 'b': false})), CYLStatus.failed);
    expect(cylStatusOf(CYLKind.automated, run: const CYLRunResult([], error: 'x')), CYLStatus.notRun);
    expect(cylStatusOf(CYLKind.manual), CYLStatus.manual);
    expect(cylStatusOf(CYLKind.manual, manualAnswer: true), CYLStatus.passed);
    expect(cylStatusOf(CYLKind.manual, manualAnswer: false), CYLStatus.failed);
    expect(cylStatusOf(CYLKind.notPorted), CYLStatus.notPorted);
    expect(cylStatusOf(CYLKind.unavailable), CYLStatus.notAvailable);
    expect(cylStatusLabel(CYLStatus.notAvailable), 'Not available here');
    final counts = cylCounts([CYLStatus.passed, CYLStatus.failed, CYLStatus.notRun, CYLStatus.manual, CYLStatus.notPorted]);
    expect((counts.passed, counts.failed, counts.notRun), (1, 1, 2));
  });

  test('verdict wording and probe labels', () {
    expect(cylVerdict(run({'a': true, 'b': true})), 'Passed 2/2');
    expect(cylVerdict(run({'a': true, 'b': false})), 'Failed 1/2');
    expect(cylVerdict(const CYLRunResult([], error: 'timed out after 30 s')), 'Could not run: timed out after 30 s');
    expect(cylProbeLabel('csrfToken', 88), 'csrf token: found 88');
    expect(cylProbeLabel('title', 'Sign in to GitHub'), 'title: found Sign in to GitHub');
    expect(cylProbeLabel('pageOpens', null), 'page opens');
    const skipped = CYLRunResult([CYLProbeOutcome('a', passed: true), CYLProbeOutcome('n', passed: false, skipped: true)]);
    expect(skipped.total, 1);
    expect(skipped.passed, isTrue);
  });

  test('ON vs OFF summary', () {
    final on = run({'title': true, 'form': true, 'fields': true, 'https': true});
    expect(cylCompareSummary(on, run({'title': true, 'form': false, 'fields': false, 'https': true})), 'ON 4/4, OFF 2/4: the switch matters (changed: form, fields)');
    expect(cylCompareSummary(on, run({'title': true, 'form': true, 'fields': true, 'https': true})), 'same result: this switch does not matter here');
    expect(cylCompareSummary(run({'pageOpens': false}), run({'pageOpens': true})), 'ON 0/1, OFF 1/1: the switch matters (changed: pageOpens)');
  });
}
