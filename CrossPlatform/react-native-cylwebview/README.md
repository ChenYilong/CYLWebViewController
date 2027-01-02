# cyl-web-view-controller-react-native

**[EN]** CYLWebViewController for React Native: a Fabric component, `CYLWebView`, that hosts the web view and JSBridge
engine of the native core, so the pages written for the iOS library run unchanged (`window.CYLJSBridge`, event `CYLJSBridgeReady`). The core includes MIT licensed code (see `LICENSE`).

**[CN]** CYLWebViewController 的 React Native 版：Fabric 组件 `CYLWebView` 承载原生核心的 WebView 与 JSBridge 引擎，为 iOS 库编写的页面
无需改动即可运行（`window.CYLJSBridge`，事件 `CYLJSBridgeReady`）。核心移植自
含 MIT 协议代码（见 `LICENSE`）。

## Status / 状态

| | |
|:---|:---|
| Android | **[EN]** Built and run on an emulator (see "Verified"). **[CN]** 已构建并在模拟器上运行（见「已验证」）。 |
| iOS | **[EN]** Swift Package Manager only (`npx react-native spm`, experimental in React Native 0.88), iOS 17: `ios/README.md`. **[CN]** 仅支持 Swift Package Manager（`npx react-native spm`，React Native 0.88 中为实验功能），iOS 17，见 `ios/README.md`。 |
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
| `addressBarVisible`, `refreshEnabled` | **[EN]** Switches of the core's container the component shows (below); both default true. **[CN]** 组件所展示的核心容器的开关（见下）；默认均为 true。 |
| `onAddressChange` | **[EN]** The address the native field shows changed (`string`, or null). **[CN]** 原生地址栏显示的地址发生变化（`string` 或 null）。 |
| `addressBarEditable`, `onAddressBarPress`, `ref`: `loadAddress(text)` | **[EN]** `addressBarEditable={false}` (default true) makes the native field a button: a tap calls `onAddressBarPress` and does not edit. Show your own address page there (the example's second-level page) and hand its result to `loadAddress(text)`, which loads it as Go in the field does (the core completes the scheme, the field shows the address). **[CN]** `addressBarEditable={false}`（默认 true）使原生地址栏成为按钮：点击调用 `onAddressBarPress` 而不进入编辑。在其中展示自己的地址页面（示例的二级页面），并把结果交给 `loadAddress(text)`：与在地址栏中按“前往”相同（核心补全协议，地址栏显示该地址）。 |
| `ref`: `goBack()`, `reload()`, `stopLoading()` | **[EN]** One step back in the page's history, load again, stop the load: `webView.current?.goBack()`. **[CN]** 网页历史后退一步、重新加载、停止加载。 |
| `CYLWebViewHostControl.getAllowedOriginRules()` | **[EN]** The origin rules in force (Android): `const rules = await CYLWebViewHostControl.getAllowedOriginRules();` (Android; rejects on other platforms). **[CN]** 当前生效的来源规则（Android；其他平台会 reject）。 |
| `onHistoryChange` | **[EN]** Whether the page's history has a page before or after: `{canGoBack, canGoForward}` (Android). **[CN]** 网页历史中是否有前一页或后一页（Android）。 |
| `onLoadStateChange` | **[EN]** Every step of a load: `{state: 'started' \| 'progress' \| 'finished' \| 'failed', url, progress, description}` (`CYLWebViewLoadState`); `finished` also follows `failed`. **[CN]** 加载的每一步（`CYLWebViewLoadState`）；`failed` 之后也会有 `finished`。 |
| `ref`: `loadUrl(url)`, `dispatchEvent(eventName, data?)`, `respond(callbackId, data?)` | **[EN]** Commands; the event reaches `window.CYLJSBridge.on(eventName, callback)`; `respond` answers a call seen in `onMessage` (a module method answers through its `responseCallback` instead). **[CN]** 命令；事件到达 `window.CYLJSBridge.on`；`respond` 应答 `onMessage` 中看到的调用（模块方法则通过 `responseCallback` 应答）。 |

**[EN]** On Android the component shows the container of the core (`CYLWebViewContainer`): above the page the native address
field (CYLSearch's `CYLSearchBarView`: URL keyboard, Go loads the text, a text without a scheme gets one, the text follows
the page; CYLSearch's back and forward buttons before and after it, enabled from the page's history, also with
`addressBarEditable={false}`), over the page the progress HUD and, after a failed load, the error page with Retry; a pull at the top reloads.
`addressBarVisible={false}` and `refreshEnabled={false}` switch the field and the pull off; the HUD has no switch and the error page cannot be
turned off. `keepsServerErrorPage` (default false) keeps the server's page for 401, 403 and 404; an answer with
`Content-Length: 0` still shows the error page.

**[CN]** 在 Android 上组件展示核心的容器（`CYLWebViewContainer`）：网页上方是原生地址栏（CYLSearch 的 `CYLSearchBarView`：URL 键盘、
“前往”加载输入的文本、没有协议的文本自动补上、文本跟随页面；其前后是 CYLSearch 的后退与前进按钮，按页面历史启用，`addressBarEditable={false}` 时同样可用），网页之上是进度 HUD，加载失败后是带“重试”的错误页；在顶部下拉会重新加载。
`addressBarVisible={false}` 与 `refreshEnabled={false}` 关闭地址栏与下拉；HUD 没有开关，错误页不能关闭。`keepsServerErrorPage`（默认 false）保留服务器为 401、403、404 发来的页面；`Content-Length: 0` 的应答仍显示错误页。

**[EN]** The native component (`src/CylwebviewViewNativeComponent.ts`, name `CylwebviewView`) has the props `source`,
`moduleMethods`, `addressBarVisible`, `refreshEnabled`, `addressBarEditable`, `ajaxSameSiteHosts` and `ajaxMaxResponseBytes`, the events `onBridgeMessage`, `onBridgeReady`, `onAddressBarPress`, `onAddressChange`,
`onHistoryChange` and `onLoadStateChange`, and the commands `loadUrl`, `loadAddress`, `dispatchEvent`, `goBack`, `reload`, `stopLoading` and
`respond(callbackId, data)`; `CYLWebView` wraps it.

**[CN]** 原生组件（`src/CylwebviewViewNativeComponent.ts`，名称 `CylwebviewView`）有属性 `source`、`moduleMethods`、
`addressBarVisible`、`refreshEnabled`、`addressBarEditable`、`ajaxSameSiteHosts`、`ajaxMaxResponseBytes`，事件 `onBridgeMessage`、`onBridgeReady`、`onAddressBarPress`、`onAddressChange`、`onHistoryChange`、`onLoadStateChange`，命令 `loadUrl`、`loadAddress`、`dispatchEvent`、`goBack`、`reload`、`stopLoading`、`respond(callbackId, data)`；`CYLWebView` 是它的封装。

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

## HTTPDNS (Android, iOS) / HTTPDNS（Android、iOS）

- **[EN]** Opt-in, off by default. `import { CYLWebViewHttpDns } from 'cyl-web-view-controller-react-native'`; `await CYLWebViewHttpDns.enable({ 'example.com': '1.2.3.4' })` (false when the WebView has no proxy override), `setHostMappings(map)`, `disable()`, `await isEnabled()`; several addresses per host and the connect timeout: `await CYLWebViewHttpDns.setHostAddresses({ 'example.com': ['1.2.3.4', '1.2.3.5'] })`, `await CYLWebViewHttpDns.setConnectTimeoutMillis(3000)`. A classic native module `NativeModules.CYLWebViewHttpDns` (the package has no TurboModule spec; the New Architecture loads it through interop); every call runs on the main thread. Other platforms do nothing and report false. See `docs/HTTPDNS-Android.md`.
- **[CN]** 可选启用，默认关闭。`await CYLWebViewHttpDns.enable({ 'example.com': '1.2.3.4' })`（WebView 不支持代理覆盖时返回 false）、`setHostMappings(map)`、`disable()`、`await isEnabled()`；每个域名多个地址与连接超时：`await CYLWebViewHttpDns.setHostAddresses({ 'example.com': ['1.2.3.4', '1.2.3.5'] })`、`await CYLWebViewHttpDns.setConnectTimeoutMillis(3000)`。经典原生模块 `NativeModules.CYLWebViewHttpDns`（本包没有 TurboModule 规范，新架构经 interop 加载）；每次调用都在主线程运行。其他平台不做任何事并返回 false。见 `docs/HTTPDNS-Android.md`。
- **[EN]** Host control (Android; used by the example's Test panel): `CYLWebViewHostControl.getState()`, `setAjaxHook(enabled)` (`CYLJSBridgeEngine.isAjaxHookEnabled` of every live web view, and the setting of later ones), `setUsesWebViewPool(enabled)` (`CYLWebViewHost.usesWebViewPool`, for web views created afterwards), `setAjaxHookIncludedPageRules(rules)` and `setAjaxHookExcludedPageRules(rules)` (from the next page), `getAllowedOriginRules()`, `evaluateJavaScript(urlPrefix, script)` (the JSON result of a script in the live web view whose address starts with `urlPrefix`). Other platforms: switches report off, `evaluateJavaScript` and `getAllowedOriginRules` reject.
- **[CN]** 宿主控制（Android；供示例测试面板使用）：`CYLWebViewHostControl.getState()`、`setAjaxHook(enabled)`（每个存活 WebView 的 `CYLJSBridgeEngine.isAjaxHookEnabled`，以及之后创建者的设置）、`setUsesWebViewPool(enabled)`（`CYLWebViewHost.usesWebViewPool`，对之后创建的 WebView 生效）、`setAjaxHookIncludedPageRules(rules)` 与 `setAjaxHookExcludedPageRules(rules)`（自下一个页面起生效）、`getAllowedOriginRules()`、`evaluateJavaScript(urlPrefix, script)`（在地址以 `urlPrefix` 开头的存活 WebView 中执行脚本并返回 JSON 结果）。其他平台：开关报告为关，`evaluateJavaScript` 与 `getAllowedOriginRules` 会 reject。
- **[EN]** The app adds the Maven repository of the proxy to its Android Gradle files (`example/android/build.gradle`). An app that added the
  group `com.chenyilong` before replaces it with this:
- **[CN]** App 需要在自己的 Android Gradle 文件中添加代理所在的 Maven 仓库（见 `example/android/build.gradle`）。此前添加过 group `com.chenyilong`
  的 App 改成下面的写法：

```groovy
maven {
  url "https://raw.githubusercontent.com/ChenYilong/CYLCURLNetworking/dc46c8d1532a8065394e45f496620eb0998ece30/Binaries/android/maven"
  content { includeModule "io.github.chenyilong", "cyl-curl-networking-local-proxy" }
}
```

## Local server (Android, iOS) / 本地服务器（Android、iOS）

- **[EN]** `CYLLocalServer` serves on the phone itself (loopback only); on other platforms `start` gives null. Use `CYLLocalServer.start()`, `stop()`, `isRunning()` and the handle's `origin()`. The built-in routes (`exampleRoutes`) are off by default; with them on there is always a token, made by the host and returned as `token`. Only the Host names `127.0.0.1`, `localhost`, `[::1]` and `allowedHosts` are answered. The app needs a Network Security Config that allows cleartext to these hosts.
- **[CN]** `CYLLocalServer` 在手机本机提供服务（仅回环）；其他平台 `start` 返回 null。内置接口（`exampleRoutes`）默认关闭；开启时总有令牌，由宿主生成并以 `token` 返回。只应答 Host 为 `127.0.0.1`、`localhost`、`[::1]` 与 `allowedHosts` 的请求。App 需要 Network Security Config 允许对这些主机的明文流量。

## Limits / 限制

- **[EN]** Sync calls: native modules only (`WebChromeClient.onJsPrompt`, above). **[CN]** 同步调用仅限原生模块（见上）。
- **[EN]** The Android view `CylwebviewView` is a `FrameLayout` that holds the container (until 2026-12-13 it was a subclass
  of the core's `CYLWebView`); its web view is `CylwebviewView.webView`, and `CYLWebViewHost.onWebViewCreated` gets it as
  before. The app's Android build must provide CYLSearchViewController (the core's dependency), as the example does
  (`example/android/settings.gradle`). The page lifecycle of the container has no JavaScript API.
  **[CN]** Android 视图 `CylwebviewView` 是承载容器的 `FrameLayout`（2026-12-13 之前是核心 `CYLWebView` 的子类）；其 WebView 为
  `CylwebviewView.webView`，`CYLWebViewHost.onWebViewCreated` 照旧得到它。App 的 Android 构建须提供 CYLSearchViewController（核心的依赖），
  做法见示例（`example/android/settings.gradle`）。容器的页面生命周期没有 JavaScript API。
- **[EN]** `callbackId` in `onMessage` is a token of the native side (`rn_1`, …), not the page's id: the core's
  `CYLJSBridgeMethod` gets a callback, not the id. **[CN]** `onMessage` 中的 `callbackId` 是原生端的令牌，而不是页面的 id：核心的
  `CYLJSBridgeMethod` 得到的是回调而不是 id。
- **[EN]** Data is a JSON object or null; an answer or event data of another type reaches the page as null (the core's
  `CYLJSBridgeResponseCallback` takes `JSONObject?`). **[CN]** 数据为 JSON 对象或 null；其他类型的应答或事件数据到达页面时为 null。
- **[EN]** `onAddressChange` can fire twice with the same address for one navigation (the start of the load and its commit); it is not
  deduplicated. **[CN]** 一次导航中 `onAddressChange` 可能以同一地址触发两次（开始加载与导航提交）；未做去重。
- **[EN]** `onBridgeReady` fires once per page (`CYLJSBridgeEngine.bridgeReadyCallback`), as on every platform of this
  library. **[CN]** `onBridgeReady` 每个页面触发一次，本库各平台一致。
- **[EN]** The `methodInvokeMapper` of a JavaScript module reaches JavaScript modules only. **[CN]** JavaScript 模块的
  `methodInvokeMapper` 只能映射到 JavaScript 模块。
- **[EN]** A JavaScript module registered after the component rendered is not known to the native side until the next
  render; a removed one stays registered without JavaScript methods (`CYLJSBridgeModuleRegister` has no removal).
  **[CN]** 组件渲染之后注册的 JavaScript 模块要到下一次渲染原生端才知道；被移除的模块仍保留注册，但不含 JavaScript 方法。
- **[EN]** `allowedOriginRules` is set for all web views in `CYLWebViewHost.config`, not per component (it is a
  constructor argument of the core's `CYLWebView`). **[CN]** `allowedOriginRules` 通过 `CYLWebViewHost.config` 对所有 WebView 设置，不能按组件设置。
- **[EN]** `ajaxSameSiteHosts` (hosts that count as one site: a request to another site carries no Strict or Lax cookie) and
  `ajaxMaxResponseBytes` (the largest answer, in bytes) are component props for the Ajax hook; without them the values of
  `CYLWebViewHost.config` apply (by default: no hosts, the library's limit).
  **[CN]** `ajaxSameSiteHosts`（视为同一站点的主机：发往其他站点的请求不携带 Strict 或 Lax Cookie）与 `ajaxMaxResponseBytes`
  （应答上限，字节）是 Ajax hook 的组件属性；未设置时使用 `CYLWebViewHost.config` 的值（默认：无主机、库的默认上限）。
- **[EN]** The Ajax hook (native code sends the page's `XMLHttpRequest` and `fetch`; trusted pages only) is set the
  same way: `CYLWebViewHost.config = CYLJSBridgeConfig(enableAjaxHook = true)`. **[CN]** Ajax hook（由原生代码发送页面的
  `XMLHttpRequest` 与 `fetch`；仅用于受信任的页面）以同样的方式设置：`CYLWebViewHost.config = CYLJSBridgeConfig(enableAjaxHook = true)`。
- **[EN]** A call JavaScript does not answer within 30 seconds (`CylwebviewView.ANSWER_TIMEOUT_MS`) is answered with
  the error `failed`; a method that throws is answered with it at once; the callbacks of a page are dropped when the
  next page starts to load. No Cookie sync is needed on Android (the page and the app share `CookieManager`).
  `CYLWebViewHost.usesWebViewPool = true` takes every web view from the core's `CYLWebViewPool` (the core keeps a spare
  web view ready by itself; `CYLWebViewPool.prepare` in `Application.onCreate` only makes the very first view faster too) and gives it back when the view is dropped.
  Off-screen prerender: with `CYLWebViewHost.usesPrerenderedPages = true`, a page the host loaded ahead of time with the
  core's `CYLWebViewPreloader.prerender(context, url)` is shown by the component whose `url` is the same address, and is
  not requested again (only when `CYLWebViewHost.config` and
  `CYLWebViewPool.config` have the same `allowedOriginRules`, `requiresOriginScoping`, `enableAjaxHook`,
  `ajaxSameSiteHosts`, `ajaxMaxResponseBytes` and `ajaxConnectionFactory`, the last one as the same object); the page ran before the JavaScript modules were registered, so a page that calls a module while
  it loads must be ready to call it again.
  When the render process of a web view is lost (a white page), the container makes a new web view and loads the page
  again (a page given as `html` is given again); `CYLWebViewHost.onWebViewCreated` runs for the new web view and the
  JavaScript modules are registered on it, so JavaScript needs to do nothing. A page that asks for the camera or the
  microphone is refused (the core's default). `src/CYLJSBridgeScript.ts` is the generated copy of the bridge script
  (`scripts/sync-bridge-js.js`), for a native side that needs the script from JavaScript; Android reads the core's asset
  and nothing imports the copy. **[CN]** JavaScript 在 30 秒（`CylwebviewView.ANSWER_TIMEOUT_MS`）内未应答的调用以错误 `failed` 应答；抛出异常的方法立即以该错误应答；
  下一个页面开始加载时丢弃上一个页面的回调。Android 上不需要 Cookie 同步（页面与 App 共用 `CookieManager`）。
  `CYLWebViewHost.usesWebViewPool = true` 让每个 WebView 取自核心的 `CYLWebViewPool`（核心会自行准备一个备用 WebView；
  在 `Application.onCreate` 中调用 `CYLWebViewPool.prepare` 只会让第一个视图也更快），视图被回收时归还。离屏预渲染：设置 `CYLWebViewHost.usesPrerenderedPages = true` 后，宿主用核心的
  `CYLWebViewPreloader.prerender(context, url)` 提前加载的页面，会由 `url` 为同一地址的组件直接显示，不会再次请求（仅当 `CYLWebViewHost.config` 与 `CYLWebViewPool.config` 的 `allowedOriginRules`、`requiresOriginScoping`、`enableAjaxHook`、`ajaxSameSiteHosts`、`ajaxMaxResponseBytes`、`ajaxConnectionFactory` 都相同时，最后一项须为同一个对象）；页面在 JavaScript
  模块注册之前就已运行，因此加载过程中就调用模块的页面需要能够重新调用。WebView 的渲染进程丢失（白屏）时，容器新建 WebView 并重新加载页面
  （以 `html` 给出的页面会重新给出）；`CYLWebViewHost.onWebViewCreated` 会对新的 WebView 再次执行，JavaScript 模块也会注册到它上面，
  JavaScript 侧无需处理。页面请求摄像头或麦克风时一律拒绝（核心的默认行为）。
  `src/CYLJSBridgeScript.ts` 是生成的桥接脚本副本，供需要从 JavaScript 取得脚本的原生端使用；Android 读取核心的 asset，目前没有代码引用该副本。

## Example / 示例

**[EN]** `example/` loads the shared demo page `Example-Shared/web/index.html` and implements its `demo` module:
`echo`, `sendEvent` and `report` in `example/src/App.tsx`, `deviceInfo` (called with `syncCall`) in
`example/android/app/src/main/java/cylwebview/example/MainApplication.kt`. The self-check results are shown as a tag list of
CollectionViewClassifyMenu's React Native package (`example/src/checkList.ts`), taken by commit: `"portal:"` under
`example/vendor/`, which `sh example/scripts/fetch-classifymenu.sh` checks out (the commit is `cylCommits` in
`example/package.json`). From this folder: `sh example/scripts/fetch-classifymenu.sh`, `yarn`, then `yarn example android`.

**[CN]** `example/` 加载共用演示页面 `Example-Shared/web/index.html` 并实现其 `demo` 模块：`echo`、`sendEvent`、`report` 在
`example/src/App.tsx`，`deviceInfo`（以 `syncCall` 调用）在 `MainApplication.kt`。自检结果用 CollectionViewClassifyMenu 的 React Native 包
显示为标签列表（`example/src/checkList.ts`），按提交依赖：`example/vendor/` 下的 `"portal:"`，由 `sh example/scripts/fetch-classifymenu.sh`
检出（提交写在 `example/package.json` 的 `cylCommits` 中）。在本目录依次执行 `sh example/scripts/fetch-classifymenu.sh`、`yarn`、`yarn example android`。

## Verified / 已验证

**[EN]** Run on Windows, 2026-12-12: `npm test` (`node --test --experimental-strip-types`, 7 tests pass);
`tsc` 6.0.3 on `src` and `example/src` against React Native 0.88.0 types (no errors); React Native codegen on the
component spec (the Kotlin view manager is written against the generated interface); `node scripts/sync-bridge-js.js --check`.
Not run then: `yarn` install, Gradle, the Kotlin compiler, the example on a device or emulator.
2026-12-13: `npm test` (11 tests pass), `yarn tsc` (no errors), `yarn` install,
`./gradlew :app:assembleDebug -PreactNativeArchitectures=x86_64` (build successful), and the example on an emulator (API 37,
Metro on port 8089): every check of the demo page true, also over http with `cookie`; the address field, the HUD, the error
page and pull to refresh were seen (`docs/Lifecycle.md`, log of 2026-12-13). Not run: `addressBarVisible` and `refreshEnabled`
set to false; a release build; a phone.
2026-12-13, second run (emulator API 35, WebView 124, Metro on port 8099, `-PreactNativeArchitectures=arm64-v8a`): the
example takes its web view from the pool (log: idle 1 after `prepare`, 0 when the web view is wired); after the render
process was killed (`kill -9` of the sandboxed process) a new web view was wired, the page loaded again and all six
checks were true again through the JavaScript module. `npm test` 11 pass, `tsc` no errors.
2026-12-13, third run (same emulator and Metro port; `adb shell am start -n cylwebview.example/.MainActivity --es cylDemoPage
http://127.0.0.1:<port>/height.html --ez cylDemoPrerender true`): the host started the prerender before React Native
started, the local server saw one request for the page, and the JavaScript module received the content height 3000 and,
after the page grew, 4500 (`Example-Shared/web/height.html`).

**[CN]** 2026-12-12 在 Windows 上运行：`npm test`（7 个测试通过）；`tsc` 6.0.3 检查 `src` 与 `example/src`（React Native 0.88.0 类型，无错误）；
对组件规范运行 React Native codegen（Kotlin 视图管理器按生成的接口编写）；`node scripts/sync-bridge-js.js --check`。
当时未运行：`yarn` 安装、Gradle、Kotlin 编译、在设备或模拟器上运行示例。
2026-12-13：`npm test`（11 个测试通过）、`yarn tsc`（无错误）、`yarn` 安装、`./gradlew :app:assembleDebug -PreactNativeArchitectures=x86_64`（构建成功），
并在模拟器（API 37，Metro 端口 8089）上运行示例：演示页面各项检查均为 true，经 http 加载时含 `cookie`；地址栏、HUD、错误页与下拉刷新均已看到
（`docs/Lifecycle.md` 2026-12-13 的记录）。未运行：把 `addressBarVisible`、`refreshEnabled` 设为 false；发布版构建；真机。
2026-12-13 第二次运行（模拟器 API 35，WebView 124，Metro 端口 8099，`-PreactNativeArchitectures=arm64-v8a`）：示例的 WebView 取自复用池
（日志：`prepare` 之后 idle 为 1，WebView 接好时为 0）；杀死渲染进程（对 sandboxed 进程 `kill -9`）后，新的 WebView 被接好、页面重新加载，
六项检查经 JavaScript 模块再次全部为 true。`npm test` 11 个通过，`tsc` 无错误。
2026-12-13 第三次运行（同一模拟器与 Metro 端口；`adb shell am start -n cylwebview.example/.MainActivity --es cylDemoPage
http://127.0.0.1:<端口>/height.html --ez cylDemoPrerender true`）：宿主在 React Native 启动之前开始预渲染，本地服务器只收到一次页面请求，
JavaScript 模块收到内容高度 3000，页面增高后收到 4500（`Example-Shared/web/height.html`）。

## License

MIT. `LICENSE` keeps the copyright of the upstream project (Copyright (c) 2019 Karosli).
