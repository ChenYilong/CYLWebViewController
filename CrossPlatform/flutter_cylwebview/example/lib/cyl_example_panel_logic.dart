// [EN] The pure logic of the Test panel v2 (docs/Example-Test-Panel.md, "Panel v2"), aligned with the Android reference
//      (`CYLExamplePanelModel.kt`, PR #61): status model, locale pick, cards of the shared file, verdict wording, the ON vs OFF
//      comparison and the Run all queue. No Flutter import, so a plain Dart test runs it.
// [CN] 测试面板 v2 的纯逻辑（docs/Example-Test-Panel.md「Panel v2」），与 Android 参考实现（`CYLExamplePanelModel.kt`，PR #61）对齐：
//      状态模型、语言选择、共用文件的卡片、结论措辞、开/关对照与“全部运行”队列。不引用 Flutter，普通 Dart 测试即可运行。

/// [EN] The tag of a scenario card. [notAvailable] is Flutter's own (a case that needs the local web server); the rest is Android's.
/// [CN] 场景卡片上的状态标签。[notAvailable] 是 Flutter 独有的（需要本地服务的用例）；其余与 Android 相同。
enum CYLStatus { notRun, passed, failed, manual, notPorted, notAvailable }

/// [EN] The plain label (Android: `CYLPanelStatus.label`). [CN] 纯文字标签（Android：`CYLPanelStatus.label`）。
String cylStatusLabel(CYLStatus status) => switch (status) {
      CYLStatus.notRun => 'Not run',
      CYLStatus.passed => 'Passed',
      CYLStatus.failed => 'Failed',
      CYLStatus.manual => 'Manual',
      CYLStatus.notPorted => 'Not ported',
      CYLStatus.notAvailable => 'Not available here',
    };

/// [EN] The text of the tag: Passed and Failed carry the tick or the cross, as on Android. [CN] 标签文字：通过与失败带对勾或叉号，同 Android。
String cylStatusTitle(CYLStatus status) => switch (status) {
      CYLStatus.passed => '✓ Passed',
      CYLStatus.failed => '✗ Failed',
      _ => cylStatusLabel(status),
    };

/// [EN] The reason of a card that needs the local web server, where there is none (not Android). [CN] 需要本地 Web 服务、而当前平台没有（非 Android）时卡片的原因。
const String cylNeedsLocalServer = 'needs the local web server, which the package has on Android only';

/// [EN] Why the self-check page cannot run here. [CN] 自检页面在此不能运行的原因。
const String cylSelfCheckNeedsRoutes = 'its 23 cases need routes the built-in local server does not have (/beacon, /form, /r302, /setc)';

/// [EN] The placeholder the file leaves for the person's real IP. [CN] 数据文件中留给使用者填写真实 IP 的占位符。
const String cylRealIpPlaceholder = '<real IP>';

/// [EN] A text of the data file: a plain string, or `{en, cn}` picked by [languageCode] (`zh` takes cn, anything else en);
///      a blank one falls back to the other. [CN] 数据文件中的文字：普通字符串，或按 [languageCode] 选取的 `{en, cn}`
///      （`zh` 取 cn，其他取 en）；为空则退回另一种。
String cylPickText(Object? value, String languageCode) {
  if (value == null) return '';
  if (value is Map) {
    final en = '${value['en'] ?? ''}';
    final cn = '${value['cn'] ?? ''}';
    final first = languageCode == 'zh' ? cn : en;
    return first.trim().isEmpty ? (languageCode == 'zh' ? en : cn) : first;
  }
  return '$value';
}

/// [EN] The first sentence, the one line a card shows. [CN] 第一句，卡片上显示的那一行。
String cylFirstSentence(String text) {
  final end = RegExp(r'[。！？]|[.!?](\s|$)').firstMatch(text);
  final sentence = (end == null ? text : text.substring(0, end.start + 1)).trim();
  return sentence.isEmpty ? sentence : sentence[0].toUpperCase() + sentence.substring(1);
}

/// [EN] Sentences of a text, one per line of a checklist. [CN] 把文字拆成句子，清单每行一句。
List<String> cylSentences(String text) =>
    [for (final part in text.split(RegExp(r'(?<=[。！？])|(?<=[.!?])\s+'))) if (part.trim().isNotEmpty) part.trim()];

/// [EN] How a scenario is handled. [todo]: the file marks it `todo`; [covered]: a test elsewhere covers it (`automated` of the
///      file); [unavailable]: needs the Android local web server (Flutter only). [CN] 场景的处理方式。
enum CYLKind { automated, manual, notPorted, unavailable, todo, covered }

/// [EN] The three lists of the shared file, as Android groups them. [CN] 共用文件的三个列表，分组同 Android。
enum CYLGroup { realPage, localServer, dnsPollution }

/// [EN] The heading of a group (same as Android). [CN] 分组标题（同 Android）。
String cylGroupTitle(CYLGroup group) => switch (group) {
      CYLGroup.realPage => 'Real pages',
      CYLGroup.localServer => "Local server (the app's own web server, offline)",
      CYLGroup.dnsPollution => 'DNS pollution cases',
    };

/// [EN] One card of the panel, read from `scenarios`, `localServerScenarios` or `dnsPollutionCases`.
/// [CN] 面板上的一张卡片，读自 `scenarios`、`localServerScenarios` 或 `dnsPollutionCases`。
class CYLScenarioInfo {
  const CYLScenarioInfo({
    required this.id,
    required this.group,
    required this.title,
    required this.summary,
    required this.situation,
    required this.expect,
    required this.proves,
    required this.url,
    required this.kind,
    required this.on,
    required this.fileCompareSwitch,
    required this.mapping,
    required this.reason,
    required this.probes,
    required this.expectLoadFail,
    this.loadErrorContains,
    this.fallbackToSystemDns,
    this.automatedBy,
  });

  final String id;
  final CYLGroup group;
  final String title;

  /// [EN] The first sentence of [situation], the one line on the card. [CN] [situation] 的第一句，卡片上的那一行。
  final String summary;
  final String situation;
  final String expect;
  final String proves;
  final String url;
  final CYLKind kind;

  /// [EN] The switches that are on as declared (`runWith`, or the `true` ones of `switches`). [CN] 按声明开启的开关。
  final Set<String> on;

  /// [EN] `compareSwitch` of the file; null when absent. [CN] 文件中的 `compareSwitch`；没有则为 null。
  final String? fileCompareSwitch;
  final Map<String, String> mapping;

  /// [EN] Why it cannot run yet or here (todo, not available); empty otherwise. [CN] 暂无法运行或无法在此运行的原因，否则为空。
  final String reason;
  final List<Map> probes;

  /// [EN] The page must NOT load for the scenario to pass. [CN] 页面“没有加载”才算通过。
  final bool expectLoadFail;

  /// [EN] The text the expected failure has on this platform; null: any failure passes. [CN] 期望的失败在本平台的文字；null 表示任何失败都通过。
  final String? loadErrorContains;

  /// [EN] `fallbackToSystemDns` of a DNS case: set before the run (true when null), the app's previous value put back after it.
  /// [CN] DNS 用例的 `fallbackToSystemDns`：运行前设置（null 时为 true），运行后恢复 App 之前的值。
  final bool? fallbackToSystemDns;

  /// [EN] The test that covers a case that cannot show itself on a page (`automated` of the file). [CN] 覆盖该用例的测试（文件的 `automated`）。
  final String? automatedBy;

  /// [EN] The switch the Compare button turns off: the file's `compareSwitch` if the scenario runs with it, else `hostMapping`
  ///      when it brings its own mapping, else `ajaxHook`; null: nothing to compare (Android: `compareSwitch`).
  /// [CN] “对比”按钮关闭的开关：场景开启的文件 `compareSwitch`；否则自带映射时为 `hostMapping`，再否则 `ajaxHook`；null 表示无可对比。
  String? get compareSwitch {
    final declared = fileCompareSwitch;
    if (declared != null && on.contains(declared)) return declared;
    if (on.contains('hostMapping') && mapping.isNotEmpty) return 'hostMapping';
    if (on.contains('ajaxHook')) return 'ajaxHook';
    return null;
  }

  /// [EN] The real IP of the person's network is needed (`<real IP>` in the mapping or the url). [CN] 需要使用者自己网络的真实 IP。
  bool get needsRealIp => url.contains(cylRealIpPlaceholder) || mapping.values.any((ip) => ip.contains(cylRealIpPlaceholder));

  /// [EN] A field is shown: a mapping to edit, or the IP of the url. [CN] 显示输入框：可编辑的映射，或 URL 中的 IP。
  bool get hasField => mapping.isNotEmpty || url.contains(cylRealIpPlaceholder);

  /// [EN] A button can run it on its own. [CN] 可由按钮自行运行。
  bool get automated => kind == CYLKind.automated;

  /// [EN] `host=ip` of the mapping, `<real IP>` left in for the user. [CN] 映射的 `host=ip` 文本，`<real IP>` 留给用户填写。
  String get mappingText => mapping.entries.map((e) => '${e.key}=${e.value}').join(',');

  /// [EN] What the field holds before the person types: the file's mapping, else `<real IP>` for a url that needs it.
  /// [CN] 使用者输入之前输入框的内容：文件中的映射，否则（URL 需要时）为 `<real IP>`。
  String get defaultFieldText => mapping.isNotEmpty ? mappingText : (url.contains(cylRealIpPlaceholder) ? cylRealIpPlaceholder : '');
}

// [EN] As on Android (`pathUrl`): the port and the token of the running server replace the two marks. [CN] 与 Android（`pathUrl`）一致：运行中服务的端口与令牌替换两个占位符。
String _localPathUrl(String path) => 'http://127.0.0.1:{port}$path${path.contains('?') ? '&' : '?'}token={token}';

/// [EN] All cards of the data file, in the order of Android's groups: scenarios, local server scenarios, DNS cases.
/// [CN] 数据文件中的全部卡片，按 Android 的分组顺序：场景、本地服务场景、DNS 用例。
/// [EN] [localServer]: the platform has `CYLLocalServer`. A `localServerScenarios` card with a `path` is loaded from it, with the token.
/// [CN] [localServer]：本平台有 `CYLLocalServer`。带 `path` 的 `localServerScenarios` 卡片从它加载，并带令牌。
List<CYLScenarioInfo> cylScenarioInfos(Map data, String languageCode, {bool localServer = true}) {
  String t(Object? v) => cylPickText(v, languageCode);
  List<Map> list(String key) => (data[key] as List? ?? const []).whereType<Map>().toList();
  Set<String> switchesOn(Map s) => {
        for (final id in s['runWith'] as List? ?? const []) '$id',
        for (final e in (s['switches'] as Map? ?? const {}).entries)
          if (e.value == true) '${e.key}',
      };
  CYLScenarioInfo build(Map s, CYLGroup group, {String? url, List<Map>? probes, CYLKind? forced, String reason = ''}) {
    final situation = t(s['situation']).trim().isEmpty ? t(s['why']) : t(s['situation']);
    final mapping = {for (final e in (s['mapping'] as Map? ?? const {}).entries) '${e.key}': '${e.value}'};
    final theUrl = url ?? '${s['url'] ?? ''}';
    final automatedBy = '${s['automated'] ?? ''}'.isEmpty ? null : '${s['automated']}';
    final needsServer = theUrl.contains('{port}') || s['needs'] != null || group == CYLGroup.localServer;
    final kind = forced ??
        (theUrl == 'web/checks.html'
            ? CYLKind.unavailable
            : s['notPorted'] == true
            ? CYLKind.notPorted
            : s['manual'] == true
                ? CYLKind.manual
                : automatedBy != null
                    ? CYLKind.covered
                    : s['status'] == 'todo'
                        ? CYLKind.todo
                        : needsServer && !localServer
                            ? CYLKind.unavailable
                            : CYLKind.automated);
    return CYLScenarioInfo(
      id: '${s['id']}',
      group: group,
      title: t(s['title']),
      summary: cylFirstSentence(situation),
      situation: situation,
      expect: t(s['expect']),
      proves: t(s['proves']),
      url: theUrl,
      kind: kind,
      on: switchesOn(s),
      fileCompareSwitch: '${s['compareSwitch'] ?? ''}'.isEmpty ? null : '${s['compareSwitch']}',
      mapping: mapping,
      reason: theUrl == 'web/checks.html' ? cylSelfCheckNeedsRoutes : kind == CYLKind.unavailable ? cylNeedsLocalServer : (kind == CYLKind.todo ? ('${s['verified'] ?? ''}'.isEmpty ? 'TODO' : t(s['verified'])) : reason),
      probes: probes ?? (s['probes'] as List? ?? const []).whereType<Map>().toList(),
      expectLoadFail: s['expectLoadFail'] == true,
      // [EN] The texts are Android WebView's. [CN] 这些文字来自 Android WebView。
      loadErrorContains: localServer && s['loadErrorContains'] is String ? s['loadErrorContains'] as String : null,
      fallbackToSystemDns: s['fallbackToSystemDns'] is bool ? s['fallbackToSystemDns'] as bool : null,
      automatedBy: automatedBy,
    );
  }

  return [
    for (final s in list('scenarios')) build(s, CYLGroup.realPage),
    for (final s in list('localServerScenarios')) build(s, CYLGroup.localServer, url: s['url'] != null ? '${s['url']}' : _localPathUrl('${s['path'] ?? ''}')),
    for (final s in list('dnsPollutionCases')) build(s, CYLGroup.dnsPollution),
  ];
}

/// [EN] A plain-word label of a probe id: `csrfToken` becomes "CSRF token", `httpOnlyHidden` "HTTP only hidden" (Android: `probeLabel`).
/// [CN] 检查项 id 的白话名称：`csrfToken` 变成 “CSRF token”（Android：`probeLabel`）。
String cylProbeLabel(String id) {
  const words = {'csrf': 'CSRF', 'https': 'HTTPS', 'http': 'HTTP', 'url': 'URL', 'dns': 'DNS', 'xhr': 'XHR', 'sso': 'SSO', 'id': 'ID', 'ip': 'IP', 'js': 'JS', 'sid': 'sid'};
  final split = id.replaceAllMapped(RegExp(r'([a-z0-9])([A-Z])'), (m) => '${m[1]} ${m[2]}').split(' ').where((w) => w.isNotEmpty);
  final text = split.map((w) => words[w.toLowerCase()] ?? '${w[0].toLowerCase()}${w.substring(1)}').join(' ');
  return text.isEmpty ? text : text[0].toUpperCase() + text.substring(1);
}

/// [EN] One line of a result: a check, its plain-words label, whether it holds and the value found. A [skipped] row (a native
///      probe Flutter cannot read) is shown but not counted. [CN] 结果中的一行：检查项、白话名称、是否成立、找到的值。
///      [skipped]（Flutter 无法读取的原生检查）会显示但不计数。
class CYLPanelRow {
  const CYLPanelRow(this.id, this.label, this.ok, this.value, {this.skipped = false});

  final String id;
  final String label;
  final bool ok;
  final String value;
  final bool skipped;
}

/// [EN] The outcome of one run: one row per check, the first row is the load itself. [CN] 一次运行的结果：每项检查一行，第一行是加载本身。
class CYLPanelRun {
  const CYLPanelRun(this.rows, {this.timedOut = false, this.otherError = false});

  /// [EN] A card that expects a failure got one with another text. [CN] 期望失败的卡片得到了另一种文字的失败。
  final bool otherError;

  final List<CYLPanelRow> rows;

  /// [EN] The page neither finished nor failed in [cylLimitSeconds] s: its own result, never a pass (Android: `timedOut`). [CN] 页面在 [cylLimitSeconds] 秒内既没有结束也没有失败：单独的结果，绝不算通过（Android：`timedOut`）。
  final bool timedOut;

  List<CYLPanelRow> get counted => [for (final row in rows) if (!row.skipped) row];
  int get passedCount => counted.where((row) => row.ok).length;
  bool get passed => counted.every((row) => row.ok);
  String get score => '$passedCount/${counted.length}';
}

/// [EN] Result shown to the person: a summary line, whether it is good news (null: neutral) and one column per run.
/// [CN] 展示给使用者的结果：一行总结、是否是好消息（null 为中性）、每次运行一列。
class CYLPanelOutcome {
  const CYLPanelOutcome(this.summary, this.good, this.columns);

  final String summary;
  final bool? good;
  final List<(String, CYLPanelRun)> columns;
}

/// [EN] Seconds a run may take before it counts as timed out, and the error text of the load wait for it. [CN] 一次运行超过多少秒算超时，以及加载等待为此返回的错误文字。
const int cylLimitSeconds = 30;
/// [EN] Whether the end (finished or failed) of the page at [stateUrl] ends the wait for the load of [loadingUrl]: while `about:blank` is awaited only its own
///      end counts, and while a page is awaited the (late) end of `about:blank` does not. A late end of an earlier real page cannot be told apart by the address;
///      the panel protects against it by loading `about:blank` first and waiting for its end (review of #53; Android: `blankFirst`, `pageFinished`).
/// [CN] 位于 [stateUrl] 的页面结束（完成或失败）是否结束对 [loadingUrl] 加载的等待：等待 `about:blank` 时只认它自己的结束，等待页面时（迟到的）`about:blank` 结束不算。
///      更早真实页面的迟到结束仅凭地址分不出；面板先加载 `about:blank` 并等待其结束来防范（#53 评审；Android：`blankFirst`、`pageFinished`）。
bool cylEndBelongsToLoad(String? stateUrl, String? loadingUrl) => (stateUrl == 'about:blank') == (loadingUrl == 'about:blank');

/// [EN] The limits of `about:blank` before a run and of all probes of one run. [CN] 运行前 `about:blank` 的时限，以及一次运行全部检查的时限。
const int cylBlankLimitSeconds = 5;
const int cylProbeLimitSeconds = 10;

const String cylTimeoutText = 'did not finish loading in 30 s';

/// [EN] Builds the rows of a run (Android: `CYLPanelLogic.run`). [loaded] false means the page did not load ([loadError] says why);
///      the checks cannot run then and count as failed. With [expectLoadFail] the scenario passes only when the page did NOT load.
/// [CN] 生成一次运行的各行。[loaded] 为 false 表示页面未加载（原因见 [loadError]）；此时检查无法运行，计为失败。
///      有 [expectLoadFail] 时，只有页面“没有加载”才算通过。
///      [timedOut]: neither loaded nor refused in [cylLimitSeconds] s, its own result and never a pass, not even with [expectLoadFail] ("timed out" is not "refused").
///      [timedOut]：在 [cylLimitSeconds] 秒内既没有加载也没有被拒绝，是单独的结果，绝不算通过，即使有 [expectLoadFail]（“超时”不等于“被拒绝”）。
CYLPanelRun cylPanelRun({required bool expectLoadFail, required bool loaded, String? loadError, List<CYLPanelRow> probes = const [], bool timedOut = false, String? loadErrorContains}) {
  if (timedOut) {
    return CYLPanelRun([
      const CYLPanelRow('load', 'Page ended within $cylLimitSeconds s', false, 'timed out: neither loaded nor refused'),
      if (!expectLoadFail) for (final probe in probes) CYLPanelRow(probe.id, probe.label, false, 'page did not load', skipped: probe.skipped),
    ], timedOut: true);
  }
  final first = expectLoadFail
      ? CYLPanelRow('load', 'Page did not load: expected', !loaded && (loadErrorContains == null || (loadError ?? '').contains(loadErrorContains)), loaded ? 'it loaded' : loadError ?? 'did not load')
      : CYLPanelRow('load', 'Page loads', loaded, loaded ? 'loaded' : loadError ?? 'did not load');
  return CYLPanelRun([
    first,
    if (!expectLoadFail)
      for (final probe in probes) loaded ? probe : CYLPanelRow(probe.id, probe.label, false, 'page did not load', skipped: probe.skipped),
  ], otherError: expectLoadFail && !loaded && !first.ok);
}

String _names(List<CYLPanelRow> rows) => rows.take(4).map((row) => row.label.toLowerCase()).join(', ') + (rows.length > 4 ? ', ...' : '');

/// [EN] The summary of a single run (Android: `single`). [CN] 单次运行的总结。
CYLPanelOutcome cylSingle(CYLPanelRun run, bool expectLoadFail) {
  final text = run.timedOut
      ? 'Timed out after $cylLimitSeconds s: the page neither loaded nor was refused, so this is not a pass'
      : expectLoadFail && run.passed
      ? 'Page did not load: expected'
      : expectLoadFail && run.otherError
          ? 'Page did not load, but not with the error this scenario expects'
          : expectLoadFail
          ? 'Page loaded, but this scenario expects it not to load'
          : run.passed
              ? '${run.score} checks passed'
              : '${run.score} checks passed, failed: ${_names([for (final row in run.counted) if (!row.ok) row])}';
  return CYLPanelOutcome(text, run.passed, [('Result', run)]);
}

/// [EN] ON versus OFF: which checks changed, and whether the switch matters here (Android: `compare`).
/// [CN] 开启与关闭的对比：哪些检查变了，这个开关在这里是否重要。
CYLPanelOutcome cylCompare(CYLPanelRun on, CYLPanelRun off) {
  final offOk = {for (final row in off.rows) row.id: row.ok};
  final changed = [for (final row in on.rows) if (offOk[row.id] != row.ok) row];
  final text = changed.isEmpty
      ? 'Same result (ON ${on.score}, OFF ${off.score}): this switch does not matter here'
      : 'ON ${on.score}, OFF ${off.score}: the switch matters (changed: ${_names(changed)})';
  return CYLPanelOutcome(text, on.passed, [('ON', on), ('OFF', off)]);
}

/// [EN] The status after a run: Passed when the declared (ON) run passed. [CN] 运行后的状态：按声明（开启）运行通过则为 Passed。
CYLStatus cylStatusOfRun(CYLPanelRun declared) => declared.passed ? CYLStatus.passed : CYLStatus.failed;

/// [EN] The tag of a card before any run, from its kind (Android: `status0`). [CN] 卡片运行之前的标签（Android：`status0`）。
CYLStatus cylStatus0(CYLKind kind) => switch (kind) {
      CYLKind.notPorted => CYLStatus.notPorted,
      CYLKind.manual => CYLStatus.manual,
      CYLKind.unavailable => CYLStatus.notAvailable,
      _ => CYLStatus.notRun,
    };

/// [EN] The tag of a card from its kind, its last declared run and the manual answer. [CN] 由类型、最近一次按声明的运行与人工回答得到的卡片标签。
CYLStatus cylStatusOf(CYLKind kind, {CYLPanelRun? run, bool? manualAnswer}) {
  if (kind == CYLKind.manual && manualAnswer != null) return manualAnswer ? CYLStatus.passed : CYLStatus.failed;
  if (kind == CYLKind.automated && run != null) return cylStatusOfRun(run);
  return cylStatus0(kind);
}

/// [EN] The summary strip, for example `Passed 1   Failed 1   Not run 3` (Manual and Not ported are not counted, as on Android).
/// [CN] 顶部汇总条，例如 `Passed 1   Failed 1   Not run 3`（手动与未移植不计，同 Android）。
String cylSummaryLine(Iterable<CYLStatus> statuses) {
  int count(CYLStatus status) => statuses.where((s) => s == status).length;
  return 'Passed ${count(CYLStatus.passed)}   Failed ${count(CYLStatus.failed)}   Not run ${count(CYLStatus.notRun)}';
}

/// [EN] What "Run all automated" runs, in order: automated, and no real IP needed. [CN] “全部自动运行”按顺序运行的场景：可自动运行且不需要真实 IP。
List<CYLScenarioInfo> cylRunAll(List<CYLScenarioInfo> infos) => [for (final info in infos) if (info.automated && !info.needsRealIp) info];

/// [EN] [text] without blanks around it and without one pair of brackets. [CN] 去掉首尾空白与一对方括号后的 [text]。
String cylBareIp(String text) {
  final bare = text.trim();
  // [EN] Only an IPv6 address is written in brackets. [CN] 只有 IPv6 地址用方括号书写。
  return bare.startsWith('[') && bare.endsWith(']') && bare.contains(':') ? bare.substring(1, bare.length - 1) : bare;
}

/// [EN] True for an IPv4 or IPv6 address written out, as on Android; no name is looked up. [CN] 文本是写出的 IPv4 或 IPv6 地址时为 true（与 Android 一致）；不做域名解析。
bool cylIsIpLiteral(String text) {
  if (!text.contains(':')) {
    final parts = text.split('.');
    // [EN] No leading zero: `010` reads as 8. [CN] 不允许前导零：`010` 会被读成 8。
    return parts.length == 4 && parts.every((part) => RegExp(r'^(0|[1-9][0-9]{0,2})$').hasMatch(part) && int.parse(part) <= 255);
  }
  // [EN] An IPv4 tail follows the IPv4 rule. [CN] IPv4 结尾遵循 IPv4 的规则。
  final tail = text.substring(text.lastIndexOf(':') + 1);
  if (tail.contains('.') && !cylIsIpLiteral(tail)) return false;
  if (!RegExp(r'^[0-9a-fA-F:.]+$').hasMatch(text)) return false;
  try {
    Uri.parseIPv6Address(text);
    return true;
  } on FormatException {
    return false;
  }
}

/// [EN] A url that needs the person's IP does not run without one: a failed load would pass a case that expects it. [CN] 需要使用者填写 IP 的 url，没有 IP 时不运行：否则期望加载失败的用例会误判通过。
bool cylRefusesUrlIp(String url, String text) => url.contains(cylRealIpPlaceholder) && !cylIsIpLiteral(cylBareIp(text));

/// [EN] [url] with the typed IP; IPv6 goes in one pair of brackets. [CN] 把输入的 IP 填入 [url]；IPv6 加一对方括号。
String cylUrlWithIp(String url, String text) {
  final ip = cylBareIp(text);
  return url.replaceAll(cylRealIpPlaceholder, ip.contains(':') ? '[$ip]' : ip);
}

/// [EN] Why a card with a mapping of its own does not run with what is typed, or null: it needs a `host=ip` entry with a written address
/// for each of its hosts, else the normal DNS would answer and the card could pass (Android: `cylMappingRefusal`).
/// [CN] 自带映射的卡片用当前输入不能运行的原因，可运行时为 null：它的每个主机都需要一条写明地址的 `host=ip`，否则由普通 DNS 应答，卡片
/// 可能误判通过（Android：`cylMappingRefusal`）。
String? cylMappingRefusal(Map<String, String> ownMapping, bool turnsMappingOn, String? text) {
  if (ownMapping.isEmpty || !turnsMappingOn) return null;
  const pairs = 'type host=ip pairs, separated by commas';
  final typed = cylHostMappings(text);
  if (typed == null || typed.isEmpty) return pairs;
  final hosts = {for (final host in typed.keys) host.toLowerCase()};
  final missing = [for (final host in ownMapping.keys) if (!hosts.contains(host.toLowerCase())) host];
  if (missing.isNotEmpty) return 'the mapping has no entry for ${missing.join(', ')}';
  return typed.values.every((ip) => cylIsIpLiteral(cylBareIp(ip))) ? null : pairs;
}

/// [EN] Parses `host=ip` pairs separated by commas; null when a pair is malformed; empty text is no mapping (Android: `hostMappings`).
/// [CN] 解析以逗号分隔的 `host=ip`；格式错误返回 null；空文本表示没有映射。
Map<String, String>? cylHostMappings(String? text) {
  final result = <String, String>{};
  for (final raw in (text ?? '').split(',')) {
    final pair = raw.trim();
    if (pair.isEmpty) continue;
    final at = pair.indexOf('=');
    final host = at < 0 ? '' : pair.substring(0, at).trim();
    final ip = at < 0 ? '' : pair.substring(at + 1).trim();
    if (host.isEmpty || ip.isEmpty) return null;
    result[host] = ip;
  }
  return result;
}

/// [EN] The value found, shortened for display (Android: `shorten`): quotes removed, at most 60 characters.
/// [CN] 找到的值，缩短后显示（Android：`shorten`）：去掉引号，最多 60 个字符。
String cylShorten(String? raw) {
  var text = raw ?? 'null';
  if (text.length >= 2 && text.startsWith('"') && text.endsWith('"')) text = text.substring(1, text.length - 1);
  text = text.replaceAll('\\"', '"');
  return text.length > 60 ? '${text.substring(0, 57)}...' : text;
}
