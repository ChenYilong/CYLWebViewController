import 'package:cyl_tab_bar_controller/cyl_tab_bar_controller.dart';
import 'package:flutter/widgets.dart';

import 'cyl_example_data.dart';
import 'cyl_example_pages.dart';

void main() => runApp(const CYLExampleApp());

/// [EN] The demo (docs/Examples.md; docs/instructions/examples.md, rules 1 to 4): CYLTabBarController's tab bar made
///      from Example-Shared/Configurations/cyl_tabbar_configuration.json (the tabs Browser, Demos, Events, About and the
///      plus button with its Self-check page). The pages are in cyl_example_pages.dart and use the public API of the
///      libraries only.
/// [CN] 演示应用（docs/Examples.md；docs/instructions/examples.md 规则 1 至 4）：由
///      Example-Shared/Configurations/cyl_tabbar_configuration.json 创建的 CYLTabBarController TabBar
///      （Browser、Demos、Events、About 四个 Tab，以及带 Self-check 页面的 PlusButton）。各页面在 cyl_example_pages.dart 中，
///      且只使用各库的公开 API。
class CYLExampleApp extends StatelessWidget {
  const CYLExampleApp({super.key});

  @override
  Widget build(BuildContext context) => WidgetsApp(
        color: cylExamplePageColor,
        home: const CYLExampleRoot(),
        pageRouteBuilder: <T>(settings, builder) => PageRouteBuilder<T>(settings: settings, pageBuilder: (context, _, _) => builder(context)),
      );
}

/// [EN] The root: the page of the selected tab above the native tab bar. The bar reads the shared file itself
///      (`configurationRoute`); Dart reads the same file for the order of the page identifiers and for the plus button's entry (the selection and the
///      badge are set by index). The library's Flutter widget draws only the bar, so the pages are kept here, one per
///      page identifier, all alive (as the Android tab bar creates every tab's page at the start).
/// [CN] 根页面：选中 Tab 的页面位于原生 TabBar 之上。TabBar 自行读取共用文件（`configurationRoute`）；Dart 读取同一文件
///      是为了得到页面标识的顺序与 PlusButton 的条目（选中项与角标按下标设置）。库的 Flutter 组件只绘制 TabBar，因此页面保存在这里，
///      每个页面标识一个，全部保持存活（与 Android 的 TabBar 在启动时创建所有 Tab 的页面一致）。
class CYLExampleRoot extends StatefulWidget {
  const CYLExampleRoot({super.key});

  @override
  State<CYLExampleRoot> createState() => _CYLExampleRootState();
}

/// [EN] The page identifiers of the tabs of a tab bar configuration, in order, and the page identifier and the title of
///      its plus button (null: none).
/// [CN] TabBar 配置中各 Tab 的页面标识（按顺序），以及 PlusButton 的页面标识与标题（null 表示没有）。
({List<String> tabs, String? plus, String? plusTitle}) cylPageIdentifiers(Map<String, Object?> configuration) {
  final plus = configuration['CYLTabBarControllerPlusButton'] as Map?;
  return (
    tabs: [
      for (final tab in (configuration['CYLTabBarControllerTabBarItemsAttributes'] as List? ?? const []).whereType<Map>())
        '${tab['CYLTabBarItemPageIdentifier'] ?? tab['CYLTabBarItemIdentifier'] ?? ''}',
    ],
    plus: plus?['CYLTabBarItemPageIdentifier'] as String?,
    plusTitle: plus?['CYLTabBarItemTitle'] as String?,
  );
}

class _CYLExampleRootState extends State<CYLExampleRoot> {
  List<String> _tabs = const [];
  String? _plus;
  String? _plusTitle;
  CYLExampleCatalog? _catalog;
  List<String> _popular = const [];
  String _version = '';
  String? _selected;
  int _eventsUnread = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final pages = cylPageIdentifiers(await CYLExampleShared.readJson('Configurations/cyl_tabbar_configuration.json'));
    final catalog = CYLExampleCatalog.fromJson(await CYLExampleShared.readJson('catalog/cyl_webview_catalog.json'));
    final popular = cylPopularAddresses(await CYLExampleShared.readJson('catalog/cyl_webview_addresses.json'));
    final version = await CYLExampleShared.version();
    if (!mounted) return;
    setState(() {
      _tabs = pages.tabs;
      _plus = pages.plus;
      _plusTitle = pages.plusTitle;
      _catalog = catalog;
      _popular = popular;
      _version = version;
      _selected = pages.tabs.firstOrNull;
    });
  }

  // [EN] The page of a page identifier (the Android example's CYLTabBarPageRegistry). [CN] 页面标识对应的页面（即 Android 示例中的 CYLTabBarPageRegistry）。
  Widget _page(String identifier, CYLExampleCatalog catalog) => switch (identifier) {
        'browser' => CYLExampleBrowserPage(popularAddresses: _popular),
        'demos' => CYLExampleDemosPage(catalog: catalog),
        'events' => CYLExampleEventsPage(
            isShown: _selected == 'events',
            foldRows: catalog.foldRows,
            onUnreadChanged: (unread) => setState(() => _eventsUnread = unread),
          ),
        'about' => CYLExampleAboutPage(version: _version, catalog: catalog),
        'selfcheck' => const CYLExampleSelfCheckPage(),
        _ => const SizedBox.shrink(),
      };

  @override
  Widget build(BuildContext context) {
    final catalog = _catalog;
    if (catalog == null) return const ColoredBox(color: cylExamplePageColor);
    final pages = [..._tabs, ?_plus];
    final selectedTab = _tabs.indexOf(_selected ?? '');
    return ColoredBox(
      color: cylExamplePageColor,
      child: Column(children: [
        Expanded(
          child: SafeArea(
            bottom: false,
            child: IndexedStack(
              index: pages.indexOf(_selected ?? ''),
              children: [for (final identifier in pages) KeyedSubtree(key: ValueKey(identifier), child: _page(identifier, catalog))],
            ),
          ),
        ),
        // [EN] The bar takes its own height, bottom safe area and the rise of the plus button included. [CN] TabBar 自行决定高度，包含底部安全区与 PlusButton 高出的部分。
        CYLTabBar(
          configurationRoute: cylExampleTabBarRoute,
          // [EN] TODO, to be removed when the shared images exist. The shared file names nine images (`tab_browser`, ...,
          //      `tab_selfcheck`) that no library and no file of Example-Shared ships (the Android example's are drawables
          //      of its own app), so the tabs show their titles only. A plus button without an image is not registered at
          //      all (CYLTabBarController, `CYLConfigurationPlusButton`), and the Self-check page could not be opened:
          //      the plus button of the shared file is given here again with CYLTabBarController's own `cyl_tab_more`
          //      as its image (a key given here replaces the same key of the routed file). No image is drawn here.
          // [CN] TODO：共用图片出现后移除。共用文件引用了九张图片（`tab_browser`……`tab_selfcheck`），各库与 Example-Shared
          //      都没有提供（Android 示例的图片是其 App 自己的 drawable），因此 Tab 只显示标题。没有图片的 PlusButton 根本不会被注册
          //      （CYLTabBarController，`CYLConfigurationPlusButton`），Self-check 页将无法打开：因此这里把共用文件中的 PlusButton
          //      再传一次，图片改用 CYLTabBarController 自带的 `cyl_tab_more`（这里给出的键会替换路由文件中的同名键）。这里不自行绘制图片。
          plusButton: _plus == null
              ? null
              : CYLTabBarPlusButton(image: const CYLTabBarImage.name('cyl_tab_more'), title: _plusTitle, pageIdentifier: _plus),
          selectedIndex: selectedTab < 0 ? null : selectedTab,
          // [EN] The Events tab shows the events dispatched since it was last opened. [CN] Events Tab 显示自上次打开以来派发的事件数。
          badgeValues: [for (final identifier in _tabs) identifier == 'events' && _eventsUnread > 0 ? '$_eventsUnread' : ''],
          // [EN] index < 0: the plus button's own page. [CN] index < 0：PlusButton 自己的页面。
          onTabSelect: (index, identifier) => setState(() => _selected = index < 0 ? _plus : _tabs.elementAtOrNull(index)),
        ),
      ]),
    );
  }
}
