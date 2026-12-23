# harmonyos-cylwebview

**[EN]** CYLWebViewController for HarmonyOS (ArkTS / ArkWeb): the `cylwebview` library (HAR) and the example `entry`
(HAP). The JSBridge includes MIT licensed code (see `LICENSE`). The page
side is the script of the iOS core, so a page written for iOS runs here unchanged: `window.CYLJSBridge`, the event `CYLJSBridgeReady`. Decisions and the feature table: [docs/CrossPlatform.md](../../docs/CrossPlatform.md).

**[CN]** 鸿蒙版 CYLWebViewController（ArkTS / ArkWeb）：`cylwebview` 库（HAR）与示例 `entry`（HAP）。JSBridge 移植自
含 MIT 协议代码（见 `LICENSE`）。页面一侧使用 iOS 核心的脚本，为 iOS 编写的页面无需修改即可运行：
`window.CYLJSBridge`、事件 `CYLJSBridgeReady`。决策与功能表见 [docs/CrossPlatform.md](../../docs/CrossPlatform.md)。

## Status / 状态

**[EN]** Run on 2026-12-12: the unit tests below (Node), `hvigorw assembleHap`, and the example on the Mate 70 Pro
emulator, where the shared demo page reported `globals`, `syncCall`, `ajaxHookOff`, `promptCancelled`, `call`,
`failure` and `event` as true, and over http (`scripts/origin-test-server.js`) `cookie` too. The origin limit
(`scriptRules` with `proxyPermission`) was run there with two origins (docs/CrossPlatform.md, log). `CYLWebViewContainer` (address field, progress HUD, error page, pull to refresh, page lifecycle through CYLDeallocBlockExecutor) was run on the HarmonyOS emulator of this machine
(`const.product.model` reads `emulator`, API 21) on 2026-12-13
([docs/Lifecycle.md](../../docs/Lifecycle.md), "HarmonyOS" and its log). Since later that day the pins are CYLSearchViewController `cd867e1d`, CYLTableViewPlaceHolder `5a3224d1` and
CollectionViewClassifyMenu `d2fd13be` (commits of unmerged branches): built from the pins alone (`hvigorw assembleHap`) and run again on that emulator with the top bar,
the `PageLoadFailed` page and the check list in CollectionViewClassifyMenu's default style with Liquid Glass (log "HarmonyOS: top bar and `PageLoadFailed`"). Later again CollectionViewClassifyMenu moved to `da216876`
(the default Liquid Glass shows rimmed pills on a rimmed board; the example fills the check list with `title` and `replaceTags`): built and the bundled page run on that emulator, 7 checks true (log "HarmonyOS: CollectionViewClassifyMenu `da216876`"). Not run: a phone,
`scriptRules` narrowed with `proxyPermission` left empty, a change of `src` after the first load. On 2026-12-13 the example became the example design of [docs/Examples.md](../../docs/Examples.md): a `CYLTabBarController` root from the shared configuration file (Browser, Demos, the plus button with Self-check, Events, About), a second-level address page with Recent and Popular as tag lists, and search on About; `hvigorw assembleHap` for both targets and every page on the emulator (that document, "HarmonyOS example design"). The x86_64 emulator needs the target `emulator` (`-p module=entry@emulator`, HAP `entry/build/default/outputs/emulator/entry-emulator-unsigned.hap`), which leaves out the arm64 library of `@ohos/rive`. Later that day the pins moved to CYLSearchViewController `5c071776` and CollectionViewClassifyMenu `fa6a034a` (still commits of unmerged branches): built for both targets and run on that emulator, 7 checks true, Self-check and the address page as before (docs/Examples.md, "Pin move and library launch view (2026-12-13)"). Round 4 of that day: CYLSearchViewController `4b8e0123` and CollectionViewClassifyMenu `029cf7fe` (still commits of unmerged branches). The core's field is the library's URL field (`applyURLFieldInput()`, `isLoading` with the stop button, `CYLSearchURLCompletion.completedURL` as the default `addressForInput`), and the example's address page uses the library's launch view with Recent and Popular: built for the target `emulator` only and seen on that emulator, but for the look of the stop button: its tap stopped a load, the button kept its magnifier (docs/Examples.md, section "HarmonyOS and Mini Program on CYLSearch 4b8e0123 and CVCM 029cf7fe"). Later in round 4: CYLSearchViewController `ee2a1d38` (under `harmonyos/cylsearch` the same files as `4b8e0123`) and CollectionViewClassifyMenu `10dd7c71` (documentation only after `029cf7fe`); the container's address field has the library's back and forward buttons, enabled from the history of the web view: built for the target `emulator` and seen on that emulator with two pages (docs/Examples.md, section "HarmonyOS and Mini Program: newest pins, back and forward").

**[CN]** 2026-12-12 已运行：下述单元测试（Node）、`hvigorw assembleHap`，以及在 Mate 70 Pro 模拟器上运行示例，共用演示页面报告
`globals`、`syncCall`、`ajaxHookOff`、`promptCancelled`、`call`、`failure`、`event` 均为 true（见 docs/CrossPlatform.md 记录）。
经 http（`scripts/origin-test-server.js`）时 `cookie` 也为 true；来源限制（`scriptRules` 加 `proxyPermission`）已用两个来源在该模拟器上运行。
`CYLWebViewContainer`（地址栏、进度 HUD、错误页、下拉刷新、经由 CYLDeallocBlockExecutor 的页面生命周期）已于 2026-12-13 在本机的鸿蒙模拟器上运行（`const.product.model` 为 `emulator`，API 21；
见 [docs/Lifecycle.md](../../docs/Lifecycle.md)「HarmonyOS」及其记录）。当日稍后固定的提交改为 CYLSearchViewController `cd867e1d`、CYLTableViewPlaceHolder `5a3224d1`、
CollectionViewClassifyMenu `d2fd13be`（均在尚未合并的分支上）：仅凭固定的提交即可构建（`hvigorw assembleHap`），并已在该模拟器上重新运行（顶部进度条、`PageLoadFailed` 页面、
使用 CollectionViewClassifyMenu 默认样式加液态玻璃的检查列表；见记录「HarmonyOS: top bar and `PageLoadFailed`」）。
其后 CollectionViewClassifyMenu 改为 `da216876`（默认液态玻璃显示带描边的标签与面板；示例用标题加 `replaceTags` 填充检查列表）：已构建并在该模拟器上运行内置页面，7 项检查为 true。
未运行：真机、只收窄 `scriptRules` 而 `proxyPermission` 为空、首次加载后修改 `src`。 2026-12-13 示例改为 [docs/Examples.md](../../docs/Examples.md) 的示例设计：由共用配置文件生成的 `CYLTabBarController` 根页面（Browser、Demos、加号按钮即 Self-check、Events、About）、以标签列表显示最近与常用地址的二级地址页、About 页的搜索；两个 target 均已 `hvigorw assembleHap`，各页面均已在模拟器上运行（见该文档「HarmonyOS example design」）。x86_64 模拟器需使用 target `emulator`（`-p module=entry@emulator`，HAP 为 `entry/build/default/outputs/emulator/entry-emulator-unsigned.hap`），它不包含 `@ohos/rive` 的 arm64 库。当日稍后固定的提交改为 CYLSearchViewController `5c071776`、CollectionViewClassifyMenu `fa6a034a`（仍在尚未合并的分支上）：两个 target 均已构建，并在该模拟器上运行，7 项检查为 true，Self-check 与地址页与之前一致（见 docs/Examples.md「Pin move and library launch view (2026-12-13)」）。当日第 4 轮：固定的提交改为 CYLSearchViewController `4b8e0123`、CollectionViewClassifyMenu `029cf7fe`（仍在尚未合并的分支上）；核心的地址栏改用库的 URL 输入框（`applyURLFieldInput()`、带停止按钮的 `isLoading`，`addressForInput` 默认为 `CYLSearchURLCompletion.completedURL`），示例的地址页改用库自带的 Recent 与 Popular launch view：仅为 `emulator` 目标构建，并在该模拟器上见到；停止按钮除外：点击它确实停止了加载，但按钮仍显示放大镜（见 docs/Examples.md 「HarmonyOS and Mini Program on CYLSearch 4b8e0123 and CVCM 029cf7fe」一节）。第 4 轮稍后：固定的提交改为 CYLSearchViewController `ee2a1d38`（`harmonyos/cylsearch` 下的文件与 `4b8e0123` 相同）、CollectionViewClassifyMenu `10dd7c71`（相对 `029cf7fe` 只有文档变化）；容器的地址栏带有库的后退与前进按钮，根据 web view 的历史启用：已为 `emulator` 目标构建，并在该模拟器上用两个页面确认（见 docs/Examples.md 「HarmonyOS and Mini Program: newest pins, back and forward」一节）。

## Use / 用法

```ts
import { webview } from '@kit.ArkWeb';
import { CYLWebView, CYLJSBridgeEngine, CYLJSBridgeModule, CYLJSBridgeMethod, CYLJSBridgeData, CYLJSBridgeResponseCallback } from 'cyl-web-view-controller';

class DemoModule implements CYLJSBridgeModule {
  moduleName: string = 'demo';
  methods: Map<string, CYLJSBridgeMethod> = new Map<string, CYLJSBridgeMethod>();

  constructor() {
    this.methods.set('echo', (params: CYLJSBridgeData, callback: CYLJSBridgeResponseCallback | null): void => {
      if (callback !== null) {
        callback(params);
      }
    });
  }
}

// in build():
CYLWebView({
  src: $rawfile('web/index.html'),            // or 'https://example.com'
  controller: this.controller,                // webview.WebviewController
  onEngineCreated: (engine: CYLJSBridgeEngine): void => {
    engine.moduleRegister.registerModule(new DemoModule());   // before the page loads / 页面加载之前
  }
})
```

| | [EN] | [CN] |
|:---|:---|:---|
| `engine.moduleRegister.registerModule(module)` | The page calls `CYLJSBridge.call(module, method, data, callback)`. | 页面调用 `CYLJSBridge.call(module, method, data, callback)`。 |
| `engine.dispatchEvent(name, data)` | The page listens with `CYLJSBridge.on(name, callback)`. | 页面用 `CYLJSBridge.on(name, callback)` 监听。 |
| `engine.dispatchCall(module, method, data, callback)` | Calls a module method from native code. | 从原生代码调用模块方法。 |
| `engine.isBridgeReady`, `engine.bridgeReadyCallback` | Set by the first message of each page: once per page. | 由每个页面的第一条消息触发：每个页面一次。 |
| a call that cannot be done | An unknown module or method, or a method that throws: a call with a callback gets `{error, message}` (docs/CrossPlatform.md, "Failures"). | 未知模块或方法、方法抛出异常：带回调的调用收到 `{error, message}`（docs/CrossPlatform.md「失败」）。 |
| sync call | `CYLJSBridge.syncCall(module, method, data)`; the method must call its callback before it returns. | `CYLJSBridge.syncCall(module, method, data)`；方法必须在返回前调用回调。 |
| `CYLJSBridgeConfig.scriptRules` | The pages that get the bridge script and may make sync calls (default `"*"`). | 注入桥接脚本并可发起同步调用的页面（默认 `"*"`）。 |
| `CYLJSBridgeConfig.proxyPermission` | The `permission` JSON of `registerJavaScriptProxy`: the URLs allowed to call native. Empty (the default) is every frame of every page, whatever `scriptRules` says; an app that shows pages it does not own must set both. | `registerJavaScriptProxy` 的 `permission` JSON：允许调用原生的 URL。默认为空，即所有页面的所有 frame，与 `scriptRules` 无关；展示非自有页面的 App 必须两项都设置。 |

### Container with an address field / 带地址栏的容器

```ts
import { CYLWebViewContainer, cylWebViewAddressBar, cylWebViewPageLifecycle } from 'cyl-web-view-controller';

private pageLifecycle = cylWebViewPageLifecycle();   // keep it: the cleanups of the page that is shown / 保存它：当前页面的清理动作

// in build(): the address field, the page, the progress HUD, the error page with Retry, pull to refresh
CYLWebViewContainer({
  src: 'https://example.com',
  controller: this.controller,
  addressBar: cylWebViewAddressBar(),         // a CYLSearchBarView; null hides the field / 传 null 则不显示地址栏
  pageLifecycle: this.pageLifecycle,
  onPageBegin: (url: string): void => {
    // runs once, when this page is left: a navigation, a reload, the end of the component / 离开该页面时执行一次：导航、刷新、组件消失
    const identifier = this.pageLifecycle.addPageCleanup((): void => { /* release what this page holds */ });
    // this.pageLifecycle.cancelPageCleanup(identifier) removes it without running it / 移除且不执行
  },
  onEngineCreated: (engine: CYLJSBridgeEngine): void => {
    engine.moduleRegister.registerModule(new DemoModule());
  },
  onPageLoadFailed: (url: string, description: string): void => {}
})
```

**[EN]** `CYLWebViewContainer` is the counterpart of Android's `CYLWebViewActivity`: `CYLWebView` with the address field
(`CYLSearchBarView` of CYLSearchViewController: URL keyboard, Go, Cancel; `addressForInput` completes the scheme), the progress
HUD of CYLTableViewPlaceHolder while a page loads (one `CYLPlaceholderHUD` per container with `CYLPlaceholderHUDProgressStyle.TopBar`: a thin bar
at the top edge of the page area, drawn by a `CYLPlaceholderHUDTopBarView` in the container's own `Stack` above the `Web` component), its
`PageLoadFailed` page for a failed main-frame load (the library's icon and localized title, the address and the error text, Retry; the
properties `loadFailedTitle` and `retryTitle` were removed on 2026-12-13, the texts are the library's), pull to refresh (only a drag that started
with the page at its top reloads), and the page lifecycle (`pageLifecycle`, a `CYLWebViewPageLifecycle` kept with
CYLDeallocBlockExecutor's `LifecycleRegistry`: `addPageCleanup`, `cancelPageCleanup`, `currentPage`, `pageCleanupCount`). The HUD
and the registry reach this library through the re-exports of `cyl-search-view-controller`. It is the only file that imports
`cyl-search-view-controller`, the one dependency of this library; `CYLWebView` alone uses none. The address field has the
library's back and forward buttons (`showsBackForwardButtons`, set by `cylWebViewAddressBar()`; the container sets
`canGoBack` / `canGoForward` from `accessBackward()` / `accessForward()` and calls `backward()` / `forward()`). The Back key stays with the page
(`controller.accessBackward()`, `backward()` in `onBackPress`). What it does not have, and why: docs/Lifecycle.md, "HarmonyOS".

**[CN]** `CYLWebViewContainer` 对应 Android 的 `CYLWebViewActivity`：`CYLWebView` 加地址栏（CYLSearchViewController 的
`CYLSearchBarView`：URL 键盘、前往、取消；`addressForInput` 补全协议）、页面加载期间 CYLTableViewPlaceHolder 的进度 HUD
（每个容器一个 `CYLPlaceholderHUD`，样式为 `CYLPlaceholderHUDProgressStyle.TopBar`：网页区域顶边的细进度条，由容器自己的 `Stack` 中位于 `Web` 组件之上的
`CYLPlaceholderHUDTopBarView` 绘制）、主 frame 加载失败时的 `PageLoadFailed` 页面（库的图标与本地化标题、地址与错误文字、“重试”；属性 `loadFailedTitle`
与 `retryTitle` 已于 2026-12-13 移除，文字由库提供）、下拉刷新
（只有开始时网页位于顶部的拖动才会刷新），以及页面生命周期（`pageLifecycle`，即由 CYLDeallocBlockExecutor 的 `LifecycleRegistry`
管理的 `CYLWebViewPageLifecycle`：`addPageCleanup`、`cancelPageCleanup`、`currentPage`、`pageCleanupCount`）。HUD 与注册表经由
`cyl-search-view-controller` 的重新导出到达本库。
只有它引用本库唯一的依赖 `cyl-search-view-controller`；单独使用 `CYLWebView` 不需要任何库。地址栏带有库的后退与前进按钮（`showsBackForwardButtons`，由 `cylWebViewAddressBar()` 打开；容器根据 `accessBackward()` / `accessForward()` 设置 `canGoBack` / `canGoForward`，点击时调用 `backward()` / `forward()`）。系统返回键由页面处理。
缺少的部分及原因见 docs/Lifecycle.md「HarmonyOS」。

**[EN]** With your own `Web` component, wire the engine yourself; the five lines are in the comment of `CYLJSBridgeEngine`.
Pages on the network need `ohos.permission.INTERNET` in the app's `module.json5`.

**[CN]** 使用自己的 `Web` 组件时需自行接线引擎，所需的五行见 `CYLJSBridgeEngine` 的注释。加载网络页面需要在应用的
`module.json5` 中声明 `ohos.permission.INTERNET`。

## How it works / 实现

| | [EN] | [CN] |
|:---|:---|:---|
| Injection | `Web.javaScriptOnDocumentStart` with the rawfile `cylwebview/CYLJSBridge.js`, written by `scripts/sync-bridge-js.js` (never edit it). | `Web.javaScriptOnDocumentStart` 注入 rawfile `cylwebview/CYLJSBridge.js`，该文件由 `scripts/sync-bridge-js.js` 生成（不要手改）。 |
| Page to native | `WebviewController.registerJavaScriptProxy`: the object `CYLJSBridgeNative`, method `postMessage(jsonText)`. | `WebviewController.registerJavaScriptProxy`：对象 `CYLJSBridgeNative`，方法 `postMessage(jsonText)`。 |
| Native to page | `WebviewController.runJavaScript` of `window.CYLJSBridge&&window.CYLJSBridge._handleMessageFromNative(...)`. | 通过 `WebviewController.runJavaScript` 执行 `window.CYLJSBridge&&window.CYLJSBridge._handleMessageFromNative(...)`。 |
| Sync call | `Web.onPrompt`: the message `"CYLJSBridge"` is answered with `JsResult.handlePromptConfirm`. | `Web.onPrompt`：消息为 `"CYLJSBridge"` 时用 `JsResult.handlePromptConfirm` 应答。 |
| Routing | `CYLJSBridgeMessageDispatcher.ts`, plain TypeScript, the behaviour of the Android dispatcher. | `CYLJSBridgeMessageDispatcher.ts`，纯 TypeScript，行为与 Android 的分发器相同。 |

## Limits / 限制

| API | [EN] | [CN] |
|:---|:---|:---|
| `WebviewController.registerJavaScriptProxy` | The object appears in the page at the next load only, and the call throws 17100001 before the controller is attached. `CYLWebView` therefore registers in `onControllerAttached` and loads `src` after it; a later change of `src` loads the new page. | 对象在下一次加载时才出现在页面中，controller 绑定之前调用会抛出 17100001。因此 `CYLWebView` 在 `onControllerAttached` 中注册，随后才加载 `src`；之后 `src` 变化时会加载新页面。 |
| `WebviewController.registerJavaScriptProxy` | The object is registered into every frame; limiting it needs the `permission` JSON (`proxyPermission`), for example `{"javascriptProxyPermission":{"urlPermissionList":[{"scheme":"http","host":"localhost","port":"8765","path":""}]}}` (whole hosts only, no wildcard). On the Mate 70 Pro emulator a frame outside the list still saw `window.CYLJSBridgeNative`, and its `postMessage` threw `Jsb Permission Denied`; no message arrived. | 对象注册到所有 frame；限制来源需使用 `permission` JSON（`proxyPermission`），格式见左（仅完整主机名，不支持通配）。在 Mate 70 Pro 模拟器上，列表之外的 frame 仍能看到 `window.CYLJSBridgeNative`，但其 `postMessage` 抛出 `Jsb Permission Denied`，消息未到达。 |
| `Web.onPrompt` | The prompt of a cross-origin iframe arrives too, and `OnPromptEvent.url` is the URL of the iframe, not of the top page (seen on the emulator), so the engine refuses a sync call of a frame outside `scriptRules`. For a `window.prompt` that is not a sync call the engine returns false. The SDK (`web.d.ts`) says false means "the pop-up window processing result is considered as a cancellation", so the page gets null without a dialog; seen on the Mate 70 Pro emulator (the demo page's `promptCancelled`). | 跨源 iframe 的 prompt 同样会到达，且 `OnPromptEvent.url` 是该 iframe 的 URL 而非顶层页面的（模拟器上确认），因此引擎会拒绝 `scriptRules` 之外的 frame 发起的同步调用。对不属于同步调用的 `window.prompt`，引擎返回 false。SDK（`web.d.ts`）对 false 的说明为“弹窗的处理结果视为取消”，因此页面不弹窗并得到 null；已在 Mate 70 Pro 模拟器上确认（演示页面的 `promptCancelled`）。 |
| `Web.javaScriptOnDocumentStart` | Several items run in lexicographic order, not array order; the bridge is one item. On the emulator it ran in a cross-origin iframe when `scriptRules` was `"*"`, and not in an iframe outside the rules. Whether `CYLJSBridgeNative` already exists when it runs (the script posts `cookie.bridgeReady` at once) is not verified. | 多项按字典序而非数组顺序执行；桥接脚本为单独一项。模拟器上，`scriptRules` 为 `"*"` 时脚本在跨源 iframe 中执行，规则之外的 iframe 中不执行。执行时 `CYLJSBridgeNative` 是否已存在（脚本会立即发送 `cookie.bridgeReady`）未验证。 |
| `Web.onRefreshAccessedHistory` | It also fires when a frame inside the page commits a navigation, with the frame's URL, and the event has no main-frame flag (seen on the emulator: `frame.html` with an iframe of another origin). `CYLWebView` reports `onAddressChange` only when the event's URL is `WebviewController.getUrl()` (`cylIsTopPageAddress`, node tests), so the address field keeps the top page's address. | 页面内的 frame 提交导航时也会触发，带的是 frame 的 URL，且事件没有主 frame 标志（模拟器上确认：`frame.html` 含另一来源的 iframe）。`CYLWebView` 只在事件的 URL 等于 `WebviewController.getUrl()` 时报告 `onAddressChange`（`cylIsTopPageAddress`，有 node 测试），因此地址栏保持顶层页面的地址。 |
| `$rawfile` as `src` | Every evaluation of `$rawfile(...)` gives a new object, so a parent that builds again (seen: a colour mode change) hands `CYLWebView` another object for the same file. `CYLWebView` loads `src` again only when `cylSourceKey(src)` changes (node tests); before this the bundled page was loaded again on a colour mode change. | 每次执行 `$rawfile(...)` 都得到新对象，父组件重新 build（已确认：深浅色切换）时会给 `CYLWebView` 传入指向同一文件的另一个对象。`CYLWebView` 只在 `cylSourceKey(src)` 变化时重新加载 `src`（有 node 测试）；此前深浅色切换会重新加载内置页面。 |
| `$rawfile` page | The example loads `resource://rawfile/web/index.html`. The demo page's cookie check passes on its own only for `file:` pages; whether `document.cookie` works on `resource:` is not verified. | 示例加载 `resource://rawfile/web/index.html`。演示页面的 cookie 检查只对 `file:` 页面自动通过；`resource:` 下 `document.cookie` 是否可用未验证。 |
| Ajax hook (opt-in, `CYLJSBridgeConfig.enableAjaxHook`) | Native code sends the page's `XMLHttpRequest` and `fetch`, `FormData` bodies included; no synchronous `XMLHttpRequest` ([HarmonyOS-Parity.md](../../docs/HarmonyOS-Parity.md)). | 原生代码发送页面的 `XMLHttpRequest` 与 `fetch`（含 `FormData` body）；不支持同步 `XMLHttpRequest`（[HarmonyOS-Parity.md](../../docs/HarmonyOS-Parity.md)）。 |
| Preloading (`CYLWebViewPreloader`) | Warm-up, preconnect, prefetch; not a pool of web view instances. Compiled, not run ([HarmonyOS-Pool-HostMapping.md](../../docs/HarmonyOS-Pool-HostMapping.md)). | 预热、预连接、预取；不是 WebView 实例池。已编译，未运行（[HarmonyOS-Pool-HostMapping.md](../../docs/HarmonyOS-Pool-HostMapping.md)）。 |
| not ported | A hook for a native HTML form submit; a pool of web view instances. Cookie sync is not needed: ArkWeb's cookie store (`webview.WebCookieManager`) is in the app. | 未移植：原生 HTML 表单提交的 hook；WebView 实例复用池。无需 Cookie 同步：ArkWeb 的 Cookie 存储（`webview.WebCookieManager`）就在应用内。 |

## Tests / 测试

```sh
cd cylwebview
node --test          # run with Node 22.23; Node must strip TypeScript types itself / 已在 Node 22.23 运行；需要 Node 自行去除 TypeScript 类型
```

**[EN]** `test/CYLJSBridgeMessageDispatcher.test.mjs`: the dispatcher, case for case with the Android tests.
`test/CYLWebViewAddress.test.mjs`: the scheme completion of the address field.
`test/CYLWebViewPageLifecycle.test.mjs`: the page lifecycle, case for case with the Android tests; every case runs with a stand-in
and with the real registry of CYLDeallocBlockExecutor from `vendor/` (skipped when `vendor/` is absent).
`test/CYLJSBridgePage.test.mjs`: the injected script in a fake page against the dispatcher (call, sync call, event),
and that the example's page equals `Example-Shared/web/index.html` (after a change there, copy it to
`entry/src/main/resources/rawfile/web/index.html`).

**[CN]** `test/CYLJSBridgeMessageDispatcher.test.mjs`：分发器，与 Android 的测试逐条对应。
`test/CYLWebViewAddress.test.mjs`：地址栏的协议补全。
`test/CYLWebViewPageLifecycle.test.mjs`：页面生命周期，与 Android 的测试逐条对应；每条用替身运行一次，再用 `vendor/` 中
CYLDeallocBlockExecutor 的真实注册表运行一次（没有 `vendor/` 时跳过）。
`test/CYLJSBridgePage.test.mjs`：被注入的脚本在模拟页面中与分发器联调（调用、同步调用、事件），并检查示例页面与
`Example-Shared/web/index.html` 相同（该文件修改后，请拷贝到 `entry/src/main/resources/rawfile/web/index.html`）。

## Build and run / 构建与运行

**[EN]** HarmonyOS 6.0.1 (API 21), minimum 5.0.0 (API 12), DevEco Studio 6.0. First run
`sh scripts/sync-sub-repositories.sh`: it checks CYLSearchViewController's HarmonyOS library and its dependencies out into the
git-ignored `vendor/`, at the commits written in `oh-package.json5` (by commit, never by version). Then `ohpm install --all` (again after every sync), and
open this folder in DevEco Studio, or run
`hvigorw assembleHap`; hvigor refuses paths with spaces or non-ASCII characters. The page reports its checks to the
`demo` module: `hdc shell hilog | grep CYLWebViewDemo`. A debug build of the example takes three test parameters, `url`,
`origins` and `tab` (`--pi tab 3` starts on the fourth tab; `entry/src/main/ets/entryability/EntryAbility.ets`): with `node scripts/origin-test-server.js 8765` and
`hdc rport tcp:8765 tcp:8765`, run
`hdc shell "aa start -a EntryAbility -b com.cyl.webview.harmony --ps url 'http://localhost:8765/frame.html' --ps origins 'http://localhost:8765'"`.
Cleartext http to `localhost` needed no setting.

**[CN]** HarmonyOS 6.0.1（API 21），最低 5.0.0（API 12），DevEco Studio 6.0。先运行 `sh scripts/sync-sub-repositories.sh`：它把 CYLSearchViewController 的鸿蒙库及其依赖按 `oh-package.json5` 中写明的提交检出到
git 忽略的 `vendor/`（按提交，不按版本）。然后 `ohpm install --all`，再用 DevEco Studio 打开本目录，或运行
`hvigorw assembleHap`；hvigor 不接受含空格或非 ASCII 字符的路径。页面把自检结果报告给 `demo` 模块：
`hdc shell hilog | grep CYLWebViewDemo`。示例的调试版接受三个测试参数 `url`、`origins` 与 `tab`（`--pi tab 3` 从第四个 Tab 启动；见 `entry/src/main/ets/entryability/EntryAbility.ets`）：
配合 `node scripts/origin-test-server.js 8765` 与 `hdc rport tcp:8765 tcp:8765`，命令见上。访问 `localhost` 的明文 http 无需额外设置。
