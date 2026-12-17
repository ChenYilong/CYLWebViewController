<!-- CYL-TODO-BEGIN -->
> [!todo] TODO (2 of 15 steps open; re-checked 2026-12-13, task 21, third pass; 2026-12-17, task 30, fourth pass) / 复核后仍有 2 步未完成（共 15 步）（2026-12-17 第四轮复核，任务 30）
> 
> **Evaluation / 评估:** Five questions and a snippet: another rendering engine, screenshots from the page, many bridge methods, white screen after the app comes back, web views in list cells. The first pass closed the Android white screen while the screen stayed blank, and nothing tested reuse. The second pass: the Android container now makes a new web view and loads the page again, the pool drops dead web views and clears sessionStorage, reuse is tested on both platforms. Open: the background case, Flutter, React Native, HarmonyOS.
> 
> Rule for a closed step / 关闭步骤的规则：a test that ran (its name and platform), or, for a pure "record" step, the document row. "Code, untested" and "document only" are TODO. / 必须有实际运行过的测试（名称与平台）；纯“记录”类步骤以文档行为准。“有代码未测试”“只有文档”一律为 TODO。

| # | Platform | Step | Evidence | Status |
|:--|:--|:--|:--|:--|
| 1 | All | List the six questions as items | 本笔记“复核”一节的条目表（5 个问题 + 1 段代码；第一轮写成 6 个问题） | done |
| 2 | iOS | White screen: check whether the core needs recovery code when the web content process ends | `testKilledWebContentProcessReloadsThePage`（delegate 未实现回调：WebKit 自行刷新）、`testADelegateThatHandlesTheEndOfTheProcessIsCalledOnce`（delegate 实现回调：收到一次，由它 reload） | done |
| 3 | iOS | Test the recovery with a real end of the web content process | `testKilledWebContentProcessReloadsThePage`、`testADelegateThatHandlesTheEndOfTheProcessIsCalledOnce`：真实结束 WebContent 进程（前台、正在显示的 WebView）。“App 从后台返回”未重放，见新增行 | done |
| 4 | Android | White screen: handle `onRenderProcessGone` in `CYLWebViewClient` so the app does not crash, and report it to the host | Android 仪器测试 `theContainerShowsThePageAgainAfterTheRenderProcessIsGone`：`chrome://crash` 后容器新建 WebView 并再次请求原页面（第一轮此行标为完成时屏幕实际保持空白） | done |
| 5 | Android | Unit test for the decision the client makes (crashed or killed by the system) | 原单元测试只验证恒等函数。现为仪器测试 `aWebViewWhoseRenderProcessIsGoneIsNotUsedAgain` 与 JVM 测试 `anItemThatBrokeWhileItWaitedIsNotHandedOut` | done |
| 6 | HarmonyOS | Record the equivalent: `onRenderExited`; the package is another session's | 记录类步骤 / record step: `onRenderExited` 在 SDK 20 的 d.ts 中存在；该包未实现、未运行（见新增行） | done |
| 7 | Flutter | Record: gets the Android behaviour from the core | 第三轮修复并运行：原先模块与回调只在第一个 WebView 上，恢复后的页面调不到；现在容器新建的每个 WebView 都重新接线。Flutter 示例在模拟器上 `kill -9` 渲染进程后页面重新加载，六项检查通过 | done |
| 8 | React Native | Record: gets the Android behaviour from the core | 第三轮修复并运行：同上，React Native 示例在模拟器上 `kill -9` 渲染进程前后六项检查均通过 | done |
| 9 | Mini Program | Record: not applicable, WeChat owns the `web-view` process | 记录类步骤 / record step（无需测试，以文档行为准）: section "All platforms" and the item rows of `docs/Enhancements.md`, commit `2bb3a7e` (branch `feat/enhancement-notes`) | done |
| 10 | All | Write FAQ answers: many bridge methods (modules), web views in list cells (use the pool, clear state), screenshots from the page (send the data through a module) | 记录类步骤 / record step: `docs/FAQ.md` “Questions from the talk”；其中“复用池清理状态”一句现有测试：`testAWebViewTakenAgainFromThePoolIsClean`（iOS）、`aWebViewGivenBackComesOutClean`（Android）。截图问题笔记的答案是本地 server，FAQ 给的是 bridge 模块（不同做法，已在复核中写明） | done |
| 11 | All | Record "another rendering engine / server-side rendering" as outside the library; update `docs/Enhancements.md`; close this note | 不能关闭：第 15 步仍未完成（第三轮复核，2026-12-13） | TODO |
| 12 | iOS | 复用的 WebView 打开的第一个页面留在返回列表中 | `testAWebViewTakenAgainFromThePoolIsClean`（本轮发现并修复：issue #78 的清理在首个页面提交时把该页面也移除，之后打开的页面无法返回到它；现改为保留当前项） | done |
| 13 | iOS | 白屏：App 从后台返回的场景；隐藏的 WebView；delegate 已释放而 WebView 仍在池中 | 第三轮：`CYLWebView` 实现 `webViewWebContentProcessDidTerminate`。`testAHiddenWebViewWhoseProcessEndedShowsItsPageAgain`（不在窗口中的 WebView）、`testAWebViewWhoseProcessEndedIsNotHandedOutByThePool`（池中等待、delegate 已无） | done |
| 14 | iOS | 复用池无法丢弃损坏的 WebView：`cylInvalid` 只被读取，从未被设置 | 第三轮已修复：进程结束时设置 `cylInvalid`，入池与出池都丢弃。`testAWebViewWhoseProcessEndedIsNotHandedOutByThePool` | done |
| 15 | HarmonyOS | 实现并运行 `onRenderExited` 的处理 | HarmonyOS 模拟器（Mate 70 Pro，未签名 HAP）实测：未处理时 App 存活但白屏，没有回调也没有错误页；临时加入 `onRenderExited` 后 `loadUrl` 可恢复（reason=2，新的 render 进程出现）。未提交：该包属于另一个会话。需要：在 `CYLWebView.ets` 增加 `onRenderExited` 并重新加载 （2026-12-17 复核，任务 30）：HarmonyOS 包内仍没有 `onRenderExited`（grep 无结果），保持 TODO | TODO |

<!-- CYL-TODO-END -->
  
最近我会在群里做一场直播.  
分享下WKWebView相关的适配方案,
有什么好的想法、想让我讲的问题, 可以跟我沟通.  
进入 \#视频号：iTeaTime技术清谈 点击预约，够50个人的话，2021/04/07 20:00点准时开播。
问题收集：  
[WKWebView分享QA环节问题收集](WKWebView分享QA环节问题收集.md)
  
Q: WKWebView 有没有可能换掉 js渲染引擎? via: 萧-虎牙-ios
SSR / 客户端级别 SSR.
Q: WKWebView 怎么才能接收到H5回调过来的截图? via: 小码歌-iOS-广州
A: localserver
  
Q: 龙哥讲讲 如果业务上很多JS方法 很多回调方法，该怎么封装比较好? via: 花生_北京
moudle/namespace/plugin , method, param
Q: 可以讲一下白屏问题，每次返回后台一会再切回来，wk就白屏? via: 起点
  
Q: 龙哥。可以讲讲 collectionview+ 多个wk。有没有什么好的方案吗。之前遇到利用cell的重用。但是，会出现旧数据滞留。via: Orz-北京-卖杂志的
  
  
```
URL = @"";
loadHTMLString 
```

<!-- CYL-REVIEW-BEGIN -->
## 第三轮复核（2026-12-13，任务 21）

> 第三轮补齐了第二轮列出的实现与测试。本笔记开头的步骤表已按第三轮重新标记；下方“复核”一节是第二轮的记录，其中被第三轮改变的条目列在下面的“第三轮条目表”。
> 运行环境：iOS 26.5 模拟器全量 127 项测试、0 失败（合并 master 之后的提交 f5408c1 上重新运行）；Android API 35 模拟器（WebView 124）34 项仪器测试（运行 30 项，另 4 项为 `scripts/android-cookie-restart-test.sh` 运行的跨进程阶段）+ 63 项 JVM 单元测试，全部通过；JS 36 项通过；HarmonyOS：未签名 HAP 在 Mate 70 Pro 模拟器上运行了 cookie、内容高度、渲染进程退出、POST body 四组用例（第三轮）。

### 第三轮条目表

| 条目 | 内容 | 第三轮的处理与代码 | 实际运行过的测试 | 状态 |
|:--|:--|:--|:--|:--|
| Q4 | 后台返回后白屏 | iOS：`CYLWebView` 实现 `webViewWebContentProcessDidTerminate`（标记失效、转给宿主 delegate，否则重新加载）；Flutter / React Native：新 WebView 上重新接线模块；HarmonyOS：模拟器实测未处理（白屏、无回调） | `testAHiddenWebViewWhoseProcessEndedShowsItsPageAgain`、`testAWebViewWhoseProcessEndedIsNotHandedOutByThePool`；Flutter / React Native 示例 `kill -9` 渲染进程后六项检查通过 | iOS / Android / Flutter / React Native 完成；HarmonyOS TODO（步骤表） |

### 仍未完成 2 步（共 15 步）

| # | 平台 | 步骤 | 现状与所需 |
|:--|:--|:--|:--|
| 11 | All | Record "another rendering engine / server-side rendering" as outside the library; update `docs/Enhancements.md`; close this note | 不能关闭：第 15 步仍未完成（第三轮复核，2026-12-13） |
| 15 | HarmonyOS | 实现并运行 `onRenderExited` 的处理 | HarmonyOS 模拟器（Mate 70 Pro，未签名 HAP）实测：未处理时 App 存活但白屏，没有回调也没有错误页；临时加入 `onRenderExited` 后 `loadUrl` 可恢复（reason=2，新的 render 进程出现）。未提交：该包属于另一个会话。需要：在 `CYLWebView.ets` 增加 `onRenderExited` 并重新加载 |

## 复核（2026-12-13，任务 21）

> 复核方法：重读原文与全部图片，把每个条目对到代码（文件）与**实际运行过**的测试；没有运行证据的一律重新标为 TODO。运行环境：iOS 26.5 模拟器全量 127 项测试、0 失败（合并 master 之后的提交 f5408c1 上重新运行）；Android API 35 模拟器（WebView 124）34 项仪器测试（运行 30 项，另 4 项为 `scripts/android-cookie-restart-test.sh` 运行的跨进程阶段）+ 63 项 JVM 单元测试，全部通过；JS 36 项通过。HarmonyOS：未签名 HAP 在 Mate 70 Pro 模拟器上运行了 cookie、内容高度、渲染进程退出、POST body 四组用例（第三轮）；Flutter / React Native 的 Android 侧示例已在模拟器上运行（第三轮）；它们的 iOS 侧尚未编写。

### 条目逐项

| # | 问题 | iOS | Android | 其他端 | 验收标准 | 测试（已运行） | 状态 |
|:--|:--|:--|:--|:--|:--|:--|:--|
| Q1 | 能否更换渲染引擎 | 不属于本库 | 同 | 同 | — | — | 不适用 |
| Q2 | 页面截图如何交给原生（笔记：本地 server） | FAQ 建议经 bridge 模块传数据；未提供本地 server | 同 | 同 | — | 无 | 文档（做法与笔记不同） |
| Q3 | JS 方法与回调很多：module / method / param | 模块注册 | 同一协议 | 同一协议 | 页面调用到达模块并拿到回调 | `testSwiftModuleIsCalledFromJavaScript`；Android `CYLJSBridgeMessageDispatcherTest` | 完成 |
| Q4 | 后台返回后白屏 | WebKit 自行刷新，或交给实现了回调的 delegate | **本轮修复**：容器重建 WebView 并重新加载；池丢弃失效 WebView | HarmonyOS 未实现；Flutter / RN 未重建 | 进程结束后页面再次显示原地址 | iOS 2 项；Android 2 项 | 完成（前台结束进程）；后台场景 TODO（第二轮的记录；现状见上方第三轮条目表 Q4） |
| Q5 | collectionView 中多个 WebView，复用后旧数据 | 复用池清理页面、历史、`sessionStorage`、engine | **本轮修复**：归还时清除 `sessionStorage` | 未接入 | 再次取出时：页面为空、不能后退、`sessionStorage` 为空 | `testAWebViewTakenAgainFromThePoolIsClean`；`aWebViewGivenBackComesOutClean` | 完成 |
| Q6 | 用空 URL 或 `loadHTMLString` 清理 | 归还时加载空 URL | `about:blank` | — | 同 Q5 | 同 Q5 | 完成 |

### Android 代码（本轮新增）

```kotlin
// CYLWebView.kt
var isRenderProcessGone: Boolean = false   // 渲染进程退出后为 true，此 WebView 不可再用

// CYLWebViewContainer.kt
protected open fun onWebViewRenderProcessGone(didCrash: Boolean) {
    // 销毁失效的 WebView，在原位新建并加载原先显示的地址；
    // 10 秒内再次退出则显示带重试按钮的错误页，避免“一加载就崩溃”的死循环
}
val renderProcessRebuildCount: Int

// CYLWebViewPool.kt
isUsable = { webView -> !webView.isRenderProcessGone }                 // 不回池、不出池
webView.evaluateJavascript("try { sessionStorage.clear() } catch (e) {}", null)   // 归还时
```

未重置的内容（两端一致）：`localStorage`、cookie（共享存储）、WebView 配置。
<!-- CYL-REVIEW-END -->
