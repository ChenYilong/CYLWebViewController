<!-- CYL-TODO-BEGIN -->
> [!todo] TODO (3 of 10 steps open; re-checked 2026-12-13, task 21, third pass; 2026-12-17, task 30, fourth pass) / 复核后仍有 3 步未完成（共 10 步）（2026-12-17 第四轮复核，任务 30）
> 
> **Evaluation / 评估:** Three links about iOS memory. The main article has a section on WKWebView white screens when memory is high: the first pass called the note "not about web views" without opening the links.
> 
> Rule for a closed step / 关闭步骤的规则：a test that ran (its name and platform), or, for a pure "record" step, the document row. "Code, untested" and "document only" are TODO. / 必须有实际运行过的测试（名称与平台）；纯“记录”类步骤以文档行为准。“有代码未测试”“只有文档”一律为 TODO。

| # | Platform | Step | Evidence | Status |
|:--|:--|:--|:--|:--|
| 1 | All | Read the whole note and list every item that could change the library | 本笔记“复核”一节 | done |
| 2 | All | Compare each item with the code and docs of the repository | 本笔记“复核”一节 | done |
| 3 | iOS | Check whether anything in the note (memory links) applies to the iOS package | 白屏：`testKilledWebContentProcessReloadsThePage`、`testADelegateThatHandlesTheEndOfTheProcessIsCalledOnce`、`testAHiddenWebViewWhoseProcessEndedShowsItsPageAgain`。内存警告：`testMemoryWarningEmptiesThePoolAndAReleasedPoolDoesNotListen`。问答链接已读（虚拟内存上限，无 WebView 内容）。仍未完成：视频（42 分钟，标题《iOS内存管理及优化》）未观看，字幕下载为空；图片文件不在导出中 （2026-12-17 复核，任务 30）：视频（42 分钟）仍未观看，字幕为空；图片文件仍不在仓库、历史与图片仓库 ChenYilong/ChenYilong 中，保持 TODO | TODO |
| 4 | Android | Check whether anything in the note (memory links) applies to the Android package | 渲染进程被回收：`theContainerShowsThePageAgainAfterTheRenderProcessIsGone`、`aWebViewWhoseRenderProcessIsGoneIsNotUsedAgain`（模拟器） | done |
| 5 | HarmonyOS | Check whether anything in the note (memory links) applies to the HarmonyOS package | HarmonyOS 模拟器实测：渲染进程退出后白屏、无回调；`onRenderExited` 未处理（未提交：该包属于另一个会话） （2026-12-17 复核，任务 30）：HarmonyOS 包内仍没有 `onRenderExited`，保持 TODO | TODO |
| 6 | Flutter | Check whether anything in the note (memory links) applies to the Flutter package | 第三轮修复并运行：渲染进程丢失后模块重新接到新 WebView 上（Flutter 示例，模拟器 `kill -9`） | done |
| 7 | React Native | Check whether anything in the note (memory links) applies to the React Native package | 第三轮修复并运行：同上（React Native 示例，模拟器） | done |
| 8 | Mini Program | Check whether anything in the note (memory links) applies to the Mini Program package | 不适用 | done |
| 9 | All | Write the verdict and its reason in `docs/Enhancements.md` (section "All platforms") | 记录类步骤 / record step: `docs/Enhancements.md` 对应行已重写 | done |
| 10 | All | Confirm no code change is needed and close this note | 不能关闭：第 3、5 步仍未完成（第三轮复核，2026-12-13） | TODO |

<!-- CYL-TODO-END -->
本文文档 : [https://juejin.cn/post/6844904119723884551](https://juejin.cn/post/6844904119723884551)

> [!info] What is the limit on virtual memory for iOS?  
> The cap on an iPad Pro (12.  
> [https://stackoverflow.com/a/35833857/3395008](https://stackoverflow.com/a/35833857/3395008)  
[https://youtu.be/I6ENT_OB7Js](https://youtu.be/I6ENT_OB7Js)
  
  
![Untitled.png](assets/Untitled.png)

<!-- CYL-REVIEW-BEGIN -->
## 第三轮复核（2026-12-13，任务 21）

> 第三轮补齐了第二轮列出的实现与测试。本笔记开头的步骤表已按第三轮重新标记；下方“复核”一节是第二轮的记录，其中被第三轮改变的条目列在下面的“第三轮条目表”。
> 运行环境：iOS 26.5 模拟器全量 127 项测试、0 失败（合并 master 之后的提交 f5408c1 上重新运行）；Android API 35 模拟器（WebView 124）34 项仪器测试（运行 30 项，另 4 项为 `scripts/android-cookie-restart-test.sh` 运行的跨进程阶段）+ 63 项 JVM 单元测试，全部通过；JS 36 项通过；HarmonyOS：未签名 HAP 在 Mate 70 Pro 模拟器上运行了 cookie、内容高度、渲染进程退出、POST body 四组用例（第三轮）。

### 第三轮条目表

| 条目 | 内容 | 第三轮的处理与代码 | 实际运行过的测试 | 状态 |
|:--|:--|:--|:--|:--|
| 2 | 链接文章中的“内存警告” | 复用池在内存警告时清空空闲 WebView，观察者随池释放 | `testMemoryWarningEmptiesThePoolAndAReleasedPoolDoesNotListen` | 完成 |
| 3 | 虚拟内存上限的问答、视频 | 问答链接已读：讲虚拟内存上限，没有 WebView 内容。视频（42 分钟，《iOS内存管理及优化》）未观看，字幕下载失败 | — | 问答完成（记录）；视频 TODO |

### 仍未完成 3 步（共 10 步）

| # | 平台 | 步骤 | 现状与所需 |
|:--|:--|:--|:--|
| 3 | iOS | Check whether anything in the note (memory links) applies to the iOS package | 白屏：`testKilledWebContentProcessReloadsThePage`、`testADelegateThatHandlesTheEndOfTheProcessIsCalledOnce`、`testAHiddenWebViewWhoseProcessEndedShowsItsPageAgain`。内存警告：`testMemoryWarningEmptiesThePoolAndAReleasedPoolDoesNotListen`。问答链接已读（虚拟内存上限，无 WebView 内容）。仍未完成：视频（42 分钟，标题《iOS内存管理及优化》）未观看，字幕下载为空；图片文件不在导出中 |
| 5 | HarmonyOS | Check whether anything in the note (memory links) applies to the HarmonyOS package | HarmonyOS 模拟器实测：渲染进程退出后白屏、无回调；`onRenderExited` 未处理（未提交：该包属于另一个会话） |
| 10 | All | Confirm no code change is needed and close this note | 不能关闭：第 3、5 步仍未完成（第三轮复核，2026-12-13） |

## 复核（2026-12-13，任务 21）

> 复核方法：重读原文与全部图片，把每个条目对到代码（文件）与**实际运行过**的测试；没有运行证据的一律重新标为 TODO。运行环境：iOS 26.5 模拟器全量 127 项测试、0 失败（合并 master 之后的提交 f5408c1 上重新运行）；Android API 35 模拟器（WebView 124）34 项仪器测试（运行 30 项，另 4 项为 `scripts/android-cookie-restart-test.sh` 运行的跨进程阶段）+ 63 项 JVM 单元测试，全部通过；JS 36 项通过。HarmonyOS：未签名 HAP 在 Mate 70 Pro 模拟器上运行了 cookie、内容高度、渲染进程退出、POST body 四组用例（第三轮）；Flutter / React Native 的 Android 侧示例已在模拟器上运行（第三轮）；它们的 iOS 侧尚未编写。

### 条目

| # | 条目 | iOS | Android | 验收标准 | 测试（已运行） | 状态 |
|:--|:--|:--|:--|:--|:--|:--|
| 1 | 链接文章中的“WKWebView 白屏”（内存高时 WebContent 进程被结束） | WebKit 自行刷新，或交给实现了回调的 delegate | 容器重建 WebView；池丢弃失效 WebView | 进程结束后页面再次显示 | iOS 2 项；Android 2 项 | 完成（详见 QA 笔记） |
| 2 | 链接文章中的“内存警告” | 复用池在内存警告时清空空闲 WebView，观察者在 deinit 移除 | `CYLWebViewPool.clear()` 由 App 在 `onTrimMemory` 调用 | 收到警告后空闲数为 0 | 无 | TODO（第二轮的记录；现状见上方第三轮条目表 2） |
| 3 | 虚拟内存上限的问答、视频 | 未打开 | — | — | — | TODO（未读）（第二轮的记录；现状见上方第三轮条目表 3） |
| 4 | 图片 | 文件在链接路径下不存在 | — | — | — | 无法查看 |

说明：链接文章的内容来自抓取到的摘要，不是逐字阅读。
<!-- CYL-REVIEW-END -->
