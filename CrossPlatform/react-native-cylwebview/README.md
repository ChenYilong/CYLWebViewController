# cyl-web-view-controller-react-native

**[EN]** CYLWebViewController for React Native: a Fabric component, `CYLWebView`, that hosts the web view and JSBridge
engine of the native core, so the pages written for the iOS library run unchanged (`window.CYLJSBridge`, alias
`window.CYLJSBridge`, event `KKJSBridgeReady`). The core is a port of [KKJSBridge](https://github.com/karosLi/KKJSBridge)
(karosLi, MIT; see `LICENSE`).

**[CN]** CYLWebViewController 的 React Native 版：Fabric 组件 `CYLWebView` 承载原生核心的 WebView 与 JSBridge 引擎，为 iOS 库编写的页面
无需改动即可运行（`window.CYLJSBridge`，旧别名 `window.KKJSBridge`，事件 `CYLJSBridgeReady`）。核心移植自
[KKJSBridge](https://github.com/karosLi/KKJSBridge)（karosLi，MIT，见 `LICENSE`）。

## Status / 状态

| | |
|:---|:---|
| Android | **[EN]** Written; not built and not run on a device yet (see "Verified"). **[CN]** 已编写；尚未构建，尚未在设备上运行（见「已验证」）。 |
| iOS | **[EN]** TODO, the Mac session's, after the iOS rename: `ios/README.md`. `CYLWebView` throws on iOS. **[CN]** TODO，由 Mac 会话在 iOS 重命名后完成，见 `ios/README.md`；`CYLWebView` 在 iOS 上抛出错误。 |
| npm | **[EN]** Not publishable yet: the Android core is not on Maven, so `android/build.gradle` compiles its sources from `Example-Android/cylwebview` of this repository (or `-PcylAndroidRoot=<path to Example-Android>`) and fails with a message when they are missing. **[CN]** 尚不能发布：Android 核心未发布到 Maven，`android/build.gradle` 从本仓库的 `Example-Android/cylwebview` 编译其源码（或用 `-PcylAndroidRoot` 指定），找不到时报错。 |

## Usage / 用法

```tsx
import { useRef } from 'react';
import { CYLJSBridgeModuleRegister, CYLWebView, type CYLWebViewHandle } from 'cyl-web-view-controller-react-native';

const moduleRegister = new CYLJSBridgeModuleRegister();
moduleRegister.registerModule('demo', {
  // window.CYLJSBridge.call('demo', 'echo', data, callback)
  echo: (params, responseCallback) => responseCallback?.(params),
});

function Page() {
  const webView = useRef<CYLWebViewHandle>(null);
  return (
    <CYLWebView
      ref={webView}
      style={{ flex: 1 }}
      url="https://example.com"
      moduleRegister={moduleRegister}
      onBridgeReady={() => webView.current?.dispatchEvent('hello', { from: 'native' })}
    />
  );
}
```

| API | |
|:---|:---|
| `url`, `source={{ uri }}`, `source={{ html, baseUrl }}` | **[EN]** The page; `source` wins. A changed value loads again. **[CN]** 页面；以 `source` 为准，值变化时重新加载。 |
| `moduleRegister` | **[EN]** The JavaScript modules: `registerModule(name, methods, methodInvokeMapper?)`. Register before the component renders. **[CN]** JavaScript 模块；须在组件渲染前注册。 |
| `onMessage` | **[EN]** Every call forwarded to JavaScript, `{module, method, data, callbackId}`. **[CN]** 每一次转发到 JavaScript 的调用。 |
| `onBridgeReady` | **[EN]** The first message of a page arrived; once per page. **[CN]** 收到页面的第一条消息；每个页面一次。 |
| `ref`: `loadUrl(url)`, `dispatchEvent(eventName, data?)`, `respond(callbackId, data?)` | **[EN]** Commands; the event reaches `window.CYLJSBridge.on(eventName, callback)`; `respond` answers a call seen in `onMessage` (a module method answers through its `responseCallback` instead). **[CN]** 命令；事件到达 `window.CYLJSBridge.on`；`respond` 应答 `onMessage` 中看到的调用（模块方法则通过 `responseCallback` 应答）。 |

**[EN]** The native component (`src/CylwebviewViewNativeComponent.ts`, name `CylwebviewView`) has the props `source` and
`moduleMethods`, the events `onBridgeMessage` and `onBridgeReady`, and the commands `loadUrl`, `dispatchEvent` and
`respond(callbackId, data)`; `CYLWebView` wraps it.

**[CN]** 原生组件（`src/CylwebviewViewNativeComponent.ts`，名称 `CylwebviewView`）有属性 `source`、`moduleMethods`，事件
`onBridgeMessage`、`onBridgeReady`，命令 `loadUrl`、`dispatchEvent`、`respond(callbackId, data)`；`CYLWebView` 是它的封装。

## How a call travels / 调用的路径

**[EN]** The wire protocol is the core's and is not implemented again here. On Android the core's `CYLJSBridgeEngine`
injects the bridge script, receives every message of the page and routes it with its own dispatcher (the first message
of each page makes the bridge ready; an unknown module or method is answered with an error when the call has a callback
(docs/CrossPlatform.md, "Failures"); `methodInvokeMapper` one level; a sync call without an
answer gives null). For each `"module.method"` registered in JavaScript, this package puts a method into the engine's
`CYLJSBridgeModuleRegister` that forwards the call as the event `onBridgeMessage`;
`src/CYLJSBridgeMessageDispatcher.ts` (no React Native import; tested with `node --test`) routes it to the JavaScript
method with the same rules, and the answer returns with the command `respond`, after which the core answers the page.

**[CN]** 通信协议由核心实现，这里不再重复实现。在 Android 上，核心的 `CYLJSBridgeEngine` 注入桥接脚本、接收页面的全部消息，并用自己的分发器分发
（每个页面的第一条消息即桥就绪；未知模块或方法在调用带回调时以错误应答；`methodInvokeMapper` 只映射一层；同步调用无应答时为 null）。对 JavaScript 中注册的每个
`"module.method"`，本包在引擎的 `CYLJSBridgeModuleRegister` 中放入一个方法，把调用作为 `onBridgeMessage` 事件转发；
`src/CYLJSBridgeMessageDispatcher.ts`（不引用 React Native，用 `node --test` 测试）按相同规则分发给 JavaScript 方法，
应答经命令 `respond` 返回，再由核心应答页面。

## Sync calls: native modules only / 同步调用：仅原生模块

**[EN]** `window.CYLJSBridge.syncCall` arrives as `window.prompt("CYLJSBridge", text)` and must be answered before
`WebChromeClient.onJsPrompt` returns. A JavaScript module answers through an asynchronous event, so it cannot: the page
gets null (the JavaScript method still runs). Register the methods the page calls synchronously in Kotlin, before the
first web view is created:

**[CN]** `window.CYLJSBridge.syncCall` 以 `window.prompt("CYLJSBridge", text)` 到达，必须在 `WebChromeClient.onJsPrompt` 返回之前应答。
JavaScript 模块通过异步事件应答，因此做不到：页面得到 null（JavaScript 方法仍会执行）。页面需要同步调用的方法请在第一个 WebView 创建之前用 Kotlin 注册：

```kotlin
// Application.onCreate
CYLWebViewHost.onWebViewCreated = { webView ->
  webView.engine.moduleRegister.registerModule(MyNativeModule(webView.engine)) // a CYLJSBridgeModule
}
CYLWebViewHost.config = CYLJSBridgeConfig(allowedOriginRules = setOf("https://example.com")) // optional
```

**[EN]** A JavaScript module and a native module may share a name (the example's `demo`): they are merged, and for a
method both have, the native one runs.

**[CN]** JavaScript 模块可以与原生模块同名（如示例中的 `demo`）：两者合并，双方都有的方法执行原生的。

## Limits / 限制

- **[EN]** Sync calls: native modules only (`WebChromeClient.onJsPrompt`, above). **[CN]** 同步调用仅限原生模块（见上）。
- **[EN]** `callbackId` in `onMessage` is a token of the native side (`rn_1`, …), not the page's id: the core's
  `CYLJSBridgeMethod` gets a callback, not the id. **[CN]** `onMessage` 中的 `callbackId` 是原生端的令牌，而不是页面的 id：核心的
  `CYLJSBridgeMethod` 得到的是回调而不是 id。
- **[EN]** Data is a JSON object or null; an answer or event data of another type reaches the page as null (the core's
  `CYLJSBridgeResponseCallback` takes `JSONObject?`). **[CN]** 数据为 JSON 对象或 null；其他类型的应答或事件数据到达页面时为 null。
- **[EN]** `onBridgeReady` fires once per page (`CYLJSBridgeEngine.bridgeReadyCallback`), as on every platform of this
  library. **[CN]** `onBridgeReady` 每个页面触发一次，本库各平台一致。
- **[EN]** The `methodInvokeMapper` of a JavaScript module reaches JavaScript modules only. **[CN]** JavaScript 模块的
  `methodInvokeMapper` 只能映射到 JavaScript 模块。
- **[EN]** A JavaScript module registered after the component rendered is not known to the native side until the next
  render; a removed one stays registered without JavaScript methods (`CYLJSBridgeModuleRegister` has no removal).
  **[CN]** 组件渲染之后注册的 JavaScript 模块要到下一次渲染原生端才知道；被移除的模块仍保留注册，但不含 JavaScript 方法。
- **[EN]** `allowedOriginRules` is set for all web views in `CYLWebViewHost.config`, not per component (it is a
  constructor argument of the core's `CYLWebView`). **[CN]** `allowedOriginRules` 通过 `CYLWebViewHost.config` 对所有 WebView 设置，不能按组件设置。
- **[EN]** A call JavaScript does not answer within 30 seconds (`CylwebviewView.ANSWER_TIMEOUT_MS`) is answered with
  the error `failed`; a method that throws is answered with it at once; the callbacks of a page are dropped when the
  next page starts to load. No Ajax hook, Cookie sync or
  web view pool (`docs/CrossPlatform.md`). `src/CYLJSBridgeScript.ts` is the generated copy of the bridge script
  (`scripts/sync-bridge-js.js`), for a native side that needs the script from JavaScript; Android reads the core's asset
  and nothing imports the copy. **[CN]** JavaScript 在 30 秒（`CylwebviewView.ANSWER_TIMEOUT_MS`）内未应答的调用以错误 `failed` 应答；抛出异常的方法立即以该错误应答；
  下一个页面开始加载时丢弃上一个页面的回调。没有 Ajax hook、Cookie 同步与 WebView 复用池。
  `src/CYLJSBridgeScript.ts` 是生成的桥接脚本副本，供需要从 JavaScript 取得脚本的原生端使用；Android 读取核心的 asset，目前没有代码引用该副本。

## Example / 示例

**[EN]** `example/` loads the shared demo page `Example-Shared/web/index.html` and implements its `demo` module:
`echo`, `sendEvent` and `report` in `example/src/App.tsx`, `deviceInfo` (called with `syncCall`) in
`example/android/app/src/main/java/cylwebview/example/MainApplication.kt`. From this folder: `yarn`, then
`yarn example android`.

**[CN]** `example/` 加载共用演示页面 `Example-Shared/web/index.html` 并实现其 `demo` 模块：`echo`、`sendEvent`、`report` 在
`example/src/App.tsx`，`deviceInfo`（以 `syncCall` 调用）在 `MainApplication.kt`。在本目录执行 `yarn`，再执行 `yarn example android`。

## Verified / 已验证

**[EN]** Run on Windows, 2026-12-12: `npm test` (`node --test --experimental-strip-types`, 7 tests pass);
`tsc` 6.0.3 on `src` and `example/src` against React Native 0.88.0 types (no errors); React Native codegen on the
component spec (the Kotlin view manager is written against the generated interface); `node scripts/sync-bridge-js.js --check`.
Not run: `yarn` install, Gradle, the Kotlin compiler, the example on a device or emulator. The Kotlin code, both
`build.gradle` files and the demo page inside the example are therefore unverified.

**[CN]** 2026-12-12 在 Windows 上运行：`npm test`（7 个测试通过）；`tsc` 6.0.3 检查 `src` 与 `example/src`（React Native 0.88.0 类型，无错误）；
对组件规范运行 React Native codegen（Kotlin 视图管理器按生成的接口编写）；`node scripts/sync-bridge-js.js --check`。
未运行：`yarn` 安装、Gradle、Kotlin 编译、在设备或模拟器上运行示例。因此 Kotlin 代码、两个 `build.gradle` 与示例中的演示页面均未验证。

## License

MIT. `LICENSE` keeps the copyright of KKJSBridge (Copyright (c) 2019 Karosli).
