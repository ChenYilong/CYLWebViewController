import 'dart:convert';
import 'dart:io';

import 'package:cyl_web_view_controller_example/cyl_example_panel_logic.dart';
import 'package:flutter_test/flutter_test.dart';

/// [EN] The pure logic of the Test panel v2, aligned with Android (`CYLExamplePanelTest`, PR #61): the same sentences for the same cases.
/// [CN] 测试面板 v2 的纯逻辑，与 Android（`CYLExamplePanelTest`，PR #61）对齐：相同用例使用相同句子。
void main() {
  final data = jsonDecode(File('../../../Example-Shared/catalog/cyl_webview_scenarios.json').readAsStringSync()) as Map;
  final cards = {for (final i in cylScenarioInfos(data, 'en')) i.id: i};

  CYLPanelRow row(String id, bool ok, [String value = '']) => CYLPanelRow(id, cylProbeLabel(id), ok, value);

  test('locale pick', () {
    const text = {'en': 'Hello', 'cn': '你好'};
    expect(cylPickText(text, 'zh'), '你好');
    expect(cylPickText(text, 'en'), 'Hello');
    expect(cylPickText(text, 'fr'), 'Hello');
    expect(cylPickText({'en': 'Hello', 'cn': ''}, 'zh'), 'Hello');
    expect(cylPickText({'en': '', 'cn': '你好'}, 'en'), '你好');
    expect(cylPickText('plain', 'zh'), 'plain');
    expect(cylPickText(null, 'en'), '');
  });

  test('probe labels are plain words', () {
    expect(cylProbeLabel('csrfToken'), 'CSRF token');
    expect(cylProbeLabel('form'), 'Form');
    expect(cylProbeLabel('httpOnlyHidden'), 'HTTP only hidden');
    expect(cylProbeLabel('appStoreHasSession'), 'App store has session');
    expect(cylProbeLabel('https'), 'HTTPS');
    expect(cylProbeLabel('fetchBody'), 'Fetch body');
  });

  test('verdict of one run', () {
    final good = cylPanelRun(expectLoadFail: false, loaded: true, probes: [row('form', true, 'true'), row('fields', true, 'true')]);
    expect(good.score, '3/3');
    expect(good.passed, isTrue);
    expect(cylSingle(good, false).summary, '3/3 checks passed');
    // [EN] The load is the first row; when it fails the checks cannot run and count as failed. [CN] 加载是第一行；失败时检查无法运行，计为失败。
    final notLoaded = cylPanelRun(expectLoadFail: false, loaded: false, loadError: 'net::ERR_NAME_NOT_RESOLVED', probes: [row('host', true)]);
    expect(notLoaded.score, '0/2');
    expect(notLoaded.rows[1].value, 'page did not load');
    expect(notLoaded.rows[0].value, 'net::ERR_NAME_NOT_RESOLVED');
    expect(cylSingle(notLoaded, false).summary, '0/2 checks passed, failed: page loads, host');
  });

  // [EN] A timeout is its own result: neither loaded nor refused, never a pass, not even when the case expects the load to fail (as Android). [CN] 超时是单独的结果：既没有加载也没有被拒绝，绝不算通过，即使用例期望加载失败（同 Android）。
  test('a timeout is not a refusal', () {
    final expectFail = cylPanelRun(expectLoadFail: true, loaded: false, loadError: cylTimeoutText, timedOut: true);
    expect(expectFail.timedOut, isTrue);
    expect(expectFail.passed, isFalse);
    expect(expectFail.rows.first.value, 'timed out: neither loaded nor refused');
    expect(cylSingle(expectFail, true).summary, 'Timed out after 30 s: the page neither loaded nor was refused, so this is not a pass');
    expect(cylStatusOfRun(expectFail), CYLStatus.failed);
    final plain = cylPanelRun(expectLoadFail: false, loaded: false, probes: [row('host', true)], timedOut: true);
    expect(plain.score, '0/2');
    expect(plain.rows[1].value, 'page did not load');
    expect(cylPanelRun(expectLoadFail: true, loaded: false, loadError: 'net::ERR_TUNNEL_CONNECTION_FAILED').passed, isTrue);
    expect(cylPanelRun(expectLoadFail: true, loaded: false, loadError: 'x').timedOut, isFalse);
  });

  test('expectLoadFail means not loading is the pass', () {
    final failed = cylPanelRun(expectLoadFail: true, loaded: false, loadError: '503');
    expect(failed.passed, isTrue);
    expect(cylSingle(failed, true).summary, 'Page did not load: expected');
    final loaded = cylPanelRun(expectLoadFail: true, loaded: true);
    expect(loaded.passed, isFalse);
    expect(cylSingle(loaded, true).summary, 'Page loaded, but this scenario expects it not to load');
  });

  test('compare ON versus OFF', () {
    final on = cylPanelRun(expectLoadFail: false, loaded: true, probes: [row('form', true), row('fields', true), row('title', true)]);
    final off = cylPanelRun(expectLoadFail: false, loaded: true, probes: [row('form', false), row('fields', false), row('title', true)]);
    final matters = cylCompare(on, off);
    expect(matters.summary, 'ON 4/4, OFF 2/4: the switch matters (changed: form, fields)');
    expect(matters.columns.map((c) => c.$1), ['ON', 'OFF']);
    expect(matters.good, true);
    expect(cylCompare(on, on).summary, 'Same result (ON 4/4, OFF 4/4): this switch does not matter here');
    // [EN] ON loads, OFF does not (the offline api.cyl.test case). [CN] 开启时加载，关闭时不加载（离线 api.cyl.test 用例）。
    final offFails = cylPanelRun(expectLoadFail: false, loaded: false, loadError: 'net::ERR_NAME_NOT_RESOLVED', probes: [row('host', true)]);
    final onOk = cylPanelRun(expectLoadFail: false, loaded: true, probes: [row('host', true)]);
    expect(cylCompare(onOk, offFails).summary, 'ON 2/2, OFF 0/2: the switch matters (changed: page loads, host)');
    // [EN] A case without probes (DNS) has its verdict from the load row. [CN] 没有 probes 的用例（DNS）由加载行给出结论。
    expect(cylCompare(cylPanelRun(expectLoadFail: true, loaded: false), cylPanelRun(expectLoadFail: true, loaded: true)).summary,
        'ON 1/1, OFF 0/1: the switch matters (changed: page did not load: expected)');
    final many = cylPanelRun(expectLoadFail: false, loaded: true, probes: [for (final id in ['a', 'b', 'c', 'd', 'e']) row(id, true)]);
    final none = cylPanelRun(expectLoadFail: false, loaded: false, probes: [for (final id in ['a', 'b', 'c', 'd', 'e']) row(id, true)]);
    expect(cylCompare(many, none).summary, 'ON 6/6, OFF 0/6: the switch matters (changed: page loads, a, b, c, ...)');
  });

  test('status model and summary line', () {
    expect(cylStatusOfRun(cylPanelRun(expectLoadFail: false, loaded: true)), CYLStatus.passed);
    expect(cylStatusOfRun(cylPanelRun(expectLoadFail: false, loaded: false, loadError: 'x')), CYLStatus.failed);
    final all = cards.values.map((i) => cylStatus0(i.kind)).toList();
    expect(cylSummaryLine(all), 'Passed 0   Failed 0   Not run ${all.where((s) => s == CYLStatus.notRun).length}');
    expect(cylSummaryLine([CYLStatus.passed, CYLStatus.failed, CYLStatus.manual]), 'Passed 1   Failed 1   Not run 0');
    expect([for (final s in CYLStatus.values) cylStatusLabel(s)], ['Not run', 'Passed', 'Failed', 'Manual', 'Not ported', 'Not available here']);
    expect(cylStatusTitle(CYLStatus.passed), '\u2713 Passed');
    expect(cylStatusTitle(CYLStatus.failed), '\u2717 Failed');
    expect(cylStatusTitle(CYLStatus.manual), 'Manual');
    expect(cylStatusOf(CYLKind.automated), CYLStatus.notRun);
    expect(cylStatusOf(CYLKind.manual, manualAnswer: true), CYLStatus.passed);
    expect(cylStatusOf(CYLKind.manual, manualAnswer: false), CYLStatus.failed);
  });

  test('the end of a page ends the wait only for the page being waited for', () {
    expect(cylEndBelongsToLoad('about:blank', 'about:blank'), isTrue);
    expect(cylEndBelongsToLoad('https://github.com/login', 'about:blank'), isFalse);
    expect(cylEndBelongsToLoad('https://github.com/login', 'https://github.com/login'), isTrue);
    expect(cylEndBelongsToLoad('about:blank', 'https://github.com/login'), isFalse);
    // The known limit: a late end of an earlier real page looks the same; the panel loads about:blank first.
    expect(cylEndBelongsToLoad('https://example.com/earlier', 'https://github.com/login'), isTrue);
  });

  test('cards of the shared file', () {
    // The count comes from the file: a new scenario does not break this test.
    expect(cards.length, (data['scenarios'] as List).length + (data['localServerScenarios'] as List).length + (data['dnsPollutionCases'] as List).length);
    expect(cylStatus0(cards['dnsIspSpecific']!.kind), CYLStatus.notPorted);
    expect(cylStatus0(cards['dnsSpeedRanking']!.kind), CYLStatus.notPorted);
    expect(cylStatus0(cards['dnsInvalidSystemDns']!.kind), CYLStatus.manual);
    expect(cylStatus0(cards['githubLogin']!.kind), CYLStatus.notRun);
    // [EN] A TODO scenario is Not run with "Cannot run yet", the JVM-covered case is Not run too (as Android). [CN] TODO 场景为 Not run（“Cannot run yet”），JVM 覆盖的用例同样为 Not run（同 Android）。
    expect(cards['githubLoginPost']!.kind, CYLKind.todo);
    expect(cards['dnsFailoverNextIp']!.automatedBy, startsWith('CYLWebViewHttpDnsFailoverTest'));
    // [EN] Flutter only: the local web server is Android's; without it the card says so. [CN] 仅 Flutter：本地服务是 Android 的；没有时卡片说明原因。
    final without = {for (final info in cylScenarioInfos(data, 'en', localServer: false)) info.id: info};
    expect(without['localEcho']!.kind, CYLKind.unavailable);
    expect(without['dnsBurst']!.reason, cylNeedsLocalServer);
    expect(cards['localEcho']!.kind, CYLKind.automated);
    expect(cards['localEcho']!.url, 'http://127.0.0.1:{port}/web/local/echo.html?auto=1&token={token}');
    expect(cards['localCookie']!.url, 'http://127.0.0.1:{port}/cookie?token={token}');
    expect(cards['dnsBurst']!.kind, CYLKind.automated);
    // [EN] The page needs routes the built-in server has not: it would report a pass without running a case. [CN] 该页面需要内置服务没有的路由：否则一个用例都不运行也会报告通过。
    expect(cards['localSelfCheck']!.kind, CYLKind.unavailable);
    expect(cards['localSelfCheck']!.reason, allOf(contains('/beacon'), contains('/form'), contains('/r302'), contains('/setc')));
    // [EN] Which switch Compare turns off. [CN] “对比”关闭哪个开关。
    expect(cards['githubLogin']!.compareSwitch, 'ajaxHook');
    expect(cards['localEcho']!.compareSwitch, 'ajaxHook');
    expect(cards['localDnsMapped']!.compareSwitch, 'hostMapping');
    expect(cards['dnsPollutedLoopback']!.compareSwitch, 'hostMapping');
    expect(cards['localDnsUnmapped']!.compareSwitch, isNull);
    // [EN] Case B runs with the system-DNS fallback off, every other case leaves the default (same as Android). [CN] 用例 B 关闭系统 DNS 回退运行，其余用例保持默认（同 Android）。
    expect(cards['dnsPollutedLoopback']!.fallbackToSystemDns, false);
    expect(cards['dnsBadIpFallsBack']!.fallbackToSystemDns, isNull);
    expect([for (final c in cards.values) if (c.fallbackToSystemDns == false) c.id], ['dnsPollutedLoopback']);
    expect(cards['dnsBaseline']!.compareSwitch, isNull);
    expect(cards['dnsPollutedLoopback']!.expectLoadFail, isTrue);
    expect(cards['dnsBaseline']!.expectLoadFail, isFalse);
    // [EN] Run all: automated, no real IP, not manual, not ported, no TODO. [CN] 全部运行：可自动、无需真实 IP、非手动、已移植、无 TODO。
    final queue = cylRunAll(cards.values.toList()).map((i) => i.id).toList();
    for (final id in ['dnsCorrectIp', 'dnsIpInUrl', 'dnsInvalidSystemDns', 'dnsIspSpecific', 'githubLoginPost', 'dnsFailoverNextIp']) {
      expect(queue, isNot(contains(id)), reason: id);
    }
    for (final id in ['githubLogin', 'dnsBaseline', 'dnsPollutedLoopback', 'dnsBadIpFallsBack', 'localEcho', 'dnsBurst']) {
      expect(queue, contains(id), reason: id);
    }
    expect(queue, isNot(contains('localSelfCheck')));
    expect(cards['dnsCorrectIp']!.needsRealIp, isTrue);
    expect(cards['dnsIpInUrl']!.needsRealIp, isTrue);
    expect(cards['dnsCorrectIp']!.defaultFieldText, 'github.com=<real IP>');
    expect(cards['dnsIpInUrl']!.defaultFieldText, '<real IP>');
    expect(cards['dnsPollutedLoopback']!.defaultFieldText, 'github.com=127.0.0.1');
    expect(cards['dnsBaseline']!.hasField, isFalse);
    // [EN] Chinese title and the first sentence of the situation. [CN] 中文标题与 situation 的第一句。
    expect(cylPickText((data['localServerScenarios'] as List).firstWhere((s) => s['id'] == 'localDnsMapped')['title'], 'zh'), startsWith('G.'));
    expect(cards['dnsBaseline']!.summary, 'Nothing is changed.');
    expect(cylScenarioInfos(data, 'zh').firstWhere((i) => i.id == 'dnsBaseline').summary, '什么都不改。');
    expect(cylFirstSentence('Hello world. And more.'), 'Hello world.');
    expect(cylFirstSentence('No full stop'), 'No full stop');
    expect(cylSentences('Open it. Then look! Done'), ['Open it.', 'Then look!', 'Done']);
    expect([for (final g in CYLGroup.values) cylGroupTitle(g)], ['Real pages', "Local server (the app's own web server, offline)", 'DNS pollution cases']);
  });

  test('host mappings and the value shown', () {
    expect(cylHostMappings('github.com=140.82.112.3, a.b=1.2.3.4'), {'github.com': '140.82.112.3', 'a.b': '1.2.3.4'});
    expect(cylHostMappings(''), isEmpty);
    expect(cylHostMappings(null), isEmpty);
    expect(cylHostMappings('github.com'), isNull);
    expect(cylHostMappings('github.com='), isNull);
    expect(cylHostMappings('a.b=1.2.3.4;c.d=5.6.7.8'), {'a.b': '1.2.3.4;c.d=5.6.7.8'});
    expect(cylShorten('"Sign in"'), 'Sign in');
    expect(cylShorten(null), 'null');
    expect(cylShorten('x' * 70), '${'x' * 57}...');
  });
  // [EN] The case with the IP in the url does not run without an IP: its failed load would count as a pass.
  // [CN] URL 中写 IP 的用例没有 IP 时不运行：否则加载失败会被算作通过。
  test('only an IP literal goes into the url, IPv6 in one pair of brackets', () {
    for (final bad in ['', ' ', 'abc', '1.2.3', '1.2.3.256', '<real IP>', ':::', '1.2.3.4:80', '1::2::3', '12345::', '1:2:3:4:5:6:7', '1:2:3:4:5:6:7:8:9', '[::1]']) {
      expect(cylIsIpLiteral(bad), isFalse, reason: bad);
    }
    for (final good in ['1.2.3.4', '255.255.255.255', '::', '::1', '2001:db8::1', '1:2:3:4:5:6:7:8', '::ffff:1.2.3.4']) {
      expect(cylIsIpLiteral(good), isTrue, reason: good);
    }
    const url = 'https://<real IP>/login';
    for (final bad in ['', ' ', 'abc', '[]', '[1.2.3.4]', '<real IP>']) {
      expect(cylRefusesUrlIp(url, bad), isTrue, reason: bad);
    }
    for (final good in [' 1.2.3.4 ', '2001:db8::1', '[2001:db8::1]']) {
      expect(cylRefusesUrlIp(url, good), isFalse, reason: good);
    }
    expect(cylRefusesUrlIp('https://a.example/', ''), isFalse);
    expect(cylUrlWithIp(url, ' 1.2.3.4 '), 'https://1.2.3.4/login');
    expect(cylUrlWithIp(url, '2001:db8::1'), 'https://[2001:db8::1]/login');
    expect(cylUrlWithIp(url, '[2001:db8::1]'), 'https://[2001:db8::1]/login');
  });

  // [EN] The rule of the Android panel (cylMappingRefusal). [CN] 与 Android 面板（cylMappingRefusal）同一规则。
  test('a card with a mapping of its own is refused without one for each of its hosts', () {
    const own = {'github.com': '1.1.1.1'};
    const typed = <(String, String?)>[
      ('GitHub.com=1.2.3.4', null),
      ('github.com=[2001:db8::1]', null),
      ('github.com=[[::1]]', 'type host=ip pairs, separated by commas'),
      ('github.com=[1.2.3.4]', 'type host=ip pairs, separated by commas'),
      ('github.com=example.com', 'type host=ip pairs, separated by commas'),
      ('github.com', 'type host=ip pairs, separated by commas'),
      ('', 'type host=ip pairs, separated by commas'),
      ('a.b=1.2.3.4', 'the mapping has no entry for github.com'),
    ];
    for (final (text, message) in typed) {
      expect(cylMappingRefusal(own, true, text), message, reason: text);
    }
    expect(cylMappingRefusal({'github.com': '1', 'c.d': '1'}, true, 'github.com=1.2.3.4'), 'the mapping has no entry for c.d');
    expect(cylMappingRefusal(own, false, ''), isNull);
    expect(cylMappingRefusal(const {}, true, ''), isNull);
  });

  test('an expected failure with another text does not pass', () {
    bool passed(String? error, String? wanted) => cylPanelRun(expectLoadFail: true, loaded: false, loadError: error, loadErrorContains: wanted).passed;
    expect(passed('HTTP 503', 'HTTP 503'), isTrue);
    expect(passed('net::ERR_CONNECTION_REFUSED', 'HTTP 503'), isFalse);
    expect(passed(null, 'HTTP 503'), isFalse);
    expect(passed('anything', null), isTrue);
  });

  test('an IP part with a leading zero is refused', () {
    for (final text in ['08.8.8.8', '01.2.3.4', '010.0.0.1', '::1.2.3.04']) {
      expect(cylIsIpLiteral(text), isFalse, reason: text);
    }
    for (final text in ['0.0.0.0', '10.0.0.1', '::1.2.3.4', '2001:0db8::1']) {
      expect(cylIsIpLiteral(text), isTrue, reason: text);
    }
  });

  test('a failure with another text is not called a load', () {
    final run = cylPanelRun(expectLoadFail: true, loaded: false, loadError: 'net::ERR_CONNECTION_REFUSED', loadErrorContains: 'HTTP 503');
    expect(cylSingle(run, true).summary, 'Page did not load, but not with the error this scenario expects');
  });
}
