# Address field suggestions / 地址栏备选框

## TODO (2026-12-13): tapping the address field shows the suggestions

Part of [TabBar-Navigation.md](TabBar-Navigation.md) (pull request 9).

- **[EN]** Owner: tapping the input field in CYLWeb shows CollectionViewClassifyMenu's search suggestions. The style already exists in CYLSearch (`showsHistoryAndSuggestionsLaunchView` on Android, CYLSearchViewController pull request 60), so this is an API call here, with no CYLSearch change for this item. To check on iOS: whether the same launch view exists in CYLSearch's iOS core; pull request 60 lists iOS as not having it.
- **[CN]** 负责人：在 CYLWeb 中点击输入框时展示 CollectionViewClassifyMenu 的搜索备选框。CYLSearch 已有该样式（Android 的 `showsHistoryAndSuggestionsLaunchView`，CYLSearchViewController pull request 60），这里只需调用接口，此项不需要改 CYLSearch。iOS 待核实：CYLSearch 的 iOS 核心是否已有相同的起始页；pull request 60 写明 iOS 尚无。
- **[EN]** The default search engine and the clipboard tag are CYLSearch changes: its pull request 63.
- **[CN]** 默认搜索引擎与剪切板标签属于 CYLSearch 的改动：其 pull request 63。

Status of the first item: done on iOS, see below. / 第一项：iOS 已完成，见下。

## TODO (2026-12-13 16:30): the tags of the examples use CollectionViewClassifyMenu's Liquid Glass style

- **Prompt (verbatim):** 修复cylsearch中 taglist展示问题，样式不统一，见截图 …6b8cf6c_pr9-typing-icon-cancel.png example中出现的tag应使用cvcm的液态玻璃默认样式，修改所有example展示
- **[EN]** Fix the tag list display: the style is not uniform. Every tag shown by the examples uses CollectionViewClassifyMenu's
  default Liquid Glass style; change all the examples.
- **Context:** the black blocks of the screenshot are the demo web pages' own HTML buttons; the suggestion tags asked for
  above were not built yet, so the page showed through while typing.
- **Requirements:** tapping the address field lists the suggestions as Liquid Glass tags (with the copied-text tag); the
  demo pages' buttons look like those tags (CSS: a web page cannot hold the native view).

### Done on iOS (2026-12-13, 79ea607)

- **[EN]** `CYLWebBrowserViewController.suggestionView` (a `CYLSearchView` whose bar stays hidden behind the address field)
  lists submitted addresses and the copied-text tag as Liquid Glass tags; tapping a tag loads it. Seen on an iPhone 17 Pro
  simulator (iOS 26.5). Not tried: tapping the copied-text tag (system paste prompt). With no history yet, CYLSearch
  shows no copied-text tag either. Other platforms: not written.
- **[CN]** 备选框为 `suggestionView`（自带搜索栏隐藏在地址栏之后的 `CYLSearchView`），以液态玻璃标签展示提交过的地址与剪切板标签，点击即加载。
  已在 iPhone 17 Pro 模拟器（iOS 26.5）查看。未验证：点击剪切板标签（系统粘贴授权）。没有历史记录时 CYLSearch 也不显示剪切板标签。其他平台未写。

| Suggestions / 备选框 | Demo page / 示例网页 |
|:---:|:---:|
| <img src="https://raw.githubusercontent.com/ChenYilong/ChenYilong/master/CYLWebViewController/docs/assets/2026-12-13_iOS-26.5_iPhone17Pro-sim_Xcode27.2_79ea607_pr9-glass-suggestions.png" width="300"> | <img src="https://raw.githubusercontent.com/ChenYilong/ChenYilong/master/CYLWebViewController/docs/assets/2026-12-13_iOS-26.5_iPhone17Pro-sim_Xcode27.2_79ea607_pr9-glass-page.png" width="300"> |
| 2026-12-13 · iOS 26.5 · 79ea607 | 2026-12-13 · iOS 26.5 · 79ea607 |

Score: **70 / 100** (iOS only; the copied-text tag's tap not tried). / 评分：70（仅 iOS；剪切板标签点击未验证）。

### Follow-up (2026-12-13, 3348310, CYLSearch `97210a7c`)

- **[EN]** With nothing to list the page stays visible. The copied-text tag now shows without a history; tapping it asks
  for the paste permission, and after "Allow Paste" the address is loaded. The demo pages' buttons take the tags' font,
  size and width (this replaces the "not tried" and "no history" notes above). 140 cases passed on 8f44b63; on this
  commit the 7 browser cases passed.
- **[CN]** 没有可展示内容时保持网页可见。无历史记录时也显示剪切板标签；点击后请求粘贴授权，允许后加载该地址。示例网页按钮的字体、字号、
  宽度与标签一致（替代上文“未验证”和“无历史记录”两条说明）。8f44b63 全量 140 个用例通过；本提交跑了 7 个浏览器用例。

| Demo page / 示例网页 | No history / 无历史 | Paste prompt / 粘贴授权 |
|:---:|:---:|:---:|
| <img src="https://raw.githubusercontent.com/ChenYilong/ChenYilong/master/CYLWebViewController/docs/assets/2026-12-13_iOS-26.5_iPhone17Pro-sim_Xcode27.2_3348310_pr9-glass-page-matched.png" width="240"> | <img src="https://raw.githubusercontent.com/ChenYilong/ChenYilong/master/CYLWebViewController/docs/assets/2026-12-13_iOS-26.5_iPhone17Pro-sim_Xcode27.2_3348310_pr9-copied-tag-no-history.png" width="240"> | <img src="https://raw.githubusercontent.com/ChenYilong/ChenYilong/master/CYLWebViewController/docs/assets/2026-12-13_iOS-26.5_iPhone17Pro-sim_Xcode27.2_3348310_pr9-copied-tag-paste-prompt.png" width="240"> |
| 2026-12-13 · iOS 26.5 · 3348310 | 2026-12-13 · iOS 26.5 · 3348310 | 2026-12-13 · iOS 26.5 · 3348310 |

### The demo pages use the CVCM H5 tag list (2026-12-13, 6fb3217) / 演示页面改用 CVCM 的 H5 标签列表

- **Replaces** the CSS imitation described in the follow-up above: the owner asked for a real H5 version of the tag list.
  取代上一节的 CSS 仿样式：负责人要求做真正的 H5 版标签列表。
- **Component:** `<cyl-tag-list>`, from [CollectionViewClassifyMenu #80](https://github.com/ChenYilong/CollectionViewClassifyMenu/pull/80) (`23bde9db`, `CrossPlatform/h5/`; since 2026-12-13 the merge commit `c55592da`, the same file byte for byte), copied to `CYLWebViewControllerDemo/Software/Server/cyl-tag-list.js`; `server.js` serves it.
- **Pages:** all 12 pages with links or buttons, including `ajaxRelativeTest` and `fetchRelativeTest`, which still had black buttons.
  全部 12 个带链接或按钮的页面，包括此前漏改的两个相对路径页面。
- **Checked** on the iPhone 17 Pro simulator (iOS 26.5): the index and JSBridge pages; tapping a tag navigates. The other pages were not opened.
  在模拟器上看过首页与 JSBridge 页，点击标签可跳转；其他页面未逐一打开。
- **All 12 checked in a browser (2026-12-13, Linux, headless Chromium of Playwright, 390 x 844, `node server.js`):** every
  page defines `<cyl-tag-list>` and draws each list with its shadow root and its tags (index 4, JSBridge 4, ajax 3,
  ajax hook 7, ajax iframe 4, ajax form data 1 + 1 + 1, ajax relative 4, fetch 3, fetch hook 4, fetch form data 1, fetch
  relative 4, the local ajax hook file 2). A tap on the first index tag opened `/ajaxIndex`; a tap on
  `ajax_get_with_cookie` sent `GET /testAjaxGet`. The only error on every page is the debug console script from
  `cdn.bootcss.com` (`eruda is not defined`), already on `master` and blocked by this machine's network. Not a WKWebView:
  the simulator check above is the one in the app.
  **[CN]** 12 个页面均已在浏览器中检查（Linux 上 Playwright 的无头 Chromium，390 x 844，`node server.js`）：每页都定义了
  `<cyl-tag-list>`，各列表带 shadow root 与标签（数量同上）。点击首页第一个标签打开 `/ajaxIndex`；点击 `ajax_get_with_cookie`
  发出 `GET /testAjaxGet`。每页唯一的错误是 `cdn.bootcss.com` 的调试控制台脚本（`eruda is not defined`），master 上即已存在，
  且本机网络不允许该域名。这不是 WKWebView：App 内的检查见上方模拟器一项。

<img src="https://raw.githubusercontent.com/ChenYilong/ChenYilong/master/CYLWebViewController/docs/assets/2026-12-13_iOS-26.5_iPhone17Pro-sim_Xcode27.2_6fb3217_pr9-native-vs-h5-taglist.png" width="420">

## TODO (2026-12-13 18:25): the demo folds the suggestions to one row / 示例默认只显示一行备选标签

- **Prompt (verbatim):** "example中设置默认显示一行，以测试cvcm的tail control样式折叠展开功能"
- **Prompt (English):** "In the example, show one row by default, to test CollectionViewClassifyMenu's tail-control fold and expand."
- **Requirements:** demo app only; the suggestions fold to one row with the tail chevron; enough sample history to fold.

### DONE (2026-12-13 19:10, 74d12c7) / 已完成

- **Demo:** the suggestions fold to one row with sample history. 示例默认只显示一行，并预置历史记录。
- **Core fix:** tapping the tail chevron ended editing and hid the list, because the list lies outside the address bar. While the list shows, the bar no longer ends editing on an outside touch.
  核心修复：点折叠箭头会结束编辑并隐藏列表（列表在搜索框之外）。现在列表显示期间，框外点击不再结束编辑。
- **Checked** on the iPhone 17 Pro simulator (iOS 26.5): fold, expand, fold; a tag navigates; ✕ closes the list. 140 tests, 0 failures.

<img src="https://raw.githubusercontent.com/ChenYilong/ChenYilong/master/CYLWebViewController/docs/assets/2026-12-13_iOS-26.5_iPhone17Pro-sim_Xcode27.2_74d12c7_pr9-suggestions-fold-expand.png" width="360">

**Correction (19:25) / 更正:** while the list shows, a tap on the blank area or a tool bar button ends editing; a tap on a tag or the fold chevron does not. 列表显示时，点空白处或底部按钮结束编辑；点标签或折叠箭头不结束。141 tests, 0 failures.

## TODO (2026-12-13 19:30): the Liquid Glass tags need the CVCM rim light / 液态样式标签缺少边框提亮

- **Prompt (verbatim):** "液态样式下 cvcm的tag都有边框提亮，查找cvcm相关修复记录 文档记录 commit记录找到相关细节参数，进行多平台保持一致性。请修复有问题的截图/Volumes/MacData/Caches/claude-501/grid.png"
- **Prompt (English):** "In the Liquid Glass style every CVCM tag has a lit border. Find the parameters in CVCM's fix records, docs and commits, keep the platforms consistent, and fix what the screenshot shows."

### Findings so far (2026-12-13, tag rim)

- Only light mode is affected: in dark mode the system glass edge shows on the iOS 26.5 simulator.
- iOS draws no rim of its own (`CYLLiquidGlassView` is `UIGlassEffect(.clear)`; a layer border only for an explicit colour). HarmonyOS and
  Android draw a uniform 1 vp white rim, 70% on light and 22% on dark glass (CYLTabBarController `991f76cd`, `b6e02875`).
- A white rim cannot be seen on white: CollectionViewClassifyMenu keeps the default list background at `#F2F2F7` (`20b449e8`), while
  `CYLSearchTagListStyle` clears it.
- TODO: the rim belongs in CYLTabBarController (its owner session was asked on 2026-12-13 who writes it); then the grey list background
  for glass lists in CYLSearch, header included, and measured pixels in both modes.

### Result (2026-12-13, rim measured) / 量测结果

- Request, verbatim: 「液态样式下 cvcm的tag都有边框提亮，查找cvcm相关修复记录 文档记录 commit记录找到相关细节参数，进行多平台保持一致性。请修复有问题的截图」 English: in the Liquid Glass style the CVCM tags all have a lit border; find the parameters in the CVCM records and commits, keep the platforms consistent, fix the screenshot.
- The light default glass tint (225, 222, 220 at 0.10) is the same on iOS, Android, HarmonyOS and the mini program. Only the white rim was missing on iOS; CYLTabBarController PR 851 (draft, `9462ce4ff`) adds it.
- With that rim: dark mode edge 93 → 129 (fill 56), clear. Light mode edge 254, fill 251, barely visible.
- A grey `#F2F2F7` list background does not change the tag fill or rim, so CYLSearch is not changed for it.
- Options, from temporary local edits:

![Glass tag rim options](https://raw.githubusercontent.com/ChenYilong/ChenYilong/master/CYLWebViewController/docs/assets/2026-12-13_iOS-26.5_iPhone17Pro-sim_Xcode27.2_6e23890_tag-rim-options.png)

- C in the picture is kept as a record only: a grey outline is not a lit rim, an explicit border replaces CVCM's shared rim, and it would be CYLWeb alone.
- The earlier Android (board 241-245, rim 251) and HarmonyOS (list 243,242,247, rim 252) figures are not like for like with a white page at 0.10; neither was re-measured.
- The change from 0.5 to 0.10 (`41ec389d`, 2026-11-26) was reported by the ClassifyMenu session as the owner's instruction; the instruction itself was not found on this Mac.
- Decided 2026-12-13: A, keep the shared 0.10 tint and add only the rim (PR 851). Nothing else differs between the platforms. The owner can overrule with B.
- Basis: the owner's criterion of 2026-11-25 was that glass tags show the see-through effect on a coloured background with no integrator code; a low tint serves it. No record says 0.10 was chosen for that reason.
- TODO: the fixed screenshot waits for PR 851 to be released, then CollectionViewClassifyMenu, CYLSearch and CYLWeb are repinned.

### Superseded (2026-12-14): the system glass edge instead of a rim / 改用系统玻璃边缘

The owner decided in ChenYilong/CYLTabBarController#851 to add no border of our own on iOS: the new `itemGlassStyle`
defaults to `.regular`, whose system edge shows on white. This replaces "Decided 2026-12-13: A" above; no CYLWeb code change.
TODO: after #851 is released, check CollectionViewClassifyMenu and CYLSearch for an explicit `.clear`, then take the
screenshot. / owner 决定 iOS 不自绘边框，#851 默认 `.regular`；发版后再检查下游并截图。

