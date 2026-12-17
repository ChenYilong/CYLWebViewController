<!-- CYL-TODO-BEGIN -->
> [!todo] TODO (2 of 12 steps open; re-checked 2026-12-13, task 21, third pass; 2026-12-17, task 30, fourth pass) / 复核后仍有 2 步未完成（共 12 步）（2026-12-17 第四轮复核，任务 30）
> 
> **Evaluation / 评估:** Two ways to get the content height (observing `scrollView.contentSize`, a script), the iframe check, the offset nudge after going back. Re-checked in task 21: the iOS and Android recipes are covered by tests that ran; the links of the first pass pointed to a folder that does not exist and are corrected. Open: a run on HarmonyOS, Flutter and React Native.
> 
> Rule for a closed step / 关闭步骤的规则：a test that ran (its name and platform), or, for a pure "record" step, the document row. "Code, untested" and "document only" are TODO. / 必须有实际运行过的测试（名称与平台）；纯“记录”类步骤以文档行为准。“有代码未测试”“只有文档”一律为 TODO。

| # | Platform | Step | Evidence | Status |
|:--|:--|:--|:--|:--|
| 1 | All | List the items: height by observing, height by script, the iframe check, the offset nudge after going back | 记录类步骤 / record step（无需测试，以文档行为准）: section "All platforms" and the item rows of `docs/Enhancements.md`, commit `2bb3a7e` (branch `feat/enhancement-notes`) | done |
| 2 | iOS | Write the recipe in `docs/FAQ.md`: observe `scrollView.contentSize` (Swift `observe`), why the script method fails with iframes | `docs/FAQ.md` “Content height”；测试 `testObservedContentHeightGrowsWithThePage`、`CYLWebViewControllerContentHeightTests`（5 项） | done |
| 3 | iOS | Add the iframe check to the recipe: `targetFrame.isMainFrame == false` and `sourceFrame.isMainFrame` | `CYLWebViewControllerContentHeightTests` 中的 iframe 判断用例（`/page` 为 `true:true`，iframe 为 `false:true`） | done |
| 4 | iOS | Add a package test for the recipe: the observed height grows when the page adds content | `testObservedContentHeightGrowsWithThePage` passes | done |
| 5 | Android | Write the recipe: `WebView.contentHeight` times the density, read in `onPageFinished` and on layout change | Android 仪器测试 `CYLWebViewContentHeightInstrumentedTest`（3 项，API 35 模拟器） | done |
| 6 | HarmonyOS | Write the recipe: `WebviewController.getPageHeight()` | 记录类步骤 / record step: `docs/FAQ.md` “Content height”；`getPageHeight` 在 SDK 20 的 d.ts 中存在；设备运行见第 12 行 | done |
| 7 | Flutter | Record: the platform view is sized by Flutter; the height can be sent through a bridge module | 记录类步骤 / record step（无需测试，以文档行为准）: section "All platforms" and the item rows of `docs/Enhancements.md`, commit `2bb3a7e` (branch `feat/enhancement-notes`) | done |
| 8 | React Native | Record: the same, through a bridge module | 记录类步骤 / record step（无需测试，以文档行为准）: section "All platforms" and the item rows of `docs/Enhancements.md`, commit `2bb3a7e` (branch `feat/enhancement-notes`) | done |
| 9 | Mini Program | Record: not applicable, `web-view` always fills the page | 记录类步骤 / record step（无需测试，以文档行为准）: section "All platforms" and the item rows of `docs/Enhancements.md`, commit `2bb3a7e` (branch `feat/enhancement-notes`) | done |
| 10 | All | Update the row in `docs/Enhancements.md` from "not a library feature" to "documented recipe"; close this note | 不能关闭：第 12 步仍未完成（第三轮复核，2026-12-13） | TODO |
| 11 | iOS, Android | Check every statement of the note on a real web view, and the recipes of steps 2 to 5 (added after the owner's review: steps 5 to 8 had a document as their only evidence, and the Android recipe was written from memory) | iOS: `CYLWebViewControllerContentHeightTests`, 5 tests pass. Android: `CYLWebViewContentHeightInstrumentedTest`, 3 tests pass on an Android 15 emulator. One sentence of the FAQ was wrong and is corrected; section "各平台的处理" at the end of this file | done |
| 12 | HarmonyOS, Flutter, React Native | Run the recipe on a device | HarmonyOS 模拟器（Mate 70 Pro，未签名 HAP）已运行：3000 px 高的页面在 `onPageEnd` 时 `getPageHeight()` 返回 3000（等于页面的 `scrollHeight`）；短页面返回 1811，不是内容高度；`FIT_CONTENT` 未运行（临时日志，未提交：该包属于另一个会话）。Flutter / React Native 已运行（Android 模拟器）：页面用 `ResizeObserver` 把 `scrollHeight` 经模块 `demo.contentHeight` 上报，Dart / JS 模块先后收到 3000 与 4500（`Example-Shared/web/height.html`）。仍未完成的只有 HarmonyOS 的 `FIT_CONTENT` 与内容变化后的取值 （2026-12-17 复核，任务 30）：HarmonyOS 包未变（`CrossPlatform/harmonyos-cylwebview` 最近一次改动是 #30 的版本号）；`FIT_CONTENT` 仍未运行，保持 TODO | TODO |

<!-- CYL-TODO-END -->
  
# KVO法
初始化WK的时候:
  
  
webView.scrollView addObserverForKeyPath:@"contentSize"
  
  
```
[webView.scrollView addObserverForKeyPath:@"contentSize" task:^(id  _Nonnull target) {
                
                if(self.contentSizeChanged == NO && [self.webView.realWebView isKindOfClass:[WKWebView class]]) {
                    self.contentSizeChanged = YES;
                }
            }];
```
  
  
  
```
- (void)updateContentOffsetIfNeed {
    if (self.contentSizeChanged && [self.webView.realWebView isKindOfClass:[WKWebView class]]) {
        CGFloat currentOffsetY = self.webView.scrollView.contentOffset.y;
        [self.webView.scrollView setContentOffset:CGPointMake(0, currentOffsetY + 1)];
    }
}
```
  
  
需要手动更新高度的地方:
  
```
- (void)didTapBackNavigationButton:(id)sender
{
        [self.webView goBack];
        [self updateContentOffsetIfNeed]; 
}
```
  
  
  
```
- (void)popBack
{
    if (self.presentedViewController) {
        [self.presentedViewController dismissViewControllerAnimated:YES completion:nil];
    } else if (self.navigationController && self.navigationController.topViewController != self) { //如果nav为nil会有问题
        [self.navigationController popViewControllerAnimated:YES];
    } else {
        [self didTapBackNavigationButton:nil];
    }
    [self updateContentOffsetIfNeed];
}
```
  
  
# JS脚本法
  
WKWebView 加载的HTML 里面如果有 iframe 时,这个代理不回调
![Untitled.png](assets/Untitled.png)
把这个注释了,那个代理就回调了
  
![Untitled 1.png](<assets/Untitled 1.png>)
但是iFrame 会回调下面的方法 (iOS14以上系统):
  
```
- (void)startLoadWebView:(KMYWKWebView *)webView decidePolicyForNavigationAction:(WKNavigationAction *)navigationAction decisionHandler:(void (^)(WKNavigationActionPolicy))decisionHandler {
```
  
可以这样判断是不是iframe请求:
  
```
+ (BOOL)isIframeRequestWithNavigationAction:(WKNavigationAction *)navigationAction {
    BOOL isIframeRequest = !navigationAction.targetFrame.isMainFrame && navigationAction.sourceFrame.isMainFrame;
    return isIframeRequest;
}
```
  
目前脚本方法对iframe兼容性较差, 如需使用, 需要对iframe场景做单独的适配, 故建议使用KVO方法.

<!-- CYL-ANSWER-BEGIN -->
## 各平台的处理：怎么处理、代码演示、验收标准、测试 (2026-12-13)

> [!note] 先说结论
> 1. 本库**没有新增“高度 API”**：高度是承载页面（宿主）的事，核心要保证的是不妨碍宿主拿到高度。此前我只在 FAQ 里写了一段做法、只有 1 个 iOS 测试，其他平台的做法是凭记忆写的，没有验证。
> 2. 本次在 iOS（5 个测试）和 Android 真实 WebView（3 个测试）上把笔记里的每个说法都验证了一遍，全部通过；HarmonyOS 只对照 SDK 核实了 API，Flutter / React Native 只核对了模块 API 的写法，**这三端没有在设备上运行**，顶部表格为此新增的一步保持 TODO。
> 3. 验证中发现 FAQ 里我原来的一句话是错的：“页面含 iframe 时，脚本等待的加载回调可能不会到来”。实测 iOS 26.5 上含 iframe 的页面照常收到 `didFinish`。脚本法真正的弱点是另外两个（见下表），FAQ 已改正。

### 笔记中的说法逐条验证（iOS）

| 笔记中的说法 | 实测结果 | 测试 |
|:--|:--|:--|
| KVO `contentSize` 能得到高度 | 成立。页面从 3000 变到 5000，观察者收到 5000 | `testHeightReadOnceGoesStaleAndTheObservedHeightFollows` |
| 脚本法不如 KVO | 成立，但原因是“只读一次会过期”：`didFinish` 时读到 3000，页面变高后这个值就是旧的；重新执行脚本得到的值与 KVO 一致（5000） | 同上 |
| 页面有 iframe 时代理不回调 | **在 iOS 26.5 上不成立**：含 iframe 的页面收到了 `didFinish`。iframe 的问题在于：iframe 自身文档变高（+4000）不会计入页面高度，脚本法和 KVO 法都看不到 | `testAPageWithAnIframeFinishesAndTheIframeContentIsNotInThePageHeight` |
| iframe 请求的判断：`!targetFrame.isMainFrame && sourceFrame.isMainFrame` | 成立。`CYLWebView` 把导航动作原样交给外部 delegate：页面本身为 `true:true`，iframe 为 `false:true` | `testAnIframeNavigationIsRecognised` |
| 返回上一页后要把 `contentOffset` 移动 1 pt 才能更新高度 | **现在不需要**：高页面 → 矮页面 → `goBack`，不动偏移，`contentSize` 回到 3000 | `testContentSizeIsRightAfterGoingBackWithoutMovingTheOffset` |

### 三种做法

| 做法 | 适用平台 | 优点 | 缺点 |
|:--|:--|:--|:--|
| A. 原生观察 / 读取 | iOS（KVO）、Android（`contentHeight`）、HarmonyOS（`getPageHeight`） | 不依赖页面配合 | 每个平台写法不同；Android 没有观察者，只能在需要时读 |
| B. 页面用 `ResizeObserver` 通过 bridge 上报 | 所有带 bridge 的平台，写法完全相同 | 一份页面代码，变化即通知，不轮询 | 需要页面里有这段脚本（或由宿主注入） |
| C. 页面加载完成时用脚本读一次 | 所有平台 | 最简单 | 之后页面变高就过期（笔记不推荐的就是它） |

做法 B 的页面端代码（各平台通用）：

```js
new ResizeObserver(function () {
  window.CYLJSBridge.call('page', 'height', { height: document.documentElement.scrollHeight });
}).observe(document.documentElement);
```

三种做法共同的限制：iframe 自身文档的高度不在页面高度里。需要 iframe 撑开页面时，由 iframe 内的页面把自己的高度发给父页面（`postMessage`），父页面再设置 iframe 的 `height`。

### iOS

```swift
// 做法 A：观察 contentSize（笔记推荐的 KVO 法，Swift 写法）
let observation = webView.scrollView.observe(\.contentSize, options: [.new]) { _, change in
    guard let height = change.newValue?.height else { return }
    heightConstraint.constant = height   // 宿主自己的布局
}

// 做法 B：注册一个模块接收页面上报的高度
@objc(PageModule)
final class PageModule: NSObject, CYLJSBridgeModule {
    static func moduleName() -> String { "page" }

    @objc(height:params:responseCallback:)
    func height(_ engine: CYLJSBridgeEngine, params: [String: Any]?, responseCallback: (([String: Any]?) -> Void)?) {
        let height = (params?["height"] as? NSNumber)?.doubleValue ?? 0
        // 用 height 更新布局
    }
}
CYLJSBridgeEngine.bridge(for: webView).moduleRegister.registerModuleClass(PageModule.self)

// iframe 导航的判断（笔记中的方法，Swift 写法）
func isIframeRequest(_ action: WKNavigationAction) -> Bool {
    return action.targetFrame?.isMainFrame == false && action.sourceFrame.isMainFrame
}
```

- **核心做了什么**：没有为高度加代码。`CYLWebView` 始终是自己的 navigation delegate，并把 `decidePolicyFor` 转发给外部 delegate（`Sources/CYLWebViewController/View/CYLWebView.swift` 第 160–178 行），所以宿主的 iframe 判断照常可用；`scrollView` 没有被包装，KVO 直接可用。
- **验收标准**：
  1. 页面高 3000 时 `contentSize.height` 与 `scrollHeight` 都是 3000（误差 1 以内）；页面加 2000 后观察者收到 5000。
  2. 含 iframe 的页面收到 `didFinish`；iframe 内文档加 4000 后，页面的 `contentSize` 与 `scrollHeight` 不变。
  3. 外部 delegate 看到 iframe 导航为“目标非主 frame、来源主 frame”。
  4. `goBack` 之后不移动偏移，`contentSize.height` 回到 3000。
  5. 做法 B：模块先收到 3000，页面加 2000 后收到 5000。
- **测试**：`Tests/CYLWebViewControllerTests/CYLWebViewControllerContentHeightTests.swift`，5 个测试全部通过（iOS 26.5 模拟器）；另有原先的 `testObservedContentHeightGrowsWithThePage`。
- **注意**：WebView 必须在 window 里，`contentSize` 才有值（测试里把它加进了一个 `UIWindow`）。

### Android

Android 没有 `contentSize` 的观察者。两种做法都在真实 WebView 上验证过：

```kotlin
// 做法 A：需要时读取。contentHeight 的单位是 CSS 像素，换算成视图像素要乘以屏幕密度
val heightInPixels = (webView.contentHeight * webView.resources.displayMetrics.density).toInt()

// 做法 B：注册一个模块接收页面上报的高度（与 iOS 用同一段页面脚本）
webView.engine.moduleRegister.registerModule(object : CYLJSBridgeModule {
    override val moduleName = "page"
    override val methods = mapOf(
        "height" to CYLJSBridgeMethod { params, _ ->
            val cssHeight = params?.optInt("height") ?: 0
            // 用 cssHeight * density 更新布局
        },
    )
})
```

- **验收标准与测试**（`Example-Android/cylwebview/src/androidTest/kotlin/com/cyl/webview/CYLWebViewContentHeightInstrumentedTest.kt`）：

  | 测试用例 | 验收标准 | 结果 |
  |:--|:--|:--|
  | `contentHeightFollowsThePage` | 页面高 3000 时 `contentHeight` 为 3000，与 `scrollHeight` 相同；加 2000 后两者都是 5000 | 通过 |
  | `thePageReportsItsHeightThroughTheBridge` | 模块先收到 3000，页面加 2000 后收到 5000 | 通过 |
  | `theContentOfAnIframeIsNotInThePageHeight` | iframe 内文档加 4000 后，页面的 `contentHeight` 不变 | 通过 |

  运行环境：Android 15 模拟器（API 35），系统 WebView 124；`gradle -p Example-Android :cylwebview:connectedDebugAndroidTest`。
- **实测到的两个细节**：
  1. 页面比视图矮时，`contentHeight` 和 `scrollHeight` 都是视图的高度，而不是内容的高度；两者取整方式不同，会差 1（测试设备上是 733 和 732）。要得到比视图还矮的内容高度，只能用脚本量具体元素（例如 `document.body.getBoundingClientRect().height`）。
  2. `contentHeight` 在页面刚加载完时可能还是 0 或旧值，要等到排版完成；测试里是轮询等待的。所以需要“变化即通知”时用做法 B。
- **笔记里“返回后移动 1 pt 偏移”和 iframe 导航判断**：这两条是 WKWebView 专有的，Android 没有对应的问题（`shouldOverrideUrlLoading` 的 `request.isForMainFrame` 可区分主 frame）。这一句来自文档，没有写测试。

### HarmonyOS

API 已对照本机 SDK（API 20）核实；**没有在设备上运行**：

```ts
// 做法 A：读取页面高度（单位 vp）
const height: number = this.controller.getPageHeight();

// ArkWeb 自带的“组件高度跟随内容”模式，相当于其他平台要自己写的那套逻辑
Web({ src: 'https://example.com', controller: this.controller })
  .layoutMode(WebLayoutMode.FIT_CONTENT)
```

- 做法 B 同样可用：该包与其他端共用同一份 bridge 脚本与 `registerModule`（`CrossPlatform/harmonyos-cylwebview/cylwebview/src/main/ets/CYLJSBridgeModule.ts`）。
- 验收标准：与 Android 的三个用例相同。
- `FIT_CONTENT` 有限制（SDK 注释：创建后不能切换模式等），使用前请看 `web.d.ts` 中 `layoutMode` 的说明。

### Flutter

Flutter 里 WebView 是平台视图，尺寸由 Flutter 的布局决定，原生侧的 KVO / `contentHeight` 用不上，所以用做法 B，由 Dart 模块接收高度后改 `SizedBox` 的高度。**没有运行过**（模块写法对照了 `lib/src/cyl_jsbridge_module.dart`）；仅 Android 可用，该包的 iOS 端尚未可用：

```dart
controller.registerModule(CYLJSBridgeModule(
  name: 'page',
  methods: {
    'height': (params) {
      final height = (params?['height'] as num?)?.toDouble() ?? 0;
      setState(() => _webViewHeight = height); // 逻辑像素，与 CSS 像素一致
      return null;
    },
  },
));
```

### React Native

同 Flutter，用做法 B，由 JS 模块接收高度后改组件的 `style.height`。**没有运行过**（写法对照了该包 README 中的 `moduleRegister.registerModule(name, methods)`）；仅 Android 可用，iOS 端尚未编写：

```ts
moduleRegister.registerModule('page', {
  height: (params) => setWebViewHeight(Number(params?.height ?? 0)),
});
```

### 微信小程序

不适用。`web-view` 组件自动铺满整个小程序页面，不能设置尺寸，也不需要知道内容高度；小程序侧也没有读取它的 API。

### 仍未验证

- HarmonyOS、Flutter、React Native 的代码没有在设备上运行。
- iOS 只在 26.5 模拟器上运行；“iframe 页面不回调”“返回后要移动偏移”这两条在笔记写作时的旧系统上可能成立，我没有旧系统可以验证。
- 跨域 iframe 的高度（父页面读不到 `contentDocument`）没有测试。
<!-- CYL-ANSWER-END -->

<!-- CYL-REVIEW-BEGIN -->
## 第三轮复核（2026-12-13，任务 21）

> 第三轮补齐了第二轮列出的实现与测试。本笔记开头的步骤表已按第三轮重新标记；下方“复核”一节是第二轮的记录，其中被第三轮改变的条目列在下面的“第三轮条目表”。
> 运行环境：iOS 26.5 模拟器全量 127 项测试、0 失败（合并 master 之后的提交 f5408c1 上重新运行）；Android API 35 模拟器（WebView 124）34 项仪器测试（运行 30 项，另 4 项为 `scripts/android-cookie-restart-test.sh` 运行的跨进程阶段）+ 63 项 JVM 单元测试，全部通过；JS 36 项通过；HarmonyOS：未签名 HAP 在 Mate 70 Pro 模拟器上运行了 cookie、内容高度、渲染进程退出、POST body 四组用例（第三轮）。

### 第三轮条目表

| 条目 | 内容 | 第三轮的处理与代码 | 实际运行过的测试 | 状态 |
|:--|:--|:--|:--|:--|
| 1 | KVO 法 | HarmonyOS 模拟器：3000 px 高的页面 `getPageHeight()` 为 3000；短页面为 1811（不是内容高度）；`FIT_CONTENT` 未运行。Flutter / React Native：示例页面经模块上报高度，模拟器上先后收到 3000 与 4500 | 模拟器运行（临时日志） | iOS / Android 完成；HarmonyOS 部分；Flutter / React Native 完成 |

### 仍未完成 2 步（共 12 步）

| # | 平台 | 步骤 | 现状与所需 |
|:--|:--|:--|:--|
| 10 | All | Update the row in `docs/Enhancements.md` from "not a library feature" to "documented recipe"; close this note | 不能关闭：第 12 步仍未完成（第三轮复核，2026-12-13） |
| 12 | HarmonyOS, Flutter, React Native | Run the recipe on a device | HarmonyOS 模拟器（Mate 70 Pro，未签名 HAP）已运行：3000 px 高的页面在 `onPageEnd` 时 `getPageHeight()` 返回 3000（等于页面的 `scrollHeight`）；短页面返回 1811，不是内容高度；`FIT_CONTENT` 未运行（临时日志，未提交：该包属于另一个会话）。Flutter / React Native 已运行（Android 模拟器）：页面用 `ResizeObserver` 把 `scrollHeight` 经模块 `demo.contentHeight` 上报，Dart / JS 模块先后收到 3000 与 4500（`Example-Shared/web/height.html`）。仍未完成的只有 HarmonyOS 的 `FIT_CONTENT` 与内容变化后的取值 |

## 复核（2026-12-13，任务 21）

> 复核方法：重读原文与全部图片，把每个条目对到代码（文件）与**实际运行过**的测试；没有运行证据的一律重新标为 TODO。运行环境：iOS 26.5 模拟器全量 127 项测试、0 失败（合并 master 之后的提交 f5408c1 上重新运行）；Android API 35 模拟器（WebView 124）34 项仪器测试（运行 30 项，另 4 项为 `scripts/android-cookie-restart-test.sh` 运行的跨进程阶段）+ 63 项 JVM 单元测试，全部通过；JS 36 项通过。HarmonyOS：未签名 HAP 在 Mate 70 Pro 模拟器上运行了 cookie、内容高度、渲染进程退出、POST body 四组用例（第三轮）；Flutter / React Native 的 Android 侧示例已在模拟器上运行（第三轮）；它们的 iOS 侧尚未编写。

### 结论

本笔记在任务 20 中已逐条用真实 WebView 验证（见上方“各平台的处理”一节），本轮未发现新的缺陷。更正两处：第一轮表格中指向 FAQ 的链接路径不存在（已改为测试名与文档章节名）；第 2、3、5 步原以文档为证据，现改为引用实际运行过的测试。

| # | 条目 | iOS | Android | 其他端 | 验收标准 | 测试（已运行） | 状态 |
|:--|:--|:--|:--|:--|:--|:--|:--|
| 1 | KVO 法 | 观察 `scrollView.contentSize` | `contentHeight × density` | HarmonyOS `getPageHeight()`；Flutter / RN 经 bridge 模块传出 | 页面增加内容后观察到的高度随之增大 | iOS 5 项；Android 3 项 | 完成；HarmonyOS / Flutter / RN TODO（第二轮的记录；现状见上方第三轮条目表 1） |
| 2 | JS 脚本法 | 可用，iframe 内容不计入 | 同 | 同 | — | iOS 同上 | 完成 |
| 3 | iframe 请求的判断 | `targetFrame.isMainFrame == false && sourceFrame.isMainFrame` | `request.isForMainFrame` | — | 主文档与 iframe 的判断结果不同 | iOS 1 项 | 完成 |
| 4 | 返回后偏移 1pt 的修正 | 在支持的系统上不需要 | 不适用 | — | 返回后高度正确 | `testContentSizeIsRightAfterGoingBackWithoutMovingTheOffset` | 完成 |
<!-- CYL-REVIEW-END -->
