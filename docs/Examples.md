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
| Browser | CYLSearchBarView, the web view | The navigation bar holds the whole search bar with the default search button; its text is the address. Tapping it pushes the second-level page (recent and popular addresses as tag lists, CollectionViewClassifyMenu); choosing one loads it in the web view of CYLWebViewController. |
| Demos | CollectionViewClassifyMenu | The catalog as a tag list: Liquid Glass tags on a gradient page, 3 rows then the tail control, long press shows the subtitle. A tap opens `Example-Shared/web/index.html#<id>` in a pushed web view page that runs that one demo. |
| Events | CYLTabBarController badge, the web view | `dispatchEvent` from native (a button and the badge count) and the page's `on()` log; the tab badge shows the unread events. |
| Self-check (plus) | CYLWebViewController | Runs every check of the shared page and shows the pass count (`CYLWebViewDemo` log tag). |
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
| Android (`Example-Android/app`) | TODO | TODO | TODO | exists (plain page) | none yet |
| HarmonyOS (`CrossPlatform/harmonyos-cylwebview/entry`) | TODO | TODO | TODO | exists (plain page) | none yet |
| Flutter (`CrossPlatform/flutter_cylwebview/example`) | TODO | TODO | TODO | exists (plain page) | none yet |
| React Native (`CrossPlatform/react-native-cylwebview/example`) | TODO | TODO | TODO | exists (plain page) | none yet |
| Mini Program (`CrossPlatform/wechat-miniprogram-cylwebview/example`) | TODO | TODO | TODO | exists (plain page) | none yet |
| iOS (`CYLWebViewControllerDemo`) | TODO (Mac) | TODO (Mac) | TODO (Mac) | exists | none yet |

TODO (open, owner or Mac): the gradient colours of the page (the Mac session's values, not invented); the iOS rows; the
SPM products of the three libraries for the iOS demo; the Mini Program tab bar and tag list components, if they do not exist.
