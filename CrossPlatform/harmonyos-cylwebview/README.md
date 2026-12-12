# harmonyos-cylwebview

**[EN]** CYLWebViewController for HarmonyOS (ArkTS / ArkWeb): the `cylwebview` library (HAR) and the example `entry`
(HAP). The JSBridge is a port of [KKJSBridge](https://github.com/karosLi/KKJSBridge) (MIT, see `LICENSE`). The page
side is the script of the iOS core, so a page written for iOS runs here unchanged: `window.CYLJSBridge` (alias
`window.CYLJSBridge`), the event `CYLJSBridgeReady`. Decisions and the feature table: [docs/CrossPlatform.md](../../docs/CrossPlatform.md).

**[CN]** 鸿蒙版 CYLWebViewController（ArkTS / ArkWeb）：`cylwebview` 库（HAR）与示例 `entry`（HAP）。JSBridge 移植自
[KKJSBridge](https://github.com/karosLi/KKJSBridge)（MIT，见 `LICENSE`）。页面一侧使用 iOS 核心的脚本，为 iOS 编写的页面无需修改即可运行：
`window.CYLJSBridge`（旧别名 `window.KKJSBridge`）、事件 `CYLJSBridgeReady`。决策与功能表见 [docs/CrossPlatform.md](../../docs/CrossPlatform.md)。

## Status / 状态

**[EN]** Run on 2026-12-12: the unit tests below (Node), `hvigorw assembleHap`, and the example on the Mate 70 Pro
emulator, where the shared demo page reported `globals`, `syncCall`, `ajaxHookOff`, `promptCancelled`, `call`,
`failure` and `event` as true (docs/CrossPlatform.md, log). Not run: a phone, `proxyPermission`, a page of a second
origin, a change of `src` after the first load.

**[CN]** 2026-12-12 已运行：下述单元测试（Node）、`hvigorw assembleHap`，以及在 Mate 70 Pro 模拟器上运行示例，共用演示页面报告
`globals`、`syncCall`、`ajaxHookOff`、`promptCancelled`、`call`、`failure`、`event` 均为 true（见 docs/CrossPlatform.md 记录）。
未运行：真机、`proxyPermission`、第二个来源的页面、首次加载后修改 `src`。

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
| `WebviewController.registerJavaScriptProxy` | The object is registered into every frame; limiting it needs the `permission` JSON (`proxyPermission`). Not tried. | 对象注册到所有 frame；限制来源需使用 `permission` JSON（`proxyPermission`）。未实测。 |
| `Web.onPrompt` | For a `window.prompt` that is not a sync call the engine returns false. The SDK (`web.d.ts`) says false means "the pop-up window processing result is considered as a cancellation", so the page gets null without a dialog; seen on the Mate 70 Pro emulator (the demo page's `promptCancelled`). | 对不属于同步调用的 `window.prompt`，引擎返回 false。SDK（`web.d.ts`）对 false 的说明为“弹窗的处理结果视为取消”，因此页面不弹窗并得到 null；已在 Mate 70 Pro 模拟器上确认（演示页面的 `promptCancelled`）。 |
| `Web.javaScriptOnDocumentStart` | Several items run in lexicographic order, not array order; the bridge is one item. Whether it runs in iframes, and whether `CYLJSBridgeNative` already exists when it runs (the script posts `cookie.bridgeReady` at once), is not verified. | 多项按字典序而非数组顺序执行；桥接脚本为单独一项。是否在 iframe 中执行、执行时 `CYLJSBridgeNative` 是否已存在（脚本会立即发送 `cookie.bridgeReady`），均未验证。 |
| `$rawfile` page | The example loads `resource://rawfile/web/index.html`. The demo page's cookie check passes on its own only for `file:` pages; whether `document.cookie` works on `resource:` is not verified. | 示例加载 `resource://rawfile/web/index.html`。演示页面的 cookie 检查只对 `file:` 页面自动通过；`resource:` 下 `document.cookie` 是否可用未验证。 |
| not ported | Ajax / Fetch / form body hook, web view pool. Cookie sync is not needed: ArkWeb's cookie store (`webview.WebCookieManager`) is in the app. | 未移植：Ajax / Fetch / 表单 body hook、WebView 复用池。无需 Cookie 同步：ArkWeb 的 Cookie 存储（`webview.WebCookieManager`）就在应用内。 |

## Tests / 测试

```sh
cd cylwebview
node --test          # run with Node 22.23; Node must strip TypeScript types itself / 已在 Node 22.23 运行；需要 Node 自行去除 TypeScript 类型
```

**[EN]** `test/CYLJSBridgeMessageDispatcher.test.mjs`: the dispatcher, case for case with the Android tests.
`test/CYLJSBridgePage.test.mjs`: the injected script in a fake page against the dispatcher (call, sync call, event),
and that the example's page equals `Example-Shared/web/index.html` (after a change there, copy it to
`entry/src/main/resources/rawfile/web/index.html`).

**[CN]** `test/CYLJSBridgeMessageDispatcher.test.mjs`：分发器，与 Android 的测试逐条对应。
`test/CYLJSBridgePage.test.mjs`：被注入的脚本在模拟页面中与分发器联调（调用、同步调用、事件），并检查示例页面与
`Example-Shared/web/index.html` 相同（该文件修改后，请拷贝到 `entry/src/main/resources/rawfile/web/index.html`）。

## Build and run / 构建与运行

**[EN]** HarmonyOS 6.0.1 (API 21), minimum 5.0.0 (API 12), DevEco Studio 6.0. Open this folder in DevEco Studio, or run
`hvigorw assembleHap`; hvigor refuses paths with spaces or non-ASCII characters. The page reports its checks to the
`demo` module: `hdc shell hilog | grep CYLWebViewDemo`.

**[CN]** HarmonyOS 6.0.1（API 21），最低 5.0.0（API 12），DevEco Studio 6.0。用 DevEco Studio 打开本目录，或运行
`hvigorw assembleHap`；hvigor 不接受含空格或非 ASCII 字符的路径。页面把自检结果报告给 `demo` 模块：
`hdc shell hilog | grep CYLWebViewDemo`。
