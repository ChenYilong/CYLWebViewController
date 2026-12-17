<!-- CYL-TODO-BEGIN -->
> [!todo] TODO (2 of 10 steps open; re-checked 2026-12-13, task 21, third pass; 2026-12-17, task 30, fourth pass) / 复核后仍有 2 步未完成（共 10 步）（2026-12-17 第四轮复核，任务 30）
> 
> **Evaluation / 评估:** One link: web views are slow on first use, warm one up ahead of time. The core makes a web view ahead of time (pool, tested for reuse) but loads nothing in it and nothing measures the gain. The first pass said "already there, no code change", resting on the wrong claim that the pool preloads a page.
> 
> Rule for a closed step / 关闭步骤的规则：a test that ran (its name and platform), or, for a pure "record" step, the document row. "Code, untested" and "document only" are TODO. / 必须有实际运行过的测试（名称与平台）；纯“记录”类步骤以文档行为准。“有代码未测试”“只有文档”一律为 TODO。

| # | Platform | Step | Evidence | Status |
|:--|:--|:--|:--|:--|
| 1 | All | Read the whole note and list every item that could change the library | 本笔记“复核”一节：唯一条目 S1（提前预热 WebView） | done |
| 2 | All | Compare each item with the code and docs of the repository | 本笔记“复核”一节：复用池只提前创建，不加载页面，没有测量 | done |
| 3 | iOS | Check whether anything in the note (faster first render) applies to the iOS package | 实测：新建 431–462 ms，复用池 21–25 ms。`testFirstPageTimeWithAndWithoutThePool` | done |
| 4 | Android | Check whether anything in the note (faster first render) applies to the Android package | 实测（Android API 35 模拟器（WebView 124），3 个新进程各 5 轮）：进程中首个 WebView 创建 210–302 ms，之后 11–25 ms，取出提前创建的 0–1 ms；首页完成冷启动 338–578 ms，使用提前创建的 107–135 ms。`takingAPreparedWebViewIsNotSlowerThanMakingOne` | done |
| 5 | HarmonyOS | Check whether anything in the note (faster first render) applies to the HarmonyOS package | 包内没有复用池、预连接或预取（grep）；未实现、未运行。未提交：该包属于另一个会话 （2026-12-17 复核，任务 30）：HarmonyOS 包内仍没有复用池、预连接或预取（grep 无结果），保持 TODO | TODO |
| 6 | Flutter | Check whether anything in the note (faster first render) applies to the Flutter package | 第三轮已接入并运行：`useWebViewPool`（模拟器） | done |
| 7 | React Native | Check whether anything in the note (faster first render) applies to the React Native package | 第三轮已接入并运行：`CYLWebViewHost.usesWebViewPool`（模拟器） | done |
| 8 | Mini Program | Check whether anything in the note (faster first render) applies to the Mini Program package | 不适用：小程序不能提前创建 `web-view` | done |
| 9 | All | Write the verdict and its reason in `docs/Enhancements.md` (section "All platforms") | 记录类步骤 / record step: `docs/Enhancements.md` 对应行已更正（去掉“可预加载页面”的错误说法） | done |
| 10 | All | Confirm no code change is needed and close this note | 不能关闭：第 5 步仍未完成（第三轮复核，2026-12-13） | TODO |

<!-- CYL-TODO-END -->
《Tactics to speed up WKWebView rendering of loadHTMLString-d content?》

> [!info] Tactics to speed up WKWebView rendering of loadHTMLString-d content?  
> Thanks for contributing an answer to Stack Overflow!  
> [https://stackoverflow.com/a/42109186](https://stackoverflow.com/a/42109186)

<!-- CYL-REVIEW-BEGIN -->
## 第三轮复核（2026-12-13，任务 21）

> 第三轮补齐了第二轮列出的实现与测试。本笔记开头的步骤表已按第三轮重新标记；下方“复核”一节是第二轮的记录，其中被第三轮改变的条目列在下面的“第三轮条目表”。
> 运行环境：iOS 26.5 模拟器全量 127 项测试、0 失败（合并 master 之后的提交 f5408c1 上重新运行）；Android API 35 模拟器（WebView 124）34 项仪器测试（运行 30 项，另 4 项为 `scripts/android-cookie-restart-test.sh` 运行的跨进程阶段）+ 63 项 JVM 单元测试，全部通过；JS 36 项通过；HarmonyOS：未签名 HAP 在 Mate 70 Pro 模拟器上运行了 cookie、内容高度、渲染进程退出、POST body 四组用例（第三轮）。

### 第三轮条目表

| 条目 | 内容 | 第三轮的处理与代码 | 实际运行过的测试 | 状态 |
|:--|:--|:--|:--|:--|
| S1 | 首次使用前预热 WebView，消除首次加载延迟 | 收益已测量：iOS 新建 431–462 ms、复用池 21–25 ms；Android 进程内首个 WebView 210–302 ms、取出预先创建的 0–1 ms。Flutter `useWebViewPool`、React Native `CYLWebViewHost.usesWebViewPool` 已接入 | `testFirstPageTimeWithAndWithoutThePool`、`takingAPreparedWebViewIsNotSlowerThanMakingOne`；两个示例在模拟器上 `idle=1 → 0` | 完成；HarmonyOS TODO（步骤表） |

### 仍未完成 2 步（共 10 步）

| # | 平台 | 步骤 | 现状与所需 |
|:--|:--|:--|:--|
| 5 | HarmonyOS | Check whether anything in the note (faster first render) applies to the HarmonyOS package | 包内没有复用池、预连接或预取（grep）；未实现、未运行。未提交：该包属于另一个会话 |
| 10 | All | Confirm no code change is needed and close this note | 不能关闭：第 5 步仍未完成（第三轮复核，2026-12-13） |

## 复核（2026-12-13，任务 21）

> 复核方法：重读原文与全部图片，把每个条目对到代码（文件）与**实际运行过**的测试；没有运行证据的一律重新标为 TODO。运行环境：iOS 26.5 模拟器全量 127 项测试、0 失败（合并 master 之后的提交 f5408c1 上重新运行）；Android API 35 模拟器（WebView 124）34 项仪器测试（运行 30 项，另 4 项为 `scripts/android-cookie-restart-test.sh` 运行的跨进程阶段）+ 63 项 JVM 单元测试，全部通过；JS 36 项通过。HarmonyOS：未签名 HAP 在 Mate 70 Pro 模拟器上运行了 cookie、内容高度、渲染进程退出、POST body 四组用例（第三轮）；Flutter / React Native 的 Android 侧示例已在模拟器上运行（第三轮）；它们的 iOS 侧尚未编写。

### 条目

| # | 条目 | iOS | Android | 其他端 | 验收标准 | 测试 | 状态 |
|:--|:--|:--|:--|:--|:--|:--|:--|
| S1 | 首次使用前预热 WebView，消除首次加载延迟 | `CYLWebViewPool` 提前初始化一个 WebView，不加载任何内容；每个页面加载完成后准备下一个 | `CYLWebViewPool.prepare()` 提前构造 | Flutter / RN 未接入；HarmonyOS 未实现；小程序不适用 | 同一进程内多次测量：从 `load` 到 `didFinish`，取自复用池的 WebView 快于新建的 | 仅有复用正确性的测试（见“离屏幕预加载技术”笔记），没有耗时测试 | TODO（第二轮的记录；现状见上方第三轮条目表 S1） |

### 说明

仅初始化的 WebView 不一定已启动 WebContent 进程，因此“提前创建就更快”需要测量才能成立。第一轮“已经具备，无需改代码”的结论依据的是“复用池可预加载页面”，这一说法与代码不符，已在文档中更正。
<!-- CYL-REVIEW-END -->
