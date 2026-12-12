# Examples: one design for every platform / 所有平台的统一示例设计

> 2026-12-12, owner prompt (verbatim): "advisor 为各个平台设计example 演示，最大限度地利用Example 中使用CYLTabBar，CVCM， CYLSearch 。为instructions文件更新example tag 新增或者更新该tag文档，为所有平台设计example"
>
> English: Design example demos for every platform that use CYLTabBar, CVCM and CYLSearch as much as possible, and update the
> example tag of the instruction files.

Rules: [docs/instructions/examples.md](instructions/examples.md) (tag `examples`).

## The design / 设计

**[EN]** Four screens, the same on every platform. Data: `Example-Shared/Configurations/cyl_tabbar_configuration.json` (tabs and
plus button), `Example-Shared/catalog/cyl_webview_catalog.json` (the demo tags), `Example-Shared/web/index.html` (the page).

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
| CollectionViewClassifyMenu `2e6ff2f7` | | `:classifymenu` by `pinnedCheckout` | `@cyl/classifymenu` (`file:` vendor) | TODO: its Flutter package | TODO: its React Native package | glass tag style (its mini program) | Mac |
| CYLSearchViewController `730aee37` | | `:cylsearch` (android/merged) | `cylsearch` | `flutter_cylsearch` | `react-native-cylsearch` | `cyl-search-bar` | Mac |

The mechanism is copied from `CYLSearchViewController/android/merged/settings.gradle.kts` (`pinnedCheckout`) and from its
`CrossPlatform` and `harmonyos` examples. The commits are written in each platform's own file and refreshed before a build.

## Status per platform / 各平台状态

| Platform | Root tab bar | Browser + search bar | Demos tag list | Self-check | Evidence |
|:---|:---|:---|:---|:---|:---|
| Android (`Example-Android/app`) | TODO | address field only, now the core's (`CYLWebViewActivity.createAddressBar()`, rules 10, 11, 13; one screen, no tab, no second-level page), with the core's progress HUD, error page and pull to refresh ([Lifecycle.md](Lifecycle.md)): on the emulator | TODO | the results as a tag list below the web view (rule 14), not yet behind a plus button: on the emulator | local screenshots, not yet in the image repository |
| HarmonyOS (`CrossPlatform/harmonyos-cylwebview/entry`) | TODO | TODO | TODO | exists (plain page) | none yet |
| Flutter (`CrossPlatform/flutter_cylwebview/example`) | TODO | TODO | TODO | exists (plain page) | none yet |
| React Native (`CrossPlatform/react-native-cylwebview/example`) | TODO | TODO | TODO | exists (plain page) | none yet |
| Mini Program (`CrossPlatform/wechat-miniprogram-cylwebview/example`) | TODO | TODO | TODO | exists (plain page) | none yet |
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

TODO (gaps, to be added in CYLSearch as a URL field style, rule 12; then pinned here):

- TODO: scheme. `CYLSearchBarView` has no API that turns a text without a scheme into an address; the core does it in
  `CYLWebViewActivity.addressForInput`.
- TODO: select all on focus. `CYLSearchBarView` has no property for it; the core sets it on the public `textField`.
- TODO: loading state. `CYLSearchBarView` has no loading state (no progress or activity indicator in the field, no stop / reload
  button that follows it). The progress is shown by CYLTableViewPlaceHolder's HUD over the page ([Lifecycle.md](Lifecycle.md)); there is
  no way to stop a load.
- TODO: one URL preset. The keyboard, capitalisation, correction and Go are four separate properties that take Android
  constants; a URL field style would set them together.
- TODO: Android: the tab bar, the Demos tab, the second-level page, the plus button (rules 1 to 4); screenshots in the image
  repository (rule 8). HarmonyOS, Flutter, React Native, Mini Program: all of this task. iOS: Mac session.
