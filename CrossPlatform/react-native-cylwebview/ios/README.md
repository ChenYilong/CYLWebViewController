# iOS

**[EN]** TODO. The iOS side of this package is not written. It is the Mac session's, and it waits for the iOS rename of
the core (KK to CYL; `docs/CrossPlatform.md`, decision 4). Until then the package has no podspec, `react-native.config.js`
sets `ios: null`, and `CYLWebView` throws on iOS.

What the iOS side has to provide, so the TypeScript API in `src/` works unchanged:

- A Fabric component `CylwebviewView` (spec: `src/CylwebviewViewNativeComponent.ts`) that hosts the core's `CYLWebView`
  with its `CYLJSBridgeEngine`; add `ios.components` to `codegenConfig` in `package.json` and a podspec that depends
  on `CYLWebViewController`.
- Prop `source` (`{uri, html, baseUrl}`), loaded after the other props of the same update.
- Prop `moduleMethods` (`"module.method"` strings): for each, a module method in the engine's `CYLJSBridgeModuleRegister`
  that sends the event `onBridgeMessage` with `{message: '{"module","method","data","callbackId"}'}`; `callbackId` is a
  token of the native side, or null. A native method of the same module and name wins.
- Commands `loadUrl(url)`, `dispatchEvent(eventName, dataJSON)` and `respond(callbackId, dataJSON)`.
- Event `onBridgeReady`, and a hook for the host app to register native modules (Android: `CYLWebViewHost`), which are
  the only ones that can answer sync calls.
- Then rename `src/CYLWebView.android.tsx` to `src/CYLWebView.native.tsx`.

**[CN]** TODO。本包的 iOS 部分尚未编写，由 Mac 会话负责，并等待核心的 iOS 重命名（KK 改为 CYL；见 `docs/CrossPlatform.md` 决策 4）。
在此之前，本包没有 podspec，`react-native.config.js` 中 `ios: null`，`CYLWebView` 在 iOS 上会抛出错误。

为使 `src/` 中的 TypeScript API 无需改动即可工作，iOS 部分需要提供：

- Fabric 组件 `CylwebviewView`（规范：`src/CylwebviewViewNativeComponent.ts`），承载核心的 `CYLWebView` 及其 `CYLJSBridgeEngine`；
  在 `package.json` 的 `codegenConfig` 中加入 `ios.components`，并提供依赖 `CYLWebViewController` 的 podspec。
- 属性 `source`（`{uri, html, baseUrl}`），在同一次更新的其他属性之后加载。
- 属性 `moduleMethods`（`"module.method"` 字符串）：为每一项在引擎的 `CYLJSBridgeModuleRegister` 中提供模块方法，
  该方法发送事件 `onBridgeMessage`，内容为 `{message: '{"module","method","data","callbackId"}'}`；`callbackId` 是原生端的令牌或 null。
  同模块同名的原生方法优先。
- 命令 `loadUrl(url)`、`dispatchEvent(eventName, dataJSON)`、`respond(callbackId, dataJSON)`。
- 事件 `onBridgeReady`，以及供宿主 App 注册原生模块的钩子（Android：`CYLWebViewHost`）；只有原生模块才能应答同步调用。
- 然后把 `src/CYLWebView.android.tsx` 重命名为 `src/CYLWebView.native.tsx`。
