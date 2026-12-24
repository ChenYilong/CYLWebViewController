# Search history tab of the example / 示例的搜索记录 Tab

## Task of 2026-12-13 (done 2026-12-14): a tab of search records next to the plus button

Part of [TabBar-Navigation.md](TabBar-Navigation.md) (pull request 9).

### Prompt / 原始指令

> 在本example中cylweb plusbutton旁边的tabbaritem为 使用cvcm做的搜索记录。使用数据库缓存到example本地，使用cvcm液态样式展示所有的搜索记录，点击tag可以新建cylweb访问该url地址网页

English: In this example, the tab bar item next to the CYLWeb plus button is the search history, built with CVCM. Cache it in a database local to the example, show all search records in CVCM's Liquid Glass style, and tapping a tag opens a new CYLWeb page at that URL.

### Requirements / 需求

| # | [EN] | [CN] | Points |
|:---|:---|:---|---:|
| 1 | Item 4 of the tab bar, right of the plus button, is the history page; this replaces the page count there in the example | TabBar 第 4 项（PlusButton 右侧）为历史页；在示例中取代该位置的页面数量 | 15 |
| 2 | Every submitted search and address is saved in a database in the example, with its URL and time; it survives a restart | 每次提交的搜索与地址写入示例本地数据库（URL 与时间），重启后仍在 | 30 |
| 3 | All records are shown as a CVCM tag list, default style with its default Liquid Glass, newest first | 用 CVCM 标签列表展示全部记录，默认样式加默认液态玻璃，最新在前 | 25 |
| 4 | Tapping a tag opens a new CYLWeb page at that URL | 点击标签新建 CYLWeb 页面访问该 URL | 20 |
| 5 | A run on a simulator with a screenshot | 模拟器运行与截图 | 10 |

### Assumptions to check / 待确认的假设

- **[EN]** "Next to the plus button" is item 4: items 1 and 2 on the left are reserved for back and forward. "This example" is the iOS demo first. The database belongs to the example, not to the core.
- **[CN]** “PlusButton 旁边”指第 4 项：左侧第 1、2 项已保留给后退与前进。“本 example”先指 iOS 示例。数据库放在示例中，不放进核心库。

Status on 2026-12-13: TODO, score 0 / 100. Done on 2026-12-14, see below. / 2026-12-13 时未开始；2026-12-14 已完成，见下。

## DONE (2026-12-14): in the iOS example, score **100 / 100** / iOS 示例已完成

- `CYLWebViewControllerDemo/DemoHistory.swift`: SQLite in Application Support, one row per submitted text (submitting it
  again moves it to the top); the default tab bar browser shows it as item 4. / 每个提交文本一行，再次提交移到最前。
- Checked on the simulator: saved, still there after a restart, newest first, a tapped tag opens a new page. The score
  is against the table above; no unit test (the example has no test target), no device run.
  模拟器验证通过；示例没有单元测试目标，未做真机验证。

![2026-12-14 175f373 iOS 26.5 iPhone 17 Pro simulator, Xcode 27.2: search history before and after a restart, and a tapped tag](https://raw.githubusercontent.com/ChenYilong/ChenYilong/master/CYLWebViewController/docs/assets/2026-12-14_iOS-26.5_iPhone17Pro-sim_Xcode27.2_175f373_search-history.png)
