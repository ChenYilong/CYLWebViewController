<!-- CYL-TODO-BEGIN -->
> [!todo] TODO (2 of 11 steps open; re-checked 2026-12-13, task 21, third pass; 2026-12-17, task 30, fourth pass) / 复核后仍有 2 步未完成（共 11 步）（2026-12-17 第四轮复核，任务 30）
> 
> **Evaluation / 评估:** A video link and five slide files (architecture, stability, test automation, smoothness, build system). Only the text layer of the slides was read; most slides are pictures and the video was not watched, so "nothing about web views" holds for the text layer only.
> 
> Rule for a closed step / 关闭步骤的规则：a test that ran (its name and platform), or, for a pure "record" step, the document row. "Code, untested" and "document only" are TODO. / 必须有实际运行过的测试（名称与平台）；纯“记录”类步骤以文档行为准。“有代码未测试”“只有文档”一律为 TODO。

| # | Platform | Step | Evidence | Status |
|:--|:--|:--|:--|:--|
| 1 | All | Read the whole note and list every item that could change the library | 本笔记“复核”一节 | done |
| 2 | All | Compare each item with the code and docs of the repository | 本笔记“复核”一节 | done |
| 3 | iOS | Check whether anything in the note (slides) applies to the iOS package | 五个文件共 198 页已全部按图片查看（36 张拼图）；架构一篇中字太小的 9 页（6、10、11、15、19、21、25、26、28）已按原尺寸重读。WebView 只出现两处：第 11 页把 `WebViewService` 画在基础服务层；第 15 页的组件依赖度排行中 WebView 为 8.75（第三）。对应到内核：包没有任何外部依赖、不依赖业务代码，业务能力通过模块接口由 App 注册（`Package.swift`；CI 的 SwiftPM 构建）。稳定性与流畅性两点：不再 `main.sync`（`testMultipartBodyIsReadWhileTheMainThreadWaits`），复用池不在持锁时回调（`testThePoolDoesNotHoldItsLockWhileItCallsAWebView`），URL protocol 类惰性注册（`testRequestsPassThroughURLProtocol`）。另外两篇中约 20 页调试器 / 工具截图的正文只能部分辨认（标题可读，无 WebView 字样） （2026-12-17 复核，任务 30）：`testRequestsPassThroughURLProtocol`（URL protocol 惰性注册）随 #25 移除，该点不再适用（已没有 URL protocol 类）；`testMultipartBodyIsReadWhileTheMainThreadWaits`、`testThePoolDoesNotHoldItsLockWhileItCallsAWebView` 仍在 | done |
| 4 | Android | Check whether anything in the note (slides) applies to the Android package | 不适用：条目是 Objective-C / iOS 的语言与运行时话题 | done |
| 5 | HarmonyOS | Check whether anything in the note (slides) applies to the HarmonyOS package | 不适用：条目是 Objective-C / iOS 的语言与运行时话题 | done |
| 6 | Flutter | Check whether anything in the note (slides) applies to the Flutter package | 不适用：条目是 Objective-C / iOS 的语言与运行时话题 | done |
| 7 | React Native | Check whether anything in the note (slides) applies to the React Native package | 不适用：条目是 Objective-C / iOS 的语言与运行时话题 | done |
| 8 | Mini Program | Check whether anything in the note (slides) applies to the Mini Program package | 不适用 | done |
| 9 | All | Write the verdict and its reason in `docs/Enhancements.md` (section "All platforms") | 记录类步骤 / record step: `docs/Enhancements.md` 对应行已重写 | done |
| 10 | All | Confirm no code change is needed and close this note | 不能关闭：第 11 步仍未完成（第三轮复核，2026-12-13） | TODO |
| 11 | All | 查看五个文件中的图片页与视频 | 图片页已全部查看（见第 3 行）。仍未完成：视频（3 小时 54 分，沙龙录像）未观看，字幕下载为空 （2026-12-17 复核，任务 30）：沙龙录像（3 小时 54 分）仍未观看，字幕为空，保持 TODO | TODO |

<!-- CYL-TODO-END -->
[https://youtu.be/Yzb66uq_NdA](https://youtu.be/Yzb66uq_NdA)
![大型App架构演进及挑战（对外）.pdf](assets/大型App架构演进及挑战（对外）.pdf)
![抖音_iOS_稳定性优化与探索.pdf](assets/抖音_iOS_稳定性优化与探索.pdf)
![抖音_iOS_自动化服务：容器化和规模化探索.pdf](assets/抖音_iOS_自动化服务：容器化和规模化探索.pdf)
![抖音iOS体验优化：流畅性优化探索.pdf](assets/抖音iOS体验优化：流畅性优化探索.pdf)
![超级App构建效能提升40！JoJo，字节自研iOS构建系统.pdf](assets/超级App构建效能提升40！JoJo，字节自研iOS构建系统.pdf)

<!-- CYL-REVIEW-BEGIN -->
## 第三轮复核（2026-12-13，任务 21）

> 第三轮补齐了第二轮列出的实现与测试。本笔记开头的步骤表已按第三轮重新标记；下方“复核”一节是第二轮的记录，其中被第三轮改变的条目列在下面的“第三轮条目表”。
> 运行环境：iOS 26.5 模拟器全量 127 项测试、0 失败（合并 master 之后的提交 f5408c1 上重新运行）；Android API 35 模拟器（WebView 124）34 项仪器测试（运行 30 项，另 4 项为 `scripts/android-cookie-restart-test.sh` 运行的跨进程阶段）+ 63 项 JVM 单元测试，全部通过；JS 36 项通过；HarmonyOS：未签名 HAP 在 Mate 70 Pro 模拟器上运行了 cookie、内容高度、渲染进程退出、POST body 四组用例（第三轮）。

### 第三轮条目表

| 条目 | 内容 | 第三轮的处理与代码 | 实际运行过的测试 | 状态 |
|:--|:--|:--|:--|:--|
| 1 | WebView 相关内容 | 五个文件 198 页已按图片全部查看；WebView 出现两处：架构一篇第 11 页的 `WebViewService`（基础服务层）与第 15 页组件依赖度排行（WebView 8.75，第三）。内核对应：包没有外部依赖、不依赖业务代码 | `Package.swift`；CI 的 SwiftPM 构建 | 图片完成；视频 TODO |
| 2 | 稳定性：主线程被与其他线程共用的锁阻塞 | `main.sync` 已删除；复用池不在持锁时回调 WebView | `testMultipartBodyIsReadWhileTheMainThreadWaits`、`testThePoolDoesNotHoldItsLockWhileItCallsAWebView` | 完成 |

### 仍未完成 2 步（共 11 步）

| # | 平台 | 步骤 | 现状与所需 |
|:--|:--|:--|:--|
| 10 | All | Confirm no code change is needed and close this note | 不能关闭：第 11 步仍未完成（第三轮复核，2026-12-13） |
| 11 | All | 查看五个文件中的图片页与视频 | 图片页已全部查看（见第 3 行）。仍未完成：视频（3 小时 54 分，沙龙录像）未观看，字幕下载为空 |

## 复核（2026-12-13，任务 21）

> 复核方法：重读原文与全部图片，把每个条目对到代码（文件）与**实际运行过**的测试；没有运行证据的一律重新标为 TODO。运行环境：iOS 26.5 模拟器全量 127 项测试、0 失败（合并 master 之后的提交 f5408c1 上重新运行）；Android API 35 模拟器（WebView 124）34 项仪器测试（运行 30 项，另 4 项为 `scripts/android-cookie-restart-test.sh` 运行的跨进程阶段）+ 63 项 JVM 单元测试，全部通过；JS 36 项通过。HarmonyOS：未签名 HAP 在 Mate 70 Pro 模拟器上运行了 cookie、内容高度、渲染进程退出、POST body 四组用例（第三轮）；Flutter / React Native 的 Android 侧示例已在模拟器上运行（第三轮）；它们的 iOS 侧尚未编写。

### 条目

| # | 条目 | 内核中的对应 | 测试 | 状态 |
|:--|:--|:--|:--|:--|
| 1 | WebView 相关内容 | 五个文件的文字层中未找到（检索词：web view、hybrid、bridge、cookie、URL protocol、离线包、白屏） | — | 仅文字层；图片页与视频未查看（TODO）（第二轮的记录；现状见上方第三轮条目表 1） |
| 2 | 稳定性：主线程被与其他线程共用的锁阻塞 | 复用池的信号量在主线程与其他线程上使用，只包住集合操作；`CYLJSBridgeStreamingMultipartFormData` 的 `main.sync` | 无 | TODO（第二轮的记录；现状见上方第三轮条目表 2） |
| 3 | 稳定性：`main` 之前执行的代码 | URL protocol 类惰性注册，不在加载时执行 | `testRequestsPassThroughURLProtocol`（2026-12-17 复核：测试与 URL protocol 类已随 #25 移除，该点不再适用） | 完成 |
<!-- CYL-REVIEW-END -->
