import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:cyl_web_view_controller_example/cyl_example_pages.dart';
import 'package:cyl_web_view_controller_example/cyl_example_showcase.dart';
import 'package:cyl_web_view_controller_example/cyl_example_panel_logic.dart';
import 'package:cyl_web_view_controller_example/cyl_example_test_panel.dart';
import 'package:cyl_web_view_controller/cyl_web_view_controller.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// [EN] The probe operators, the host mapping input and the switches of the shared data file on Flutter.
/// [CN] 探针运算符、域名映射输入，以及共用数据文件中各开关在 Flutter 上的状态。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => cylAskAgainDelay = Duration.zero);
  showcaseTests();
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
      reloadPage: () async {},
      load: (_, _) async => null,
      evaluate: (_) async => null,
      ajaxHook: false,
      webViewPool: true,
    );
    final toggles = (data['toggles'] as List).whereType<Map>();
    final live = {for (final toggle in toggles) if (model.disabledReason(toggle) == null) toggle['id']};
    expect(live, {'ajaxHook', 'webViewPool', 'hostMapping', 'eventLog'});
    for (final toggle in toggles.where((toggle) => !live.contains(toggle['id']))) {
      expect(model.disabledReason(toggle), isNotEmpty, reason: '${toggle['id']}');
    }
  });

  // [EN] Review of #53 (run flow): a run loads about:blank first, then the case's address; a page that never ends is a timeout and
  //      not a refusal. [CN] #53 评审（运行流程）：运行先加载
  //      about:blank，再加载用例地址；一直不结束的页面是超时而不是被拒绝。
  test('a run loads about:blank first, and a page that never ends is a timeout', () async {
    final calls = _mockHttpDns();
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    final data = (jsonDecode(File('../../../Example-Shared/catalog/cyl_webview_scenarios.json').readAsStringSync()) as Map).cast<String, Object?>();
    final loaded = <String>[];
    var timeOut = true;
    final model = CYLExampleTestModel(
      data: data,
      setView: ({required ajaxHook, required webViewPool, required reload}) async {},
      reloadPage: () async {},
      load: (url, limit) async {
        loaded.add('$url ${limit.inSeconds}');
        return url == 'about:blank' ? null : (timeOut ? cylTimeoutText : null);
      },
      evaluate: (_) async => null,
      ajaxHook: false,
      webViewPool: true,
    );
    final info = model.infos.firstWhere((card) => card.id == 'dnsBaseline');
    expect(info.automated, isTrue);
    await model.run(info);
    expect(loaded.first, 'about:blank 5');
    expect(loaded.length, 2);
    expect(loaded.last, endsWith(' $cylLimitSeconds'));
    expect(model.runs[info.id]!.timedOut, isTrue);
    expect(model.runs[info.id]!.rows.first.ok, isFalse);
    // [EN] The next run gets its own answer: nothing of the timeout is kept. [CN] 下一次运行得到自己的结果：超时不留任何痕迹。
    timeOut = false;
    loaded.clear();
    await model.run(info);
    expect(loaded.first, 'about:blank 5');
    expect(model.runs[info.id]!.timedOut, isFalse);
    expect(model.runs[info.id]!.rows.first.ok, isTrue);
    // [EN] Each run: the value for the run, then the previous one back (true here). [CN] 每次运行：先设置运行用的值，再恢复之前的值（此处为 true）。
    expect(calls, ['true', 'true', 'true', 'true']);
  });

  // [EN] The case with the IP in the url loads nothing without an IP: a failed load would count as its pass.
  // [CN] URL 中写 IP 的用例没有 IP 时什么都不加载：否则加载失败会算作它通过。
  test('the card with the IP in the url runs only with an IP', () async {
    _mockHttpDns();
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    final loaded = <String>[];
    final model = _model(load: (url, _) async {
      loaded.add(url);
      return null;
    }, evaluate: (_) async => null);
    final info = model.infos.firstWhere((card) => card.id == 'dnsIpInUrl');
    for (final text in ['', 'abc']) {
      model.setInput(info, text);
      await model.run(info);
      expect(model.message, contains('real IP'), reason: text);
      expect(model.runs[info.id], isNull, reason: text);
      expect(loaded, isEmpty, reason: text);
    }
    model.setInput(info, '2001:db8::1');
    await model.run(info);
    expect(loaded.last, 'https://[2001:db8::1]/login');
  });

  // [EN] A local card starts the server with a token and loads its address; a server that does not start gives a message and no verdict.
  // [CN] 本地卡片用令牌启动服务并加载其地址；服务启动失败时给出信息且不产生结论。
  test('a local server card starts the server and loads from it', () async {
    _mockHttpDns();
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    const server = MethodChannel('com.cyl.webview/CYLLocalServer');
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    final calls = <String>[];
    final tokens = <String>[];
    var fails = false;
    messenger.setMockMethodCallHandler(server, (call) async {
      calls.add(call.method);
      if (call.method != 'start') return null;
      if (fails) throw PlatformException(code: 'start_failed', message: 'no port');
      tokens.add((call.arguments as Map)['token'] as String);
      return <String, Object?>{'port': 4321, 'token': 'made'};
    });
    addTearDown(() => messenger.setMockMethodCallHandler(server, null));
    final loaded = <String>[];
    final model = _model(load: (url, _) async {
      loaded.add(url);
      return null;
    }, evaluate: (_) async => null);
    final echo = model.infos.firstWhere((card) => card.id == 'localEcho');
    await model.run(echo);
    // [EN] A server left from before a hot restart has another token: it is stopped first. [CN] 热重启前遗留的服务使用另一个令牌：先停止它。
    expect(calls, ['stop', 'start']);
    expect(tokens.single, matches(RegExp(r'^[0-9a-f]{32}$')));
    expect(loaded.last, 'http://127.0.0.1:4321/web/local/echo.html?auto=1&token=${tokens.single}');
    calls.clear();
    await model.run(echo);
    expect(calls, ['start']);
    expect(tokens.last, tokens.first);
    fails = true;
    loaded.clear();
    final cookie = model.infos.firstWhere((card) => card.id == 'localCookie');
    await model.run(cookie);
    expect(model.message, contains('no port'));
    expect(model.runs[cookie.id], isNull);
    expect(loaded, isEmpty);
  });

  // [EN] A card without `fallbackToSystemDns` runs with true, a DNS case with its own value, and the app's value comes back after each run.
  // [CN] 没有 `fallbackToSystemDns` 的卡片以 true 运行，DNS 用例以自己的值运行，每次运行后恢复 App 的值。
  test('the system-DNS fallback of the app comes back after each run', () async {
    final calls = _mockHttpDns();
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    await CYLWebViewHttpDns.setFallbackToSystemDns(false);
    addTearDown(() => CYLWebViewHttpDns.setFallbackToSystemDns(true));
    final model = _model(load: (_, _) async => null, evaluate: (_) async => null);
    for (final (id, wanted) in [('dnsBaseline', 'true'), ('dnsPollutedLoopback', 'false')]) {
      calls.clear();
      await model.run(model.infos.firstWhere((card) => card.id == id));
      expect(calls, [wanted, 'false'], reason: id);
    }
  });

  // [EN] A probe that never answers (the render process is gone) ends the run after one limit for all probes; the panel is free again.
  // [CN] 一直不应答的检查（渲染进程已丢失）在所有检查共用的时限后结束本次运行；面板恢复可用。
  testWidgets('a probe that never answers ends the run as timed out', (tester) async {
    _mockHttpDns();
    var asked = 0;
    final model = _model(
      load: (_, _) async => null,
      evaluate: (_) {
        asked++;
        return Completer<String?>().future;
      },
    );
    final info = model.infos.firstWhere((card) => card.id == 'githubLogin');
    final probes = info.probes.where((probe) => probe['where'] == 'page').length;
    expect(probes, greaterThan(1));
    var done = false;
    model.run(info).then((_) => done = true);
    await tester.pump(const Duration(seconds: 1)); // [EN] The wait for the page's scripts. [CN] 等待页面脚本。
    await tester.pump(const Duration(seconds: 10));
    expect(done, isTrue);
    expect(model.running, isNull);
    expect(asked, 1);
    final timedOut = model.runs[info.id]!.rows.where((row) => row.value == 'timed out');
    expect(timedOut.length, probes);
    expect(timedOut.every((row) => !row.ok && !row.skipped), isTrue);
  });

  test('a failed probe is asked again, and one that stays wrong still fails', () async {
    _mockHttpDns();
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    var asked = 0;
    final model = _model(
        load: (_, _) async => null,
        evaluate: (_) async {
          asked++;
          return null;
        });
    final info = model.infos.firstWhere((card) => card.id == 'githubLogin');
    final probes = info.probes.where((probe) => probe['where'] == 'page').length;
    await model.run(info);
    expect(asked, probes * (cylAskAgainTimes + 1));
    expect(model.runs[info.id]!.rows.where((row) => !row.ok && !row.skipped), isNotEmpty);
  });

  test('a run with a host mapping starts from a new proxy', () async {
    final methods = <String>[];
    const dns = MethodChannel('com.cyl.webview/CYLWebViewHttpDns');
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(dns, (call) async {
      methods.add(call.method);
      return call.method == 'getFallbackToSystemDns' || call.method == 'enable' ? true : null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(dns, null));
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    final model = _model(load: (_, _) async => null, evaluate: (_) async => null);
    await model.run(model.infos.firstWhere((card) => card.id == 'dnsPollutedLoopback'));
    expect(methods.where((method) => method == 'disable' || method == 'enable').toList(), ['disable', 'enable']);
  });

  // [EN] A proxy that does not start: the card did not run. An expectLoadFail card would otherwise pass without having loaded anything.
  // [CN] 代理未能启动：卡片没有运行。否则 expectLoadFail 卡片什么都没加载就会通过。
  test('a card whose proxy does not start has a message and no verdict', () async {
    const dns = MethodChannel('com.cyl.webview/CYLWebViewHttpDns');
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(dns, (call) async {
      if (call.method == 'enable') throw PlatformException(code: 'proxy', message: 'no proxy');
      return call.method == 'getFallbackToSystemDns' ? true : null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(dns, null));
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    var loads = 0;
    final model = _model(
        load: (_, _) async {
          loads++;
          return null;
        },
        evaluate: (_) async => null);
    final info = model.infos.firstWhere((card) => card.id == 'dnsPollutedLoopback');
    await model.run(info);
    expect(model.message, contains('no proxy'));
    expect(model.outcomes[info.id], isNull);
    expect(model.runs[info.id], isNull);
    expect(loads, 0);
  });

  // [EN] A field without the card's host is refused before anything loads: the normal DNS would answer and the card could pass.
  // [CN] 缺少卡片主机的输入在加载前就被拒绝：否则由普通 DNS 应答，卡片可能误判通过。
  test('a card does not run with a mapping that lacks its host', () async {
    _mockHttpDns();
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    var loads = 0;
    final model = _model(
        load: (_, _) async {
          loads++;
          return null;
        },
        evaluate: (_) async => null);
    final info = model.infos.firstWhere((card) => card.id == 'dnsCorrectIp');
    model.setInput(info, 'a.b=1.2.3.4');
    await model.run(info);
    expect(model.message, 'the mapping has no entry for github.com');
    expect(model.runs[info.id], isNull);
    model.setInput(info, ' ');
    await model.run(info);
    expect(model.message, 'type host=ip pairs, separated by commas');
    expect(loads, 0);
  });

  // [EN] The verdict of an earlier run does not stay on a card that could not start.
  // [CN] 未能启动的卡片不保留先前运行的结论。
  test('a card whose proxy does not start loses its older verdict', () async {
    const dns = MethodChannel('com.cyl.webview/CYLWebViewHttpDns');
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    var broken = false;
    messenger.setMockMethodCallHandler(dns, (call) async {
      if (broken && call.method == 'enable') throw PlatformException(code: 'proxy', message: 'no proxy');
      return call.method == 'getFallbackToSystemDns' || call.method == 'enable' ? true : null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(dns, null));
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    final model = _model(load: (_, _) async => null, evaluate: (_) async => null);
    final info = model.infos.firstWhere((card) => card.id == 'dnsPollutedLoopback');
    await model.run(info);
    expect(model.outcomes[info.id], isNotNull);
    expect(model.runs[info.id], isNotNull);
    broken = true;
    await model.run(info);
    expect(model.outcomes[info.id], isNull);
    expect(model.runs[info.id], isNull);
  });

  // [EN] Run all counts the cards that ran and names the others with their reason; a card that did not run keeps no older status.
  // [CN] “全部运行”只统计实际运行的卡片，并列出其余卡片及原因；未运行的卡片不保留旧状态。
  test('Run all lists the cards that could not start and drops their older status', () async {
    var broken = false;
    _mockDns((method) {
      if (broken && method == 'enable') throw PlatformException(code: 'proxy', message: 'no proxy');
      return method == 'enable' || method == 'getFallbackToSystemDns' ? true : null;
    });
    final model = _model(load: (_, _) async => null, evaluate: (_) async => null);
    await model.runAll();
    final queue = cylRunAll(model.infos);
    final mapped = queue.where((card) => card.on.contains('hostMapping')).toList();
    expect(mapped, isNotEmpty);
    expect(model.message, 'Run all finished: ${queue.length} scenarios run');
    broken = true;
    await model.runAll();
    expect(model.message, startsWith('Run all finished: ${queue.length - mapped.length} scenarios run\n'));
    for (final card in mapped) {
      expect(model.message, contains('Not run: ${card.title}: '));
      expect(model.runs[card.id], isNull, reason: card.id);
      expect(model.outcomes[card.id], isNull, reason: card.id);
    }
  });

  // [EN] A web view without proxy override answers false: the card did not run through the proxy and must not pass.
  // [CN] 不支持代理覆盖的 WebView 返回 false：卡片没有经过代理运行，不能算通过。
  test('a proxy that answers false: the card does not run and the switch stays off', () async {
    var proxy = false;
    _mockDns((method) => method == 'getFallbackToSystemDns' ? true : (method == 'enable' ? proxy : null));
    final model = _model(load: (_, _) async => null, evaluate: (_) async => null);
    final info = model.infos.firstWhere((card) => card.id == 'dnsBadIpFallsBack');
    await model.run(info);
    expect(model.runs[info.id], isNull);
    expect(model.message, contains('proxy'));
    expect(model.on, isNot(contains('hostMapping')));
    model.hostInput = 'example.com=127.0.0.1';
    await model.toggle(_hostMapping(model));
    expect(model.on, isNot(contains('hostMapping')));
    expect(model.message, contains('proxy'));
  });

  // [EN] A proxy that cannot be stopped ends the run with its reason, not with an error nobody catches.
  // [CN] 无法停止的代理以原因结束本次运行，而不是抛出无人捕获的错误。
  test('a proxy that cannot be stopped is a reason, and Run all goes on', () async {
    _mockDns((method) {
      if (method == 'disable') throw PlatformException(code: 'proxy', message: 'stuck');
      return method == 'enable' || method == 'getFallbackToSystemDns' ? true : null;
    });
    final model = _model(load: (_, _) async => null, evaluate: (_) async => null);
    await model.runAll();
    expect(model.message, startsWith('Run all finished: '));
    expect(model.message, contains('stuck'));
    expect(model.on, isNot(contains('hostMapping')));
  });

  // [EN] Compare puts the switches back afterwards; a proxy that does not come back is a message, not an uncaught error.
  // [CN] “对比”之后恢复开关；代理未能恢复时显示原因，而不是未捕获的错误。
  test('a proxy that answers false when Compare restores the switches is a message', () async {
    var enabled = 0;
    _mockDns((method) => method == 'getFallbackToSystemDns' ? true : (method == 'enable' ? ++enabled == 1 : null));
    final model = _model(load: (_, _) async => null, evaluate: (_) async => null);
    final info = model.infos.firstWhere((card) => card.automated && card.compareSwitch == 'hostMapping' && model.compareBlock(card) == null);
    await model.compare(info);
    expect(model.message, contains('proxy'));
    expect(model.on, isNot(contains('hostMapping')));
  });

  // [EN] The status of a card is a CVCM tag (docs/instructions/examples.md, rule 16), and a tap on it opens the card.
  // [CN] 卡片状态是 CVCM 标签（docs/instructions/examples.md 规则 16），点击它打开该卡片。
  testWidgets('the status of a card is a CVCM tag that opens the card', (tester) async {
    tester.view.physicalSize = const Size(800, 40000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform_views, (call) async => call.method == 'create' ? 1 : null);
    addTearDown(() => messenger.setMockMethodCallHandler(SystemChannels.platform_views, null));
    final model = _model(load: (_, _) async => null, evaluate: (_) async => null);
    await tester.pumpWidget(Directionality(textDirection: TextDirection.ltr, child: CYLExampleTestPanel(model: model, onClose: () {})));
    final tags = find.byWidgetPredicate((widget) =>
        widget is CYLExampleTagListView && jsonEncode(widget.configuration).contains('"${cylStatusTitle(CYLStatus.notRun)}"'));
    expect(tags, findsNWidgets(model.infos.where((info) => model.statusOf(info) == CYLStatus.notRun).length));
    await tester.tapAt(tester.getTopLeft(tags.first) + const Offset(8, 1));
    expect(model.selected, model.infos.firstWhere((info) => model.statusOf(info) == CYLStatus.notRun).id);
    await tester.pumpWidget(const SizedBox());
  });
}

/// [EN] Answers the HTTPDNS channel with a stored system-DNS flag (true at first); the result lists every value set.
/// [CN] 用保存的系统 DNS 开关（初始为 true）应答 HTTPDNS channel；返回值记录每次设置的值。
List<String> _mockHttpDns() {
  _mockLocalServer();
  const dns = MethodChannel('com.cyl.webview/CYLWebViewHttpDns');
  final calls = <String>[];
  var fallback = true;
  final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(dns, (call) async {
    if (call.method == 'getFallbackToSystemDns') return fallback;
    if (call.method == 'setFallbackToSystemDns') {
      fallback = (call.arguments as Map)['fallbackToSystemDns'] as bool;
      calls.add('$fallback');
    }
    if (call.method == 'enable') return true;
    return null;
  });
  addTearDown(() => messenger.setMockMethodCallHandler(dns, null));
  return calls;
}

CYLExampleTestModel _model({required Future<String?> Function(String, Duration) load, required Future<String?> Function(String) evaluate}) => CYLExampleTestModel(
      data: (jsonDecode(File('../../../Example-Shared/catalog/cyl_webview_scenarios.json').readAsStringSync()) as Map).cast<String, Object?>(),
      setView: ({required ajaxHook, required webViewPool, required reload}) async {},
      reloadPage: () async {},
      load: load,
      evaluate: evaluate,
      ajaxHook: false,
      webViewPool: true,
    );

// [EN] The local server plugin of the same device. [CN] 同一设备的本地服务插件。
void _mockLocalServer() {
  const server = MethodChannel('com.cyl.webview/CYLLocalServer');
  final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(server, (call) async => call.method == 'start' ? <String, Object?>{'port': 4321, 'token': 'made'} : null);
  addTearDown(() => messenger.setMockMethodCallHandler(server, null));
}

// [EN] The HTTPDNS plugin of an Android device whose answers [answer] gives. [CN] 由 [answer] 给出应答的 Android HTTPDNS 插件。
void _mockDns(Object? Function(String method) answer) {
  _mockLocalServer();
  const dns = MethodChannel('com.cyl.webview/CYLWebViewHttpDns');
  final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(dns, (call) async => answer(call.method));
  addTearDown(() => messenger.setMockMethodCallHandler(dns, null));
  debugDefaultTargetPlatformOverride = TargetPlatform.android;
  addTearDown(() => debugDefaultTargetPlatformOverride = null);
}

Map _hostMapping(CYLExampleTestModel model) => model.shownToggles({'hostMapping'}).single;

// [EN] Showcase (docs/Example-Showcase.md). [CN] 展示组。
void showcaseTests() {
  // [EN] The dns demo flips the proxy only: no new view, so the flip loads the page again itself. [CN] dns 示例只切换代理：不会换新视图，因此由切换本身重新加载页面。
  test('Showcase: a flip that makes no new view loads the page again, after the proxy changed', () async {
    final calls = <String>[];
    _mockDns((method) {
      calls.add(method);
      return method == 'enable' ? true : null;
    });
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    final data = (jsonDecode(File('../../../Example-Shared/catalog/cyl_webview_scenarios.json').readAsStringSync()) as Map).cast<String, Object?>();
    var view = (false, true);
    final model = CYLExampleTestModel(
      data: data,
      // [EN] The page's rule: the same view settings make no new view and load nothing. [CN] 页面的规则：视图设置相同时不换视图，也不加载。
      setView: ({required ajaxHook, required webViewPool, required reload}) async {
        if ((ajaxHook, webViewPool) == view) return;
        view = (ajaxHook, webViewPool);
        if (reload) calls.add('load');
      },
      reloadPage: () async => calls.add('load'),
      load: (_, _) async => null,
      evaluate: (_) async => null,
      ajaxHook: false,
      webViewPool: true,
    );
    CYLShowcaseDemo demo(String id) => model.demos.firstWhere((d) => d.id == id);
    await model.openDemo(demo('dns'));
    calls.clear();
    await model.flipDemo(demo('dns'));
    expect(calls.where((call) => call == 'load'), hasLength(1));
    expect(calls.indexOf('disable'), lessThan(calls.indexOf('load')));
    await model.openDemo(demo('githubLogin'));
    calls.clear();
    await model.flipDemo(demo('githubLogin'));
    expect(calls.where((call) => call == 'load'), hasLength(1));
  });

  test('Showcase: a second Open while one is opening does nothing', () async {
    _mockHttpDns();
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    final model = _model(load: (_, _) async => null, evaluate: (_) async => null);
    final demo = model.demos.firstWhere((d) => d.id == 'githubLogin');
    final first = model.openDemo(demo);
    expect(model.running, isNotNull);
    expect(await model.openDemo(demo), isNull);
    expect(await first, isNotNull);
    expect(model.running, isNull);
  });

  testWidgets('Showcase: the panel route is popped only while it is the current one', (tester) async {
    late BuildContext panel;
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(Directionality(
        textDirection: TextDirection.ltr,
        child: Navigator(key: navigator, onGenerateRoute: (_) => cylExampleRoute<void>((_) => const Text('browser')))));
    void open() => navigator.currentState!.push<void>(cylExampleRoute<void>((context) {
          panel = context;
          return const Text('panel');
        }));
    open();
    await tester.pumpAndSettle();
    expect(cylPopCurrentRoute(panel), isTrue);
    // [EN] Already on its way out: a second pop would take the Browser page. [CN] 正在退出：再次弹出会弹掉 Browser 页。
    expect(cylPopCurrentRoute(panel), isFalse);
    await tester.pumpAndSettle();
    expect(find.text('browser'), findsOneWidget);
  });

  test('Showcase: opening a demo sets exactly its switches and gives the address to load; flipping turns the compared one', () async {
    _mockHttpDns();
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    final views = <String>[];
    final data = (jsonDecode(File('../../../Example-Shared/catalog/cyl_webview_scenarios.json').readAsStringSync()) as Map).cast<String, Object?>();
    final model = CYLExampleTestModel(
      data: data,
      setView: ({required ajaxHook, required webViewPool, required reload}) async => views.add('$ajaxHook $reload'),
      reloadPage: () async {},
      load: (_, _) async => null,
      evaluate: (_) async => null,
      ajaxHook: false,
      webViewPool: true,
    );
    CYLShowcaseDemo demo(String id) => model.demos.firstWhere((d) => d.id == id);
    expect(await model.openDemo(demo('dns')), matches(r'^http://127\.0\.0\.1:\d+/web/showcase/dns\.html\?token=[0-9a-f]{32}$'));
    expect(model.on, {'hostMapping'});
    expect(await model.openDemo(demo('githubLogin')), 'https://github.com/login');
    expect(model.on, {'ajaxHook'});
    views.clear();
    await model.flipDemo(demo('githubLogin'));
    expect(model.on, isEmpty);
    expect(views, ['false true']);
  });
}
