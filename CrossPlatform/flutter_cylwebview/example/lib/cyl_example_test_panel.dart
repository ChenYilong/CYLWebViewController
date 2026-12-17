import 'dart:async';
import 'dart:convert';

import 'package:cyl_collection_view_classify_menu/cyl_collection_view_classify_menu.dart';
import 'package:cyl_search_view_controller/cyl_search_view_controller.dart';
import 'package:cyl_web_view_controller/cyl_web_view_controller.dart';
import 'package:flutter/widgets.dart';

import 'cyl_example_data.dart';
import 'cyl_example_pages.dart';

/// [EN] The platform key of Example-Shared/catalog/cyl_webview_scenarios.json. [CN] cyl_webview_scenarios.json 中本平台的键。
const String cylTestPlatform = 'flutter';

/// [EN] The switches this example has a Dart call for (docs/Example-Test-Panel.md): `enableAjaxHook` and `useWebViewPool`
///      are creation parameters of [CYLWebView], so a change makes a new view; `hostMapping` is [CYLWebViewHttpDns].
///      A switch of the data file that is not here is shown disabled, whatever its `api` says.
/// [CN] 本示例有 Dart 调用可用的开关（docs/Example-Test-Panel.md）：`enableAjaxHook` 与 `useWebViewPool` 是 [CYLWebView] 的创建参数，
///      变化会生成新的视图；`hostMapping` 对应 [CYLWebViewHttpDns]。数据文件中不在此列的开关一律显示为不可用，不论其 `api` 写了什么。
const Set<String> cylTestLiveToggles = {'ajaxHook', 'webViewPool', 'hostMapping'};

/// [EN] Whether a probe's [actual] value meets `expect` (operators equals, contains, greaterThan, containsAll).
/// [CN] 探针的实际值 [actual] 是否满足期望（运算符 equals、contains、greaterThan、containsAll）。
bool cylProbePasses(String op, Object? actual, Object? expected) => switch (op) {
      'equals' => actual == expected,
      'contains' => '$actual'.contains('$expected'),
      'greaterThan' => actual is num && expected is num && actual > expected,
      'containsAll' => actual is List && expected is List && expected.every(actual.contains),
      _ => false,
    };

/// [EN] "host=ip" pairs separated by comma, semicolon or space, as the host mapping's input holds them.
/// [CN] 以逗号、分号或空格分隔的 “host=ip” 对，即域名映射开关的输入内容。
Map<String, String> cylParseHostMappings(String text) => {
      for (final pair in text.split(RegExp(r'[,;\s]+')))
        if (pair.split('=') case [final host, final ip] when host.isNotEmpty && ip.isNotEmpty) host: ip,
    };

/// [EN] The state of the Test panel: the switches, the host mapping input and the result of the last scenario. The Browser
///      tab gives it the three things it cannot do itself: [setView] (a new view for new creation parameters), [load] (load
///      a page and wait for the end) and [evaluate] (the page's JavaScript).
/// [CN] 测试面板的状态：开关、域名映射输入与最近一次场景的结果。Browser 页提供它自己做不到的三件事：[setView]（创建参数变化时换新视图）、
///      [load]（加载页面并等待结束）与 [evaluate]（在页面中执行 JavaScript）。
class CYLExampleTestModel extends ChangeNotifier {
  CYLExampleTestModel({
    required this.data,
    required this.setView,
    required this.load,
    required this.evaluate,
    required bool ajaxHook,
    required bool webViewPool,
  }) : on = {if (ajaxHook) 'ajaxHook', if (webViewPool) 'webViewPool'};

  final Map<String, Object?> data;
  final Future<void> Function({required bool ajaxHook, required bool webViewPool, required bool reload}) setView;
  final Future<bool> Function(String url) load;
  final Future<String?> Function(String script) evaluate;

  /// [EN] The switches that are on. [CN] 已开启的开关。
  final Set<String> on;
  String hostInput = '';
  String? _running;
  String _resultTitle = '';
  List<CYLExampleTag> _results = const [];

  List<Map> get _toggles => (data['toggles'] as List? ?? const []).whereType<Map>().toList();
  List<Map> get _scenarios => (data['scenarios'] as List? ?? const []).whereType<Map>().toList();

  /// [EN] Why a switch is disabled on this platform; null when it works. [CN] 开关在本平台不可用的原因；可用时为 null。
  String? disabledReason(Map toggle) {
    if (toggle['status'] == 'todo') return '${toggle['todo']}';
    final api = toggle['api'] as Map? ?? const {};
    final notReady = toggle['notReady'] as Map? ?? const {};
    if (api[cylTestPlatform] == null) return '${notReady[cylTestPlatform] ?? 'not available on Flutter'}';
    if (!cylTestLiveToggles.contains(toggle['id'])) return 'TODO: no Dart call in this example for ${api[cylTestPlatform]}';
    return null;
  }

  Future<void> _apply({required bool reload}) async {
    await setView(ajaxHook: on.contains('ajaxHook'), webViewPool: on.contains('webViewPool'), reload: reload);
    if (on.contains('hostMapping')) {
      await CYLWebViewHttpDns.enable(cylParseHostMappings(hostInput));
    } else {
      await CYLWebViewHttpDns.disable();
    }
  }

  Future<void> toggle(Map toggle) async {
    final id = '${toggle['id']}';
    if (disabledReason(toggle) != null || _running != null) return;
    if (!on.remove(id)) on.add(id);
    notifyListeners();
    await _apply(reload: true);
  }

  /// [EN] Runs a scenario: exactly its `runWith` switches on (those this platform cannot serve are listed, not faked), the
  ///      page loaded, then every probe evaluated. [CN] 运行场景：恰好打开其 `runWith` 开关（本平台无法提供的开关会列出，不伪造），加载页面，再逐项执行探针。
  Future<void> run(Map scenario) async {
    if (_running != null || scenario['status'] == 'todo') return;
    final runWith = [for (final id in scenario['runWith'] as List? ?? const []) '$id'];
    final live = {for (final toggle in _toggles) if (disabledReason(toggle) == null) '${toggle['id']}'};
    _running = '${scenario['id']}';
    _resultTitle = '${scenario['title']}: running';
    _results = const [];
    notifyListeners();
    on
      ..clear()
      ..addAll(runWith.where(live.contains));
    final tags = <CYLExampleTag>[
      for (final id in runWith.where((id) => !live.contains(id)))
        CYLExampleTag('not applied: $id',
            subtitle: '${(_toggles.firstWhere((toggle) => toggle['id'] == id, orElse: () => const {})['notReady'] as Map?)?[cylTestPlatform] ?? 'not available on Flutter'}'),
    ];
    var passed = 0;
    var total = 0;
    try {
      await _apply(reload: false);
      final url = '${scenario['url']}';
      if (!await load(url.contains('://') ? url : '$cylExampleSharedRoot$url')) {
        tags.add(const CYLExampleTag('page load', subtitle: 'the page did not finish loading', image: 'cyl_check_failed'));
        total++;
      } else {
        for (final probe in (scenario['probes'] as List? ?? const []).whereType<Map>()) {
          final tag = probe['where'] == 'page'
              ? await _probe(probe)
              : CYLExampleTag('${probe['id']}',
                  subtitle: 'skipped: a native probe (${probe['read']}); the Flutter wrapper has no cookie store call');
          tags.add(tag);
          if (tag.image != null) total++;
          if (tag.image == 'cyl_check_passed') passed++;
        }
      }
      _resultTitle = '${scenario['title']}: $passed of $total passed';
    } catch (error) {
      _resultTitle = '${scenario['title']}: error';
      tags.add(CYLExampleTag('error', subtitle: '$error', image: 'cyl_check_failed'));
    }
    _results = tags;
    _running = null;
    notifyListeners();
  }

  Future<CYLExampleTag> _probe(Map probe) async {
    final expect = probe['expect'] as Map? ?? const {};
    final raw = await evaluate('${probe['js']}');
    Object? actual = raw;
    try {
      if (raw != null) actual = jsonDecode(raw);
    } on FormatException {
      actual = raw;
    }
    final passed = cylProbePasses('${expect['op']}', actual, expect['value']);
    return CYLExampleTag('${probe['id']}',
        subtitle: 'got $actual; expected ${expect['op']} ${expect['value']}', image: passed ? 'cyl_check_passed' : 'cyl_check_failed');
  }

  /// [EN] The panel's tag list: Switches, Scenarios and the last result. [CN] 面板的标签列表：开关、场景与最近一次的结果。
  List<CYLExampleTagSection> get sections => [
        CYLExampleTagSection('Switches', [
          for (final toggle in _toggles)
            if (disabledReason(toggle) case final reason?)
              CYLExampleTag('${toggle['title']}', subtitle: 'disabled: $reason', enabled: false)
            else
              CYLExampleTag('${toggle['title']}',
                  subtitle: '${on.contains(toggle['id']) ? 'on' : 'off'}: ${toggle['subtitle']}',
                  image: on.contains(toggle['id']) ? 'cyl_check_passed' : 'cyl_check_failed'),
        ]),
        CYLExampleTagSection('Scenarios', [
          for (final scenario in _scenarios)
            CYLExampleTag('${scenario['title']}',
                subtitle: scenario['status'] == 'todo' ? 'disabled: ${scenario['verified']}' : '${scenario['why']} (runs with ${(scenario['runWith'] as List?)?.join(', ')})',
                enabled: scenario['status'] != 'todo' && _running == null),
        ]),
        CYLExampleTagSection(_resultTitle, _results),
      ];

  /// [EN] The switch or scenario a tap on the list hit. [CN] 点击命中的开关或场景。
  Future<void> tapped(CylTagTap tap) {
    final shown = cylShownSections(sections);
    final title = shown[tap.section].title;
    if (title == 'Switches') return toggle(_toggles[tap.item]);
    if (title == 'Scenarios') return run(_scenarios[tap.item]);
    return Future.value();
  }
}

/// [EN] The Test panel (docs/Example-Test-Panel.md): the host mapping's input (CYLSearch's `CYLSearchBarView`, rule 15),
///      then one tag list with the switches, the scenarios and the result of the last run. A tap on a switch flips it, a tap
///      on a scenario runs it in the Browser tab.
/// [CN] 测试面板（docs/Example-Test-Panel.md）：域名映射的输入框（CYLSearch 的 `CYLSearchBarView`，规则 15），其下是一个标签列表，
///      含开关、场景与最近一次运行的结果。点击开关即翻转，点击场景即在 Browser 页运行。
class CYLExampleTestPanel extends StatelessWidget {
  const CYLExampleTestPanel({super.key, required this.model, required this.onClose});

  final CYLExampleTestModel model;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final color = cylExampleIsDark(context) ? const Color(0xFFFFFFFF) : const Color(0xFF000000);
    return ColoredBox(
      color: cylExamplePageColor(context),
      child: SafeArea(
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: Row(children: [
              Expanded(child: Text('${(model.data['topRightButton'] as Map?)?['title'] ?? 'Test'}', style: TextStyle(color: color, fontSize: 20, fontWeight: FontWeight.w600, decoration: TextDecoration.none))),
              GestureDetector(
                onTap: onClose,
                child: Text('Close', style: TextStyle(color: color, fontSize: 17, decoration: TextDecoration.none)),
              ),
            ]),
          ),
          SizedBox(
            height: CYLSearchNavigationBar.standardHeight,
            child: CYLSearchBarView(
              preset: CYLSearchBarPreset.navigationField,
              embedsInNavigationBar: true,
              placeholder: 'HTTPDNS host=ip, comma separated',
              text: model.hostInput,
              onTextChanged: (text) => model.hostInput = text,
            ),
          ),
          Expanded(
            child: ListenableBuilder(
              listenable: model,
              builder: (context, _) => CYLExampleTagListView(configuration: cylExampleTagList(model.sections), onTap: model.tapped),
            ),
          ),
        ]),
      ),
    );
  }
}
