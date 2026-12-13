# Search history tab of the example / 示例的搜索记录 Tab

## TODO (2026-12-13): a tab of search records next to the plus button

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

Status: TODO, score **0 / 100**. / 状态：未开始。
