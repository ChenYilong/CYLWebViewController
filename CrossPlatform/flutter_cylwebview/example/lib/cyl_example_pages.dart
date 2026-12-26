import 'dart:async';
import 'dart:convert';

import 'package:cyl_collection_view_classify_menu/cyl_collection_view_classify_menu.dart';
import 'package:cyl_search_view_controller/cyl_search_view_controller.dart';
import 'package:cyl_web_view_controller/cyl_web_view_controller.dart';
import 'package:flutter/widgets.dart';

import 'cyl_example_event_log.dart';
import 'cyl_example_showcase.dart';
import 'cyl_example_data.dart';
import 'cyl_example_panel_logic.dart';
import 'cyl_example_test_panel.dart';

/// [EN] A tag list of the example: CollectionViewClassifyMenu's `CylTagListView` with a configuration made by
///      [cylExampleTagList]. The native list does not follow a changed `configuration` by itself, so a change is applied
///      through the library's controller (`applyConfiguration`).
/// [CN] 示例中的标签列表：CollectionViewClassifyMenu 的 `CylTagListView`，配置由 [cylExampleTagList] 生成。
///      原生列表不会自行跟随 `configuration` 的变化，因此变化通过库的 controller（`applyConfiguration`）应用。
class CYLExampleTagListView extends StatefulWidget {
  const CYLExampleTagListView({super.key, required this.configuration, this.onTap, this.sizesToContent = false});

  final Map<String, Object?> configuration;
  final ValueChanged<CylTagTap>? onTap;

  /// [EN] True: as tall as its tags, for a list beside other content; false: the list is the page and scrolls by itself.
  /// [CN] 为 true 时高度等于内容，用于与其他内容并排的列表；为 false 时列表即页面并自行滚动。
  final bool sizesToContent;

  @override
  State<CYLExampleTagListView> createState() => _CYLExampleTagListViewState();
}

class _CYLExampleTagListViewState extends State<CYLExampleTagListView> {
  final CylTagListController _controller = CylTagListController();
  // [EN] Set in initState: a `late` field with an initializer would first be read in didUpdateWidget, with the new
  //      configuration, and the first change would never be applied.
  // [CN] 在 initState 中赋值：带初始值的 `late` 字段会在 didUpdateWidget 中才第一次被读取，此时已是新的配置，第一次变化将永远不会被应用。
  late String _applied;

  @override
  void initState() {
    super.initState();
    _applied = jsonEncode(widget.configuration);
  }

  @override
  void didUpdateWidget(CYLExampleTagListView oldWidget) {
    super.didUpdateWidget(oldWidget);
    final next = jsonEncode(widget.configuration);
    if (next == _applied) return;
    _applied = next;
    _apply(next);
  }

  // [EN] The native list is created after the first frame: a change that comes earlier waits for it. [CN] 原生列表在第一帧之后才创建：更早到来的变化要等它创建完成。
  void _apply(String configuration) {
    if (!mounted || configuration != _applied) return;
    if (_controller.isAttached) {
      _controller.applyConfiguration(widget.configuration);
    } else {
      Future<void>.delayed(const Duration(milliseconds: 50), () => _apply(configuration));
    }
  }

  @override
  Widget build(BuildContext context) => CylTagListView(
        configuration: widget.configuration,
        controller: _controller,
        onTap: widget.onTap,
        sizesToContent: widget.sizesToContent,
      );
}

/// [EN] Whether the system is in dark mode. [CN] 系统是否处于深色模式。
bool cylExampleIsDark(BuildContext context) => MediaQuery.platformBrightnessOf(context) == Brightness.dark;

/// [EN] The colour behind a page and around its native views: white, as the example had before, and black in dark mode
///      (the native lists and the search bar follow the system, so a page that stayed white showed white bands around
///      them). TODO: the gradient (docs/instructions/examples.md, rule 2; its colours come from the Mac session).
/// [CN] 页面背后及原生视图四周的底色：白色（与示例此前一致），深色模式下为黑色（原生列表与搜索栏跟随系统，页面若保持白色，
///      其四周会出现白色条带）。TODO：渐变（docs/instructions/examples.md 规则 2；颜色由 Mac 会话提供）。
Color cylExamplePageColor(BuildContext context) => cylExampleIsDark(context) ? const Color(0xFF000000) : const Color(0xFFFFFFFF);

/// [EN] A full screen route of the example, without a transition of its own. [CN] 示例的全屏路由，不带自己的转场。
PageRoute<T> cylExampleRoute<T>(WidgetBuilder builder) => PageRouteBuilder<T>(pageBuilder: (context, _, _) => builder(context));

/// [EN] Pops the route of [context] if it is still the current one; false when it is closed or on its way out, so a late answer
///      never pops the page under it. [CN] 仅当 [context] 的路由仍是当前路由时弹出；已关闭或正在退出时返回 false，避免迟到的结果弹掉下面的页面。
bool cylPopCurrentRoute(BuildContext context) {
  if (!context.mounted || ModalRoute.of(context)?.isCurrent != true) return false;
  Navigator.of(context).pop();
  return true;
}

/// [EN] Registers the Dart part of the module the shared demo page talks to. The page calls the module "demo": the
///      native module of that name (android/.../MainActivity.kt) answers `deviceInfo` itself, because the page calls it
///      synchronously, and maps the other methods to this Dart module, "demoDart".
/// [CN] 注册共用演示页面所调用模块的 Dart 部分。页面调用 "demo" 模块：同名原生模块（android/.../MainActivity.kt）
///      自己应答 `deviceInfo`（页面同步调用它），并把其余方法映射到这个 Dart 模块 "demoDart"。
///
/// [logsReport]: [EN] whether the page's self-check is written to the log (`adb logcat -s flutter`). [CN] 是否把页面自检结果写入日志。
/// [onEventDispatched]: [EN] called after the page asked for an event and it was dispatched. [CN] 页面请求事件且事件已派发后调用。
/// [onReport]: [EN] gets the page's self-check results. [CN] 接收页面的自检结果。
/// [onContentHeight]: [EN] gets the height (CSS px) the content height page reported. [CN] 接收内容高度页面报告的高度（CSS px）。
void cylRegisterDemoModule(
  CYLWebViewController controller, {
  bool logsReport = true,
  VoidCallback? onEventDispatched,
  ValueChanged<Map<String, Object?>>? onReport,
  ValueChanged<Object?>? onContentHeight,
}) {
  controller.registerModule(CYLJSBridgeModule(name: 'demoDart', methods: {
    'echo': (params) => params,
    'sendEvent': (params) async {
      final name = params?['name'];
      await controller.dispatchEvent(name is String ? name : 'demoEvent', {'from': 'native'});
      onEventDispatched?.call();
      return null;
    },
    // [EN] The content height case (Example-Shared/web/height.html): the page's height in CSS px, answered with the
    //      same data so that the page knows it arrived.
    // [CN] 内容高度用例（Example-Shared/web/height.html）：页面高度（CSS px），原样应答，让页面知道已送达。
    'contentHeight': (params) {
      debugPrint('CYLWebViewDemo contentHeight ${params?['height']}');
      onContentHeight?.call(params?['height']);
      return params;
    },
    'report': (params) {
      if (logsReport) debugPrint('CYLWebViewDemo report $params');
      if (params != null) onReport?.call(params);
      return null;
    },
  }));
}

/// [EN] The Browser tab (docs/Examples.md): the plugin's native container with its address field (CYLSearch's
///      `CYLSearchBarView`, so there is no Dart text field). Rule 4: a tap on the field does not edit it in place; it
///      opens the second-level page ([CYLExampleAddressPage]), and the address chosen or typed there is loaded here by
///      the core's own Go handling (`submitAddress`).
/// [CN] Browser 页（docs/Examples.md）：插件的原生容器及其地址栏（CYLSearch 的 `CYLSearchBarView`，因此没有 Dart 输入框）。
///      规则 4：点击地址栏不再原地编辑，而是打开二级页面（[CYLExampleAddressPage]）；在那里选择或输入的地址
///      由核心自身的“前往”逻辑在此加载（`submitAddress`）。
///
/// [EN] From master (docs/Examples.md, "Merge of master into feat/cross-platform"): the web view comes from the core's
///      pool (`useWebViewPool`); [page] is the first page and [usesPrerenderedPage] shows the web view
///      `CYLWebViewPreloader.prerender` holds for it (lib/main.dart); the height a page reports with `demo.contentHeight`
///      (Example-Shared/web/height.html) is shown as a tag under the page until the next page starts.
/// [CN] 来自 master（见 docs/Examples.md「Merge of master into feat/cross-platform」）：WebView 取自核心的复用池（`useWebViewPool`）；
///      [page] 是第一个页面，[usesPrerenderedPage] 为 true 时直接显示 `CYLWebViewPreloader.prerender` 为它保存的 WebView
///      （lib/main.dart）；页面通过 `demo.contentHeight` 报告的高度（Example-Shared/web/height.html）以标签形式显示在页面下方，
///      直到下一个页面开始加载。
class CYLExampleBrowserPage extends StatefulWidget {
  const CYLExampleBrowserPage({super.key, required this.popularAddresses, this.page = cylExamplePage, this.usesPrerenderedPage = false});

  final List<String> popularAddresses;

  /// [EN] The first page of the tab. [CN] 该 Tab 的第一个页面。
  final String page;

  /// [EN] Whether [page] was prerendered before the app started (`CYLWebView.usePrerenderedPage`). [CN] [page] 是否已在 App 启动前预渲染（`CYLWebView.usePrerenderedPage`）。
  final bool usesPrerenderedPage;

  @override
  State<CYLExampleBrowserPage> createState() => _CYLExampleBrowserPageState();
}

class _CYLExampleBrowserPageState extends State<CYLExampleBrowserPage> {
  late CYLWebViewController _controller = _makeController();
  Object? _contentHeight;
  // [EN] The address of a view made again that nothing was loaded into yet. [CN] 换新但尚未加载任何内容的视图原来的地址。
  String? _unloaded;

  // [EN] The Test panel's view settings: `enableAjaxHook` and `useWebViewPool` are creation parameters, so a change makes a
  //      new view (new key, new controller). The pool is on as before; the Ajax hook was never on in this tab.
  // [CN] 测试面板的视图设置：`enableAjaxHook` 与 `useWebViewPool` 是创建参数，变化时生成新视图（新 key、新 controller）。
  //      复用池与此前一样开启；此 Tab 此前从未开启 Ajax hook。
  bool _ajaxHook = false;
  bool _webViewPool = true;
  int _generation = 0;
  Completer<String?>? _loadEnd;
  String _loadingUrl = '';
  Map<String, Object?>? _testData;
  CYLExampleTestModel? _testModel;
  // [EN] The Showcase demo whose banner is above the page. [CN] 横幅显示在页面上方的展示示例。
  CYLShowcaseDemo? _demo;

  void _setContentHeight(Object? height) {
    if (mounted && height != _contentHeight) setState(() => _contentHeight = height);
  }

  CYLWebViewController _makeController() {
    final controller = CYLWebViewController();
    cylRegisterDemoModule(controller, onContentHeight: _setContentHeight);
    // [EN] What the native container reports; in the log (`adb logcat -s flutter`). [CN] 原生容器报告的内容；写入日志（`adb logcat -s flutter`）。
    controller.onBridgeReady = () => debugPrint('CYLWebViewDemo bridge ready');
    controller.onAddressChanged = (address) => debugPrint('CYLWebViewDemo address $address');
    controller.onLoadStateChanged = (state) {
      if (state.phase == CYLWebViewLoadPhase.progress) return;
      debugPrint('CYLWebViewDemo load ${state.phase.name} ${state.url} ${state.description ?? ''}');
      // [EN] A new page: the height of the page before it goes away. [CN] 新页面：上一个页面的高度不再显示。
      if (state.phase == CYLWebViewLoadPhase.started) _setContentHeight(null);
      // [EN] The end of the page the Test panel waits for. [CN] 测试面板等待的页面结束。
      // [EN] Only the end of the page being waited for counts: while `about:blank` is awaited only its end does, and while the target is awaited the
      //      (late) end of `about:blank` does not (Android: `blankFirst`, `pageFinished`). [CN] 只有正在等待的页面的结束才算：等待 `about:blank` 时只认它自己的结束，等待目标页面时（迟到的）`about:blank` 结束不算（Android：`blankFirst`、`pageFinished`）。
      final end = _loadEnd;
      final mine = cylEndBelongsToLoad(state.url, _loadingUrl);
      if (end == null || end.isCompleted || !mine) return;
      if (state.phase == CYLWebViewLoadPhase.finished) end.complete(null);
      if (state.phase == CYLWebViewLoadPhase.failed) end.complete(state.description ?? 'load failed');
    };
    controller.onAddressBarTap = _openAddressPage;
    return controller;
  }

  @override
  void initState() {
    super.initState();
    // [EN] Before the first page, so its requests are listed. [CN] 在第一个页面之前，使其请求能被列出。
    CYLExampleEventLog.instance.start();
    _controller.loadUrl(widget.page);
    CYLExampleShared.readJson('catalog/cyl_webview_scenarios.json').then((data) {
      if (mounted) setState(() => _testData = data);
    });
  }

  // [EN] The Test panel's [CYLExampleTestModel.setView]. [CN] 测试面板的 [CYLExampleTestModel.setView]。
  Future<void> _setView({required bool ajaxHook, required bool webViewPool, required bool reload}) async {
    if (ajaxHook == _ajaxHook && webViewPool == _webViewPool) return;
    final address = _controller.address ?? widget.page;
    setState(() {
      _ajaxHook = ajaxHook;
      _webViewPool = webViewPool;
      _generation++;
      _controller = _makeController();
    });
    _unloaded = reload ? null : address;
    if (reload) await _controller.loadUrl(address);
  }

  // [EN] Loads [url] and waits for the end of the load (at most [limit]): null is loaded, else why not. The panel adds the wait for the page's scripts. [CN] 加载 [url] 并等待加载结束（最多 [limit]）：null 表示已加载，否则为原因。面板自己再等待页面脚本。
  Future<String?> _loadAndWait(String url, Duration limit) async {
    final end = _loadEnd = Completer<String?>();
    _loadingUrl = url;
    await _controller.loadUrl(url);
    final error = await end.future.timeout(limit, onTimeout: () => cylTimeoutText);
    _loadEnd = null;
    return error;
  }

  Future<void> _openTestPanel() async {
    final data = _testData;
    if (data == null) return;
    final model = _testModel ??= CYLExampleTestModel(
      data: data,
      setView: _setView,
      load: _loadAndWait,
      evaluate: (script) async => _controller.evaluateJavascript(script),
      reloadPage: () => _controller.loadUrl(_controller.address ?? widget.page),
      ajaxHook: _ajaxHook,
      webViewPool: _webViewPool,
      languageCode: WidgetsBinding.instance.platformDispatcher.locale.languageCode,
    );
    if (!mounted) return;
    setState(() => _demo = null);
    await Navigator.of(context).push<void>(cylExampleRoute<void>((routeContext) => CYLExampleTestPanel(
        model: model,
        onClose: () => Navigator.of(routeContext).pop(),
        onOpenDemo: (url, demo) {
          if (!cylPopCurrentRoute(routeContext)) {
            // [EN] The panel was closed meanwhile: nothing is opened, and a view made again gets its page back. [CN] 面板已关闭：不打开任何内容，换新的视图恢复原来的页面。
            if (_controller.address == null && _unloaded != null) _controller.loadUrl(_unloaded!);
            return;
          }
          setState(() => _demo = demo);
          _controller.loadUrl(url);
        })));
  }

  Future<void> _openAddressPage() async {
    final address = await Navigator.of(context).push<String>(
        cylExampleRoute<String>((_) => CYLExampleAddressPage(popularAddresses: widget.popularAddresses, address: _controller.address)));
    if (address != null && address.isNotEmpty) await _controller.submitAddress(address);
  }

  @override
  Widget build(BuildContext context) => Column(children: [
        // [EN] The Test button at the top right (`topRightButton` of cyl_webview_scenarios.json). [CN] 右上角的“测试”按钮（cyl_webview_scenarios.json 的 `topRightButton`）。
        if (_testData case final data?) Align(
          alignment: Alignment.centerRight,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: _openTestPanel,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Text('${(data['topRightButton'] as Map?)?['title'] ?? 'Test'}',
                  style: TextStyle(
                      color: cylExampleIsDark(context) ? const Color(0xFFFFFFFF) : const Color(0xFF000000),
                      fontSize: 17,
                      fontWeight: FontWeight.w600,
                      decoration: TextDecoration.none)),
            ),
          ),
        ),
        if (_demo case final demo?) CYLExampleShowcaseBanner(demo: demo, model: _testModel!, onHide: () => setState(() => _demo = null)),
        Expanded(
          child: CYLWebView(
            key: ValueKey(_generation),
            controller: _controller,
            addressBarPlaceholder: 'Enter an address',
            addressBarOpensPage: true,
            enableAjaxHook: _ajaxHook,
            useWebViewPool: _webViewPool,
            usePrerenderedPage: widget.usesPrerenderedPage,
          ),
        ),
        if (_contentHeight case final height?)
          CYLExampleTagListView(
            sizesToContent: true,
            configuration: cylExampleTagList([
              CYLExampleTagSection('Reported by the page', [
                CYLExampleTag('content height $height px', subtitle: 'demo.contentHeight: document.documentElement.scrollHeight in CSS px'),
              ]),
            ]),
          ),
      ]);
}

/// [EN] The second-level page of the Browser tab (rule 4): CYLSearchViewController's own search page ([CYLSearchView]),
///      pushed as a full screen route. Its field is the URL field (`urlFieldInput`); its history is the library's
///      suggestion cache (a database, kept between launches), which records every submitted text as the completed
///      address. The page is the library's built-in launch view with two sections
///      (`showsHistoryAndSuggestionsLaunchView`): the history, newest first, with the list's clear button, under the
///      library's own title, and Popular (the shared file), one tag list with the library's default look (rules 16 and
///      18: nothing of the look is set here). It opens with [address] in the field, selected, over the two sections
///      (`showsLaunchViewUntilTextChanges`). A tap on a tag submits it through the page, so it is recorded like a typed
///      address; Go submits what was typed; Cancel, the back arrow and system Back close the page and load nothing.
///      While the person types, the library lists the matching recent and popular addresses itself.
///      TODO (CYLSearchViewController, Flutter package, docs/Examples.md): [CYLSearchView] has no name for the title of
///      the history section (Android `suggestionCacheTitleLabel`), so it is the library's "Recent searches", not
///      "Recent" as in the Android example.
/// [CN] Browser 页的二级页面（规则 4）：CYLSearchViewController 自带的搜索页（[CYLSearchView]），以全屏路由推入。
///      其输入框为 URL 输入框（`urlFieldInput`）；历史记录使用库的建议缓存（数据库，重启后仍在），每次提交的文本都以补全后的地址记录。
///      页面内容是库自带的两分组 launch view（`showsHistoryAndSuggestionsLaunchView`）：历史记录（最新在前，带列表自带的清除按钮，
///      标题为库的默认值）与 Popular（共用文件），同一个标签列表，外观为库的默认值（规则 16 与 18：这里不设置任何外观）。
///      打开时输入框内是 [address] 并被选中，两个分组同时显示（`showsLaunchViewUntilTextChanges`）。点击标签会通过该页面提交，
///      因此与输入的地址一样被记录；“前往”提交输入的内容；取消、返回箭头与系统返回键关闭页面且不加载任何内容。
///      输入过程中，匹配的最近与热门地址由库自行列出。
///      TODO（CYLSearchViewController 的 Flutter 包，见 docs/Examples.md）：[CYLSearchView] 没有设置历史分组标题的名称
///      （Android 为 `suggestionCacheTitleLabel`），因此标题是库的 “Recent searches”，而不是 Android 示例中的 “Recent”。
class CYLExampleAddressPage extends StatefulWidget {
  const CYLExampleAddressPage({super.key, required this.popularAddresses, this.address});

  final List<String> popularAddresses;

  /// [EN] The address the Browser tab's field shows. [CN] Browser 页地址栏当前显示的地址。
  final String? address;

  @override
  State<CYLExampleAddressPage> createState() => _CYLExampleAddressPageState();
}

class _CYLExampleAddressPageState extends State<CYLExampleAddressPage> {
  bool _closed = false;

  // [EN] The route is popped once: with the submitted text, or with nothing. [CN] 路由只弹出一次：带上提交的文本，或不带任何内容。
  void _close([String? address]) {
    if (_closed || !mounted) return;
    _closed = true;
    Navigator.of(context).pop(address);
  }

  @override
  Widget build(BuildContext context) => ColoredBox(
        color: cylExamplePageColor(context),
        child: CYLSearchView(
          query: widget.address,
          placeholder: 'Enter an address',
          urlFieldInput: true,
          suggestionCacheName: 'CYLWebViewExampleAddresses',
          suggestions: widget.popularAddresses,
          submitsOnSuggestionSelection: true,
          // [EN] The title of the second section (text, not look). [CN] 第二个分组的标题（文字内容，不是外观）。
          suggestionsSectionTitle: 'Popular',
          showsHistoryAndSuggestionsLaunchView: true,
          showsLaunchViewUntilTextChanges: true,
          // [EN] The page records the text; the Browser tab loads it. [CN] 页面记录该文本；由 Browser 页加载。
          onSubmitted: (text) => _close(text.trim()),
          onClose: _close,
        ),
      );
}

/// [EN] The Demos tab (rule 2): the shared catalog as a tag list that is the page. A long press shows the subtitle; a
///      tap opens the item's page in [CYLExampleDemoPage].
/// [CN] Demos 页（规则 2）：共用目录以标签列表展示，列表即页面。长按显示副标题；点击在 [CYLExampleDemoPage] 中打开该项的页面。
class CYLExampleDemosPage extends StatelessWidget {
  const CYLExampleDemosPage({super.key, required this.catalog});

  final CYLExampleCatalog catalog;

  @override
  Widget build(BuildContext context) => CYLExampleTagListView(
        configuration: catalog.configuration,
        onTap: (tap) => cylOpenDemo(context, cylShownSections(catalog.sections)[tap.section].tags[tap.item]),
      );
}

/// [EN] Opens the page of a catalog tag; a tag without a page does nothing. [CN] 打开目录标签的页面；没有页面的标签不做任何事。
void cylOpenDemo(BuildContext context, CYLExampleTag tag) {
  final page = tag.page;
  if (page == null) return;
  Navigator.of(context).push(cylExampleRoute<void>((_) => CYLExampleDemoPage(url: '$cylExampleSharedRoot$page')));
}

/// [EN] One demo of the catalog, pushed from the Demos and About tabs: the plugin's container with the demo module. Its
///      address field edits in place. The shared page does not read `location.hash`, so it runs every check (docs/Examples.md).
///      Its web view comes from the core's pool and goes back to it when the page is closed (`useWebViewPool`).
/// [CN] 示例目录中的单个示例，从 Demos 页与 About 页打开：插件的容器加上演示模块。其地址栏原地编辑。
///      共用页面不读取 `location.hash`，因此会执行全部检查（见 docs/Examples.md）。其 WebView 取自核心的复用池，页面关闭时归还（`useWebViewPool`）。
class CYLExampleDemoPage extends StatefulWidget {
  const CYLExampleDemoPage({super.key, required this.url});

  final String url;

  @override
  State<CYLExampleDemoPage> createState() => _CYLExampleDemoPageState();
}

class _CYLExampleDemoPageState extends State<CYLExampleDemoPage> {
  final CYLWebViewController _controller = CYLWebViewController();

  @override
  void initState() {
    super.initState();
    cylRegisterDemoModule(_controller);
    _controller.loadUrl(widget.url);
  }

  @override
  Widget build(BuildContext context) =>
      ColoredBox(color: cylExamplePageColor(context), child: SafeArea(child: CYLWebView(controller: _controller, useWebViewPool: true)));
}

/// [EN] The Events tab: a tag dispatches `demoEvent` from native (`controller.dispatchEvent`), the shared page below
///      writes what its `on()` listener got into its log, and the section Reported lists what the core reported for
///      this page, newest first (bridge ready, the steps of the load, each dispatched event). [onUnreadChanged] gets the
///      number of events dispatched since the tab was last shown, for the tab's badge; showing the tab marks them read.
///      The dispatch control and the reported events are tags of one CollectionViewClassifyMenu list (rule 16).
/// [CN] Events 页：一个标签从原生派发 `demoEvent`（`controller.dispatchEvent`），下方的共用页面把 `on()` 监听到的内容写入其日志，
///      Reported 分组按从新到旧列出核心为本页面报告的内容（桥就绪、加载的各个步骤、每次派发的事件）。
///      [onUnreadChanged] 接收自上次显示该 Tab 以来派发的事件数，用于 Tab 角标；显示该 Tab 即视为已读。
///      派发控件与报告的事件都是同一个 CollectionViewClassifyMenu 列表中的标签（规则 16）。
class CYLExampleEventsPage extends StatefulWidget {
  const CYLExampleEventsPage({super.key, required this.isShown, required this.foldRows, required this.onUnreadChanged});

  /// [EN] Whether the tab is the selected one. [CN] 该 Tab 是否为选中状态。
  final bool isShown;

  /// [EN] The rows of reported events before the list folds (the catalog's `foldRows`). [CN] 报告的事件在折叠前显示的行数（目录的 `foldRows`）。
  final int foldRows;
  final ValueChanged<int> onUnreadChanged;

  @override
  State<CYLExampleEventsPage> createState() => _CYLExampleEventsPageState();
}

class _CYLExampleEventsPageState extends State<CYLExampleEventsPage> {
  static const String _dispatchTitle = 'dispatchEvent("demoEvent")';

  final CYLWebViewController _controller = CYLWebViewController();
  final List<String> _reported = [];
  int _dispatched = 0;
  int _unread = 0;

  @override
  void initState() {
    super.initState();
    // [EN] The page asks for one event when it loads; its report is the Self-check page's business, not logged here.
    // [CN] 页面加载时会请求一次事件；其自检报告由 Self-check 页负责，这里不写日志。
    cylRegisterDemoModule(_controller, logsReport: false, onEventDispatched: () => _eventDispatched('asked by the page'));
    _controller.onBridgeReady = () => _report('bridge ready');
    _controller.onLoadStateChanged = (state) {
      if (state.phase != CYLWebViewLoadPhase.progress) _report('load ${state.phase.name}');
    };
    _controller.loadUrl(cylExamplePage);
  }

  @override
  void didUpdateWidget(CYLExampleEventsPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isShown && !oldWidget.isShown && _unread > 0) {
      _unread = 0;
      WidgetsBinding.instance.addPostFrameCallback((_) => widget.onUnreadChanged(0));
    }
  }

  void _report(String event) {
    if (mounted) setState(() => _reported.insert(0, event));
  }

  void _eventDispatched(String origin) {
    _dispatched += 1;
    _report('demoEvent $_dispatched ($origin)');
    if (widget.isShown) return;
    _unread += 1;
    widget.onUnreadChanged(_unread);
  }

  Future<void> _dispatch() async {
    await _controller.dispatchEvent('demoEvent', {'from': 'native', 'count': _dispatched + 1});
    _eventDispatched('from native');
  }

  @override
  Widget build(BuildContext context) {
    final sections = [
      const CYLExampleTagSection('Native to page', [
        CYLExampleTag(_dispatchTitle, subtitle: 'Dispatches demoEvent to the page below, which logs what its on() listener got'),
      ]),
      CYLExampleTagSection('Reported', [for (final event in _reported) CYLExampleTag(event)]),
    ];
    return Column(children: [
      CYLExampleTagListView(
        sizesToContent: true,
        configuration: cylExampleTagList(sections, more: {
          'defaultVisibleRows': widget.foldRows,
          'foldControl': {'position': 'tail', 'content': 'icon'},
        }),
        onTap: (tap) {
          if (tap.title == _dispatchTitle) _dispatch();
        },
      ),
      // [EN] No address field on this page. [CN] 本页不显示地址栏。
      Expanded(child: CYLWebView(controller: _controller, addressBarVisible: false)),
    ]);
  }
}

/// [EN] The Self-check page, behind the plus button: the shared page runs every check, and its `report` data is shown
///      below it as a tag list (rule 14): one tag per check, its state in the icon and the subtitle, the pass count in
///      the section title. The list takes no space until the report arrives.
/// [CN] Self-check 页（PlusButton 的页面）：共用页面执行全部检查，其 `report` 数据在下方以标签列表展示（规则 14）：
///      每项检查一个标签，状态体现在图标与副标题上，分组标题为通过数量。报告到达之前列表不占空间。
class CYLExampleSelfCheckPage extends StatefulWidget {
  const CYLExampleSelfCheckPage({super.key});

  @override
  State<CYLExampleSelfCheckPage> createState() => _CYLExampleSelfCheckPageState();
}

class _CYLExampleSelfCheckPageState extends State<CYLExampleSelfCheckPage> {
  final CYLWebViewController _controller = CYLWebViewController();
  Map<String, Object?>? _report;

  @override
  void initState() {
    super.initState();
    cylRegisterDemoModule(_controller, onReport: (report) => setState(() => _report = report));
    // [EN] The check list belongs to one page. [CN] 检查列表只属于当前页面。
    _controller.onLoadStateChanged = (state) {
      if (state.phase == CYLWebViewLoadPhase.started) setState(() => _report = null);
    };
    _controller.loadUrl(cylExamplePage);
  }

  @override
  Widget build(BuildContext context) => Column(children: [
        Expanded(child: CYLWebView(controller: _controller, addressBarVisible: false)),
        if (_report case final report?)
          CYLExampleTagListView(sizesToContent: true, configuration: cylExampleTagList(cylCheckListSections(report))),
      ]);
}

/// [EN] The About tab: a search field (CYLSearch's `CYLSearchBarView` with the navigation preset, rule 15) above one
///      tag list that is the page ([cylAboutSections]). With no match the list has no section and shows what the library
///      shows for an empty list. A long press shows the subtitle; a tap on a catalog title opens its page, as on the Demos tab.
/// [CN] About 页：搜索框（CYLSearch 的 `CYLSearchBarView`，导航栏预设，规则 15）位于作为页面的标签列表上方（[cylAboutSections]）。
///      没有匹配时列表没有分组，显示库对空列表的默认表现。长按显示副标题；点击目录标题打开其页面，与 Demos 页相同。
class CYLExampleAboutPage extends StatefulWidget {
  const CYLExampleAboutPage({super.key, required this.version, required this.catalog});

  final String version;
  final CYLExampleCatalog catalog;

  @override
  State<CYLExampleAboutPage> createState() => _CYLExampleAboutPageState();
}

class _CYLExampleAboutPageState extends State<CYLExampleAboutPage> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final sections = cylAboutSections([
      CYLExampleTag('version ${widget.version}', subtitle: 'The version of the example app'),
      const CYLExampleTag('platform flutter-android', subtitle: 'The platform id the demo module reports (deviceInfo)'),
      // [EN] The widgets of this example set no `allowedOriginRules`: the library's default, every origin. [CN] 本示例的组件未设置 `allowedOriginRules`：使用库的默认值，即所有来源。
      const CYLExampleTag('origin *', subtitle: 'allowedOriginRules: pages of this origin get the bridge'),
    ], widget.catalog.tags, _query);
    final shown = cylShownSections(sections);
    return Column(children: [
      // [EN] The height of CYLSearch's navigation bar; the bar itself is the library's. [CN] 高度取 CYLSearch 导航栏的高度；导航栏本身由库提供。
      SizedBox(
        height: CYLSearchNavigationBar.standardHeight,
        child: CYLSearchBarView(
          preset: CYLSearchBarPreset.navigationField,
          embedsInNavigationBar: true,
          placeholder: 'Search the catalog',
          onTextChanged: (text) => setState(() => _query = text),
        ),
      ),
      Expanded(
        child: CYLExampleTagListView(
          configuration: cylExampleTagList(sections),
          onTap: (tap) => cylOpenDemo(context, shown[tap.section].tags[tap.item]),
        ),
      ),
    ]);
  }
}
