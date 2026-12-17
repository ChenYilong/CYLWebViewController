// [EN] The pure logic of the Test panel v2 (docs/Example-Test-Panel.md, "Panel v2"): status model, locale pick, verdict
//      wording and the ON vs OFF comparison. No Flutter import, so a plain Dart test runs it.
// [CN] 测试面板 v2 的纯逻辑（docs/Example-Test-Panel.md「Panel v2」）：状态模型、语言选择、结论措辞与开/关对照。
//      不引用 Flutter，普通 Dart 测试即可运行。

/// [EN] The chip of a scenario card. [CN] 场景卡片上的状态标签。
enum CYLStatus { notRun, passed, failed, manual, notPorted, notAvailable }

/// [EN] The chip text. [CN] 标签文字。
String cylStatusLabel(CYLStatus status) => switch (status) {
      CYLStatus.notRun => 'Not run',
      CYLStatus.passed => 'Passed',
      CYLStatus.failed => 'Failed',
      CYLStatus.manual => 'Manual',
      CYLStatus.notPorted => 'Not ported',
      CYLStatus.notAvailable => 'Not available here',
    };

/// [EN] The reason shown with a scenario that needs the Android local web server. [CN] 需要 Android 本地服务的场景所显示的原因。
const String cylNeedsLocalServer = 'needs the local web server, TODO for this platform';

/// [EN] A text of the data file: a plain string, or `{en, cn}` picked by [languageCode] (`zh` takes cn), falling back to en.
/// [CN] 数据文件中的文字：普通字符串，或按 [languageCode] 选取的 `{en, cn}`（`zh` 取 cn），缺失时退回 en。
String cylPickText(Object? value, String languageCode) {
  if (value == null) return '';
  if (value is Map) {
    final preferred = languageCode == 'zh' ? value['cn'] : value['en'];
    return '${preferred ?? value['en'] ?? value['cn'] ?? ''}';
  }
  return '$value';
}

/// [EN] How a scenario is handled. [CN] 场景的处理方式。
enum CYLKind { automated, manual, notPorted, unavailable }

/// [EN] One card of the panel, read from `scenarios`, `dnsPollutionCases` or `localServerScenarios`.
/// [CN] 面板上的一张卡片，读自 `scenarios`、`dnsPollutionCases` 或 `localServerScenarios`。
class CYLScenarioInfo {
  const CYLScenarioInfo({
    required this.id,
    required this.title,
    required this.why,
    required this.situation,
    required this.expect,
    required this.proves,
    required this.url,
    required this.kind,
    required this.on,
    required this.keySwitch,
    required this.mapping,
    required this.mappingHint,
    required this.reason,
    required this.probes,
    required this.isDns,
  });

  final String id;
  final String title;

  /// [EN] The one plain sentence on the card. [CN] 卡片上的一句话说明。
  final String why;
  final String situation;
  final String expect;
  final String proves;
  final String url;
  final CYLKind kind;

  /// [EN] The switches that are on as declared. [CN] 按声明开启的开关。
  final Set<String> on;

  /// [EN] `hostMapping` for DNS cases, `ajaxHook` for the others. [CN] DNS 用例为 `hostMapping`，其余为 `ajaxHook`。
  final String keySwitch;
  final Map<String, String> mapping;
  final String mappingHint;

  /// [EN] Why it cannot run here or is not ported; empty otherwise. [CN] 无法在此运行或未移植的原因，否则为空。
  final String reason;
  final List<Map> probes;
  final bool isDns;

  /// [EN] `host=ip` of the mapping, `<real IP>` left in for the user. [CN] 映射的 `host=ip` 文本，`<real IP>` 留给用户填写。
  String get mappingText => mapping.entries.map((e) => '${e.key}=${e.value}').join(', ');
}

/// [EN] What a DNS case without probes must show, by its id: whether the page opens. The wording of its `expect` says the
///      same ("The page does NOT open", "A certificate error", "cannot find the server"). [CN] 没有探针的 DNS 用例按 id 对应的结果：页面是否打开，与其 `expect` 文字一致。
const Map<String, bool> cylDnsPageOpens = {
  'dnsBaseline': true,
  'dnsPollutedLoopback': false,
  'dnsCorrectIp': true,
  'dnsBadIpFallsBack': true,
  'dnsIpInUrl': false,
  'dnsNxdomainHijack': false,
};

/// [EN] All cards of the data file, in order: scenarios, DNS cases, local server scenarios. [CN] 数据文件中的全部卡片，按序：场景、DNS 用例、本地服务场景。
List<CYLScenarioInfo> cylScenarioInfos(Map data, String languageCode) {
  String t(Object? v) => cylPickText(v, languageCode);
  List<Map> list(String key) => (data[key] as List? ?? const []).whereType<Map>().toList();
  final result = <CYLScenarioInfo>[];
  for (final s in list('scenarios')) {
    final probes = (s['probes'] as List? ?? const []).whereType<Map>().toList();
    final todo = s['status'] == 'todo';
    final kind = todo
        ? CYLKind.notPorted
        : probes.isEmpty
            ? CYLKind.unavailable
            : CYLKind.automated;
    result.add(CYLScenarioInfo(
      id: '${s['id']}',
      title: t(s['title']),
      why: t(s['why']),
      situation: t(s['why']),
      expect: probes.isEmpty ? t(s['verified']) : probes.map((p) => '${p['id']}: ${t(p['why'])}').join('\n'),
      proves: t(s['verified']),
      url: '${s['url']}',
      kind: kind,
      on: {for (final id in s['runWith'] as List? ?? const []) '$id'},
      keySwitch: 'ajaxHook',
      mapping: const {},
      mappingHint: '',
      reason: todo ? t(s['verified']) : (kind == CYLKind.unavailable ? cylNeedsLocalServer : ''),
      probes: probes,
      isDns: false,
    ));
  }
  for (final c in list('dnsPollutionCases')) {
    final url = '${c['url']}';
    final local = url.contains('{port}') || c['needs'] != null;
    final kind = c['notPorted'] == true
        ? CYLKind.notPorted
        : c['manual'] == true
            ? CYLKind.manual
            : local
                ? CYLKind.unavailable
                : CYLKind.automated;
    final switches = (c['switches'] as Map? ?? const {});
    result.add(CYLScenarioInfo(
      id: '${c['id']}',
      title: t(c['title']),
      why: t(c['situation']),
      situation: t(c['situation']),
      expect: t(c['expect']),
      proves: t(c['proves']),
      url: url,
      kind: kind,
      on: {for (final e in switches.entries) if (e.value == true) '${e.key}'},
      keySwitch: 'hostMapping',
      mapping: {for (final e in (c['mapping'] as Map? ?? const {}).entries) '${e.key}': '${e.value}'},
      mappingHint: t(c['mappingHint']),
      reason: kind == CYLKind.unavailable ? cylNeedsLocalServer : (kind == CYLKind.notPorted ? 'not ported to this platform' : ''),
      probes: const [],
      isDns: true,
    ));
  }
  for (final s in list('localServerScenarios')) {
    result.add(CYLScenarioInfo(
      id: '${s['id']}',
      title: t(s['title']),
      why: t(s['why'] ?? s['situation']),
      situation: t(s['situation'] ?? s['why']),
      expect: t(s['expect']),
      proves: t(s['proves']),
      url: '${s['url'] ?? ''}',
      kind: CYLKind.unavailable,
      on: {for (final id in s['runWith'] as List? ?? const []) '$id'},
      keySwitch: 'ajaxHook',
      mapping: const {},
      mappingHint: '',
      reason: cylNeedsLocalServer,
      probes: const [],
      isDns: false,
    ));
  }
  return result;
}

/// [EN] A probe's outcome in one run. A [skipped] probe (a native one) is shown but not counted.
/// [CN] 一次运行中探针的结果。[skipped]（原生探针）会显示但不计数。
class CYLProbeOutcome {
  const CYLProbeOutcome(this.id, {required this.passed, this.actual, this.skipped = false});

  final String id;
  final bool passed;
  final Object? actual;
  final bool skipped;
}

/// [EN] One run of a scenario. [error] is set when it could not run (for example the input is missing).
/// [CN] 场景的一次运行。[error] 非空表示无法运行（例如缺少输入）。
class CYLRunResult {
  const CYLRunResult(this.probes, {this.error});

  final List<CYLProbeOutcome> probes;
  final String? error;

  List<CYLProbeOutcome> get counted => [for (final p in probes) if (!p.skipped) p];
  int get ok => counted.where((p) => p.passed).length;
  int get total => counted.length;
  bool get passed => error == null && total > 0 && ok == total;
}

/// [EN] A plain-word label of a probe from its id (camelCase split) and the value found. [CN] 由探针 id（驼峰拆词）与实际值得到的通俗标签。
String cylProbeLabel(String id, Object? actual) {
  final words = id.replaceAllMapped(RegExp(r'([a-z0-9])([A-Z])'), (m) => '${m[1]} ${m[2]}').toLowerCase();
  final text = '$actual';
  final shown = text.length > 40 ? '${text.substring(0, 40)}...' : text;
  return actual == null ? words : '$words: found $shown';
}

/// [EN] The verdict line of one run. [CN] 一次运行的结论行。
String cylVerdict(CYLRunResult result) {
  if (result.error != null) return 'Could not run: ${result.error}';
  if (result.total == 0) return 'No probe ran';
  return result.passed ? 'Passed ${result.ok}/${result.total}' : 'Failed ${result.ok}/${result.total}';
}

/// [EN] The ON vs OFF summary, for example `ON 8/8, OFF 3/8: the switch matters (changed: form, fields)`, or
///      `same result: this switch does not matter here`. [CN] 开/关对照结论。
String cylCompareSummary(CYLRunResult on, CYLRunResult off) {
  final offById = {for (final p in off.counted) p.id: p.passed};
  final changed = [for (final p in on.counted) if (offById[p.id] != p.passed) p.id];
  if (changed.isEmpty && on.total == off.total) return 'same result: this switch does not matter here';
  final counts = 'ON ${on.ok}/${on.total}, OFF ${off.ok}/${off.total}';
  return '$counts: the switch matters${changed.isEmpty ? '' : ' (changed: ${changed.join(', ')})'}';
}

/// [EN] The chip of a card from its kind, its last run and the manual answer. [CN] 由类型、最近一次运行与人工回答得到的卡片标签。
CYLStatus cylStatusOf(CYLKind kind, {CYLRunResult? run, bool? manualAnswer}) => switch (kind) {
      CYLKind.notPorted => CYLStatus.notPorted,
      CYLKind.unavailable => CYLStatus.notAvailable,
      CYLKind.manual => manualAnswer == null ? CYLStatus.manual : (manualAnswer ? CYLStatus.passed : CYLStatus.failed),
      CYLKind.automated => run == null || run.error != null ? CYLStatus.notRun : (run.passed ? CYLStatus.passed : CYLStatus.failed),
    };

/// [EN] The summary strip counts. [CN] 顶部汇总条的计数。
({int passed, int failed, int notRun}) cylCounts(Iterable<CYLStatus> statuses) => (
      passed: statuses.where((s) => s == CYLStatus.passed).length,
      failed: statuses.where((s) => s == CYLStatus.failed).length,
      notRun: statuses.where((s) => s == CYLStatus.notRun || s == CYLStatus.manual).length,
    );

/// [EN] Whether a mapping text still holds the `<real IP>` placeholder. [CN] 映射文本中是否仍有 `<real IP>` 占位符。
bool cylNeedsRealIp(String text) => text.contains('<');
