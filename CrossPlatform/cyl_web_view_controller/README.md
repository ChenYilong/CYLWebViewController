# cyl_web_view_controller (folder `cyl_web_view_controller`)

**[EN]** CYLWebViewController as a Flutter widget: a web view with the JSBridge of the native libraries. The page uses
the same script as on iOS and Android (`window.CYLJSBridge`), so one page runs everywhere.
The bridge includes MIT licensed code (see `LICENSE`).

**[CN]** CYLWebViewController 的 Flutter 组件：带原生库 JSBridge 的 WebView。页面使用与 iOS、Android 相同的脚本
（`window.CYLJSBridge`），同一个页面可在各平台运行。桥移植自
含 MIT 协议代码（见 `LICENSE`）。

## Status / 状态

| | |
|:---|:---|
| Android | **[EN]** built and run on an emulator (2026-12-13, API 37): the example reports every check true, also over http with `cookie`; the address field, the HUD, the error page and pull to refresh were seen (docs/Lifecycle.md, log). The Dart side is unit-tested (`flutter test`). **[CN]** 已构建并在模拟器上运行（2026-12-13，API 37）：示例的各项检查均为 true，经 http 加载时含 `cookie`；地址栏、HUD、错误页与下拉刷新均已看到（docs/Lifecycle.md 的记录）。Dart 侧有单元测试（`flutter test`）。 |
| iOS | **[EN]** Swift Package Manager only (no CocoaPods), iOS 17, Flutter 3.41 or later. Works from a checkout; a pub git dependency is expected to work but is not verified; pub.dev does not work. The app sets its deployment target to 17.0, then `flutter build ios --config-only`. Shown: the widget with its view calls and events, Dart modules, Ajax hook page rules. Not yet: HTTPDNS, local server, preloader, pool, `ajaxSameSiteHosts`, `ajaxMaxResponseBytes`, Ajax hook events. Native modules and camera / microphone: `CYLFlutterWebViewPlugin.onWebViewCreated` (camera and microphone are refused unless the app sets `mediaCapturePermissionHandler`). Ajax page rules are judged for the main frame only, not for each frame as on Android. Check: `scripts/flutter-ios-host.sh`. **[CN]** 仅支持 Swift Package Manager（不支持 CocoaPods），iOS 17，Flutter 3.41 及以上。适用于本地检出；pub git 依赖预期可用但未验证；不适用于 pub.dev。App 需把部署目标设为 17.0，然后运行 `flutter build ios --config-only`。已支持：组件及其视图调用与事件、Dart 模块、Ajax hook 页面规则。尚未支持：HTTPDNS、本地服务器、预加载、复用池、`ajaxSameSiteHosts`、`ajaxMaxResponseBytes`、Ajax hook 事件。原生模块与摄像头 / 麦克风：`CYLFlutterWebViewPlugin.onWebViewCreated`（App 不设置 `mediaCapturePermissionHandler` 时摄像头与麦克风一律拒绝）。Ajax 页面规则仅按主框架判断，不像 Android 按每个 frame 判断。验证脚本：`scripts/flutter-ios-host.sh`。 |

## Use / 用法

```dart
import 'package:cyl_web_view_controller/cyl_web_view_controller.dart';

final controller = CYLWebViewController();
controller.registerModule(CYLJSBridgeModule(name: 'user', methods: {
  // window.CYLJSBridge.call('user', 'profile', {id: 1}, function (data) { ... })
  'profile': (params) async => {'id': params?['id'], 'name': 'Ada'},
}));
controller.onBridgeReady = () => controller.dispatchEvent('login', {'ok': true}); // window.CYLJSBridge.on('login', ...)
controller.loadUrl('https://example.com/');

// in build():
CYLWebView(controller: controller)
```

**[EN]**

- A method gets the `data` object of the call and returns the answer (a map, or null for an answer without data). It
  may be `async`. When it throws, or the module has no such method, a page call with a callback is answered with
  `{"error": "failed" | "methodNotFound", "message": text}` (docs/CrossPlatform.md, "Failures").
- A module the host registered in Kotlin under the same name keeps its methods; they win over the Dart ones.
- `methodInvokeMapper` sends a method to another module (`{'old': 'other.new'}`), one level, as on iOS and Android. The
  native dispatcher applies it, so the other module may be a Dart or a native one.
- `CYLWebView(allowedOriginRules: {'https://example.com'})` limits the bridge to those origins
  (`CYLJSBridgeConfig.allowedOriginRules` of the Android library, with the same condition: `isOriginScoped`).
- `CYLWebView(enableAjaxHook: true)` lets native code send the page's `XMLHttpRequest` and `fetch`
  (`CYLJSBridgeConfig.enableAjaxHook` of the Android library). Native code applies the browser's origin rules itself
  (cookies to another origin only with `withCredentials`, preflight, an answer of another origin only when its CORS headers
  allow it). The app sends the request: trusted pages only.
  `ajaxSameSiteHosts` lists hosts that count as one site (a request to another site carries no Strict or Lax cookie),
  `ajaxMaxResponseBytes` caps an answer (0: the library's default).
- The widget shows the container of the Android library (`CYLWebViewContainer`): above the page the native address field
  (CYLSearch's `CYLSearchBarView`: URL keyboard, Go loads the text, a text without a scheme gets one, the text follows the
  page; CYLSearch's back and forward buttons before and after it, enabled from the page's history, also when the field is
  a button), over the page the progress HUD and, after a failed load, the error page with Retry; a pull at the top reloads.
  `CYLWebView(addressBarVisible: false, refreshEnabled: false)` switches the field and the pull off (both default true; they
  may change while the widget lives). There is no switch for the HUD or to turn the error page off.
  On Android `keepsServerErrorPage: true` (default false) keeps the server's page for 401, 403 and 404; an answer with
  `Content-Length: 0` still shows the error page. / Android 上 `keepsServerErrorPage: true`（默认 false）保留服务器为
  401、403、404 发来的页面；`Content-Length: 0` 的应答仍显示错误页。
  `addressBarPlaceholder` is the field's placeholder text. `addressBarOpensPage: true` uses the field as a button: a tap
  does not edit it and calls `controller.onAddressBarTap`; `controller.submitAddress(text)` then loads what was chosen
  on your page, as Go in the field does (both parameters are read once, when the native view is created).
- `controller.address` and `controller.onAddressChanged` follow the address the field shows; `controller.loadState` and
  `controller.onLoadStateChanged` give every step of a load (`CYLWebViewLoadState`: `started`, `progress` with 0 to 100,
  `finished`, `failed` with a description; `finished` also follows `failed`).
- Modules and the last `loadUrl` set before the native view exists are kept and sent when it does: the modules first.
  `goBack`, `reload` and `stopLoading` are not kept. Events sent without a native view are dropped.
- `controller.canGoBack`, `controller.canGoForward` and `controller.onHistoryChanged` (Android) follow the page's
  history. `await CYLJSBridgeConfig.setAjaxHookIncludedPageRules({'https://*.example.com'})` and
  `setAjaxHookExcludedPageRules(...)` choose the pages the Ajax hook works for (all web views, from the next page).
- `controller.goBack()`, `controller.reload()` and `controller.stopLoading()` (Android) answer false without a native
  view; `goBack()` also when there is no page to go back to, `reload()` also when there is no address to load: `if (!await controller.goBack()) Navigator.of(context).pop();`
- The transport of hooked requests (Android) is set in Kotlin before the first widget, for example in
  `FlutterActivity.configureFlutterEngine`: `CYLFlutterWebViewPlugin.ajaxConnectionFactory = myFactory`
  (a `CYLJSBridgeAjaxConnectionFactory`).

**[CN]**

- 方法收到调用中的 `data` 对象，返回值即应答（map；返回 null 表示无数据的应答）。可以是 `async`。方法抛出异常或模块没有该方法时，带回调的页面调用会收到
  `{"error": "failed" | "methodNotFound", "message": 文本}`（docs/CrossPlatform.md「失败」）。
- 宿主在 Kotlin 中以同名注册的模块保留其方法，且优先于 Dart 方法。
- `methodInvokeMapper` 把方法映射到其他模块（`{'old': 'other.new'}`），只映射一层，与 iOS、Android 相同。映射由原生分发器执行，
  所以目标模块可以是 Dart 模块，也可以是原生模块。
- `CYLWebView(allowedOriginRules: {'https://example.com'})` 把桥限制在这些来源
  （Android 库的 `CYLJSBridgeConfig.allowedOriginRules`，生效条件相同：`isOriginScoped`）。
- `CYLWebView(enableAjaxHook: true)` 让原生代码发送页面的 `XMLHttpRequest` 与 `fetch`
  （Android 库的 `CYLJSBridgeConfig.enableAjaxHook`）。原生代码自己执行浏览器的源规则（仅在
  `withCredentials` 时向其他源发送 Cookie、预检、其他源的应答仅在 CORS 头允许时交给页面）。请求由 App 发出：仅用于受信任的页面。
  `ajaxSameSiteHosts` 列出视为同一站点的主机（发往其他站点的请求不携带 Strict 或 Lax Cookie），`ajaxMaxResponseBytes`
  限制应答大小（0 为库的默认值）。
- 组件展示 Android 库的容器（`CYLWebViewContainer`）：网页上方是原生地址栏（CYLSearch 的 `CYLSearchBarView`：URL 键盘、“前往”加载输入的文本、
  没有协议的文本自动补上、文本跟随页面；其前后是 CYLSearch 的后退与前进按钮，按页面历史启用，地址栏作为按钮时同样可用），网页之上是进度 HUD，加载失败后是带“重试”的错误页；在顶部下拉会重新加载。
  `CYLWebView(addressBarVisible: false, refreshEnabled: false)` 关闭地址栏与下拉（默认均为 true，组件存在期间可更改）。HUD 没有开关，错误页不能关闭。
  `addressBarPlaceholder` 是地址栏的占位文字。`addressBarOpensPage: true` 把地址栏当作按钮：点击不进入编辑，而是调用
  `controller.onAddressBarTap`；随后 `controller.submitAddress(text)` 加载在你的页面中选定的内容，与在地址栏中按“前往”相同
  （两个参数仅在创建原生视图时读取一次）。
- `controller.address` 与 `controller.onAddressChanged` 跟随地址栏显示的地址；`controller.loadState` 与 `controller.onLoadStateChanged`
  给出加载的每一步（`CYLWebViewLoadState`：`started`、带 0 到 100 的 `progress`、`finished`、带原因的 `failed`；`failed` 之后也会有 `finished`）。
- 原生视图创建之前设置的模块与最近一次 `loadUrl` 会被保留，创建后发送：先模块。`goBack`、`reload` 与 `stopLoading` 不保留。没有原生视图时发送的事件会被丢弃。
- `controller.canGoBack`、`controller.canGoForward` 与 `controller.onHistoryChanged`（Android）跟随网页历史。
  `await CYLJSBridgeConfig.setAjaxHookIncludedPageRules({'https://*.example.com'})` 与 `setAjaxHookExcludedPageRules(...)`
  选择 Ajax hook 生效的页面（对所有 WebView，自下一个页面起）。
- 没有原生视图时，`controller.goBack()`、`controller.reload()` 与 `controller.stopLoading()`（Android）返回 false；没有可后退的页面时 `goBack()`、没有可加载的地址时 `reload()` 也返回 false：
  `if (!await controller.goBack()) Navigator.of(context).pop();`
- 被接管请求的传输层（Android）在第一个组件之前用 Kotlin 设置，例如在 `FlutterActivity.configureFlutterEngine` 中：
  `CYLFlutterWebViewPlugin.ajaxConnectionFactory = myFactory`（一个 `CYLJSBridgeAjaxConnectionFactory`）。

## Sync calls need a native module / 同步调用需要原生模块

**[EN]** `window.CYLJSBridge.syncCall` arrives as `window.prompt("CYLJSBridge", json)`. The Android library answers it
inside the call: `CYLJSBridgeEngine.handleJsPrompt` calls `JsPromptResult.confirm` with what the module has answered by
then. A Dart method is reached with `MethodChannel.invokeMethod`, whose answer arrives later. So a Dart module cannot
answer a sync call: its method is not run and the page gets `null`. (`JsPromptResult.confirm` may be called later, so a
change in the library could lift this limit; the page would stay blocked until Dart answers.) Register the module (or only its sync methods, with a mapper for the rest, as the example does) in the host
app's Kotlin, before the widget is created:

**[CN]** `window.CYLJSBridge.syncCall` 以 `window.prompt("CYLJSBridge", json)` 的形式到达。Android 库在该调用之内应答：
`CYLJSBridgeEngine.handleJsPrompt` 用模块此时已给出的应答调用 `JsPromptResult.confirm`。调用 Dart 方法要经过
`MethodChannel.invokeMethod`，其应答稍后才到。所以 Dart 模块无法应答同步调用：方法不会执行，页面得到 `null`。
（`JsPromptResult.confirm` 可以稍后调用，所以修改库可以解除这一限制；在 Dart 应答之前页面会一直阻塞。）请在宿主 App 的 Kotlin 中、
组件创建之前注册模块（或只注册其中的同步方法，其余用方法映射，示例即如此）：

```kotlin
class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        // com.cyl.webview.flutter_cylwebview.CYLFlutterWebViewPlugin
        CYLFlutterWebViewPlugin.registerNativeModule("demo") { engine -> DemoModule(engine) } // a com.cyl.webview.CYLJSBridgeModule
        super.configureFlutterEngine(flutterEngine)
    }
}
```

## Local server (Android) / 本地服务器（Android）

- **[EN]** `CYLLocalServer` serves on the phone itself (loopback only); on other platforms `start` gives null. Use `CYLLocalServer.start()`, `stop()`, `isRunning()` and `origin()`. The built-in routes (`exampleRoutes`) are off by default; with them on there is always a token, made by the host and returned as `token`. Only the Host names `127.0.0.1`, `localhost`, `[::1]` and `allowedHosts` are answered. The app needs a Network Security Config that allows cleartext to these hosts.
- **[CN]** `CYLLocalServer` 在手机本机提供服务（仅回环）；其他平台 `start` 返回 null。内置接口（`exampleRoutes`）默认关闭；开启时总有令牌，由宿主生成并以 `token` 返回。只应答 Host 为 `127.0.0.1`、`localhost`、`[::1]` 与 `allowedHosts` 的请求。App 需要 Network Security Config 允许对这些主机的明文流量。

## Limits / 限制

**[EN]**

- Android build: the plugin compiles `Example-Android/cylwebview` of this repository (`android/build.gradle.kts`). The
  library is not on Maven yet, so the plugin builds only inside the repository or with `-PcylAndroidRoot=<Example-Android>`.
- Native modules are registered for the whole process (every `CYLWebView` of every Flutter engine).
- No Cookie sync is needed on Android (the page and the app share `CookieManager`). `CYLWebView(useWebViewPool: true)`
  takes the native web view from the Android library's `CYLWebViewPool` (the core keeps a spare web view ready by itself
  once the pool is used; `CYLWebViewPool.prepare` in the host app only makes the very first widget faster too) and gives it back when the widget is disposed; the pool
  is used only when `allowedOriginRules`, `ajaxSameSiteHosts` and `ajaxMaxResponseBytes`, and on the Android side
  `requiresOriginScoping` and `ajaxConnectionFactory`, are those of the pool's configuration.
- Opt-in HTTPDNS / IP direct connection (Android only; other platforms return false): `await CYLWebViewHttpDns.enable({'example.com': '1.2.3.4'})`, then `setHostMappings(map)`, `disable()`, `await isEnabled()`; optional `await CYLWebViewHttpDns.setFallbackToSystemDns(false)` (or `enable(map, fallbackToSystemDns: false)`) so a polluted answer fails instead of falling back to the system DNS (default true; `await CYLWebViewHttpDns.fallbackToSystemDns` reads the native value); several addresses per host and the connect timeout: `await CYLWebViewHttpDns.setHostAddresses({'example.com': ['1.2.3.4', '1.2.3.5']})`, `await CYLWebViewHttpDns.setConnectTimeoutMillis(3000)`; see `docs/HTTPDNS-Android.md`.
- Off-screen prerender: `await CYLWebViewPreloader.prerender(url)` loads a page in a hidden web view of the pool
  (`hasFinishedPrerendering(url)`, `discardPrerenderedPages()`); a `CYLWebView(usePrerenderedPage: true)` whose
  controller loads the same address shows that web view and the page is not requested again (only when
  `allowedOriginRules`, `enableAjaxHook`, `ajaxSameSiteHosts` and `ajaxMaxResponseBytes` are those of the pool's configuration). The page ran before the
  modules were registered, so a page that calls a module while it loads must be ready to call it again. Run on an
  emulator (API 35, WebView 124, 2026-12-13) with `--dart-define=CYL_DEMO_PAGE=http://127.0.0.1:<port>/height.html
  --dart-define=CYL_DEMO_PRERENDER=true`: the local server saw one request for the page, and the Dart module received
  the content height 3000 and, after the page grew, 4500 (`Example-Shared/web/height.html`).
- When the render process of the web view is lost (a white page), the container makes a new web view and loads the page
  again; the native modules and the modules registered in Dart are put on the new engine, so Dart needs to do nothing.
  Run on an emulator (API 35, WebView 124, 2026-12-13): the render process of the example was killed, the page came
  back and all six checks of the demo page were true again through the Dart module.
- A page that asks for the camera or the microphone is refused (the core's default); there is no Dart API to grant it.
  `WebView.setWebContentsDebuggingEnabled(true)` is the host app's call. `CYLWebViewActivity` of the
  Android library is compiled but not declared in the plugin's manifest.
- The app's Android build must provide CYLSearchViewController (the core's dependency), as the example does
  (`example/android/settings.gradle.kts`). The native views get `Theme.AppCompat.DayNight.NoActionBar`: they follow the
  system's dark mode, not the Flutter app's brightness.
- The page lifecycle of the container (`CYLWebViewPageLifecycle`) has no Dart API.
- The demo page is loaded as an Android asset (`file:///android_asset/...`), not as a Flutter asset.

**[CN]**

- Android 构建：插件直接编译本仓库的 `Example-Android/cylwebview`（`android/build.gradle.kts`）。该库尚未发布到 Maven，
  所以插件只能在仓库内构建，或使用 `-PcylAndroidRoot=<Example-Android>`。
- 原生模块按进程注册（对所有 Flutter 引擎的所有 `CYLWebView` 生效）。
- Android 上不需要 Cookie 同步（页面与 App 共用 `CookieManager`）。`CYLWebView(useWebViewPool: true)` 从 Android 库的
  `CYLWebViewPool` 取原生 WebView（使用复用池后核心会自行准备一个备用 WebView；宿主 App 调用 `CYLWebViewPool.prepare` 只会让第一个组件也更快），
  组件销毁时归还；仅当 `allowedOriginRules`、`ajaxSameSiteHosts`、`ajaxMaxResponseBytes` 以及 Android 侧的 `requiresOriginScoping`、`ajaxConnectionFactory` 与复用池配置相同时才使用复用池。
- 可选启用的 HTTPDNS / IP 直连（仅 Android；其他平台返回 false）：`await CYLWebViewHttpDns.enable({'example.com': '1.2.3.4'})`，之后用 `setHostMappings(map)`、`disable()`、`await isEnabled()`；可选 `await CYLWebViewHttpDns.setFallbackToSystemDns(false)`（或 `enable(map, fallbackToSystemDns: false)`），让被污染的答案直接失败而不回退到系统 DNS（默认 true；`await CYLWebViewHttpDns.fallbackToSystemDns` 读取原生侧的值）；每个域名多个地址与连接超时：`await CYLWebViewHttpDns.setHostAddresses({'example.com': ['1.2.3.4', '1.2.3.5']})`、`await CYLWebViewHttpDns.setConnectTimeoutMillis(3000)`；见 `docs/HTTPDNS-Android.md`。
- 离屏预渲染：`await CYLWebViewPreloader.prerender(url)` 在取自复用池的隐藏 WebView 中加载页面
  （另有 `hasFinishedPrerendering(url)`、`discardPrerenderedPages()`）；设置了 `CYLWebView(usePrerenderedPage: true)` 的组件在其
  controller 加载同一地址时直接显示该 WebView，页面不会再次请求（仅当 `allowedOriginRules`、`enableAjaxHook`、`ajaxSameSiteHosts`、`ajaxMaxResponseBytes` 和复用池配置相同时）。页面在模块注册之前就已运行，因此加载过程中就调用模块的页面需要能够重新调用。
  已在模拟器（API 35，WebView 124，2026-12-13）上以 `--dart-define=CYL_DEMO_PAGE=http://127.0.0.1:<端口>/height.html
  --dart-define=CYL_DEMO_PRERENDER=true` 运行：本地服务器只收到一次页面请求，Dart 模块收到内容高度 3000，页面增高后收到 4500
  （`Example-Shared/web/height.html`）。
- WebView 的渲染进程丢失（白屏）时，容器新建 WebView 并重新加载页面；原生模块与 Dart 注册的模块会放到新的引擎上，Dart 侧无需处理。
  已在模拟器（API 35，WebView 124，2026-12-13）上运行：杀死示例的渲染进程后页面恢复，演示页面的六项检查经 Dart 模块再次全部为 true。
- 页面请求摄像头或麦克风时一律拒绝（核心的默认行为）；没有用于授权的 Dart API。`WebView.setWebContentsDebuggingEnabled(true)`
  由宿主 App 调用。Android 库的 `CYLWebViewActivity` 会被编译，但未在插件的 manifest 中声明。
- App 的 Android 构建须提供 CYLSearchViewController（核心的依赖），做法见示例（`example/android/settings.gradle.kts`）。
  原生视图使用 `Theme.AppCompat.DayNight.NoActionBar`：跟随系统的深色模式，而不是 Flutter App 的亮度。
- 容器的页面生命周期（`CYLWebViewPageLifecycle`）没有 Dart API。
- 演示页面作为 Android asset 加载（`file:///android_asset/...`），而不是 Flutter asset。

## Method channel / 通道协议

**[EN]** For the iOS side. Platform view `com.cyl.webview/CYLWebView`, creation parameters `allowedOriginRules` (list of
strings or null), `ajaxSameSiteHosts` (list of strings), `ajaxMaxResponseBytes` (int), `enableAjaxHook`, `useWebViewPool` and `usePrerenderedPage` (booleans, default false), `addressBarVisible` and `refreshEnabled` (booleans, default true), `addressBarPlaceholder` (string or null) and `addressBarOpensPage` (boolean, default false); one method channel per view, `com.cyl.webview/CYLWebView/<viewId>`, and one for the preloader, `com.cyl.webview/CYLWebViewPreloader` (`prerender`, `hasFinishedPrerendering`, both with `url` and a boolean result; `discardPrerenderedPages`). `data` is JSON text or null.

**[CN]** 供 iOS 侧参考。平台视图 `com.cyl.webview/CYLWebView`，创建参数 `allowedOriginRules`（字符串列表或 null）、
`ajaxSameSiteHosts`（字符串列表）、`ajaxMaxResponseBytes`（整数）、`enableAjaxHook`、`useWebViewPool` 与 `usePrerenderedPage`（布尔值，默认 false）、`addressBarVisible` 与 `refreshEnabled`（布尔值，默认 true）、`addressBarPlaceholder`（字符串或 null）与 `addressBarOpensPage`（布尔值，默认 false）；
每个视图一个 method channel：`com.cyl.webview/CYLWebView/<viewId>`；预加载器另有一个：`com.cyl.webview/CYLWebViewPreloader`
（`prerender`、`hasFinishedPrerendering`，参数均为 `url`，返回布尔值；`discardPrerenderedPages`）。`data` 为 JSON 文本或 null。

| Direction | Method | Arguments | Result |
|:---|:---|:---|:---|
| Dart to native | `registerModule` | `{name, methods: [String], mapper: {String: String}}` | null |
| Dart to native | `loadUrl` | `{url}` | null |
| Dart to native | `dispatchEvent` | `{eventName, data}` | null |
| native to Dart | `call` | `{module, method, data}` (after the mapper) | JSON text of the answer (`"null"`: no data); null: no such method (the page gets `methodNotFound`); an error: the page gets `failed` |
| native to Dart | `pageStarted` | none: a page starts to load, the bridge is not ready | null |
| native to Dart | `bridgeReady` | none: the first message of the page, once per page | null |
| Dart to native | `setAddressBarVisible` | `{visible}` | null |
| Dart to native | `setRefreshEnabled` | `{enabled}` | null |
| Dart to native | `submitAddress` | `{text}`: what a person typed or chose; loaded as Go in the field does | null |
| native to Dart | `addressBarTapped` | none: the field was tapped while `addressBarOpensPage` is true | null |
| native to Dart | `addressChanged` | `{url}` (string or null): the address the field shows | null |
| native to Dart | `loadStateChanged` | `{state, url, progress, description}`: `state` is `started`, `progress`, `finished` or `failed`; the others are null where they do not apply | null |

## Files / 文件

- `lib/src/cyl_jsbridge_script.dart`: **[EN]** written by `node scripts/sync-bridge-js.js`; do not edit. Android injects
  its own copy (an asset of the Android library); the Dart constant is for a side that injects from Dart.
  **[CN]** 由 `node scripts/sync-bridge-js.js` 生成，请勿修改。Android 注入的是 Android 库 asset 中的副本；Dart 常量留给从 Dart 注入的平台。
- `test/`: `flutter test`. `example/`: **[EN]** the shared demo page; its self-check results are shown as a tag list of
  CollectionViewClassifyMenu's Flutter package, taken by commit (`example/pubspec.yaml`; docs/Examples.md).
  **[CN]** 共用演示页面；自检结果用 CollectionViewClassifyMenu 的 Flutter 包显示为标签列表，按提交依赖（`example/pubspec.yaml`；docs/Examples.md）。
