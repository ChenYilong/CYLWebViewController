import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:cyl_search_view_controller/cyl_search_view_controller.dart';
import 'package:cyl_web_view_controller/cyl_web_view_controller.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import 'cyl_example_event_log.dart';
import 'cyl_example_data.dart';
import 'cyl_example_pages.dart';
import 'cyl_example_panel_logic.dart';
import 'cyl_example_showcase.dart';

/// [EN] The platform key of Example-Shared/catalog/cyl_webview_scenarios.json. [CN] cyl_webview_scenarios.json 中本平台的键。
const String cylTestPlatform = 'flutter';

/// [EN] The name of this platform in "Not available on ...". [CN] “Not available on ...” 中本平台的名称。
const String cylTestPlatformName = 'Flutter';

/// [EN] How often and how far apart a failed probe is asked again (8 s of waiting in all).
/// [CN] 失败的检查再次执行的次数与间隔（共等待 8 秒）。
const int cylAskAgainTimes = 16;
Duration cylAskAgainDelay = const Duration(milliseconds: 500);

/// [EN] The switches this example has a Dart call for (docs/Example-Test-Panel.md): `enableAjaxHook` and `useWebViewPool`
///      are creation parameters of [CYLWebView], so a change makes a new view; `hostMapping` is [CYLWebViewHttpDns], `eventLog` is [CYLExampleEventLog].
///      A switch of the data file that is not here is shown disabled, whatever its `api` says.
/// [CN] 本示例有 Dart 调用可用的开关（docs/Example-Test-Panel.md）：`enableAjaxHook` 与 `useWebViewPool` 是 [CYLWebView] 的创建参数，
///      变化会生成新的视图；`hostMapping` 对应 [CYLWebViewHttpDns]，`eventLog` 对应 [CYLExampleEventLog]。数据文件中不在此列的开关一律显示为不可用，不论其 `api` 写了什么。
const Set<String> cylTestLiveToggles = {'ajaxHook', 'webViewPool', 'hostMapping', 'eventLog'};

String _text(Object? value) => value == null ? 'null' : (value is num && value.isFinite && value == value.truncateToDouble() ? '${value.toInt()}' : '$value');

/// [EN] Whether a probe's [actual] value meets `expect`, compared as Android does (as text): equals, contains, greaterThan,
///      containsAll (every expected entry is an entry of the actual list, or of the actual text split at commas).
/// [CN] 探针的实际值 [actual] 是否满足期望，比较方式同 Android（按文本）：equals、contains、greaterThan、containsAll
///      （期望的每一项都在实际列表中，或在按逗号拆分的实际文本中）。
bool cylProbePasses(String op, Object? actual, Object? expected) {
  switch (op) {
    case 'equals':
      return _text(actual) == _text(expected);
    case 'contains':
      return _text(actual).contains(_text(expected));
    case 'greaterThan':
      final a = double.tryParse(_text(actual));
      final e = double.tryParse(_text(expected));
      return a != null && e != null && a > e;
    case 'containsAll':
      final have = actual is List ? [for (final item in actual) _text(item)] : [for (final part in _text(actual).split(',')) part.trim()];
      return expected is List && expected.every((item) => have.contains(_text(item)));
    default:
      return false;
  }
}

/// [EN] The state of the Test panel: the switches, the host mapping input, the cards and the outcome of their runs. The
///      Browser tab gives it the three things it cannot do itself: [setView] (a new view for new creation parameters),
///      [load] (load a page and wait for the end, at most the given time: null is loaded, else why not) and [evaluate] (the page's JavaScript).
/// [CN] 测试面板的状态：开关、域名映射输入、卡片及其运行结果。Browser 页提供它自己做不到的三件事：[setView]（创建参数变化时换新视图）、
///      [load]（加载页面并在给定时间内等待结束：null 表示已加载，否则为原因）与 [evaluate]（在页面中执行 JavaScript）。
class CYLExampleTestModel extends ChangeNotifier {
  CYLExampleTestModel({
    required this.data,
    required this.setView,
    required this.load,
    required this.evaluate,
    required this.reloadPage,
    required bool ajaxHook,
    required bool webViewPool,
    this.languageCode = 'en',
    CYLExampleEventLog? events,
  })  : events = events ?? CYLExampleEventLog.instance,
        demos = cylShowcaseDemos(data, languageCode, androidCore: defaultTargetPlatform == TargetPlatform.android),
        on = {if (ajaxHook) 'ajaxHook', if (webViewPool) 'webViewPool'},
        infos = cylScenarioInfos(data, languageCode, localServer: defaultTargetPlatform == TargetPlatform.android) {
    this.events.addListener(notifyListeners);
  }

  /// [EN] The switch `eventLog` and its lines; it is not in [on], which a run or a demo replaces. [CN] 开关 `eventLog` 及其各行；它不在运行或示例会替换的 [on] 中。
  final CYLExampleEventLog events;

  @override
  void dispose() {
    events.removeListener(notifyListeners);
    super.dispose();
  }

  final Map<String, Object?> data;
  final Future<void> Function({required bool ajaxHook, required bool webViewPool, required bool reload}) setView;
  final Future<String?> Function(String url, Duration limit) load;
  final Future<String?> Function(String script) evaluate;

  /// [EN] Loads the page shown again. [CN] 重新加载当前页面。
  final Future<void> Function() reloadPage;

  /// [EN] The cards (scenarios, local server scenarios, DNS cases). [CN] 卡片（场景、本地服务场景、DNS 用例）。
  final List<CYLScenarioInfo> infos;

  final String languageCode;

  /// [EN] The Showcase demos. [CN] 展示示例。
  final List<CYLShowcaseDemo> demos;

  /// [EN] The switches that are on. [CN] 已开启的开关。
  final Set<String> on;

  /// [EN] The host mapping typed in the list page's field. [CN] 列表页输入框中的域名映射。
  String hostInput = '';

  /// [EN] The line under the title (Android: the status text); empty hides it. [CN] 标题下的一行提示（Android：状态文字）；为空则隐藏。
  String message = '';

  /// [EN] The scenario whose detail is open; null shows the list. [CN] 已打开详情的场景；为 null 时显示列表。
  String? selected;
  String? running;
  bool runningAll = false;
  final Map<String, String> _inputs = {};

  /// [EN] The last run as declared (ON) per card: it sets the tag. [CN] 每张卡片最近一次按声明（开启）的运行：决定标签。
  final Map<String, CYLPanelRun> runs = {};

  /// [EN] What the detail shows per card. [CN] 详情页显示的结果。
  final Map<String, CYLPanelOutcome> outcomes = {};
  final Map<String, bool> manualAnswers = {};

  List<Map> get _toggles => (data['toggles'] as List? ?? const []).whereType<Map>().toList();

  /// [EN] Why a switch is disabled on this platform; null when it works. [CN] 开关在本平台不可用的原因；可用时为 null。
  String? disabledReason(Map toggle) {
    final api = toggle['api'] as Map? ?? const {};
    final notReady = toggle['notReady'] as Map? ?? const {};
    final todo = '${toggle['todo'] ?? ''}';
    if (toggle['status'] == 'todo' || api[cylTestPlatform] == null) {
      final reason = '${notReady[cylTestPlatform] ?? ''}';
      return reason.isNotEmpty ? reason : (todo.isNotEmpty ? todo : 'no API on $cylTestPlatformName');
    }
    if (!cylTestLiveToggles.contains(toggle['id'])) return 'TODO: no Dart call in this example for ${api[cylTestPlatform]}';
    return null;
  }

  Map? _toggleOf(String id) => _toggles.where((toggle) => toggle['id'] == id).firstOrNull;
  String? _reasonOf(String id) {
    final toggle = _toggleOf(id);
    return toggle == null ? 'no switch for $id' : disabledReason(toggle);
  }

  String _titleOf(String id) => '${_toggleOf(id)?['title'] ?? id}';

  /// [EN] The switches this platform cannot serve, with the reason. [CN] 本平台无法提供的开关及原因。
  List<(String, String)> get unavailable => [
        for (final toggle in _toggles)
          if (disabledReason(toggle) case final reason?) ('${toggle['title']}', reason),
      ];

  // [EN] One token for the app process: the server answers only requests that carry it. [CN] 进程内使用同一个令牌：服务只应答带它的请求。
  static final String _serverToken = () {
    final random = Random.secure();
    return List.generate(16, (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0')).join();
  }();
  bool _serverStopped = false;

  // [EN] [url] with the running server's port and the token. The first time a server left from before a hot restart is stopped: it has another
  //      token. [CN] 把运行中服务的端口与令牌填入 [url]。第一次时先停止热重启前遗留的服务：它使用另一个令牌。
  Future<String> _localUrl(String url) async {
    if (!_serverStopped) {
      await CYLLocalServer.stop();
      _serverStopped = true;
    }
    final server = await CYLLocalServer.start(token: _serverToken, exampleRoutes: true, allowedHosts: const ['api.cyl.test']);
    if (server == null) throw StateError(cylNeedsLocalServer);
    return url.replaceAll('{port}', '${server.port}').replaceAll('{token}', _serverToken);
  }

  /// [EN] Exactly [demo]'s switches on and its page's address; null, with [message] set, when it could not start. [CN] 恰好开启 [demo] 的开关并返回页面地址；无法开始时返回 null，并设置 [message]。
  Future<String?> openDemo(CYLShowcaseDemo demo) async {
    if (running != null || runningAll || demo.reason.isNotEmpty) return null;
    // [EN] Busy until the address is known: a second Open would pop a second route. [CN] 拿到地址前处于忙碌状态：第二次“打开”会多弹出一个路由。
    running = 'showcase:${demo.id}';
    notifyListeners();
    on
      ..clear()
      ..addAll(demo.switchesOn.where((id) => _reasonOf(id) == null));
    try {
      // [EN] A new proxy: a tunnel of an earlier run still reaches its address. [CN] 使用新的代理：之前运行的隧道仍通向旧地址。
      if (on.contains('hostMapping')) await CYLWebViewHttpDns.disable();
      await _apply(demo.mapping, reload: false);
      final url = demo.isLocal ? await _localUrl(demo.url) : demo.url;
      message = '';
      notifyListeners();
      return url;
    } catch (error) {
      await _showProxy();
      message = '${demo.title}: $error';
      notifyListeners();
      return null;
    } finally {
      running = null;
      notifyListeners();
    }
  }

  /// [EN] The banner's button: the compared switch the other way, then the page again. [CN] 横幅按钮：切换对比开关并重新加载页面。
  Future<void> flipDemo(CYLShowcaseDemo demo) async {
    final id = demo.compareSwitch;
    if (!on.remove(id)) on.add(id);
    try {
      await _apply(demo.mapping, reload: true);
      // [EN] These two make a new view, which loads the page; any other switch changes nothing of the view. [CN] 这两个开关会换新视图并由它加载页面；其他开关不改变视图。
      if (id != 'ajaxHook' && id != 'webViewPool') await reloadPage();
      message = '';
    } catch (error) {
      await _showProxy();
      message = '${_titleOf(id)}: $error';
    }
    notifyListeners();
  }

  CYLScenarioInfo? get selectedInfo => infos.where((info) => info.id == selected).firstOrNull;

  /// [EN] The `input` hint of the host mapping switch (the placeholder of the list page's field). [CN] 域名映射开关的 `input` 提示（列表页输入框的占位文字）。
  String get hostInputHint => '${_titleOf('hostMapping')}: ${_toggleOf('hostMapping')?['input'] ?? 'host=ip'}';

  /// [EN] What the card's field holds: what was typed, else the file's mapping or `<real IP>`. [CN] 卡片输入框的内容：已输入的，否则为文件中的映射或 `<real IP>`。
  String fieldText(CYLScenarioInfo info) => _inputs[info.id] ?? info.defaultFieldText;
  void setInput(CYLScenarioInfo info, String text) => _inputs[info.id] = text;

  /// [EN] The host mapping text a run uses: the card's own mapping field, else the list page's field. [CN] 一次运行使用的域名映射文本：卡片自己的映射输入框，否则列表页输入框。
  String _mappingFor(CYLScenarioInfo info) => info.mapping.isNotEmpty ? fieldText(info) : hostInput;

  CYLStatus statusOf(CYLScenarioInfo info) => cylStatusOf(info.kind, run: runs[info.id], manualAnswer: manualAnswers[info.id]);

  void select(String? id) {
    selected = id;
    notifyListeners();
  }

  void answerManual(CYLScenarioInfo info, bool saw) {
    manualAnswers[info.id] = saw;
    notifyListeners();
  }

  Future<void> _apply(String mapping, {required bool reload}) async {
    await setView(ajaxHook: on.contains('ajaxHook'), webViewPool: on.contains('webViewPool'), reload: reload);
    if (on.contains('hostMapping')) {
      // [EN] false: this web view has no proxy override, nothing would go through the proxy. [CN] false：该 WebView 不支持代理覆盖，请求不会经过代理。
      if (!await CYLWebViewHttpDns.enable(cylHostMappings(mapping) ?? const {})) throw StateError('host mapping: no proxy override in this web view');
    } else {
      await CYLWebViewHttpDns.disable();
    }
  }

  /// [EN] After a proxy call failed: the switch shows what the proxy is. [CN] 代理调用失败后：开关显示代理的实际状态。
  Future<void> _showProxy() async {
    if (!await CYLWebViewHttpDns.isEnabled()) on.remove('hostMapping');
  }

  String _effect(String id) => switch (id) {
        'ajaxHook' || 'webViewPool' => 'the Browser view is made again and reloads',
        'hostMapping' => 'holds from the next load',
        _ => '',
      };

  Future<void> toggle(Map toggle) async {
    final id = '${toggle['id']}';
    if (disabledReason(toggle) != null || running != null) return;
    if (id == 'eventLog') {
      final want = !events.isOn;
      message = '${toggle['title']}: ${want ? 'on' : 'off'}';
      await events.set(want);
      notifyListeners();
      return;
    }
    final want = !on.contains(id);
    if (id == 'hostMapping' && want && cylHostMappings(hostInput) == null) {
      message = '${toggle['title']}: type host=ip pairs, separated by commas';
      notifyListeners();
      return;
    }
    if (want) {
      on.add(id);
    } else {
      on.remove(id);
    }
    message = '${toggle['title']}: ${want ? 'on' : 'off'}, ${_effect(id)}';
    notifyListeners();
    try {
      await _apply(hostInput, reload: true);
    } catch (error) {
      await _showProxy();
      message = '${toggle['title']}: $error';
      notifyListeners();
    }
  }

  /// [EN] Runs [info] once: exactly its `runWith` switches on, except [off] (the Compare button turns one off; those this platform
  ///      cannot serve stay off, not faked), then about:blank, the page, and every probe. Null, with [message] set, when it could not start.
  /// [CN] 运行 [info] 一次：恰好开启其 `runWith` 开关，但 [off] 除外（“对比”按钮关闭其中一个；本平台无法提供的开关保持关闭，不伪造），
  ///      然后 about:blank、页面、每项检查。无法开始时返回 null，并设置 [message]。
  Future<CYLPanelRun?> _execute(CYLScenarioInfo info, {String? off}) async {
    final text = fieldText(info);
    if ((info.hasField && text.contains(cylRealIpPlaceholder)) || cylRefusesUrlIp(info.url, text)) {
      message = 'Type the real IP in the field first (replace $cylRealIpPlaceholder)';
      return null;
    }
    var url = info.url;
    if (url.contains(cylRealIpPlaceholder)) url = cylUrlWithIp(url, text);
    final wanted = {for (final id in info.on) if (id != off && _reasonOf(id) == null) id};
    final mapping = _mappingFor(info);
    final refused = cylMappingRefusal(info.mapping, wanted.contains('hostMapping'), mapping);
    if (refused != null) {
      message = refused;
      return null;
    }
    if (wanted.contains('hostMapping') && cylHostMappings(mapping) == null) {
      message = '${_titleOf('hostMapping')}: type host=ip pairs, separated by commas';
      return null;
    }
    on
      ..clear()
      ..addAll(wanted);
    final previousFallback = await CYLWebViewHttpDns.fallbackToSystemDns;
    try {
      // [EN] The case's system-DNS setting holds for this run only (Android: `fallbackToSystemDns`); the previous value comes back (review of #63). [CN] 用例的系统 DNS 设置只在本次运行有效（Android：`fallbackToSystemDns`）；之后恢复之前的值（#63 评审）。
      await CYLWebViewHttpDns.setFallbackToSystemDns(info.fallbackToSystemDns ?? true);
      try {
        // [EN] A run with a host mapping starts from a new proxy: a tunnel the last run left open still reaches its address.
        // [CN] 带主机映射的运行使用新的代理：上一次运行遗留的隧道仍通向其旧地址。
        if (wanted.contains('hostMapping')) await CYLWebViewHttpDns.disable();
        await _apply(mapping, reload: false);
        if (url.contains('{port}')) url = await _localUrl(url);
      } catch (error) {
        // [EN] The proxy or the local server did not start: the card did not run. A failed first row would pass an expectLoadFail card.
        // [CN] 代理或本地服务未能启动：卡片没有运行。失败的首行会让 expectLoadFail 卡片通过。
        await _showProxy();
        message = '$error';
        return null;
      }
      return await _runPage(info, url.contains('://') ? url : '$cylExampleSharedRoot$url');
    } catch (error) {
      return cylPanelRun(expectLoadFail: info.expectLoadFail, loaded: false, loadError: '$error', probes: _unreadProbes(info), loadErrorContains: info.loadErrorContains);
    } finally {
      await CYLWebViewHttpDns.setFallbackToSystemDns(previousFallback);
    }
  }

  List<CYLPanelRow> _unreadProbes(CYLScenarioInfo info) => [
        for (final probe in info.probes) CYLPanelRow('${probe['id']}', cylProbeLabel('${probe['id']}'), false, '', skipped: probe['where'] != 'page'),
      ];

  Future<CYLPanelRun> _runPage(CYLScenarioInfo info, String url) async {
    // [EN] about:blank first: the end of the previous page (or its late events) is over before the target loads, so a stale event
    //      cannot end this run. [CN] 先加载 about:blank：上一个页面（及其迟到的事件）在目标加载前已结束，因此过期事件不会结束本次运行。
    await load('about:blank', const Duration(seconds: cylBlankLimitSeconds));
    final error = await load(url, const Duration(seconds: cylLimitSeconds));
    if (error != null) return cylPanelRun(expectLoadFail: info.expectLoadFail, loaded: false, loadError: error, probes: _unreadProbes(info), timedOut: error == cylTimeoutText, loadErrorContains: info.loadErrorContains);
    // [EN] A second for scripts that build the page after the load event. [CN] 留一秒给 load 事件之后才构建页面的脚本。
    await Future<void>.delayed(Duration(milliseconds: info.probes.isEmpty ? 300 : 1000));
    if (info.expectLoadFail || info.probes.isEmpty) return cylPanelRun(expectLoadFail: info.expectLoadFail, loaded: true);
    final rows = <CYLPanelRow>[];
    // [EN] One limit for all probes: a lost render process never answers, and the panel must get free again. [CN] 所有检查共用一个时限：渲染进程丢失后永远不会应答，面板必须恢复可用。
    var timedOut = false;
    final expired = Completer<String?>();
    final timer = Timer(const Duration(seconds: cylProbeLimitSeconds), () {
      timedOut = true;
      expired.complete(null);
    });
    try {
      Future<CYLPanelRow> ask(Map probe) async {
        final id = '${probe['id']}';
        if (probe['where'] != 'page') {
          // [EN] A native probe reads the app's cookie store; the Flutter wrapper has no call for it. [CN] 原生检查读取 App 的 cookie 存储；Flutter 封装没有对应调用。
          return CYLPanelRow(id, cylProbeLabel(id), false, 'native probe, not read here', skipped: true);
        }
        final raw = timedOut ? null : await Future.any([evaluate('${probe['js']}'), expired.future]);
        if (timedOut) return CYLPanelRow(id, cylProbeLabel(id), false, 'timed out');
        Object? actual = raw;
        try {
          if (raw != null) actual = jsonDecode(raw);
        } on FormatException {
          actual = raw;
        }
        final expect = probe['expect'] as Map? ?? const {};
        return CYLPanelRow(id, cylProbeLabel(id), cylProbePasses('${expect['op']}', actual, expect['value']), cylShorten(raw));
      }

      final probes = info.probes.toList();
      for (final probe in probes) {
        rows.add(await ask(probe));
      }
      // [EN] A probe asked right after the load can be early: failed ones are asked again, within the same limit. [CN] 刚加载完就执行的检查可能过早：失败的在同一时限内再次执行。
      for (var again = 0; again < cylAskAgainTimes && !timedOut && rows.any((row) => !row.ok && !row.skipped); again++) {
        await Future.any([Future<void>.delayed(cylAskAgainDelay), expired.future]);
        for (var i = 0; i < probes.length && !timedOut; i++) {
          if (rows[i].ok || rows[i].skipped) continue;
          final row = await ask(probes[i]);
          // [EN] A row that already has an answer keeps it when the time runs out. [CN] 时限到达时，已有应答的行保留原应答。
          if (!timedOut) rows[i] = row;
        }
      }
    } finally {
      timer.cancel();
    }
    return cylPanelRun(expectLoadFail: false, loaded: true, probes: rows);
  }

  /// [EN] A card that could not start keeps no older status: it would read as the result of this run.
  /// [CN] 未能启动的卡片不保留旧状态：否则会被当成本次结果。
  void _notRun(CYLScenarioInfo info) {
    outcomes.remove(info.id);
    runs.remove(info.id);
  }

  /// [EN] Run once, as declared. [CN] 按声明运行一次。
  Future<void> _runOnce(CYLScenarioInfo info) async {
    final run = await _execute(info);
    if (run == null) return _notRun(info);
    outcomes[info.id] = cylSingle(run, info.expectLoadFail);
    runs[info.id] = run;
  }

  /// [EN] Run as declared, then with the key switch off; the switches are put back as declared afterwards.
  /// [CN] 先按声明运行，再关闭关键开关运行；之后把开关恢复为声明的状态。
  Future<void> _runCompare(CYLScenarioInfo info) async {
    final key = info.compareSwitch;
    if (key == null) return;
    final onRun = await _execute(info);
    if (onRun == null) return _notRun(info);
    final offRun = await _execute(info, off: key);
    if (offRun == null) {
      _notRun(info);
    } else {
      outcomes[info.id] = cylCompare(onRun, offRun);
      runs[info.id] = onRun;
    }
    on
      ..clear()
      ..addAll({for (final id in info.on) if (_reasonOf(id) == null) id});
    try {
      await _apply(_mappingFor(info), reload: false);
    } catch (error) {
      await _showProxy();
      message = '$error';
    }
  }

  Future<void> _guard(String id, String start, Future<void> Function() body) async {
    if (running != null || runningAll) return;
    running = id;
    message = start;
    notifyListeners();
    try {
      await body();
    } finally {
      running = null;
      if (message.startsWith('Running')) message = '';
      notifyListeners();
    }
  }

  /// [EN] The Run button. [CN] “Run”按钮。
  Future<void> run(CYLScenarioInfo info) async {
    if (!info.automated) return;
    await _guard(info.id, 'Running ${info.title}...', () => _runOnce(info));
  }

  /// [EN] Why Compare ON vs OFF cannot run on this platform (its key switch is unavailable); null when it can.
  /// [CN] 为何本平台无法“对比”（其关键开关不可用）；可以时为 null。
  String? compareBlock(CYLScenarioInfo info) {
    final key = info.compareSwitch;
    final reason = key == null ? null : _reasonOf(key);
    return reason == null ? null : 'Compare needs ${_titleOf(key!)}, not available on $cylTestPlatformName: $reason';
  }

  /// [EN] The Compare ON vs OFF button. [CN] “Compare ON vs OFF”按钮。
  Future<void> compare(CYLScenarioInfo info) async {
    if (!info.automated || info.compareSwitch == null || compareBlock(info) != null) return;
    await _guard(info.id, 'Running ${info.title} with the switch ON, then OFF...', () => _runCompare(info));
  }

  /// [EN] Runs every automated card that needs no real IP, one after the other; each step of a card is time-limited, so the queue always ends.
  /// [CN] 依次运行所有可自动运行且不需要真实 IP 的卡片；每张卡片的每一步都有时限，因此队列一定会结束。
  Future<void> runAll() async {
    if (running != null || runningAll) return;
    runningAll = true;
    final queue = cylRunAll(infos);
    try {
      final notRun = <String>[];
      for (var i = 0; i < queue.length; i++) {
        running = queue[i].id;
        message = 'Running ${i + 1} of ${queue.length}: ${queue[i].title}';
        notifyListeners();
        await _runOnce(queue[i]);
        if (runs[queue[i].id] == null) notRun.add('\nNot run: ${queue[i].title}: $message');
      }
      message = 'Run all finished: ${queue.length - notRun.length} scenarios run${notRun.join()}';
    } finally {
      running = null;
      runningAll = false;
      notifyListeners();
    }
  }

  /// [EN] The switches of the list page and of a detail ([ids] limits it to the switches a scenario uses).
  /// [CN] 列表页与详情页的开关（[ids] 限定为场景所用的开关）。
  List<Map> shownToggles([Set<String>? ids]) => [for (final toggle in _toggles) if (ids == null || ids.contains(toggle['id'])) toggle];

  /// [EN] The tags of the switches. In a detail [declared] is the scenario's own state (read only); otherwise it is the live state.
  /// [CN] 开关标签。详情页中 [declared] 是场景声明的状态（只读）；否则为实时状态。
  CYLExampleTagSection switchSection(String title, {Set<String>? ids, Set<String>? declared}) => CYLExampleTagSection(title, [
        for (final toggle in shownToggles(ids))
          if (disabledReason(toggle) case final reason?)
            CYLExampleTag('${toggle['title']}', subtitle: reason, enabled: false)
          else
            CYLExampleTag('${toggle['title']}',
                subtitle: '${toggle['subtitle']}',
                image: (declared ?? on).contains(toggle['id']) || (toggle['id'] == 'eventLog' && events.isOn) ? 'cyl_check_passed' : 'cyl_check_failed'),
      ]);
}

const Color _green = Color(0xFF34C759);
const Color _red = Color(0xFFFF3B30);
const Color _gray = Color(0xFF8E8E93);

TextStyle _style(BuildContext context, {double size = 15, FontWeight weight = FontWeight.w400, bool dim = false}) {
  final base = cylExampleIsDark(context) ? const Color(0xFFFFFFFF) : const Color(0xFF000000);
  return TextStyle(color: dim ? base.withValues(alpha: 0.6) : base, fontSize: size, fontWeight: weight, decoration: TextDecoration.none);
}

/// [EN] The status of a card: one CVCM tag, as in the Android and React Native panels (rule 16: a state is a tag, never a chip of
///      my own). It takes no touches, so a tap on it opens the card like a tap anywhere else on it.
/// [CN] 卡片状态：一个 CVCM 标签，与 Android、React Native 面板相同（规则 16：状态就是标签，不自己画 chip）。它不接收触摸，
///      点在标签上与点在卡片其他位置一样打开卡片。
class _StatusTag extends StatelessWidget {
  const _StatusTag(this.status);
  final CYLStatus status;

  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: CYLExampleTagListView(
          sizesToContent: true,
          configuration: cylExampleTagList([CYLExampleTagSection('', [CYLExampleTag(cylStatusTitle(status))])]),
        ),
      );
}

class _Button extends StatelessWidget {
  const _Button(this.label, this.onTap, {this.enabled = true, this.primary = true});
  final String label;
  final VoidCallback onTap;
  final bool enabled;
  final bool primary;

  @override
  Widget build(BuildContext context) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: enabled ? onTap : null,
        child: Opacity(
          opacity: enabled ? 1 : 0.4,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
            decoration: BoxDecoration(color: const Color(0xFF0A84FF), borderRadius: BorderRadius.circular(10)),
            child: Text(label, style: TextStyle(color: const Color(0xFFFFFFFF), fontSize: 15, fontWeight: primary ? FontWeight.w700 : FontWeight.w400, decoration: TextDecoration.none)),
          ),
        ),
      );
}

Color _cardColor(BuildContext context) => cylExampleIsDark(context) ? const Color(0xFF2C2C2E) : const Color(0xFFFFFFFF);

/// [EN] The Test panel v2 (docs/Example-Test-Panel.md, "Panel v2"), aligned with the Android panel (PR #61): a summary strip and
///      the cards in three groups; a tap on a card opens its detail (what happens, what you should see, what it proves, its
///      switches, Run and Compare ON vs OFF). The host mapping's input is CYLSearch's `CYLSearchBarView` (rule 15); the
///      switches are the example's tag list.
/// [CN] 测试面板 v2（docs/Example-Test-Panel.md「Panel v2」），与 Android 面板（PR #61）对齐：顶部汇总条与分三组的卡片；点击卡片进入详情
///      （发生什么、应看到什么、证明什么、所用开关、Run 与 Compare ON vs OFF）。域名映射输入框为 CYLSearch 的 `CYLSearchBarView`
///      （规则 15）；开关为示例的标签列表。
class CYLExampleTestPanel extends StatelessWidget {
  const CYLExampleTestPanel({super.key, required this.model, required this.onClose, this.onOpenDemo});

  /// [EN] Shows a Showcase demo in the Browser tab, under its banner. [CN] 在 Browser 页横幅下方显示展示示例。
  final void Function(String url, CYLShowcaseDemo demo)? onOpenDemo;

  final CYLExampleTestModel model;
  final VoidCallback onClose;

  Widget _header(BuildContext context, String title, String action, VoidCallback onTap) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Row(children: [
          Expanded(child: Text(title, maxLines: 1, style: _style(context, size: 20, weight: FontWeight.w600))),
          GestureDetector(behavior: HitTestBehavior.opaque, onTap: onTap, child: Text(action, style: _style(context, size: 17))),
        ]),
      );

  Widget _message(BuildContext context) => model.message.isEmpty
      ? const SizedBox.shrink()
      : Padding(padding: const EdgeInsets.fromLTRB(16, 6, 16, 2), child: Text(model.message, style: _style(context, size: 12)));

  Widget _label(BuildContext context, String text, {double top = 14, bool dim = true, double size = 13}) =>
      Padding(padding: EdgeInsets.fromLTRB(16, top, 16, 2), child: Text(text, style: _style(context, size: size, weight: dim ? FontWeight.w600 : FontWeight.w400, dim: dim)));

  Widget _searchField(CYLScenarioInfo? info) => SizedBox(
        key: ValueKey(info?.id ?? 'list'),
        height: CYLSearchNavigationBar.standardHeight,
        child: CYLSearchBarView(
          preset: CYLSearchBarPreset.navigationField,
          embedsInNavigationBar: true,
          placeholder: info == null ? model.hostInputHint : 'host=ip',
          text: info == null ? model.hostInput : model.fieldText(info),
          onTextChanged: (text) => info == null ? model.hostInput = text : model.setInput(info, text),
        ),
      );

  Widget _summary(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        child: Row(children: [
          Expanded(child: Text(cylSummaryLine(model.infos.map(model.statusOf)), style: _style(context, size: 14, weight: FontWeight.w700))),
          _Button('Run all automated', model.runAll, enabled: model.running == null && !model.runningAll),
        ]),
      );

  Widget _card(BuildContext context, CYLScenarioInfo info) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => model.select(info.id),
        child: Container(
          margin: const EdgeInsets.fromLTRB(16, 0, 16, 10),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: _cardColor(context), borderRadius: BorderRadius.circular(12)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(info.title, style: _style(context, size: 15, weight: FontWeight.w700)),
            const SizedBox(height: 4),
            Text(info.summary, maxLines: 3, overflow: TextOverflow.ellipsis, style: _style(context, size: 13, dim: true)),
            const SizedBox(height: 4),
            _StatusTag(model.statusOf(info)),
          ]),
        ),
      );

  Widget _demo(BuildContext context, CYLShowcaseDemo demo) => Container(
        key: ValueKey('showcase-${demo.id}'),
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 10),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: _cardColor(context), borderRadius: BorderRadius.circular(12)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(demo.title, style: _style(context, size: 15, weight: FontWeight.w700)),
          Text(cylShowcaseWhere(demo, model.languageCode), style: _style(context, size: 12, dim: true)),
          Text(demo.promise, style: _style(context, size: 13)),
          if (demo.switchIds.isNotEmpty)
            CYLExampleTagListView(
              sizesToContent: true,
              configuration: cylExampleTagList([model.switchSection('', ids: demo.switchIds.toSet(), declared: demo.switchesOn.toSet())]),
            ),
          Text(cylShowcaseCompareLine(demo, model.languageCode), style: _style(context, size: 12, dim: true)),
          const SizedBox(height: 6),
          if (demo.reason.isNotEmpty)
            Text('Cannot run here: ${demo.reason}', style: _style(context, size: 12, dim: true))
          else
            _Button('Open demo', () async {
              final url = await model.openDemo(demo);
              if (url != null) onOpenDemo?.call(url, demo);
            }, enabled: model.running == null && !model.runningAll),
        ]),
      );

  Widget _list(BuildContext context) {
    final unavailable = model.unavailable;
    return Column(children: [
      _header(context, '${(model.data['topRightButton'] as Map?)?['title'] ?? 'Test'}', 'Close', onClose),
      _message(context),
      Expanded(
        // [EN] Lazy: only the cards on screen create the native view of their status tag. [CN] 惰性构建：只有屏幕上的卡片创建状态标签的原生视图。
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            _summary(context),
            _label(context, 'Showcase (${model.demos.length})', top: 16, dim: false, size: 15),
            for (final demo in model.demos) _demo(context, demo),
            for (final group in CYLGroup.values) ...[
              _label(context, '${cylGroupTitle(group)} (${model.infos.where((info) => info.group == group).length})', top: 16, dim: false, size: 15),
              for (final info in model.infos.where((info) => info.group == group)) _card(context, info),
            ],
            _label(context, 'Switches', top: 16, dim: false, size: 15),
            CYLExampleTagListView(
              sizesToContent: true,
              configuration: cylExampleTagList([model.switchSection('Switches')]),
              onTap: (tap) => model.toggle(model.shownToggles()[tap.item]),
            ),
            if (model.events.lines.isNotEmpty)
              CYLExampleTagListView(
                sizesToContent: true,
                configuration: cylExampleTagList([CYLExampleTagSection('', [for (final line in model.events.lines) CYLExampleTag(line)])]),
              ),
            _searchField(null),
            if (unavailable.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                child: Text('Not available on $cylTestPlatformName:\n${[for (final (title, reason) in unavailable) '- $title: $reason'].join('\n')}', style: _style(context, size: 12, dim: true)),
              ),
          ],
        ),
      ),
    ]);
  }

  Widget _block(BuildContext context, String title, String text) => text.trim().isEmpty
      ? const SizedBox.shrink()
      : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _label(context, title),
          Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: Text(text, style: _style(context))),
        ]);

  Widget _checklist(BuildContext context, String title, String text) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _label(context, title),
        for (final sentence in cylSentences(text))
          Padding(padding: const EdgeInsets.fromLTRB(16, 2, 16, 2), child: Text('☐  $sentence', style: _style(context))),
      ]);

  Widget _note(BuildContext context, String text, {bool bold = false}) =>
      Padding(padding: const EdgeInsets.fromLTRB(16, 14, 16, 0), child: Text(text, style: _style(context, size: 13, weight: bold ? FontWeight.w600 : FontWeight.w400, dim: true)));

  Widget _outcome(BuildContext context, CYLPanelOutcome outcome) {
    Widget column(String header, CYLPanelRun run) => Expanded(
          child: Container(
            margin: const EdgeInsets.only(right: 6),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(color: _cardColor(context), borderRadius: BorderRadius.circular(12)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('$header  ${run.score}', style: _style(context, size: 14, weight: FontWeight.w700)),
              for (final row in run.rows)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    SizedBox(
                      width: 22,
                      child: Text(row.skipped ? '-' : (row.ok ? '✓' : '✗'),
                          style: TextStyle(color: row.skipped ? _gray : (row.ok ? _green : _red), fontSize: 16, fontWeight: FontWeight.w700, decoration: TextDecoration.none)),
                    ),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(row.label, style: _style(context, size: 13)),
                        if (row.value.isNotEmpty) Text(row.value, maxLines: 2, overflow: TextOverflow.ellipsis, style: _style(context, size: 11, dim: true)),
                      ]),
                    ),
                  ]),
                ),
            ]),
          ),
        );
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 10, 24),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(outcome.summary, style: TextStyle(color: outcome.good == null ? null : (outcome.good! ? _green : _red), fontSize: 16, fontWeight: FontWeight.w700, decoration: TextDecoration.none)),
        const SizedBox(height: 10),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [for (final (header, run) in outcome.columns) column(header, run)]),
      ]),
    );
  }

  /// [EN] The scenario's own switches, read only (a tap does nothing), as Android shows them. [CN] 场景自己的开关，只读（点击无效），同 Android。
  List<Widget> _switches(BuildContext context, CYLScenarioInfo info) {
    final usedAll = {...info.on, if (info.compareSwitch != null) info.compareSwitch!};
    final toggles = model.shownToggles(usedAll);
    final used = {for (final toggle in toggles) if (model.disabledReason(toggle) == null) '${toggle['id']}'};
    final missing = [for (final toggle in toggles) if (model.disabledReason(toggle) != null) '${toggle['title']}'];
    return [
      _note(context, 'Switches it uses (on = ticked)', bold: true),
      if (used.isEmpty)
        Padding(padding: const EdgeInsets.fromLTRB(16, 4, 16, 0), child: Text('None: every switch is off for this scenario.', style: _style(context, size: 14)))
      else
        CYLExampleTagListView(
          sizesToContent: true,
          configuration: cylExampleTagList([model.switchSection('', ids: used, declared: info.on)]),
        ),
      if (missing.isNotEmpty)
        Padding(padding: const EdgeInsets.fromLTRB(16, 4, 16, 0), child: Text('Not available on $cylTestPlatformName: ${missing.join(', ')}', style: _style(context, size: 12, dim: true))),
      if (info.compareSwitch case final id?)
        Padding(padding: const EdgeInsets.fromLTRB(16, 4, 16, 0), child: Text('Compare turns off: ${model._titleOf(id)}', style: _style(context, size: 13, dim: true))),
    ];
  }

  Widget _detail(BuildContext context, CYLScenarioInfo info) {
    final children = <Widget>[
      Padding(padding: const EdgeInsets.fromLTRB(16, 4, 16, 0), child: Text(info.title, style: _style(context, size: 18, weight: FontWeight.w700))),
      Padding(padding: const EdgeInsets.fromLTRB(16, 4, 16, 0), child: _StatusTag(model.statusOf(info))),
    ];
    if (info.kind == CYLKind.manual) {
      // [EN] A manual case is a checklist: do this, then look for that. [CN] 手动用例是清单：先做这些，再看那些。
      children
        ..add(_checklist(context, 'Do', info.situation))
        ..add(_checklist(context, 'You should see', info.expect))
        ..add(_block(context, 'What it proves', info.proves));
    } else {
      children
        ..add(_block(context, 'What happens', info.situation))
        ..add(_block(context, 'What you should see', info.expect))
        ..add(_block(context, 'What it proves', info.proves));
    }
    if (info.automatedBy case final test?) {
      children.add(_note(context, 'Checked by the JVM test $test, not on the phone: nothing to run here.', bold: true));
    } else if (info.kind == CYLKind.notPorted) {
      children.add(_note(context, 'Not ported: there is nothing to run on this platform.', bold: true));
    } else if (info.kind == CYLKind.manual) {
      children.add(Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
        child: Row(children: [
          Expanded(child: _Button('I saw it', () => model.answerManual(info, true))),
          const SizedBox(width: 8),
          Expanded(child: _Button('I did not', () => model.answerManual(info, false), primary: false)),
        ]),
      ));
    } else if (info.kind == CYLKind.todo || info.kind == CYLKind.unavailable) {
      children.add(_note(context, 'Cannot run yet: ${info.reason}'));
    } else {
      final block = model.compareBlock(info);
      final idle = model.running == null && !model.runningAll;
      children
        ..addAll(_switches(context, info))
        ..addAll([
          if (info.hasField) ...[
            _label(context, info.mapping.isNotEmpty ? 'Host mapping (host=ip)' : 'IP for the URL'),
            Padding(padding: const EdgeInsets.only(top: 2), child: _searchField(info)),
          ],
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
            child: Row(children: [
              Expanded(child: _Button('Run', () => model.run(info), enabled: idle, primary: info.compareSwitch == null)),
              if (info.compareSwitch != null) ...[
                const SizedBox(width: 8),
                Expanded(flex: 2, child: _Button('Compare ON vs OFF', () => model.compare(info), enabled: idle && block == null)),
              ],
            ]),
          ),
          if (block != null) _note(context, block),
          if (model.outcomes[info.id] case final outcome?) _outcome(context, outcome),
        ]);
    }
    return Column(children: [
      Align(
        alignment: Alignment.centerLeft,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => model.select(null),
          child: Padding(padding: const EdgeInsets.fromLTRB(16, 10, 16, 4), child: Text('< Back', style: _style(context, size: 17))),
        ),
      ),
      _message(context),
      Expanded(
        child: SingleChildScrollView(
          padding: const EdgeInsets.only(bottom: 24),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
        ),
      ),
    ]);
  }

  @override
  Widget build(BuildContext context) => ColoredBox(
        color: cylExamplePageColor(context),
        child: SafeArea(
          child: ListenableBuilder(
            listenable: model,
            builder: (context, _) => switch (model.selectedInfo) {
              final info? => _detail(context, info),
              _ => _list(context),
            },
          ),
        ),
      );
}

/// [EN] The banner above a running demo: what to look at, and for a compared demo the state of the switch and the button that flips it.
/// [CN] 示例运行时上方的横幅：看什么；对比示例还显示开关状态和切换按钮。
class CYLExampleShowcaseBanner extends StatelessWidget {
  const CYLExampleShowcaseBanner({super.key, required this.demo, required this.model, required this.onHide});
  final CYLShowcaseDemo demo;
  final CYLExampleTestModel model;
  final VoidCallback onHide;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: model,
        builder: (context, _) {
          final on = model.on.contains(demo.compareSwitch);
          return Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            color: _cardColor(context),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('What to look at', style: _style(context, size: 14, weight: FontWeight.w700)),
              Text(demo.caption, style: _style(context, size: 13)),
              if (demo.sequential) Text(cylShowcaseStateLine(model._titleOf(demo.compareSwitch), on, model.languageCode), style: _style(context, size: 13)),
              if (model.message.isNotEmpty) Text(model.message, style: _style(context, size: 12)),
              const SizedBox(height: 6),
              Row(children: [
                if (demo.sequential) ...[
                  _Button(cylShowcaseFlipLabel(on, model.languageCode), () => model.flipDemo(demo)),
                  const SizedBox(width: 8),
                ],
                _Button('Hide', onHide, primary: false),
              ]),
            ]),
          );
        },
      );
}
