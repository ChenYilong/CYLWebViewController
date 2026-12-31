/// [EN] The pure logic of the Showcase group of the Test panel (docs/Example-Showcase.md), as `CYLExampleShowcaseModel.kt` of the
///      Android example: the demos of the shared file, whether each runs here, and the words of the cards and the banner.
/// [CN] 测试面板展示（Showcase）组的纯逻辑（docs/Example-Showcase.md），与 Android 示例的 `CYLExampleShowcaseModel.kt` 相同：
///      共用文件中的示例、本平台能否运行，以及卡片与横幅上的文字。
library;

class CYLShowcaseDemo {
  const CYLShowcaseDemo({required this.id, required this.title, required this.promise, required this.caption, required this.url,
      required this.switchIds, required this.switchesOn, required this.mapping, required this.compareSwitch, required this.reason});
  final String id, title, promise, caption, url;
  final List<String> switchIds, switchesOn;

  /// [EN] `host=ip` pairs, "" for none. [CN] `host=ip` 对，没有时为 ""。
  final String mapping;

  /// [EN] The switch a banner button flips; "" when nothing is compared. [CN] 横幅按钮切换的开关；没有对比时为 ""。
  final String compareSwitch;

  /// [EN] Why it does not run here; "" when it does. [CN] 本平台不能运行的原因；可以运行时为 ""。
  final String reason;

  bool get isLocal => url.contains('{port}');

  /// [EN] One web view at a time, so `sideBySide` of the file is shown one after the other too. [CN] 同时只有一个 WebView，因此文件中的 `sideBySide` 也改为先后对比。
  bool get sequential => compareSwitch.isNotEmpty;
}

String _pick(Object? text, String language) {
  if (text is! Map) return '${text ?? ''}';
  return '${text[language == 'zh' ? 'cn' : 'en'] ?? text['en'] ?? ''}';
}

/// [EN] All demos in file order. [androidCore]: the local server and the switches exist. [CN] 按文件顺序返回全部示例。[androidCore]：本地服务与开关是否存在。
List<CYLShowcaseDemo> cylShowcaseDemos(Map data, String language, {required bool androidCore}) {
  final list = ((data['showcase'] as Map?)?['demos'] as List? ?? const []).whereType<Map>();
  return [
    for (final raw in list)
      () {
        final switches = raw['switches'] as Map? ?? const {};
        final url = '${raw['url']}';
        final compare = '${raw['compare'] ?? 'none'}';
        var reason = '';
        if (!(raw['platforms'] as List).contains('flutter')) {
          reason = 'for the Android example only';
        } else if (url.contains('{port}') && !androidCore) {
          reason = 'needs the local web server, which the package has on Android only';
        } else if (switches.isNotEmpty && !androidCore) {
          reason = 'needs a switch of the Android core';
        }
        // [EN] One web view shows a side by side demo one after the other: its own words, and the page runs by itself.
        // [CN] 只有一个 WebView 时，并排示例改为先后显示：使用对应的文字，页面自动运行。
        final halves = compare == 'sideBySide';
        String text(String key, String sequentialKey) => _pick(halves ? raw[sequentialKey] ?? raw[key] : raw[key], language);
        return CYLShowcaseDemo(
          id: '${raw['id']}',
          title: _pick(raw['title'], language),
          promise: text('promise', 'sequentialPromise'),
          caption: text('caption', 'sequentialCaption'),
          url: halves ? '$url${url.contains('?') ? '&' : '?'}auto=1' : url,
          switchIds: [for (final id in switches.keys) '$id'],
          switchesOn: [for (final entry in switches.entries) if (entry.value == true) '${entry.key}'],
          mapping: [for (final entry in (raw['mapping'] as Map? ?? const {}).entries) '${entry.key}=${entry.value}'].join(','),
          compareSwitch: compare == 'sideBySide' || compare == 'sequential' ? '${raw['compareSwitch'] ?? ''}' : '',
          reason: reason,
        );
      }(),
  ];
}

String _words(String en, String cn, String language) => language == 'zh' ? cn : en;

/// [EN] One line on how ON and OFF are compared. [CN] 一行说明开与关如何对比。
String cylShowcaseCompareLine(CYLShowcaseDemo demo, String language) => demo.sequential
    ? _words('Compare: one after the other, with a button that flips the switch and reloads.', '对比：先后各一次，用按钮切换开关并刷新。', language)
    : _words('Compare: none here, the page shows its own result.', '对比：这里没有，页面自己显示结果。', language);

/// [EN] The label of the banner button, given whether the switch is on now. [CN] 横幅按钮的文字（参数为开关当前是否开启）。
String cylShowcaseFlipLabel(bool on, String language) =>
    on ? _words('Turn OFF and reload', '关闭并刷新', language) : _words('Turn ON and reload', '开启并刷新', language);

/// [EN] The state line of the banner, e.g. `Ajax hook: ON`. [CN] 横幅的状态行，如 `Ajax hook：开启`。
String cylShowcaseStateLine(String switchTitle, bool on, String language) =>
    _words('$switchTitle: ${on ? 'ON' : 'OFF'}', '$switchTitle：${on ? '开启' : '关闭'}', language);

/// [EN] Where the page of a demo comes from. [CN] 示例页面来自哪里。
String cylShowcaseWhere(CYLShowcaseDemo demo, String language) => demo.isLocal
    ? _words('on the phone, no internet needed', '在手机上，不需要联网', language)
    : _words('real site, needs internet', '真实网站，需要联网', language);
