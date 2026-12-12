# Examples: one design for every platform / 所有平台的统一示例设计

> 2026-12-12, owner prompt (verbatim): "advisor 为各个平台设计example 演示，最大限度地利用Example 中使用CYLTabBar，CVCM， CYLSearch 。为instructions文件更新example tag 新增或者更新该tag文档，为所有平台设计example"
>
> English: Design example demos for every platform that use CYLTabBar, CVCM and CYLSearch as much as possible, and update the
> example tag of the instruction files.

Rules: [docs/instructions/examples.md](instructions/examples.md) (tag `examples`).

## The design / 设计

**[EN]** Four screens, the same on every platform. Data: `Example-Shared/Configurations/cyl_tabbar_configuration.json` (tabs and
plus button), `Example-Shared/catalog/cyl_webview_catalog.json` (the demo tags), `Example-Shared/web/index.html` (the page),
`Example-Shared/catalog/cyl_webview_addresses.json` (added 2026-12-13; key `popular`: the popular addresses of the Browser tab's
second-level page, in order. An entry without a scheme, `web/index.html`, is a file of `Example-Shared`, as the catalog's `page` is: each
platform turns it into the address of its bundled copy. The two `localhost:8765` entries are pages of `scripts/origin-test-server.js`
on its default port. Read by the Android example; the other platforms read the same file when they build the page.)

| Screen | Uses | What it shows |
|:---|:---|:---|
| Root | CYLTabBarController | Four tabs (Browser, Demos, Events, About) and a raised plus button with its own page (Self-check), built from the configuration file. |
| Browser | CYLSearchBarView, the web view | The navigation bar holds the whole search bar with the default search button; its text is the address, with the URL field behaviour of rule 11 (URL keyboard, Go, the text follows the page). Tapping it pushes the second-level page (recent and popular addresses as tag lists, CollectionViewClassifyMenu); choosing one loads it in the web view of CYLWebViewController. |
| Demos | CollectionViewClassifyMenu | The catalog as a tag list: Liquid Glass tags on a gradient page, 3 rows then the tail control, long press shows the subtitle. A tap opens `Example-Shared/web/index.html#<id>` in a pushed web view page that runs that one demo. |
| Events | CYLTabBarController badge, the web view | `dispatchEvent` from native (a button and the badge count) and the page's `on()` log; the tab badge shows the unread events. |
| Self-check (plus) | CYLWebViewController, CollectionViewClassifyMenu | Runs every check of the shared page; the results are a tag list, one tag per check (rule 14), with the pass count (`CYLWebViewDemo` log tag). |
| About | CYLSearchBarView | The version, the platform id, the origin rules in force and a search over the catalog titles. |

**[CN]** 四个页面，所有平台一致。数据文件：tab 配置、示例目录（标签）、共用网页，均放在 `Example-Shared/`。

## Dependency matrix / 依赖矩阵 (newest commit on any branch, 2026-12-12)

| Library | Commit | Android | HarmonyOS | Flutter | React Native | Mini Program | iOS |
|:---|:---|:---|:---|:---|:---|:---|:---|
| CYLTabBarController `4ef01dc2` | `git log --remotes -1` | `:cyltabbar` by `pinnedCheckout` | `cyltabbar` (`file:` vendor) | `flutter_cyltabbar` (git ref + path) | `react-native-cyltabbar` (`portal:`) | TODO: check its mini program component | Mac |
| CollectionViewClassifyMenu `2e6ff2f7` | | `:classifymenu` by `pinnedCheckout` | `@cyl/classifymenu` (`file:` vendor) | `cyl_collection_view_classify_menu` (git ref `d2fd13be` + path `flutter/cyl_tag_list`) | `cyl-collection-view-classify-menu-react-native` (`portal:` under `vendor/`, `d2fd13be`) | glass tag style (its mini program) | Mac |
| CYLSearchViewController `730aee37` | | `:cylsearch` (android/merged) | `cylsearch` | `flutter_cylsearch` | `react-native-cylsearch` | `cyl-search-bar` | Mac |

The mechanism is copied from `CYLSearchViewController/android/merged/settings.gradle.kts` (`pinnedCheckout`) and from its
`CrossPlatform` and `harmonyos` examples. The commits are written in each platform's own file and refreshed before a build.

## Status per platform / 各平台状态

| Platform | Root tab bar | Browser + search bar | Demos tag list | Self-check | Evidence |
|:---|:---|:---|:---|:---|:---|
| Android (`Example-Android/app`) | done: `CYLTabBarController.tabBarControllerWithConfigurationFile` on the shared file, four tabs and the plus button with its page: on the emulator | the core's container in a tab (`CYLWebViewFragment`, address field of rules 10, 11, 13, progress HUD, error page, pull to refresh, [Lifecycle.md](Lifecycle.md)): on the emulator. A tap on the field opens the second-level page (rule 4): CYLSearch's `CYLSearchView` with the URL field, its history as Recent and the shared file as Popular, two sections of one tag list: on the emulator (log of 2026-12-13, "the pages still missing") | the catalog as a `CYLTagListView`, three sections, long press shows the subtitle, a tap opens the page in `CYLWebViewActivity`: on the emulator. TODO: the gradient (the Mac session's colours), the icons (no Android image under the catalog's names in the libraries), the fold (no section has more than 3 rows); the page does not read `#<id>` | behind the plus button, the results as a tag list (rule 14): on the emulator, 6 of 6 | local screenshots (`ex-android-*.png`, `ex2-android-*.png`), not yet in the image repository. About tab: a `CYLSearchBarView` above the list filters the catalog titles: on the emulator |
| HarmonyOS (`CrossPlatform/harmonyos-cylwebview/entry`) | TODO | address field only, the core's (`CYLWebViewContainer`, `cylWebViewAddressBar()`, rules 10, 11, 13; one screen, no tab, no second-level page), with the core's progress as a thin top bar, the `PageLoadFailed` error page with the address, the error and Retry, pull to refresh and page lifecycle (one logging cleanup per page; [Lifecycle.md](Lifecycle.md), "HarmonyOS", log of 2026-12-13 "top bar and `PageLoadFailed`"; built from the pins alone, CYLSearch `cd867e1d`): on the emulator | TODO | the results as a tag list below the web view (`CYLTagListView`, rule 14) in CollectionViewClassifyMenu's default style with its Liquid Glass and nothing else of the look (rule 18), with the list title "Self-check: 7 of 7 passed" right above the board; not yet behind a plus button; passed and failed differ by shape, not colour (SVG images are tinted; TODO: bitmaps); since CollectionViewClassifyMenu `da216876` the list is filled with `title` and `replaceTags`, as the Android example's, and shows glass pills with a rim on a glass board with a rim, with no `showsSectionHeaders` and no `backgroundColor` in the example (section "Tag list", 2026-12-13, round 3): on the emulator, 7 of 7 | local screenshots (`life-harmony-*.jpeg`, `life-harmony2-*.jpeg`, `life-harmony3-*.jpeg`, `life-harmony4-default.jpeg`), not yet in the image repository |
| Flutter (`CrossPlatform/flutter_cylwebview/example`) | TODO | address field only, the core's (the plugin hosts `CYLWebViewContainer`, rules 10, 11, 13; one screen, no tab, no second-level page), with the core's HUD, error page and pull to refresh ([Lifecycle.md](Lifecycle.md), log of 2026-12-13): on the emulator | TODO | the results as a tag list below the web view (`CylTagListView` of CollectionViewClassifyMenu's Flutter package, rule 14; the default style with the default Liquid Glass, rule 18), not yet behind a plus button; passed and failed differ by shape, not colour (the icons are tinted): on the emulator, 6 of 6 and 7 of 7 over http | local screenshots (`life-flutter-*.png`), not yet in the image repository |
| React Native (`CrossPlatform/react-native-cylwebview/example`) | TODO | address field only, the core's (the Fabric view hosts `CYLWebViewContainer`, rules 10, 11, 13; one screen, no tab, no second-level page), with the core's HUD, error page and pull to refresh ([Lifecycle.md](Lifecycle.md), log of 2026-12-13): on the emulator | TODO | the results as a tag list below the web view (`CylTagListView` of CollectionViewClassifyMenu's React Native package, rule 14; the default style with the default Liquid Glass, rule 18), not yet behind a plus button; passed and failed differ by shape, not colour (the icons are tinted): on the emulator, 6 of 6 and 7 of 7 over http | local screenshots (`life-rn-*.png`), not yet in the image repository |
| Mini Program (`CrossPlatform/wechat-miniprogram-cylwebview/example`) | TODO | written, not run: an address page with the core's `cyl-web-address-bar` (CYLSearch's `cyl-search-bar`; Go, scheme, Cancel) and the history as a tag list with the library's clear button (section key `showsClearButton`, event `clearbuttontap`, CollectionViewClassifyMenu `da216876`); the web view is on the next page, because a `web-view` fills its page; a failed load shows a page with `cyl-placeholder` and Retry ([Lifecycle.md](Lifecycle.md), "Mini Program"). No tab, no second-level page | TODO | written, not run: the results as a tag list on the address page after the return (rule 14; a sectioned `cyl-tag-list` with the default style and the default Liquid Glass, rule 18, as the history is); the report arrives when the page of the web-view is left | none: it needs a real AppID and a business domain; node tests only. WeChat DevTools tried 2026-12-13 for the address page: `open_project_window` answered `APPID_ERROR` twice with the placeholder AppID (section "Tag list", round 3) |
| iOS (`CYLWebViewControllerDemo`) | TODO (Mac) | TODO (Mac) | TODO (Mac) | exists | none yet |

TODO (open, owner or Mac): the gradient colours of the page (the Mac session's values, not invented); the iOS rows; the
SPM products of the three libraries for the iOS demo; the Mini Program tab bar and tag list components, if they do not exist.

## Task: address field and check list (2026-12-12)

> Owner prompt (verbatim): "example tag更新，如下， URL 地址输入框，使用CYLSearch， 如有必要更新CYLSearch 增加URL输入框样式，如有必要，可以在本项目的core层面， 依赖CYLSearch以方便完成默认地址输入框展示，以及后续行为继承。 以满足 URL地址输入框完整需求。 check list复用 CVCM组件，"
>
> English: in [instructions/examples.md](instructions/examples.md), rules 10 to 14. The owner also asked to carry the rule out once in this task.

| | 100 | 60 |
|:---|:---|:---|
| Rule written (20) | tag file, `AGENTS.md` summary, skill file, this document | tag file |
| Address field (50) | every item of rule 11 on every non-iOS platform, shown on an emulator; gaps added in CYLSearch and pinned | Android: the field is `CYLSearchBarView`, typing an address and Go loads it, the text follows the page, shown on the emulator |
| Check list (30) | a tag list on every non-iOS platform, with screenshots | Android: the results as a tag list on the emulator |

Status (2026-12-12): rule written 20 of 20; address field 30 of 50 (the 60 level: Android, on the emulator); check list 18 of 30
(the 60 level: Android, on the emulator). 68 of 100. TODO: the lines below.

### Log / 记录

- 2026-12-12, Android (`Example-Android/app` only; the library `Example-Android/cylwebview` is unchanged and has no new
  dependency. Rule 13 allows a dependency of the core on CYLSearch; it was not needed for the example and was not added.)
  **[CN]** 仅改动 Android 演示应用；库 `cylwebview` 未改动、未新增依赖（规则 13 允许但不要求核心依赖 CYLSearch）。
  - Build: AGP 9.2.1, Kotlin 2.2.20, Gradle 9.4.1 (was 8.7.3, 2.0.21, 8.14.3; `cross-platform.yml` follows).
    `settings.gradle.kts` has CYLSearchViewController's `pinnedCheckout` (from its `android/merged/settings.gradle.kts` at
    `76024bdb`) and checks CYLSearchViewController out into `.cyl-deps/`. Its Android project is then an included build, as
    in its own Flutter and React Native examples, not a set of modules of this build: `cylsearch/build.gradle.kts` reads
    `rootProject.file("../../CYLSearchViewController.podspec")`, which only exists under its own root. That build's settings
    file checks out the three other libraries with the same `pinnedCheckout`; the commits come from this project's
    `gradle.properties`, passed on as project properties.
  - Commits pinned (the newest commit on any branch of each repository, by committer date, read from GitHub on 2026-12-12 at about 08:35 UTC):
    CYLSearchViewController `76024bdb9ab8d39a550c64da42cb7bdfe8e8063a`, CYLTabBarController
    `d4d9f76caaa3e8121fb721b3ed61c6dfb4c37eac`, CollectionViewClassifyMenu `e9d73509c87500e6db347943af9a98d301cf0b03`,
    CYLTableViewPlaceHolder `37c520610a4efc9a493ae977e693a71334447dec`. After the build each checkout's `HEAD` was that commit.
  - Ran: `gradle -p Example-Android :cylwebview:testDebugUnitTest :app:assembleDebug`: build successful, 18 tests, 0 failed.
  - Address field (rule 11), each item with the public API of `CYLSearchBarView` that does it:

    | Item | API | On the emulator (`emulator-5558`, API 37) |
    |:---|:---|:---|
    | The field, navigation preset | `applyPreset(CYLSearchBarPreset.NavigationField)`, `embedInToolbar(activity, content)` | shown above the web view |
    | URL keyboard | `keyboardType` (`TYPE_CLASS_TEXT or TYPE_TEXT_VARIATION_URI`) | the keyboard with `/` and `.` keys was shown |
    | No autocorrection, no capitalisation | `autocorrectionType = No`, `autocapitalizationType = None` | set; not observable with `adb shell input text` |
    | Return key is Go and loads the text | `returnKeyType = IME_ACTION_GO`, `searchBarViewSearchButtonClicked`, `hideKeyboard()` | Enter loaded the typed address |
    | A text without a scheme gets one | none in CYLSearch: done in the example's delegate (http for localhost, https otherwise) | `localhost:8765/index.html` became `http://localhost:8765/index.html` |
    | The text follows the page | `text`, set from `doUpdateVisitedHistory` unless `isActive` | followed the first page, a typed page and Back; a redirect was not tried |
    | Focus selects the whole text | no property: the public `textField` (`setSelectAllOnFocus`) | typing after a tap replaced the whole address |
    | Cancel puts the current address back | `showsCancelButtonWhenEditing`, `searchBarViewCancelButtonClicked`, `searchBarViewDidEndEditing` | Cancel after typing `example.org` restored the address |
    | Loading state with a way to stop | none | left out (the progress bar of `CYLWebViewActivity` is unchanged in code; not observed) |

  - Check list (rule 14): the `report` data becomes one `CYLTag` per check in a `CYLTagListView` below the web view
    (`replaceTags`); the state is the tag's `image` (a green check or a red cross, kept in its own colours with
    `cyl_imageWithRenderingModeAlwaysOriginal()`) and its `subtitle`; the list's `title` has the pass count. The page is unchanged.
  - Emulator run: the bundled page: `report {"globals":true,"syncCall":true,"ajaxHookOff":true,"call":true,"failure":true,"event":true}`,
    six tags. After a tap on the field, `adb shell input text "localhost:8765/index.html"` and Enter (with
    `scripts/origin-test-server.js` and `adb reverse`): the field shows `http://localhost:8765/index.html`,
    `report {"globals":true,"cookie":true,"syncCall":true,"ajaxHookOff":true,"call":true,"failure":true,"event":true}`, seven tags.
    `/frame.html` the same way: the field shows it; Back: the field shows `http://localhost:8765/index.html` again. The debug
    extras `url` and `origins` still work: with `origins = http://localhost:8765` the page from `localhost` loaded and reported;
    the page from `127.0.0.1` loaded and logcat had no `bridge ready` and no `report` line.
  - Not run: the workflow on GitHub with Gradle 9.4.1 (its Android job now clones the four repositories while the settings
    file is evaluated); a release build; the Flutter and React Native examples (they compile the library's sources, which did
    not change); a failing check (the red tag was not seen); a long press on a tag; dark mode; a phone.

- 2026-12-12, Android, rule 13 carried out (tag `lifecycle`; details and results in [Lifecycle.md](Lifecycle.md), log).
  **[CN]** Android：落实规则 13（标签 `lifecycle`；细节与结果见 Lifecycle.md 的记录）。
  - The library `Example-Android/cylwebview` now depends on CYLSearchViewController (one `api` line). The address field moved from the
    example into `CYLWebViewActivity`: `createAddressBar()` (default shown; null hides it), `addressForInput(text)`, `onAddressChanged(url)`
    and the `CYLSearchBarViewDelegate` methods, all open. `MainActivity` only sets the placeholder text, adds the check list to
    `contentView` and clears it in `onPageStarted`.
  - The Flutter and React Native plugins have the same dependency; both examples were built again (`flutter build apk --debug`,
    `:app:assembleDebug`). Not run on the emulator after this change.
  - Emulator, the Android example: the bundled page reports the six checks true; typing `localhost:8765/tall.html` and Enter loads it and
    the field shows `http://localhost:8765/tall.html`; Cancel after typing restores the address.

- 2026-12-12, HarmonyOS, rules 10, 11, 13 and 14 (`CrossPlatform/harmonyos-cylwebview`; details, gaps and results in
  [Lifecycle.md](Lifecycle.md), "HarmonyOS" and its log; not committed by this session).
  **[CN]** 鸿蒙：落实规则 10、11、13、14（细节、缺口与结果见 Lifecycle.md「HarmonyOS」及其记录；本会话未提交）。
  - The address field is the core's (`CYLWebViewContainer`, `cylWebViewAddressBar()`: `CYLSearchBarView` with the navigation preset,
    `keyboardType = InputType.URL`, `returnKeyType = EnterKeyType.Go`, `showsCancelButtonWhenEditing`); the example sets the placeholder
    text only. On the emulator: the URL keyboard; Enter loaded `localhost:8766/tall.html` as `http://localhost:8766/tall.html`; the text
    followed the first page, a typed page and Back; typing after a tap replaced the whole address; Cancel restored it.
    Not in CYLSearch's HarmonyOS library: scheme completion and select all on focus (both done in the core), properties for
    autocorrection and autocapitalisation, a loading state, a URL preset.
  - Check list (rule 14): one tag per check in CollectionViewClassifyMenu's `CYLTagListView` below the web view (`CYLMenuDataSource`:
    title, image, subtitle for the long press; the list's `title` has the pass count). On the emulator: "Self-check: 7 of 7 passed" with
    seven tags for the bundled page, eight over http. A failing check and a long press were not seen.
  - The debug parameters `url` and `origins` still work (Lifecycle.md, log).

- 2026-12-12, Android, the design of this document (rules 1 to 4) in `Example-Android/app`; not committed by this session.
  **[CN]** Android：在 `Example-Android/app` 中实现本文档的设计（规则 1 至 4）；本会话未提交。
  - Root: `CYLTabBarController.tabBarControllerWithConfigurationFile(activity, "Configurations/cyl_tabbar_configuration.json")`: the shared file itself (the
    assets root is `Example-Shared`), as CYLSearchViewController's Android example does with its own file. Pages by page identifier in
    `CYLTabBarPageRegistry` (`browser`, `demos`, `events`, `about`, `selfcheck`). `:cyltabbar` comes from the pinned checkout: one substitution line in
    `cyl-search.settings.gradle.kts` (`io.github.chenyilong:cyl-tab-bar-controller`), no commit changed. The file names nine images; they are new vector
    drawables of the app (`tab_*.xml`, grey and blue), drawn for this example: the other platforms need images of the same names.
  - Core: a tab page is a fragment, the container was an activity. It is now a class, `CYLWebViewContainer`, shown by `CYLWebViewActivity` and by the new
    `CYLWebViewFragment` ([Lifecycle.md](Lifecycle.md)). The Flutter and React Native examples were built again.
  - Browser: `CYLWebViewFragment`, the container with its address field. A tap on the field edits in place; the second-level page is TODO. The debug
    extras `url` and `origins` act on this tab; `--ei tab <index>` (debug only) selects a tab.
  - Demos: the catalog as one `CYLTagListView` (`CYLMenuDataSource`: three sections), `CYLSearchTagListStyle` defaults with the Liquid Glass
    background, `defaultVisibleRows` = `foldRows`, the tail fold control, `CYLTagLongPressActions.callout`. The page background is the library's default.
    A tap starts `CYLExampleDemoActivity` (a `CYLWebViewActivity`) with `file:///android_asset/web/index.html#<id>`.
  - Events: a button calls `engine.dispatchEvent("demoEvent", {from, count})`; the shared page below logs what its `on()` listener got. The badge
    (`cylShowBadgeValue`) counts the events dispatched since the tab was last opened; opening the tab clears it (`cylClearBadge`). The page asks for one
    event when it loads, and the tab bar creates every tab's page at the start, so the badge shows 1 after the launch.
  - Self-check (plus button): the shared page and, below it, the check list of rule 14; the list is `GONE` until the report arrives.
  - About: tags with the version, `platform android` and one tag per origin rule in force.
  - Ran: `gradle -p Example-Android :cylwebview:testDebugUnitTest :app:assembleDebug`: `BUILD SUCCESSFUL in 1m 2s`, 26 tests, 0 failed.
  - Emulator (`emulator-5558`, API 37; `scripts/origin-test-server.js`, `adb reverse`), each line seen:
    - Launch: the Browser tab with the bundled page, four tabs, the plus button above the bar's top edge, badge 1 on Events;
      `report {"globals":true,"syncCall":true,"ajaxHookOff":true,"call":true,"failure":true,"event":true}`.
    - Demos: three sections, nine tags; a long press on `call` shows "Page calls a native module and gets the answer in a callback"; a tap on
      `syncCall` opens `CYLExampleDemoActivity`, its field shows `file:///android_asset/web/index.html#syncCall`, the same six checks true; Back returns.
    - Events: opening the tab removes the badge; three taps on the button: badge 3 (accessibility text "3 new messages"), the page's log has
      `PASS event: {"from":"native","count":2}`, `3` and `4`.
    - Self-check: `Self-check: 6 of 6 passed`, six tags with green icons, the same `report` line.
    - About: `version 1.0`, `platform android`, `origin *`; with `--es origins http://localhost:8765`: `origin http://localhost:8765`.
    - Browser, typed `localhost:8765/index.html` and Enter: the field shows `http://localhost:8765/index.html`,
      `report {"globals":true,"cookie":true,"syncCall":true,"ajaxHookOff":true,"call":true,"failure":true,"event":true}`; Back: the field shows the page before.
    - `--es url http://localhost:8765/index.html --es origins http://localhost:8765`: `bridge ready` and the seven checks true; with the page from
      `127.0.0.1`: the field shows it, no `bridge ready`, no `report`.
    - Screenshots (local): `ex-android-browser.png`, `ex-android-demos.png`, `ex-android-events.png`, `ex-android-selfcheck.png`, `ex-android-about.png`.
  - Gaps and limits (recorded, not worked around):
    - The shared page does not read `location.hash`: `index.html#<id>` runs every check, not one demo. The page is shared and stays unchanged (rule 7).
    - The catalog's `icon` values are SF Symbol names; there is no Android image for them, so the tags have no icon.
    - No section of the catalog has more than `foldRows` rows of tags on this screen, so the tail control was not seen.
    - The shared configuration has no key for how far the plus button is raised; the library's default was used.
    - The Events button is an `android.widget.Button`; the `report` line is logged by the Browser, Self-check and pushed demo pages, not by the Events page.
  - Not run: a failing check (the red tag); dark mode; a rotation (the activity is recreated); the Flutter and React Native examples on the emulator; a
    release build; the workflow on GitHub; a phone.

- 2026-12-13, Flutter and React Native (Android side), rules 5, 10, 13 and 14 (details and results in [Lifecycle.md](Lifecycle.md), log of 2026-12-13; not committed by this session).
  **[CN]** Flutter 与 React Native（Android 侧）：落实规则 5、10、13、14（细节与结果见 Lifecycle.md 2026-12-13 的记录；本会话未提交）。
  - Address field: the core container's native field, shown by the plugin; the examples add no Dart or JavaScript text field. Typing `localhost:8791/index.html` and
    Enter loaded `http://localhost:8791/index.html` in both; focus selected the whole text and showed Cancel. Back and a redirect were not tried.
  - Check list (rule 14): one tag per check in CollectionViewClassifyMenu's `CylTagListView` (Flutter: `cylCheckListConfiguration` in `example/lib/main.dart`,
    `sizesToContent`; React Native: `example/src/checkList.ts`, sized by `onContentHeightChange`): title, `image` (the app's drawables `cyl_check_passed` and
    `cyl_check_failed`, drawn for these examples), `subtitle` for the long press (`longPressAction: callout`); the section title has the pass count. Seen: "Self-check: 6 of 6 passed"
    and, over http, "7 of 7". The list tints the icons, so the colours of the drawables are not shown. A failing check and a long press were not seen.
  - Pinned (rule 5): the wrappers at CollectionViewClassifyMenu `f12d50b2083d991f71a522db4db16a666ab849fe` (the newest commit on any branch, `feat/api-parity`, read from the
    local clone and `git ls-remote` on 2026-12-12). Flutter: git `ref` and `path` in `example/pubspec.yaml`. React Native: `portal:` under `example/vendor/`
    (not committed), fetched by `example/scripts/fetch-classifymenu.sh` from the commit in `example/package.json` (`cylCommits`), with Metro reading its sources, as
    CYLSearchViewController's React Native example does with CYLTabBarController. Both wrappers name the Android library by its Maven coordinate, which
    `Example-Android/cyl-search.settings.gradle.kts` replaces with the source build at `cyl.classifymenu.commit` (`e9d73509`); between the two commits only a test
    file differs in the wrappers and the Android library (`git diff --stat`).
  - TODO, both: the tab bar root, the Demos tab, the plus button, the second-level page (rules 1 to 4); screenshots in the image repository (rule 8).

- 2026-12-13, Android, the pages still missing from the design (`Example-Android/app/.../CYLExamplePages.kt`, `Example-Shared/catalog/cyl_webview_addresses.json`;
  the core `Example-Android/cylwebview` and the pins are unchanged; not committed by this session).
  **[CN]** Android：补齐设计中尚缺的页面（仅改动示例应用与新增的共用地址文件；核心与固定提交未改动；本会话未提交）。
  - Browser, second-level page (rule 4). The library's own example builds its page by hand (`CYLSearchDiscoverFragment`, recents in memory,
    `CYLSearchTagListStyle`); the library's page class is `CYLSearchView`, used here: `searchBarView.applyURLFieldInput()` (the URL field),
    `suggestionCacheName` (the library's history, a database), `suggestions` (the popular addresses, for the matches while typing),
    `submitsOnSuggestionSelection`, `clearsQueryOnClose`, and a `launchView`: one `CYLTagListView` (`cylExampleTagList`: the default style with
    the default Liquid Glass, nothing else) with the sections Recent (`suggestionCache.cachedQueries()`, the list's own clear button) and Popular. A
    tap on a tag calls `setQuery(text, true)`, so the page records it; `searchViewDidSubmitText` hands the text to the container's own Go handling
    (`searchBarViewSearchButtonClicked`: `addressForInput`, the load). The first-level field refuses editing
    (`searchBarViewShouldBeginEditing` false) and opens the page from `searchBarViewDidTapWhileNotEditable`. "Pushes" on Android: the page opens
    over the whole screen (`showSearch(activity)`), tab bar included; Cancel, its back arrow and Back close it.
  - About: a `CYLSearchBarView` (navigation preset, in a `CYLSearchNavigationBar`) above the list, which is still the page. Empty field: the sections
    About and Catalog (the nine titles). While typing: only the catalog titles that contain the text, any case (reading of "a search over the catalog
    titles": the version and origin tags are not searched). A tap on a title opens its page, as on the Demos tab. No platform text field
    (rule 17 search of `Example-Android` for `EditText`, `SearchView`, `Chip`, `AutoCompleteTextView`: none).
  - Icons: the catalog names nine SF Symbols. Searched at the pinned commits (CYLTabBarController `d4d9f76c`, CollectionViewClassifyMenu `a9158eb8`,
    file names with `arrow up right`, `bolt`, `bell`, `network`, `doc text`, `hexagongrid`, `exclamationmark`, `lock`, `checkmark`, `seal`):
    the Android library modules (`cyltabbar`, `cylbadge`, `cylanimateditem`, `classifymenu`) ship none. The only hits are files of those
    repositories' own examples, not of a library: `Example-Shared/DemoList/icons/doc_text.png`, `exclamationmark_triangle.png`, `checkmark.png`
    (CYLTabBarController) and `android/merged/example/.../cyl_system_circle_hexagongrid.xml`, `ic_query_network.xml` (CollectionViewClassifyMenu).
    Nothing was copied, drawn or downloaded: the tags stay without icons.
  - Ran: `gradle -p Example-Android :cylwebview:testDebugUnitTest :app:assembleDebug` (Gradle 9.4.1, JDK 17): `BUILD SUCCESSFUL in 7s` (the unit test
    task was up to date); then `:cylwebview:testDebugUnitTest --rerun`: `BUILD SUCCESSFUL in 3s`, 27 tests, 0 failed (13, 6 and 8 in the three result files).
  - Emulator (`emulator-5558`, API 37; `node scripts/origin-test-server.js 8765`, `adb reverse tcp:8765 tcp:8765`; after `pm clear`), each line seen:
    - Launch: `report {"globals":true,"syncCall":true,"ajaxHookOff":true,"call":true,"failure":true,"event":true}`.
    - A tap on the field: the page with the back arrow, the empty field ("Enter an address"), the search button, Cancel, the URL keyboard, and
      Popular with the four addresses on a glass board (no Recent: the history was empty).
    - A tap on `http://localhost:8765/index.html`: the page closes, the Browser field shows that address,
      `report {"globals":true,"cookie":true,"syncCall":true,"ajaxHookOff":true,"call":true,"failure":true,"event":true}`.
    - The next visit: Recent (with the clear button) holds `http://localhost:8765/index.html`, above Popular. Cancel: the page closes, the address is
      unchanged. Back: the first press hides the keyboard (`dumpsys input_method`: `mInputShown=false`) and the page stays, the second closes the page; the app stays.
    - Typed `localhost:8765/tall.html`: the library lists the matching popular address; Enter loads `http://localhost:8765/tall.html` (the server
      printed `REQUEST GET /tall.html`). The field's back button then went back to `index.html`.
    - After a force stop and a new launch: Recent holds `localhost:8765/tall.html` (as typed) and `http://localhost:8765/index.html`; the clear button
      empties it and only Popular is left. The tap on the clear button also ends editing: the keyboard goes down and Cancel, which the URL field
      shows only while editing, goes away; the back arrow and one Back press still close the page.
    - With the server stopped, a tap on `http://localhost:8765/tall.html`: the core's error page ("This page couldn't be loaded",
      `net::ERR_EMPTY_RESPONSE`, Retry) under the field, which shows that address; the address is under Recent on the next visit.
    - About: the field above About (three tags) and Catalog (nine tags). Typed `co`: Catalog with `Cookie` only. Typed on to `cozzz`: no section, an
      empty page (what the list shows for no sections: nothing). `sync`: `syncCall`; a tap opens `CYLExampleDemoActivity`, the six checks true.
    - Screenshots (local): `ex2-android-address-page.png`, `ex2-android-address-recent.png`, `ex2-android-about-search.png` (and
      `-address-loaded`, `-address-typing`, `-address-cleared`, `-address-failed`, `-about`, `-about-empty`), each looked at. Nothing overlaps; the tag lists have the default glass look.
  - Not run: a rotation or a recreated activity with the page open; dark mode; a long list of recents (the fold); `https://example.com` and the
    bundled-page tag; a long press on an address tag; the stop button and Retry with the field as a button; the Flutter and React Native
    examples (the core did not change); a release build; a phone.

TODO (gaps, to be added in CYLSearch as a URL field style, rule 12; then pinned here):

- Closed on Android 2026-12-13 (`CYLSearchURLCompletion`, CYLSearchViewController pull request 60, pinned at `1db382ce`, an unmerged branch commit; [Lifecycle.md](Lifecycle.md), log); other platforms TODO. Was: scheme. `CYLSearchBarView` has no API that turns a text without a scheme into an address; the core does it in
  `CYLWebViewContainer.addressForInput`.
- Closed on Android 2026-12-13 (`selectsAllOnFocus`, the same pull request); other platforms TODO. Was: select all on focus. `CYLSearchBarView` has no property for it; the core sets it on the public `textField`.
- Closed on Android 2026-12-13 (`isLoading`, `searchBarViewStopButtonClicked`; a tap on the stop button stopped `/slow.html` on the emulator); other platforms TODO. Was: loading state. `CYLSearchBarView` has no loading state (no progress or activity indicator in the field, no stop / reload
  button that follows it). The progress is shown by CYLTableViewPlaceHolder's HUD over the page ([Lifecycle.md](Lifecycle.md)); there is
  no way to stop a load.
- Closed on Android 2026-12-13 (`applyURLFieldInput()`); other platforms TODO. Was: one URL preset. The keyboard, capitalisation, correction and Go are four separate properties that take Android
  constants; a URL field style would set them together.
- TODO: Android (the tab bar, the Demos tab and the plus button are done, log above). Closed 2026-12-13 (log above, "the pages still missing"): the
  second-level page of the Browser tab with recent and popular addresses as tags (rule 4); the search over the catalog on the About tab. Still open:
  the gradient page (it needs the Mac session's colours; none is invented); the catalog's icons (SF Symbol names; searched 2026-12-13 at the pinned
  commits: the Android libraries of CYLTabBarController and CollectionViewClassifyMenu ship no image under those names, log above); screenshots in
  the image repository (rule 8).
- TODO: CYLSearchViewController, Android, seen while building the second-level page with `CYLSearchView` (rule 12; recorded, not worked around):
  1. Its built-in launch view (`showsSuggestionsLaunchView`) lists the history or else `suggestions`, never both, so "recent and popular" needs a
     `launchView` of the app. A launch view with the two sections would belong in the library.
  2. A launch view is hidden while the field has text, so the page cannot open with the current address in the field and selected (rule 11, "focus
     selects the whole text") and show the two lists at the same time: the example opens it with an empty field.
  3. The suggestion cache records the text as typed (`localhost:8765/tall.html`), before `CYLSearchURLCompletion` completes it; a URL field's
     history would hold the completed address.
  4. The tags it lists while the person types (`suggestionsTagView`) have the library's flat look on a white board, not CollectionViewClassifyMenu's
     default Liquid Glass of the lists around them (rule 18: the library's to decide and fix).
- TODO: CollectionViewClassifyMenu, Android: a `CYLTagListView` with no tags and no title still draws its board (an empty rounded bar). The
  example hides its check list (`GONE`) until the report arrives; whether the list should take no space by itself is that library's to decide.
  HarmonyOS, Flutter, React Native, Mini Program: all of this task. iOS: Mac session.

## Address field: back and forward buttons

- Owner prompt (verbatim, 2026-12-12): "update cylsearch url style add left and right button to action go back and go forward action to webview those button should support liquidglass style and flatdesign switch"
- Android: CYLSearchViewController `5804fbfa` (PR 59) adds `showsBackForwardButtons`, `canGoBack`, `canGoForward`, `backForwardButtonStyle` (`Flat` or `LiquidGlass`) and the delegate methods `searchBarViewBackButtonClicked` / `searchBarViewForwardButtonClicked`. `CYLWebViewContainer` shows both buttons, enables them from the web view's history in `onAddressChanged`, calls `goBack` / `goForward`, and `backForwardButtonStyle()` is the override that switches the look. Built and the unit tests ran (Gradle 9.4.1, `:cylwebview:testDebugUnitTest :app:assembleDebug`); not run on an emulator, no screenshot yet.
- TODO: HarmonyOS, Flutter, React Native, Mini Program: the same wiring (the library has the API on each); iOS: Mac session.

## Rule: every input box reuses CYLSearch, every tag reuses CVCM

- Owner prompt (verbatim, 2026-12-13): "UPDATE EXAMPLE TAG IN AGENT.MD, ALL INPUT BOX SHOULD REUSE CYLSEARCH , AND ALL TAGS SHOULD REUSE CVVM."
- English: update the examples tag in `AGENTS.md`; every input box reuses CYLSearch, and every tag reuses CVCM (CollectionViewClassifyMenu).
- Written: [docs/instructions/examples.md](instructions/examples.md), rules 15 to 17; the summary under the `examples` heading of `AGENTS.md`; the skill `cyl-example-address-field`.
- Rubric (100, pass 60): the rule in the tag file with the prompt (30); the summary in `AGENTS.md`, still under 200 lines (15); the skill (10); a search of the examples for other input boxes and chips (25); each hit replaced or recorded (20).
- Score: 80. Search of 2026-12-13 (`git grep` for `EditText`, `TextField`, `TextInput`, `<input`, `Chip` and the like in `Example-Android`, the HarmonyOS entry and library, the Flutter, React Native and Mini Program packages): no platform text field and no chip in native code; the only `<input>` is in the shared web page, which is page content (rule 17).
- TODO (20): iOS demo not searched (Mac session). Tag-shaped items not yet built as tags: recent and popular addresses on the second-level page (rule 4) on every platform; the Mini Program address history is to be checked against rule 16 when it runs in DevTools.

## Tag list: the gap between a header and its tags

- Owner prompts (verbatim, 2026-12-13): "CHECK WHY CURRENT EXAMPLE CVCM SHOWS BUG: GAP BETWEEN HEADER AND LIST IS TOO LARGE TOO LONG, NOT AS I EXPECT." / "MAKE SURE TO USE DEFAULT LIQUIDGLASS STYPLE OF CVCM , IF THIS BUG STILL EXIST , YOU SHOULD FIX IN THE CORE OF CVCM TO MAKE SURE IT SHOWS RIGHT BY DEFAULT OF CVCM INSTEAD OF FIXING IT IN EXAMPLE" / "CONTINUE FIX gAP BUG IN CVCM"
- Rubric (100, pass 60): the cause found (20); the example uses the library's default Liquid Glass style and holds no fix of its own (20); the remaining defect fixed in the library's core with tests (30); pinned here and seen on the emulator (20); the other platforms (10).
- Two causes, Android:
  1. Section headers (Demos tab): the example used CYLSearch's tag-list defaults, which set a 44 dp header; on a glass board a height the app set is kept as the minimum, so the title stood far from its tags. The example now uses `CYLMenuStyle.defaultStyle()` with `backgroundStyle` and `sectionBackgroundStyle` set to Liquid Glass, and nothing else (`cylExampleTagList`).
  2. List title (Self-check and About tabs): with the default style the title kept a 10 dp inset in a tag-high box and the first section added its 10 dp top inset: 25.4 dp from the title text to the board, against 7.5 dp for a section header. Fixed in CollectionViewClassifyMenu's Android core: branch `fix/title-board-gap`, commit `a9158eb8`, draft pull request https://github.com/ChenYilong/CollectionViewClassifyMenu/pull/78 (387 unit tests pass, 14 new; 8.2 dp after the fix on the emulator).
- Here: `cyl.classifymenu.commit` was `a9158eb8` and is `d2fd13be` since the log entry below (the same branch, still unmerged; move it after the merge). `gradle :cylwebview:testDebugUnitTest :app:assembleDebug` passed; on the emulator (API 37) the Self-check, About and Demos tabs were looked at: each title sits right above its board; the report line has six checks true.
- Score: 90.
- TODO (10): the same title geometry on iOS (Mac session), HarmonyOS and the Mini Program, listed with file and line in that pull request; Flutter and React Native get it with the next Android core build of that library. 2026-12-13 (log entry below): the Flutter and React Native examples were rebuilt on `d2fd13be` and run that core; their check lists have a section title, not a list title, so what was seen there is the section header right above its board, not the list-title geometry. The Mini Program fix (`beb2c5ed`, in `d2fd13be`) is pinned, not run in WeChat.
- Rule written: [docs/instructions/examples.md](instructions/examples.md), rule 18 (the libraries' default look; a wrong look is fixed in the library's core).
- Also 2026-12-13: on the Demos and About tabs the list is now the page (it fills the tab and scrolls by itself). Before, the list was as tall as its content inside a scroll view, and its default grouped background ended where the list ended: a two-tone page. Seen on the emulator after the change.
- TODO (rule 18, other platforms): the Flutter, React Native, HarmonyOS and Mini Program examples set no look of their own on their tag lists (searched 2026-12-13), but none sets Liquid Glass either: they show the library's flat default. Turn the default Liquid Glass on in each and look at the title gap there. iOS: Mac session. Closed 2026-12-13 for Flutter and React Native (on the emulator) and written for the Mini Program (node tests only), log entry below; HarmonyOS: turned on 2026-12-13 and seen on the emulator (the HarmonyOS bullet below, with the gap it shows).
- HarmonyOS, 2026-12-13 (rule 18 carried out; [Lifecycle.md](Lifecycle.md), log "HarmonyOS: top bar and `PageLoadFailed`"; the state until round 3, bullet below: `showsSectionHeaders = false` is gone and the pin is `da216876`): the check list uses `CYLMenuStyle.defaultStyle()` with `backgroundStyle` and `sectionBackgroundStyle` set to `CYLTagBackgroundStyle.liquidGlass`, and sets nothing else of the look. It also sets `showsSectionHeaders = false` (content: its one section has no header; the library then treats the list title as the header of the board). Pins: CYLSearchViewController `cd867e1d`, CollectionViewClassifyMenu `d2fd13be` (the title is drawn), CYLTableViewPlaceHolder `5a3224d1`. On the emulator: the title sits right above the board; with section headers on (first run) an empty header line stood between them.
  **[CN]** 鸿蒙（第 3 轮之前的状态，见下方条目：已不再设置 `showsSectionHeaders`，固定提交为 `da216876`）：检查列表使用 `CYLMenuStyle.defaultStyle()`，只把 `backgroundStyle` 与 `sectionBackgroundStyle` 设为液态玻璃，不设置其他外观；另设 `showsSectionHeaders = false`（内容：唯一的分组没有标题栏）。模拟器上标题紧贴面板。
  - CLOSED 2026-12-13 by CollectionViewClassifyMenu `da216876` (its commit `20b449e8`; the round 3 bullet below). Not as the last sentence of this line proposed: the grey list background stays, as on Android; what was wrong was that the glass brightened it to white, and that is what the library changed. Was TODO (CollectionViewClassifyMenu, HarmonyOS, at `d2fd13be`; rule 18, recorded with a screenshot, not worked around): with the default style and both background styles set to Liquid Glass, the capture shows a light grey list area from edge to edge and a white board on it; nothing of the page shows through. From the code (not measured): `CYLLiquidGlass.isActive()` is always true on HarmonyOS, so both styles resolve to glass, and a list whose `backgroundColor` was never set draws the grouped background of `resolvedBackgroundColor()` (documented there as `#F2F2F7`), so the glass has only that flat colour behind it. That library's session reports that it stays so until `backgroundColor` is clear; the example does not set it. Screenshot (local): `life-harmony3-default.jpeg`. Closing it: with a glass board the default list background is clear, in the library's core.
    **[CN]** 已关闭（2026-12-13，CollectionViewClassifyMenu `da216876`，见下方第 3 轮条目；灰色列表背景保留，与 Android 相同，库修复的是玻璃把它提亮成白色的问题）。原待办（CollectionViewClassifyMenu，鸿蒙，`d2fd13be`）：默认样式加两项液态玻璃后，列表仍在整个区域绘制不透明的默认背景（截图中为整块浅灰色区域加白色面板；按代码为分组背景），玻璃后面只有这层颜色，看不到页面内容；示例不设置 `backgroundColor`（规则 18），应在库的核心中修复。
  - CLOSED 2026-12-13 on the example's side, no library change: a section whose title is empty still gets a header line while `showsSectionHeaders` is true (`headerHeight` does not look at the title), on Android too; the Android example shows none because it fills the list with `replaceTags`, and the HarmonyOS example now does the same (round 3 bullet below). Whether an untitled section of an app's own data source should drop its header on every platform is left to the owner in that library's record.
  - TODO (HarmonyOS example, unchanged): the tab bar root, the Demos tab, the second-level address page, the plus button; bitmaps for the two check images; screenshots in the image repository (rule 8).
- Pins that differ: CollectionViewClassifyMenu is `da216876` on HarmonyOS and the Mini Program and `d2fd13be` on Android, Flutter and React Native (the Android core did not change in round 3; bullet below). Android names CYLSearchViewController `1db382ce`, HarmonyOS names `cd867e1d` since 2026-12-13 (the same branch, with the base merged in and the HarmonyOS pins and re-exports of the top bar and `PageLoadFailed`; before: `7ddd00c3`), run on the emulator at that commit (the HarmonyOS bullet below). (Run 2026-12-13, log entry below: the React Native example on the coordinator-based core; the Flutter and React Native examples on `d2fd13be`, whose Android library is the one of `a9158eb8`.)
- 2026-12-13, Android, Flutter, React Native and Mini Program: the pin `d2fd13bee3471e157421bbfa9630274a6887fd95` and rule 18 (not committed by this session).
  **[CN]** Android、Flutter、React Native 与小程序：固定提交改为 `d2fd13be`，并落实规则 18（本会话未提交）。
  - Pin (rule 5): CollectionViewClassifyMenu `d2fd13be` (branch `fix/title-board-gap`, draft pull request 78; after a fetch `git log --remotes -1` names it: the newest commit on any branch) in
    `Example-Android/gradle.properties` (`cyl.classifymenu.commit`), the Flutter example's git `ref`, the React Native example's `cylCommits` and the Mini Program
    package's `collectionViewClassifyMenuCommit` (was `a9158eb8`, `f12d50b2`, `f12d50b2`, `596bf98d`). `git diff --stat a9158eb8 d2fd13be -- android flutter react-native`
    is empty: the Android library and the two wrappers are the same files; what is new is in the HarmonyOS and Mini Program cores, tests and docs.
  - How the Flutter and React Native wrappers get the Android core here: both name `io.github.chenyilong:cyl-collection-view-classify-menu:0.1.0` and a Maven folder that
    `publishReleasePublicationToBuildRepository` fills. In this repository nothing is published: `Example-Android/cyl-search.settings.gradle.kts` substitutes the coordinate
    with the source build at `cyl.classifymenu.commit`. `:app:dependencyInsight --dependency cyl-collection-view-classify-menu --configuration debugRuntimeClasspath` in both
    Android projects: `io.github.chenyilong:cyl-collection-view-classify-menu:0.1.0 -> project :merged:classifymenu` ("by composite build"); after the builds the checkout
    `Example-Android/.cyl-deps/CYLSearchViewController/android/merged/.cyl-deps/CollectionViewClassifyMenu` was at `d2fd13be`. So moving the property and building again is all it takes.
  - Rule 18: Flutter (`cylCheckListConfiguration`) and React Native (`checkList.ts`) add `style: {backgroundStyle: 'liquidGlass', sectionBackgroundStyle: 'liquidGlass'}` and
    nothing else. Mini Program: the two lists of the address page were flat `tags` with attributes; the two glass keys exist only in a configuration's `style`, so both are now
    sectioned lists (`cylTagListConfiguration` in `utils/cyl_demo_tags.js`: the same two keys, one section; behaviour keys only: `longPressAction`, `defaultVisibleRows` 3 with
    `foldControl` `tail`). Android was already so. No `backgroundColor`, `backdrop` or other look key in any of the four.
  - Seen (`emulator-5558`, API 37; screenshots `r18-android-*.png`, `r18-flutter-*.png`, `r18-rn-*.png`, local, each looked at). Flutter and React Native: the check list has the
    same glass board and glass tags as the Android example on the same emulator, without the `backdrop` and clear `backgroundColor` the wrappers' README names for Android: no
    defect to record. The section title sits right above its board in both (`uiautomator`: title box bottom 2054 px, first tag top 2096 px, the board's edge between them);
    Android: Self-check and About titles right above their boards (title box bottom 1888 px, first tag top 1927 px on Self-check), Demos unchanged.
  - Ran: Android `gradle -p Example-Android :cylwebview:testDebugUnitTest :app:assembleDebug` (Gradle 9.4.1, JDK 17): `BUILD SUCCESSFUL`, every task up to date (the sources did not
    change); `:cylwebview:testDebugUnitTest --rerun`: 27 tests, 0 failed; `report {"globals":true,"syncCall":true,"ajaxHookOff":true,"call":true,"failure":true,"event":true}`.
    Flutter and React Native: [Lifecycle.md](Lifecycle.md), log of 2026-12-13 ("the pin `d2fd13be`"). Mini Program: `node scripts/cyl_install_components.js` over the network
    (`CYL_VENDOR_DIR` outside the worktree; the checkout and the installed `COMMIT` file say `d2fd13be`), then `npm test`: `# tests 73`, `# pass 73`, `# fail 0`, `# skipped 0`
    (72 before; the page tests now read the two configurations with the library's own `model.normalize`). Not run in WeChat or its DevTools: no template was rendered, so the glass,
    the title gap fix of `beb2c5ed` and the fold control are unseen on this platform.
  - CLOSED 2026-12-13 by CollectionViewClassifyMenu `da216876` (its commit `e2385fa0`: section key `showsClearButton`, event `clearbuttontap` with `{section, sectionTitle}`; the History list has its clear button again, round 3 bullet below; node tests only, not rendered), was TODO (CollectionViewClassifyMenu, Mini Program; rule 6, recorded, not worked around): a sectioned `cyl-tag-list` (`configuration`) has no clear button (at `d2fd13be`, `cyl-tag-list.wxml`: the button, line 23, is inside the block
    `wx:if="{{flat}}"` of line 17, and the sections, from line 115, have none; `_updateClearButton` reads the flat style), and the flat list has no section board and no `sectionBackgroundStyle`. The example's History list therefore lost its
    clear button with this change (`CYLWebAddressHistory.clear()` of the core is unchanged); it comes back when the sectioned list has one.
  - Not run: a failing check, a long press and dark mode in any of the three Android-side examples; the Flutter example over http; a release build; a phone.

- 2026-12-13, round 3 of CollectionViewClassifyMenu's pull request 78 taken into HarmonyOS and the Mini Program (not committed by this session): the pin `da21687617f3f5cd7b0156d9941638c9a8abe52f`, and the two example workarounds rule 18 forbids are gone.
  **[CN]** 鸿蒙与小程序采用 CollectionViewClassifyMenu PR 78 第 3 轮的提交 `da216876`，并移除规则 18 不允许的两处示例绕行（本会话未提交）。
  - Pins that differ (rule 5): HarmonyOS (`oh-package.json5`) and the Mini Program (`package.json`) name CollectionViewClassifyMenu `da216876`; Android, Flutter and React Native keep `d2fd13be`:
    `git diff --stat d2fd13be da216876 -- android flutter react-native` in that repository is empty (the Android core and the two wrappers did not change in round 3). CYLSearchViewController `cd867e1d`
    still names `d2fd13be` in its own `harmonyos/oh-package.json5`; `scripts/sync-sub-repositories.sh` reads only this package's keys, so nothing had to be equal (TODO for CYLSearch pull request 60: [Lifecycle.md](Lifecycle.md), "The pin").
  - HarmonyOS example (`entry/src/main/ets/pages/Index.ets`): the check list is filled as the Android example's, `title` and `replaceTags` with one `CYLTag` per check (`subtitle`, `image`); the data source class,
    `showsSectionHeaders = false` and its comment are removed. What is left: `CYLMenuStyle.defaultStyle()` with the two Liquid Glass lines, and the behaviour lines the Android helper also has (`selectionMode` none, `isScrollEnabled` false, `longPressAction` callout). No `backgroundColor`.
  - Ran: `sh scripts/sync-sub-repositories.sh` (`vendor/classifymenu da2168761`), `ohpm install --all`, `node --test` in `cylwebview` (Node 22.23.5): `# tests 47`, `# pass 47`, `# fail 0`; `hvigorw assembleHap --no-daemon`: `BUILD SUCCESSFUL`.
    Emulator (`127.0.0.1:5555`, 1316 × 2832 px, left running): `report {"globals":true,"syncCall":true,"ajaxHookOff":true,"promptCancelled":true,"call":true,"failure":true,"event":true}`.
  - Seen (`life-harmony4-default.jpeg`, local, looked at beside the Android capture `r18-android-2-selfcheck.png` and the earlier `life-harmony3-default.jpeg`): the title right above the board, no empty header line; seven pills with a bright rim on a board with a bright rim, on the grey list background.
    Pixels: list background 243,242,247 (Android 242,242,247); board inside 243 to 247 with a rim of 249 to 252 (Android 242 to 246, rim 251 to 252); a tag inside 243,243,245 with a rim of 248 to 252 (Android 241,241,243, rim 251); before (`life-harmony3`): board and tags 255, no rim.
    The grey list background stays, as on Android: it is the library's grouped default on both, not the defect (that library's record, round 3).
    What still differs from Android: the check icons are dark grey (SVG images are tinted) where Android's are green; seven tags take three rows where Android's six take two; below the list the page is white down to the system bar (no tab bar on this platform yet). Not seen: dark mode, a long press, a failing check.
  - Mini Program: the History section has `showsClearButton: true` (the fourth argument of `cylTagListConfiguration`: keys of the section), the page binds `bind:clearbuttontap="onClearHistory"`, and `onClearHistory` (`CYLWebAddressHistory.clear()`, then the list) is back.
    Ran: `node scripts/cyl_install_components.js` over the network (`CYL_VENDOR_DIR` outside the worktree; the checkout's `HEAD` and the installed `COMMIT` file say `da216876`), then `npm test`: `# tests 73`, `# pass 73`, `# fail 0`, `# skipped 0`
    (the page test now reads `showsClearButton` and `sectionShowsHeader` with the library's own `model`, and clears the history through the handler, in storage too).
  - WeChat DevTools, tried once for the address page, not seen: on a temporary copy of the example outside the worktree (deleted afterwards; this session changed no setting of DevTools and did not log in; the CLI ran its own `auth` step for the client name `ClaudeCode`),
    `wechatide.cmd -c ClaudeCode check_wechatide_status --skill-version 0.3.11` answered `"success": false`, `"error": "AggregateError: "`, `"loginExpired": false`; then `wechatide.cmd -c ClaudeCode open_project_window --project <copy>`, twice:
    `"code": "APPID_ERROR"`, `"There is no such AppID. Please check and reenter"` (the example's `project.config.json` has the placeholder `touristappid`; a different failure from the "AppID request timed out" that CollectionViewClassifyMenu's session saw with a local AppID, a route not tried here: this repository's instructions name none). No page was opened and no screenshot exists: the clear button, the glass and the title gap are still unrendered on this platform.

## Task: the open list of 2026-12-13 (second round)

- Prompt (verbatim, owner, 2026-12-13): "continue fix TODO", with the list: "The library changes are Android only; HarmonyOS has no thin top bar, so its progress is a centred box. / The title-gap fix and the default Liquid Glass are not yet on HarmonyOS, Flutter, React Native or the Mini Program. / Not re-run after the last pin moves: the React Native example on the new core, Flutter and React Native on the CVCM fix, HarmonyOS on the emulator at its final pin (it builds). / Android example: the second-level address page, the gradient (needs the Mac's colours), catalog icons, search on About. / iOS: the Mac session has the list (PR 1 comment). / Unchanged from before: Mini Program DevTools run, Maven publishing, your decision on the default origin rule *."
- Rubric (100 is all of it, 60 passes): 15 thin top bar and failed-page scenario in the placeholder's HarmonyOS package and used here; 20 title gap and default Liquid Glass on HarmonyOS, Flutter, React Native, Mini Program; 15 the three re-runs; 20 Android second-level address page and About search; 5 catalog icons; 5 gradient; 10 Mini Program in WeChat DevTools; 5 Maven; 5 docs and hand-off to the Mac.
- Score 2026-12-13: 73 (was 70). Done and seen on emulators: top bar and failed page (15), re-runs (15), address page and About search (20), docs and hand-off (5). Title gap and default Liquid Glass (18 of 20, was 15): Flutter and React Native look right; HarmonyOS at CollectionViewClassifyMenu `da216876` shows glass pills on a glass board with the title right above it, with no `showsSectionHeaders` and no `backgroundColor` in the example: seen on the emulator; the Mini Program's History list has its clear button again through the library (node tests), still not rendered. The three defects were fixed in CollectionViewClassifyMenu's core (pull request 78, round 3), not here (rule 18). Mini Program in WeChat DevTools (0 of 10): tried, `APPID_ERROR` twice ("Tag list" section, round 3 bullet).
- TODO: catalog icons (no library ships images under those names: needs the owner's or the Mac's images); gradient (the Mac's colours); Mini Program in WeChat DevTools (needs an AppID DevTools accepts: the placeholder is refused; then look at the clear button, the glass and the title gap); move the Android, Flutter and React Native pins to `da216876` or to the merge commit with their next build; CYLSearchViewController pull request 60 still names `d2fd13be` for HarmonyOS; Maven publishing (owner: an account and a release decision); the owner's decision on the default origin rule `*`; the Android "bundled page" and `example.com` tags of the address page were not tapped.
