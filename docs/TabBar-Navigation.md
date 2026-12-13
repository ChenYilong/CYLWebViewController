# Tab bar navigation in the core / 核心库的 TabBar 导航

## TODO (2026-12-13): CYLTabBarController navigation in the CYLWebViewController core

### Context / 背景

- **[EN]** The core (`Sources/CYLWebViewController/`, one SwiftPM target) has no dependency. It holds the web view, the JSBridge and the pool; it has no view controller with a tab bar. CYLTabBarController is used by the examples only.
- **[CN]** 核心库（`Sources/CYLWebViewController/`，单一 SwiftPM target）目前没有任何依赖，包含 WebView、JSBridge 与复用池，没有带 TabBar 的视图控制器。CYLTabBarController 目前只用于示例。

### Prompt / 原始指令

> 新建pr，为CYLWeb core核心代码，增加CYLTabBar依赖。通过CYLTabBar前两个tabbar作为保留tabbaritem 控制webview 前进后退。第三个plusbutton为新增webview页面保留按钮。其余可自定义。

English: Open a new pull request. Add a CYLTabBar dependency to the CYLWeb core. The first two tab bar items are reserved and control the web view's back and forward. The third item, the plus button, is reserved for adding a new web view page. The other items are customisable.

### Requirements / 需求

| # | [EN] | [CN] | Points |
|:---|:---|:---|---:|
| 1 | The iOS core target depends on CYLTabBarController (SwiftPM, the published mirror) | iOS 核心 target 依赖 CYLTabBarController（SwiftPM 发布镜像） | 15 |
| 2 | Item 1 goes back and item 2 goes forward in the shown web view; neither selects a page; each is disabled when it cannot act | 第 1 项后退、第 2 项前进，作用于当前 WebView；不切换页面；不可用时置灰 | 30 |
| 3 | Item 3 is the plus button and adds a new web view page | 第 3 项为 PlusButton，新增一个 WebView 页面 | 25 |
| 4 | The app defines the remaining items | 其余项由 App 自定义 | 10 |
| 5 | Tests in the package, a demo screen run on a simulator with screenshots, README and docs | 包内测试、在模拟器上运行的示例页面与截图、README 与文档 | 20 |

100 = all five; do not stop below 60. / 100 分为五项全部完成；低于 60 分不停止。

### Assumptions to check / 待确认的假设

- **[EN]** The work starts with iOS. Android, Flutter, React Native, HarmonyOS and the Mini Program stay TODO.
- **[EN]** This dependency overrides the line in `AGENTS.md` (tag `lifecycle`) that the core depends directly on CYLSearch only; that line is updated in the implementing change.
- **[CN]** 先做 iOS；Android、Flutter、React Native、HarmonyOS、小程序保留为 TODO。
- **[CN]** 该依赖优先于 `AGENTS.md`（`lifecycle` 标签）中“核心只直接依赖 CYLSearch”的表述；实现时同步修改。

### Status / 状态

TODO, score **0 / 100**: recorded only; no code yet. / 仅记录，尚未编写代码。
