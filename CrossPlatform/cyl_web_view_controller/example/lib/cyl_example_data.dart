import 'dart:convert';

import 'package:flutter/services.dart';

/// [EN] Where the files of Example-Shared are in the app: Example-Shared is an Android assets folder of this app
///      (android/app/build.gradle.kts), as in Example-Android/app, so nothing is copied.
/// [CN] Example-Shared 的文件在 App 中的位置：Example-Shared 是本 App 的 Android assets 目录
///      （android/app/build.gradle.kts），与 Example-Android/app 相同，因此没有任何副本。
const String cylExampleSharedRoot = 'file:///android_asset/';

/// [EN] The shared demo page (Example-Shared/web/index.html). [CN] 共用演示页面（Example-Shared/web/index.html）。
const String cylExamplePage = '${cylExampleSharedRoot}web/index.html';

/// [EN] The tab bar configuration every platform shares, as a resource route of CYLTabBarController
///      (Example-Shared/Configurations/cyl_tabbar_configuration.json; docs/instructions/examples.md, rule 3).
/// [CN] 各平台共用的 TabBar 配置，以 CYLTabBarController 的资源路由表示
///      （Example-Shared/Configurations/cyl_tabbar_configuration.json；docs/instructions/examples.md 规则 3）。
const String cylExampleTabBarRoute = 'bundle:Configurations?name=cyl_tabbar_configuration';

/// [EN] Reads the files of Example-Shared and the app's version through the example's own method channel
///      (android/.../MainActivity.kt): Dart cannot open an Android asset that is not a Flutter asset.
/// [CN] 通过示例自己的 method channel（android/.../MainActivity.kt）读取 Example-Shared 的文件与 App 版本：
///      Dart 无法直接打开不是 Flutter asset 的 Android asset。
class CYLExampleShared {
  CYLExampleShared._();

  static const MethodChannel _channel = MethodChannel('com.cyl.webview.example/shared');

  /// [EN] The JSON object of a file of Example-Shared, by its path there. [CN] Example-Shared 中某个文件的 JSON 对象，按其在该目录中的路径。
  static Future<Map<String, Object?>> readJson(String path) async =>
      (jsonDecode(await _channel.invokeMethod<String>('read', path) ?? '{}') as Map).cast<String, Object?>();

  /// [EN] The version name of the app. [CN] App 的版本名。
  static Future<String> version() async => await _channel.invokeMethod<String>('version') ?? '';
}

/// [EN] One tag of a list of the example: its title, the subtitle a long press shows, the image and, for a catalog
///      title, its page (a path in Example-Shared).
/// [CN] 示例列表中的一个标签：标题、长按显示的副标题、图片，目录标题另有其页面（Example-Shared 中的路径）。
class CYLExampleTag {
  const CYLExampleTag(this.title, {this.subtitle, this.image, this.page, this.enabled = true});

  final String title;
  final String? subtitle;
  final String? image;
  final String? page;

  /// [EN] False: the tag is shown disabled (the Test panel's switches the platform cannot serve). [CN] 为 false 时标签显示为不可用（测试面板中本平台无法提供的开关）。
  final bool enabled;
}

/// [EN] One section of a tag list of the example. [CN] 示例标签列表中的一个分组。
class CYLExampleTagSection {
  const CYLExampleTagSection(this.title, this.tags);

  final String title;
  final List<CYLExampleTag> tags;
}

/// [EN] The configuration of a tag list with the look every list of the example has: CollectionViewClassifyMenu's
///      default style with its default Liquid Glass (tags and section board) and nothing else of the look
///      (docs/instructions/examples.md, rule 18: a wrong look is fixed in the library's core, never here). No selection;
///      a long press shows the subtitle in a callout. [more] holds behaviour keys only (the fold). Sections without tags
///      are left out. TODO: the gradient page behind the lists (rule 2): its colours come from the Mac session, none is invented.
/// [CN] 示例中所有列表共用外观的标签列表配置：CollectionViewClassifyMenu 的默认样式加其默认液态玻璃（标签与分组底板），
///      不设置其他任何外观值（docs/instructions/examples.md 规则 18：外观不对在库的核心中修复，绝不在这里修）。不可选中；
///      长按以气泡显示副标题。[more] 只放行为相关的键（折叠）。没有标签的分组不列出。
///      TODO：列表背后的渐变页面（规则 2）：颜色由 Mac 会话提供，这里不自行设定。
Map<String, Object?> cylExampleTagList(List<CYLExampleTagSection> sections, {Map<String, Object?> more = const {}}) => {
      'selectionMode': 'none',
      'longPressAction': 'callout',
      'style': {'backgroundStyle': 'liquidGlass', 'sectionBackgroundStyle': 'liquidGlass'},
      ...more,
      'sections': [
        for (final section in cylShownSections(sections))
          {
            'title': section.title,
            'items': [
              for (final tag in section.tags) {'title': tag.title, 'subtitle': ?tag.subtitle, 'image': ?tag.image, if (!tag.enabled) 'enabled': false},
            ],
          },
      ],
    };

/// [EN] The sections a list made by [cylExampleTagList] shows (those with tags), so that the section and item index of
///      a tap find their tag. [CN] [cylExampleTagList] 生成的列表实际显示的分组（有标签的分组），用于按点击的分组与条目下标找到标签。
List<CYLExampleTagSection> cylShownSections(List<CYLExampleTagSection> sections) =>
    [for (final section in sections) if (section.tags.isNotEmpty) section];

/// [EN] The demo catalog every platform shares (Example-Shared/catalog/cyl_webview_catalog.json): its sections as tag
///      sections, and the rows a section shows before it folds. TODO: the catalog's `icon` values are SF Symbol names;
///      no library and no file of Example-Shared ships an image under them, so the tags have no icon.
/// [CN] 各平台共用的示例目录（Example-Shared/catalog/cyl_webview_catalog.json）：其分组即标签分组，另有分组折叠前显示的行数。
///      TODO：目录的 `icon` 为 SF Symbol 名称；各库与 Example-Shared 均未提供对应图片，因此标签没有图标。
class CYLExampleCatalog {
  const CYLExampleCatalog({required this.foldRows, required this.sections});

  factory CYLExampleCatalog.fromJson(Map<String, Object?> json) => CYLExampleCatalog(
        foldRows: (json['foldRows'] as num?)?.toInt() ?? 3,
        sections: [
          for (final section in (json['sections'] as List? ?? const []).whereType<Map>())
            ?_section(section),
        ],
      );

  /// [EN] A catalog section as tags. A row with `native` (`browser.tabBar`, `browser.searchBar`) is a native screen of a
  ///      platform that has a native browser; Flutter has none, so the row is skipped, never opened as a web page, and a
  ///      section left without rows is dropped (no empty header, no fold count). [CN] 把目录分组转为标签。带 `native`
  ///      （`browser.tabBar`、`browser.searchBar`）的行是有原生浏览器的平台的原生页面；Flutter 没有，因此跳过该行，绝不当作网页
  ///      打开；没有剩余行的分组整体去掉（不留空标题，也不影响折叠行数）。
  static CYLExampleTagSection? _section(Map section) {
    final tags = [
      for (final item in (section['items'] as List? ?? const []).whereType<Map>())
        if (item['native'] == null)
          CYLExampleTag('${item['title'] ?? ''}', subtitle: item['subtitle'] as String?, page: item['page'] as String?),
    ];
    return tags.isEmpty ? null : CYLExampleTagSection('${section['title'] ?? ''}', tags);
  }

  final int foldRows;
  final List<CYLExampleTagSection> sections;

  /// [EN] Every tag of the catalog, in order. [CN] 目录中的全部标签，按顺序。
  List<CYLExampleTag> get tags => [for (final section in sections) ...section.tags];

  /// [EN] The Demos tab (rule 2): one section per catalog section, folded after [foldRows] rows behind the tail control.
  /// [CN] Demos 页（规则 2）：目录的每个分组对应一个 section，超过 [foldRows] 行后折叠，末尾为展开控件。
  Map<String, Object?> get configuration => cylExampleTagList(sections, more: {
        'defaultVisibleRows': foldRows,
        'foldControl': {'position': 'tail', 'content': 'icon'},
      });
}

/// [EN] The popular addresses every platform shares (Example-Shared/catalog/cyl_webview_addresses.json, key
///      `popular`). An entry without a scheme is a file of Example-Shared, as the catalog's `page` is: here it is in the
///      app's Android assets.
/// [CN] 各平台共用的热门地址（Example-Shared/catalog/cyl_webview_addresses.json 的 `popular` 键）。不带协议的条目是
///      Example-Shared 中的文件（与目录的 `page` 相同）：在这里它位于 App 的 Android assets 中。
List<String> cylPopularAddresses(Map<String, Object?> json) => [
      for (final address in (json['popular'] as List? ?? const []).whereType<String>())
        address.contains('://') ? address : '$cylExampleSharedRoot$address',
    ];

/// [EN] The sections of the About tab. With an empty [query]: About ([about]) and Catalog (every title of the shared
///      catalog). While the person types: only the catalog titles that contain the text, any case; the About tags are
///      not searched (reading of "a search over the catalog titles", as in the Android example).
/// [CN] About 页的分组。[query] 为空时：About（[about]）与 Catalog（共用目录的全部标题）。输入时只列出包含该文本
///      （不区分大小写）的目录标题；About 标签不参与搜索（对“搜索目录标题”的理解，与 Android 示例相同）。
List<CYLExampleTagSection> cylAboutSections(List<CYLExampleTag> about, List<CYLExampleTag> catalog, String query) {
  final text = query.trim().toLowerCase();
  if (text.isEmpty) return [CYLExampleTagSection('About', about), CYLExampleTagSection('Catalog', catalog)];
  return [
    CYLExampleTagSection('Catalog', [for (final tag in catalog) if (tag.title.toLowerCase().contains(text)) tag]),
  ];
}

/// [EN] The section of the check list for the page's `report` data (rule 14): one tag per check, its state in the icon
///      (the app's drawables `cyl_check_passed` and `cyl_check_failed`) and in the subtitle, which a long press shows;
///      the section title has the pass count. Values that are not check results are not shown.
/// [CN] 由页面 `report` 数据生成的检查列表分组（规则 14）：每项检查一个标签，状态体现在图标（App 的 drawable
///      `cyl_check_passed` 与 `cyl_check_failed`）与副标题（长按显示）中；分组标题含通过数量。不是检查结果的值不展示。
List<CYLExampleTagSection> cylCheckListSections(Map<String, Object?> report) {
  final checks = [for (final check in report.entries) if (check.value is bool) check];
  final passed = checks.where((check) => check.value == true).length;
  return [
    CYLExampleTagSection('Self-check: $passed of ${checks.length} passed', [
      for (final check in checks)
        CYLExampleTag(
          check.key,
          subtitle: check.value == true ? '${check.key}: passed' : '${check.key}: failed',
          image: check.value == true ? 'cyl_check_passed' : 'cyl_check_failed',
        ),
    ]),
  ];
}
