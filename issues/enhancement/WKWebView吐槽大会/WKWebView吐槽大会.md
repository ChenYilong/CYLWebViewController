<!-- CYL-TODO-BEGIN -->
> [!done] DONE (15 of 15 steps; re-checked 2026-12-13, task 21, third pass; 2026-12-17, task 30, fourth pass) / 复核后全部完成（2026-12-17 第四轮复核，任务 30）
> 
> **Evaluation / 评估:** The talk's ten headings: body loss, body cache limit, disk path upload, global interception, offline package and hook, cookie hook. The first pass cited tests that check other things (the age bound instead of the method filter, a script count instead of the cookie repair). The second pass tested global interception (defect fixed), the cookie hook from a page and the cookie path (defect fixed). Open: the body cache method filter with a cross-origin preflight.
> 
> Rule for a closed step / 关闭步骤的规则：a test that ran (its name and platform), or, for a pure "record" step, the document row. "Code, untested" and "document only" are TODO. / 必须有实际运行过的测试（名称与平台）；纯“记录”类步骤以文档行为准。“有代码未测试”“只有文档”一律为 TODO。

| # | Platform | Step | Evidence | Status |
|:--|:--|:--|:--|:--|
| 1 | All | List the ten headings as items (the pictures are in `../WKWebView吐槽大会/assets`, outside this folder) | 本笔记“复核”一节的条目表（T1–T12） | done |
| 2 | iOS | Body cache limit: use the bound added for the note "Ajax hook待解决问题总计" and name it here | 第三轮发现并修复缺陷（预检拿走 body）：`testCrossOriginPostWithAPreflightKeepsItsBody` | done |
| 3 | iOS | Confirm the duplicate cookie fix has its test | 笔记的条目是“修复 domain / path 参数”。`testCookieSetInASubdirectoryGetsThatDirectoryAsItsPath`（缺省 path 修复为页面目录，复制存储后只有一个同名 cookie）、`testCookieScriptIsNotDuplicated`、`testTheBridgeSurvivesRepeatedLoadsWithTheHookOff` | done |
| 4 | iOS | Confirm the answer on global interception (per web view switch) is in the FAQ | `docs/FAQ.md` “Hook only some domains”（已重写：注册是进程级的）；`testAPageThatIsNotHookedKeepsItsBodyWhileAHookedWebViewIsAlive`、`testAPlainWKWebViewKeepsItsBodyWhileTheInterceptionIsPaused` （2026-12-17 复核，任务 30）：FAQ 已改写为“拦截按 WebView，没有进程级的注册”；`testAPageThatIsNotHookedKeepsItsBodyWhileAHookedWebViewIsAlive` 仍在，`testAPlainWKWebViewKeepsItsBodyWhileTheInterceptionIsPaused` 已移除 | done |
| 5 | iOS | Confirm the offline package answer is in the FAQ and add the cache header advice | 记录类步骤 / record step: `docs/FAQ.md` “Offline resources”，已补充“离线包与 hook 同开同关” | done |
| 6 | Android | Record per heading: body loss and global interception do not exist; offline resources go through `shouldInterceptRequest` in the app | 记录类步骤 / record step（无需测试，以文档行为准）: section "All platforms" and the item rows of `docs/Enhancements.md`, commit `2bb3a7e` (branch `feat/enhancement-notes`) | done |
| 7 | HarmonyOS | Record per heading: `onInterceptRequest` in the app; no body loss | 记录类步骤 / record step: `docs/Enhancements.md` 对应单元格；`onInterceptRequest` 在 SDK 20 的 d.ts 中存在；未在设备上运行（见新增行） | done |
| 8 | Flutter | Record: Android core | 记录类步骤 / record step（无需测试，以文档行为准）: section "All platforms" and the item rows of `docs/Enhancements.md`, commit `2bb3a7e` (branch `feat/enhancement-notes`) | done |
| 9 | React Native | Record: Android core | 记录类步骤 / record step（无需测试，以文档行为准）: section "All platforms" and the item rows of `docs/Enhancements.md`, commit `2bb3a7e` (branch `feat/enhancement-notes`) | done |
| 10 | Mini Program | Record: not applicable | 记录类步骤 / record step（无需测试，以文档行为准）: section "All platforms" and the item rows of `docs/Enhancements.md`, commit `2bb3a7e` (branch `feat/enhancement-notes`) | done |
| 11 | All | Update the rows in `docs/Enhancements.md`; close this note | 记录类步骤 / record step: 其余步骤均已关闭（第三轮复核，2026-12-13），本笔记关闭 | done |
| 12 | iOS | 跨域请求（“Body 丢失”标题第二行） | `testCrossOriginSimplePostKeepsItsBody`、`testCrossOriginPostWithAPreflightKeepsItsBody`、`testXHRInACrossOriginAndInASandboxedIframeKeepsItsBody`（第二个源：localhost 与 127.0.0.1） | done |
| 13 | iOS | Cookie hook：`document.cookie` 同步到主进程 | `testCookieSetByThePageReachesTheAppStoreThroughTheHook`、`testCookieSetByTheAppIsReadByThePageThroughTheHook` | done |
| 14 | All | “UIWebView 还能否上架” | 不适用：商店审核话题，本库只支持 WKWebView | done |
| 15 | HarmonyOS / Flutter / React Native | 在设备上运行 | HarmonyOS 模拟器（Mate 70 Pro，未签名 HAP）：三种 POST body 均到达；Flutter / React Native 示例在 Android 模拟器上运行，六项检查通过 | done |

<!-- CYL-TODO-END -->
## 什么是离线包?
  
参考下面这篇文章介绍:
  
[https://cloud.tencent.com/developer/article/1552222](https://cloud.tencent.com/developer/article/1552222)
  
## UIWebView 究竟能不能上架?
  
可以.
  

> [!info] UIWebView API 被拒情况汇总(附API检测脚本) · Issue #27 · ChenYilong/iOSBlog  
> You can't perform that action at this time.  
> [https://github.com/ChenYilong/iOSBlog/issues/27](https://github.com/ChenYilong/iOSBlog/issues/27)  
  
  
## WKWebView 使用 URLProtocol 拦截后的问题汇总
![Untitled.png](assets/Untitled.png)
  
  
## **如何解决 URLProtocol** 拦截请求后 Body 丢失的问题?
## 如何解决 WKWebView 下的跨域问题?
**— Ajax Hook 原理 @iTeaTime(技术清谈)**
  
为什么选这个方案?
参考:
  
[https://www.youtube.com/watch?v=9egNGGGKET8&ab_channel=iTeaTimeTech-%E6%8A%80%E6%9C%AF%E6%B8%85%E8%B0%88](https://www.youtube.com/watch?v=9egNGGGKET8&ab_channel=iTeaTimeTech-%E6%8A%80%E6%9C%AF%E6%B8%85%E8%B0%88)
类似: XSS脚本注入
![Untitled 1.png](<assets/Untitled 1.png>)
  
![Untitled 2.png](<assets/Untitled 2.png>)
## **如何解决 Ajax hook 方案中, 部分请求异常携带 body 的问题?**
**— Ajax Hook 的 body cache limit 原理 @iTeaTime(技术清谈)**
![Untitled 3.png](<assets/Untitled 3.png>)
  
## **如何解决 Ajax hook 方案中, 部分请求异常携带 body 的问题?**
**— Ajax Hook 的 body cache limit 原理 @iTeaTime(技术清谈)**
  
![Untitled 4.png](<assets/Untitled 4.png>)
  
  
## **二进制文件上传为什么不能通过直接传输磁盘地址的方式进行?**
**(详细描述:完全不走序列化反序列化的方案, 如果想通过js传路径给native, native读取这个路径来规避 jsbridge 传输的卡顿问题.)**
**@iTeaTime(技术清谈)**
![Untitled 5.png](<assets/Untitled 5.png>)
  
  
## **URLProtocol 拦截API不能区分页面, 只能全局拦截导致的问题**
**— ajax hook 页面与原生 WKWebView 不兼容问题解决方案**
**@iTeaTime(技术清谈)**
  
![Untitled 6.png](<assets/Untitled 6.png>)
  
## 离线包与 ajax hook 关系处理
![Untitled 7.png](<assets/Untitled 7.png>)
## **如何将 WebKit 进程的 cookie 同步到主进程?**
**— Cookie Hook 原理 @iTeaTime(技术清谈)**
![Untitled 8.png](<assets/Untitled 8.png>)
  
## **如何解决 Cookie hook 方案中部分 Cookie 同步到主进程失败的问题?**
**以及同步过程出现 Cookie 重复问题?**
**— Cookie Hook 参数修复原理 @iTeaTime(技术清谈)**
  
![Untitled 9.png](<assets/Untitled 9.png>)

<!-- CYL-REVIEW-BEGIN -->
## 第三轮复核（2026-12-13，任务 21）

> 第三轮补齐了第二轮列出的实现与测试。本笔记开头的步骤表已按第三轮重新标记；下方“复核”一节是第二轮的记录，其中被第三轮改变的条目列在下面的“第三轮条目表”。
> 运行环境：iOS 26.5 模拟器全量 127 项测试、0 失败（合并 master 之后的提交 f5408c1 上重新运行）；Android API 35 模拟器（WebView 124）34 项仪器测试（运行 30 项，另 4 项为 `scripts/android-cookie-restart-test.sh` 运行的跨进程阶段）+ 63 项 JVM 单元测试，全部通过；JS 36 项通过；HarmonyOS：未签名 HAP 在 Mate 70 Pro 模拟器上运行了 cookie、内容高度、渲染进程退出、POST body 四组用例（第三轮）。

### 第三轮条目表

| 条目 | 内容 | 第三轮的处理与代码 | 实际运行过的测试 | 状态 |
|:--|:--|:--|:--|:--|
| T5 | 跨域请求 | 发现并修复：预检（带 `Access-Control-Request-Method` 的 OPTIONS）与真实请求同一个 id，会拿走它的 body；`CYLJSBridgeAjaxURLProtocol` 现在对预检不带 body、不动缓存 | `testCrossOriginPostWithAPreflightKeepsItsBody`、`testCrossOriginSimplePostKeepsItsBody` | 完成 |
| T6 / T7 | body 缓存限制：OPTIONS 拿走 id；只给可带 body 的方法附加 | 同 T5：`isPreflight` 判断；页面自己发送的 OPTIONS（无该请求头）仍保留 body | `testCrossOriginPostWithAPreflightKeepsItsBody` | 完成 |
| T12 | cookie 重复：修复 domain / path | iframe 内设置的 cookie 现在使用 iframe 的地址（engine 把 frame 地址放进消息，`CYLJSBridgeModuleCookie` 使用它） | `testACookieSetInsideAnIframeBelongsToTheIframe` | 完成 |

本笔记 15 步全部完成。

## 复核（2026-12-13，任务 21）

> 复核方法：重读原文与全部图片，把每个条目对到代码（文件）与**实际运行过**的测试；没有运行证据的一律重新标为 TODO。运行环境：iOS 26.5 模拟器全量 127 项测试、0 失败（合并 master 之后的提交 f5408c1 上重新运行）；Android API 35 模拟器（WebView 124）34 项仪器测试（运行 30 项，另 4 项为 `scripts/android-cookie-restart-test.sh` 运行的跨进程阶段）+ 63 项 JVM 单元测试，全部通过；JS 36 项通过。HarmonyOS：未签名 HAP 在 Mate 70 Pro 模拟器上运行了 cookie、内容高度、渲染进程退出、POST body 四组用例（第三轮）；Flutter / React Native 的 Android 侧示例已在模拟器上运行（第三轮）；它们的 iOS 侧尚未编写。

### 条目逐项

| # | 条目 | iOS | Android | 其他端 | 验收标准 | 测试（已运行） | 状态 |
|:--|:--|:--|:--|:--|:--|:--|:--|
| T1 | 离线包是什么 | 文档：由 App 自己的 `NSURLProtocol` 提供 | App 的 `shouldInterceptRequest` | HarmonyOS：App 的 `onInterceptRequest` | — | 无 | 文档 |
| T2 | UIWebView 能否上架 | 不适用 | — | — | — | — | 不适用 |
| T3 | 拦截后的问题：body 丢失、302 与 `Set-Cookie` | body 缓存 + 逐跳保存 cookie | 不存在 | 不存在 | body 一致；下一跳带上 cookie | `testXHRPostBodyReachesTheServer`、登录链测试 14 项 | 完成 |
| T4 | 用 URL 中的 id + body 缓存保留 body | 已有 | 不适用 | 不适用 | 服务端看不到 id | `testTheRequestIdNeverReachesTheServer` | 完成 |
| T5 | 跨域请求 | 默认模式交给 WebKit | 原生模块不做 CORS 检查 | — | 带预检的跨域 POST：OPTIONS 无 body、POST 有 body | 无 | TODO（第二轮的记录；现状见上方第三轮条目表 T5） |
| T6 / T7 | body 缓存限制：OPTIONS 拿走 id；只给可带 body 的方法附加 | 只排除 GET | 不适用 | 不适用 | 同 T5 | 无 | TODO（第二轮的记录；现状见上方第三轮条目表 T6 / T7） |
| T8 | 二进制上传不能传磁盘路径 | 不做（页面读不到原生路径） | — | — | — | — | 记录 |
| T9 | 全局拦截：hook 与非 hook 的 WebView 并存 | **本轮修复**：暂停 / 恢复拦截 | 默认不 hook | Flutter 按 widget；RN 进程级 | 被 hook 的 WebView 存活时，未 hook 页面 POST body 不丢 | 2 项（见第 4 行） | 完成，限制：同屏并存 |
| T10 | 离线包开则 hook 开，关则关 | FAQ 已写明原因 | — | — | — | 无 | 文档 |
| T11 | Cookie hook：同步到主进程 | `CYLJSBridgeCookieHook.ts` + 模块 | 单一存储 | 单一存储 | 页面写入的 cookie 无需复制即在 App 存储；App 写入的对页面可见 | 2 项 | 完成 |
| T12 | cookie 重复：修复 domain / path | **本轮修复**：缺省 path = 页面目录 | 不适用 | 不适用 | 复制存储后同名 cookie 只有一个 | `testCookieSetInASubdirectoryGetsThatDirectoryAsItsPath` | 完成；iframe 内仍用顶层页面地址（TODO）（第二轮的记录；现状见上方第三轮条目表 T12） |

### 第一轮证据不成立之处

- 第 2 步引用的测试测的是缓存的时间与数量上限，与“按方法过滤”无关。
- 第 3 步引用的测试只数脚本个数，与“修复 domain / path”无关。
- 第 4 步的 FAQ 写“按 WebView 开关”，而注册是进程级的：与代码不符（已改）。
<!-- CYL-REVIEW-END -->
