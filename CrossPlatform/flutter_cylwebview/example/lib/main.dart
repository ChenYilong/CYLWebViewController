import 'package:cyl_tab_bar_controller/cyl_tab_bar_controller.dart';
import 'package:cyl_web_view_controller/cyl_web_view_controller.dart' show CYLWebViewPreloader;
// [EN] Only for the theme CYLSearch's widgets read; newer Flutter versions mark this library as deprecated. [CN] 仅用于 CYLSearch 组件读取的主题；较新的 Flutter 版本将此库标为弃用。
// ignore: deprecated_member_use
import 'package:flutter/material.dart' show Theme, ThemeData;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'cyl_example_data.dart';
import 'cyl_example_pages.dart';

/// [EN] Two optional cases, chosen when the app is built (default: the shared demo page, no prerender); both act on the
///      Browser tab: `--dart-define=CYL_DEMO_PAGE=<address>` makes that page its first page (the content height case is
///      `file:///android_asset/web/height.html`, or the same file from a local server), and
///      `--dart-define=CYL_DEMO_PRERENDER=true` loads it off screen before the first frame.
/// [CN] 两个可选用例，在构建 App 时选择（默认：共用演示页面，不预渲染），均作用于 Browser 页：`--dart-define=CYL_DEMO_PAGE=<地址>` 把该页面作为其第一个页面
///      （内容高度用例为 `file:///android_asset/web/height.html`，或由本地服务器提供的同一文件）；
///      `--dart-define=CYL_DEMO_PRERENDER=true` 在第一帧之前离屏加载它。
const String cylDemoPage = String.fromEnvironment('CYL_DEMO_PAGE', defaultValue: cylExamplePage);
const bool cylDemoPrerender = bool.fromEnvironment('CYL_DEMO_PRERENDER');

Future<void> main() async {
  if (cylDemoPrerender) {
    WidgetsFlutterBinding.ensureInitialized();
    final started = await CYLWebViewPreloader.prerender(cylDemoPage);
    // [EN] The web view screen opens when the hidden page has finished (at most 10 seconds later).
    // [CN] 隐藏页面加载完成后（最多等 10 秒）才打开 WebView 页面。
    var finished = false;
    for (var i = 0; i < 100 && !finished; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 100));
      finished = await CYLWebViewPreloader.hasFinishedPrerendering(cylDemoPage);
    }
    debugPrint('CYLWebViewDemo prerender started=$started finished=$finished $cylDemoPage');
  }
  runApp(const CYLExampleApp());
}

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
        color: cylExamplePageColor(context),
        home: const CYLExampleRoot(),
        // [EN] CYLSearch's widgets take their light or dark colours from the app's theme (`Theme.of(context).brightness`),
        //      and without a theme they are light in dark mode: the theme given here has the system's brightness and nothing else.
        // [CN] CYLSearch 的组件按 App 主题（`Theme.of(context).brightness`）决定深浅色，没有主题时在深色模式下仍为浅色：
        //      这里给出的主题只带有系统的明暗，不设置其他任何值。
        builder: (context, child) => Theme(
          data: ThemeData(brightness: MediaQuery.platformBrightnessOf(context)),
          child: child ?? const SizedBox.shrink(),
        ),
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

/// [EN] The page identifiers of the tabs of a tab bar configuration, in order, and the page identifier of its plus button
///      (null: none).
/// [CN] TabBar 配置中各 Tab 的页面标识（按顺序），以及 PlusButton 的页面标识（null 表示没有）。
({List<String> tabs, String? plus}) cylPageIdentifiers(Map<String, Object?> configuration) {
  final plus = configuration['CYLTabBarControllerPlusButton'] as Map?;
  return (
    tabs: [
      for (final tab in (configuration['CYLTabBarControllerTabBarItemsAttributes'] as List? ?? const []).whereType<Map>())
        '${tab['CYLTabBarItemPageIdentifier'] ?? tab['CYLTabBarItemIdentifier'] ?? ''}',
    ],
    plus: plus?['CYLTabBarItemPageIdentifier'] as String?,
  );
}

class _CYLExampleRootState extends State<CYLExampleRoot> {
  List<String> _tabs = const [];
  String? _plus;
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
      _catalog = catalog;
      _popular = popular;
      _version = version;
      _selected = pages.tabs.firstOrNull;
    });
  }

  // [EN] The page of a page identifier (the Android example's CYLTabBarPageRegistry). [CN] 页面标识对应的页面（即 Android 示例中的 CYLTabBarPageRegistry）。
  Widget _page(String identifier, CYLExampleCatalog catalog) => switch (identifier) {
        'browser' => CYLExampleBrowserPage(popularAddresses: _popular, page: cylDemoPage, usesPrerenderedPage: cylDemoPrerender),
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
    final pageColor = cylExamplePageColor(context);
    if (catalog == null) return ColoredBox(color: pageColor);
    final pages = [..._tabs, ?_plus];
    final selectedTab = _tabs.indexOf(_selected ?? '');
    // [EN] The status bar is over the page colour (there is no app bar): dark icons on the light page, light icons on
    //      the dark page. Without this the icons stay light and cannot be seen on the white page.
    // [CN] 状态栏位于页面底色之上（没有导航栏）：浅色页面用深色图标，深色页面用浅色图标。不设置时图标始终为浅色，在白色页面上看不见。
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: cylExampleIsDark(context) ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      child: ColoredBox(
      color: pageColor,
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
          selectedIndex: selectedTab < 0 ? null : selectedTab,
          // [EN] The Events tab shows the events dispatched since it was last opened. [CN] Events Tab 显示自上次打开以来派发的事件数。
          badgeValues: [for (final identifier in _tabs) identifier == 'events' && _eventsUnread > 0 ? '$_eventsUnread' : ''],
          // [EN] index < 0: the plus button's own page. [CN] index < 0：PlusButton 自己的页面。
          onTabSelect: (index, identifier) => setState(() => _selected = index < 0 ? _plus : _tabs.elementAtOrNull(index)),
        ),
      ]),
      ),
    );
  }
}
