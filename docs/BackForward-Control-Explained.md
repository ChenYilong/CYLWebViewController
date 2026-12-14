# How web view back and forward are controlled, and why CYLTabBarController has no new interface / 网页前进后退如何控制，以及为什么 CYLTabBarController 没有新增接口

Written 2026-12-14 by the Windows session, to answer the owner's question below. What was read in source and what was run is marked on every claim.
由 Windows 会话于 2026-12-14 撰写，回答下面的负责人提问。每条结论都标明是阅读源码得到的还是实际运行过的。

## The question / 提问

> 我要求你默认 CYLWeb 中 url 前进后退使用 cyltabbar 扁平样式进行控制，但我没看到你在 cyltabbar 扁平样式 core 中增加接口完成该功能，我预期是你提供 cyltabbar 扁平样式每个 item 的自定义点击事件接口，并在 cylweb 中实现该自定义事件，并控制 url 前进与后退事件。你先解释一下你不新增 cyltabbar 扁平样式接口，你是怎么实现的？

English: You asked that CYLWeb's URL back and forward be controlled by the CYLTabBar flat style by default. You do not see an interface added in the CYLTabBar flat-style core; you expected a custom click event interface for each flat-style item, implemented in CYLWeb to drive back and forward. First explain how it was done without a new CYLTabBar interface.

## Short answer / 简短回答

1. **There are two different pieces of work, and they were done by different sessions.** / 有两件不同的工作，由不同会话完成。
   - **iOS, back and forward on the flat tab bar** is pull request 9 (`feat/tabbar-navigation`), written by the Mac session. It uses the interface the flat tab bar already has, and adds none. How it does that is in the next section. / iOS 上用扁平 TabBar 控制前进后退是 pull request 9，由 Mac 会话完成，使用扁平 TabBar 已有的接口，没有新增。
   - **Android, HarmonyOS, Mini Program** (this Windows session): back and forward are the buttons **of CYLSearch's address field**, not of CYLTabBar. They come from your earlier instruction "update cylsearch url style, add left and right buttons … liquid glass and flat design switch". CYLTabBar is not involved in them at all. / 这几个平台（Windows 会话）的前进后退是 **CYLSearch 地址栏自带的按钮**，不是 CYLTabBar；它们来自更早的指令「CYLSearch URL 样式增加左右按钮，支持液态玻璃与扁平切换」，与 CYLTabBar 无关。
2. **The Windows session did not implement the CYLTabBar flat-style approach on any non-iOS platform.** The Android, Flutter, React Native, HarmonyOS and Mini Program examples use CYLTabBar only for the five root tabs (Browser, Demos, plus, Events, About). Back and forward on a tab bar is open there. / **Windows 会话没有在任何非 iOS 平台实现「CYLTabBar 扁平样式控制前进后退」**；这些平台示例中 CYLTabBar 只用于根部的五个 Tab，用 TabBar 控制前进后退在这些平台上尚未做。
3. **Your expectation (a per-item custom click interface on the flat style) does not exist as such.** What exists is one delegate method for the whole bar. Details and the gap are below; whether to add the interface is your decision. / **你预期的「每个 item 一个自定义点击事件接口」目前并不存在**，现有的是整条 TabBar 一个代理方法；缺口见下文，是否新增由你决定。

## How iOS does it without a new interface / iOS 如何在不新增接口的情况下实现

Read in `Sources/CYLWebViewController/Browser/CYLWebBrowserViewController.swift` on `origin/feat/tabbar-navigation` (8c9c03d) and in CYLTabBarController master `5d431d8d`. The Mac session's own note says it ran on an iPhone 17 Pro simulator (iOS 26.5): a tapped link makes back usable, back returns, `+` adds a page; 143 tests, 0 failures. I did not run any iOS code. / 以下来自阅读源码；Mac 会话自述在 iPhone 17 Pro 模拟器上运行过。我没有运行过任何 iOS 代码。

The core owns one standalone flat bar, `CYLFlatDesignTabBar`, and makes **four existing public members** do the job:

| Existing member of CYLTabBarController | Used for |
|:---|:---|
| `CYLFlatDesignTabBarItem` (one object per button) | Items `backItem`, `forwardItem`, `newPageItem`, `pageCountItem` are created once and kept as properties. Their **identity is the event id**. |
| `CYLFlatDesignTabBarDelegate.tabBar(_:didSelect:)` | The single tap callback of the bar. It receives the tapped item. |
| `CYLFlatDesignTabBarItem.isEnabled` | `backItem.isEnabled = webView.canGoBack`, `forwardItem.isEnabled = webView.canGoForward`. The bar ignores a tap on a disabled item (`guard item.isEnabled else { return }`), and the appearance greys it. |
| `tabBar.items` | The order: back, forward, new page, optional page count, then the app's `customItems`. |

The "custom click event per item" is therefore written in CYLWeb, as an identity switch inside the one delegate method:

```swift
public func tabBar(_ tabBar: CYLFlatDesignTabBar, didSelect item: CYLFlatDesignTabBarItem) {
    if item === backItem        { _ = currentWebView?.goBack() }
    else if item === forwardItem { _ = currentWebView?.goForward() }
    else if item === newPageItem { openPage(nil) }
    else if item === pageCountItem { showPageList() }
    else { customItemHandler?(item) }      // the app's own items
}
```

State flows the other way by key-value observing `canGoBack` and `canGoForward` of the shown web view, which updates `isEnabled` of the two items.
状态反向通过 KVO 观察当前 WebView 的 `canGoBack` / `canGoForward`，更新两个 item 的 `isEnabled`。

So no interface was added because the existing "one callback, receives the item" plus `isEnabled` was judged enough. That judgement was recorded as an assumption **before** implementing (docs/TabBar-Navigation.md, "the tab bar is the flat style": "no new interface is expected; if one is missing … it is added in CYLTabBarController with its own pull request, not worked around here"), and after implementing the Mac session wrote "no new interface was needed".

## Where this differs from what you expected / 与你预期的差别

Checked by reading CYLTabBarController master; **not run**.

| | Your expectation | What exists |
|:---|:---|:---|
| Per-item click event | Each flat item has its own custom click handler. | There is **no per-item handler property** on `CYLFlatDesignTabBarItem`. One bar delegate gets every tap, and the app tells items apart itself. |
| An item that only acts and is not selected | A back or forward button should act without becoming the "selected" tab. | For tabs of a `CYLTabBarController`, a built-in `CYLCustomTabAction` exists: not selected, not reported, its action runs instead (`CYLFlatDesignTabBar+CYLImplementation.swift` around line 503). The standalone bar that pull request 9 uses does not go through it: after `didSelect`, with no owning tab bar controller, the code ends in `cylSetSelectedIndex(selectedIndex)`, so the tapped item **is selected** (highlight state). Whether that is visible for back and forward I have **not verified**; the Mac session's simulator screenshots show the dark and grey states, not a selected highlight. |
| Platforms | CYLWeb on every platform. | Only iOS has a tab bar based version. The other five platforms have the CYLSearch address-field buttons and no tab bar version. |

## Options, for the owner / 可选方案（由负责人决定）

| | Option | Effect |
|:---|:---|:---|
| A | Keep it as pull request 9 has it (existing delegate and `isEnabled`). | No change in CYLTabBarController. The two gaps above stay. |
| B | Add to CYLTabBarController's flat style a per-item interface, for example an optional `actionHandler` closure on `CYLFlatDesignTabBarItem` and a flag that the item acts without being selected, with its own CYLTabBarController pull request; CYLWeb then sets the handler of `backItem` and `forwardItem` instead of the identity switch. | Matches your expectation. Needs the same on the Android, HarmonyOS, Flutter, React Native and Mini Program tab bars if they are to get the feature too. |
| C | Reuse `CYLCustomTabAction` by giving the bar an owning `CYLTabBarController`. | Uses what exists, but moves CYLWeb's browser page to a tab bar controller; a larger change. Not designed here. |

My suggestion is B, since it is the one that follows the rule "a missing interface goes into the library, never worked around in the app". It is a suggestion, not something I started: no CYLTabBarController code was written for it.
我倾向 B（符合「缺的接口加到库里，不在应用里绕过」的规则），但这只是建议，没有为它写任何 CYLTabBarController 代码。

## Update 2026-12-14: aligning the non-iOS platforms with iOS / 更新：把非 iOS 平台对齐到 iOS

The owner then said: align with the iOS implementation, in this session. I read the tab bar libraries of the other platforms (CYLTabBarController master `5d431d8d`) before writing any code. **Read in source, not run.** / 负责人随后要求：对齐 iOS 的实现，在本会话完成。动手前我先阅读了其他平台的 TabBar 库源码（只读，未运行）。

| Platform | Per-item custom click | Disabled item ignores taps | Bar usable on its own, without a tab bar controller (what iOS PR 9 does) |
|:---|:---|:---|:---|
| iOS flat style | no: one delegate method for the bar, the app compares items | yes (`isEnabled`) | yes: `CYLFlatDesignTabBar` |
| Android | **yes**: `CYLCustomTabAction`: `cyl_customActionTabBarItemIdentifiers` + `cyl_customActionBlock` (or the delegate's `tabBarController_performCustomActionForViewController`); the tab is not selected, the action runs (`CYLTabBarController.kt`, `cyl_tabButtonTapped`) | yes (`item.isEnabled`) | **no**: `docs/Android-API-Map.md` marks `CYLFlatDesignTabBarDelegate` "n/a: Android has one tab bar layout"; `CYLTabBar` is created and driven by `CYLTabBarController(activity)`, which also owns the pages container |
| Flutter, React Native | the Android host's mechanism is not exposed: the Flutter bridge reports `didSelectTab(index, identifier)` (a selection) | not checked | no (they wrap the Android bar) |
| HarmonyOS, Mini Program | not found by a search for custom actions, tap handlers and disabled state; not read in depth | not checked | not checked |

What this means / 含义:

1. On Android the interface you described (a custom click per item) **already exists**, together with the disabled state. It was not added by me or by anyone for this feature; it was written for CYLTabBarController's own custom action tabs. / Android 上你描述的「每个 item 自定义点击」**已经存在**（并非为本功能新增），连同禁用状态。
2. What Android lacks is the iOS pull request 9 shape: a bar used alone as the chrome of a browser page (address field, page stack, a bar at the bottom with back, forward, new page, page count). `cylwebview` does not depend on `cyltabbar` today (only the example app does), and `CYLTabBarController` takes the activity's content view. So there are three ways to align Android, and each changes more than this repository: / Android 缺的是 iOS PR 9 的形态：把 TabBar 单独当作浏览器页面的底栏。`cylwebview` 目前不依赖 `cyltabbar`，且 `CYLTabBarController` 会接管 Activity 的内容视图。因此对齐 Android 有三种做法，每种都不止改动本仓库：

| | Way | Cost |
|:---|:---|:---|
| 1 | Add a standalone-bar mode to CYLTabBarController's Android library (the Android counterpart of `CYLFlatDesignTabBar`, with the per-item action it already has), then build a `CYLWebBrowser` class on it in the core, as iOS does. | A pull request in CYLTabBarController (its own CI and review), a new dependency of the `cylwebview` module, the browser class and tests here. The same again for HarmonyOS, Flutter, React Native and the Mini Program. This is the closest to what you asked. |
| 2 | Use the existing `CYLCustomTabAction` with a nested `CYLTabBarController` whose tabs are all custom action tabs (back, forward, new page, count), under the address field. | No library change, but a controller is made to act as a bar: its pages container is unused. It needs a prototype to know whether it works inside a fragment; I have not tried. |
| 3 | Keep the CYLSearch address-field buttons on non-iOS platforms (today), and record the tab bar style as iOS only. | No change. Not aligned. |

I stopped here and asked the owner to choose, because way 1 opens a pull request in another repository and `AGENTS.md` asks to be asked before a third pull request. / 我在此停下并请负责人选择：做法 1 会在另一个仓库开 pull request，而 `AGENTS.md` 要求开第三个 pull request 前先询问。

## What I could not confirm / 无法确认之处

- That the instruction "CYLWeb's back and forward use the flat tab bar by default" was given to this Windows session: in this session's history the back and forward instruction is the CYLSearch one. The tab bar instruction I can see is quoted in pull request 9's `docs/TabBar-Navigation.md` (the Mac session). / 我在本会话的历史里只看到 CYLSearch 那条前进后退指令；TabBar 那条只在 PR 9 的文档中（Mac 会话）。
- "By default": in pull request 9 the navigation style is chosen by the app (`tabBar` or `searchBar`, never both), per the owner's own note in that document; which one is the default I did not check. / PR 9 中两种样式由 App 选择，默认值是哪个我没有核实。

## Where the Windows code is / Windows 侧代码位置

- Android: `Example-Android/cylwebview/.../CYLWebViewContainer.kt` (`showsBackForwardButtons`, `backForwardButtonStyle()`, `updateBackForwardButtons()`, `searchBarViewBackButtonClicked` / `searchBarViewForwardButtonClicked`).
- HarmonyOS: `CrossPlatform/harmonyos-cylwebview/cylwebview/src/main/ets/CYLWebViewContainer.ets`.
- Mini Program: the library has the API (`cyl-search-bar`); `docs/Examples.md` records it as not applicable to the web-view component. The example has no tab bar back and forward.
- Flutter and React Native: the address field is the CYLSearch package's; I did not re-check here whether its back and forward buttons are wired to the web view history. Per-platform status: `docs/Examples.md`, section "Address field: back and forward buttons".
