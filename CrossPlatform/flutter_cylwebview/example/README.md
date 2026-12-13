# cyl_web_view_controller_example

**[EN]** The example design of docs/Examples.md (docs/instructions/examples.md, rules 1 to 4) on Flutter, Android side:

- Root: CYLTabBarController's `CYLTabBar` (package `cyl_tab_bar_controller`) made from the shared file
  `Example-Shared/Configurations/cyl_tabbar_configuration.json` (`configurationRoute`): Browser, Demos, Events, About and
  the plus button with its Self-check page. `MainActivity` is a `FlutterFragmentActivity`, which the tab bar needs.
  The images the shared file names are `Example-Shared/images`, put into the app's resources by the build
  (`android/app/build.gradle.kts`, task `cylCopySharedTabImages`), so no copy is kept. TODO (CYLTabBarController): the
  plus button of the shared file is given again, unchanged, because the host reports a tap only for a plus button
  given to it directly (`lib/main.dart`; docs/Examples.md).
- Browser: `CYLWebView`, the plugin's native container with its address field. A tap on the field opens the second-level
  page: CYLSearch's `CYLSearchView` (package `cyl_search_view_controller`) with recent and popular addresses as a
  CollectionViewClassifyMenu tag list (`cyl_collection_view_classify_menu`).
- Demos: `Example-Shared/catalog/cyl_webview_catalog.json` as a tag list; a tap opens the page in a pushed `CYLWebView`.
- Events: a tag dispatches `demoEvent`; what the core reports is listed as tags; the tab's badge counts unread events.
- Self-check (plus button): the shared page and its `report` as a tag list.
- About: CYLSearch's `CYLSearchBarView` above a tag list; typing filters the catalog titles.

The three libraries are taken by commit (`pubspec.yaml`: git `ref` and `path`). `Example-Shared` is an Android assets
folder of the app (`android/app/build.gradle.kts`, as in `Example-Android/app`): the page is
`file:///android_asset/web/index.html`, the tab bar reads its file from there, and Dart reads the catalog and the
addresses through the method channel of `MainActivity.kt`, so no file is copied. The `demo` module is in
`MainActivity.kt` (`deviceInfo`, answered synchronously) and in `lib/cyl_example_pages.dart` (`echo`, `sendEvent`,
`report`, `contentHeight`, reached through the native module's method mapper). Run on Android: `flutter run`; tests: `flutter test`.
There is no `ios` folder yet (docs/CrossPlatform.md, decision 4). Open points and library gaps: docs/Examples.md,
"Flutter example design".

From master (merged 2026-12-13; docs/Examples.md, "Merge of master into feat/cross-platform"): the web views of the
Browser tab and of a pushed demo come from the core's pool (`useWebViewPool`), and two optional cases are chosen when
the app is built (`lib/main.dart`); both act on the Browser tab. `--dart-define=CYL_DEMO_PAGE=file:///android_asset/web/height.html`
makes the content height page the tab's first page (the log has `CYLWebViewDemo contentHeight 3000`, then `4500`, and a
tag under the page shows the value; the same page can be typed on the address page of the normal build), and
`--dart-define=CYL_DEMO_PRERENDER=true` loads the tab's first page off screen before the first frame
(`CYLWebViewPreloader.prerender`, `usePrerenderedPage`).

**[CN]** docs/Examples.md 的示例设计（docs/instructions/examples.md 规则 1 至 4）在 Flutter（Android 侧）上的实现：

- 根：CYLTabBarController 的 `CYLTabBar`（包 `cyl_tab_bar_controller`），由共用文件
  `Example-Shared/Configurations/cyl_tabbar_configuration.json` 创建（`configurationRoute`）：Browser、Demos、Events、About
  以及带 Self-check 页面的 PlusButton。`MainActivity` 是 TabBar 所需的 `FlutterFragmentActivity`。
  共用文件引用的图片即 `Example-Shared/images`，由构建放入 App 资源（`android/app/build.gradle.kts`，任务
  `cylCopySharedTabImages`），因此不保留副本。TODO（CYLTabBarController）：共用文件的 PlusButton 原样再传一次，
  因为宿主只对直接传入的 PlusButton 上报点击（`lib/main.dart`；docs/Examples.md）。
- Browser：`CYLWebView`，即插件的原生容器及其地址栏。点击地址栏打开二级页面：CYLSearch 的 `CYLSearchView`
  （包 `cyl_search_view_controller`），最近与热门地址以 CollectionViewClassifyMenu 标签列表（`cyl_collection_view_classify_menu`）展示。
- Demos：`Example-Shared/catalog/cyl_webview_catalog.json` 以标签列表展示；点击在推入的 `CYLWebView` 中打开页面。
- Events：一个标签派发 `demoEvent`；核心报告的内容以标签列出；Tab 角标显示未读事件数。
- Self-check（PlusButton）：共用页面及其 `report` 的标签列表。
- About：CYLSearch 的 `CYLSearchBarView` 位于标签列表上方；输入时筛选目录标题。

三个库均按提交依赖（`pubspec.yaml`：git `ref` 与 `path`）。`Example-Shared` 是本 App 的 Android assets 目录
（`android/app/build.gradle.kts`，与 `Example-Android/app` 相同）：页面为 `file:///android_asset/web/index.html`，
TabBar 从那里读取其配置文件，Dart 通过 `MainActivity.kt` 的 method channel 读取示例目录与地址，因此不复制任何文件。
`demo` 模块分两处：`MainActivity.kt`（`deviceInfo`，同步应答）与 `lib/cyl_example_pages.dart`（`echo`、`sendEvent`、`report`、`contentHeight`，
经原生模块的方法映射到达）。在 Android 上运行：`flutter run`；测试：`flutter test`。目前没有 `ios` 目录
（docs/CrossPlatform.md 决策 4）。未完成项与各库的缺口：docs/Examples.md「Flutter example design」。

来自 master（2026-12-13 合并；见 docs/Examples.md「Merge of master into feat/cross-platform」）：Browser 页与被推入示例页的 WebView
取自核心的复用池（`useWebViewPool`）；另有两个在构建 App 时选择的可选用例（`lib/main.dart`），均作用于 Browser 页。
`--dart-define=CYL_DEMO_PAGE=file:///android_asset/web/height.html` 把内容高度页面作为该页的第一个页面
（日志依次为 `CYLWebViewDemo contentHeight 3000`、`4500`，页面下方的标签显示该数值；普通构建也可以在地址页面中输入同一地址）；
`--dart-define=CYL_DEMO_PRERENDER=true` 在第一帧之前离屏加载该页的第一个页面（`CYLWebViewPreloader.prerender`、`usePrerenderedPage`）。
