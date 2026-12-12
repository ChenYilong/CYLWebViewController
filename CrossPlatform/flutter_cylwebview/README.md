# cyl_web_view_controller (folder `flutter_cylwebview`)

**[EN]** CYLWebViewController as a Flutter widget: a web view with the JSBridge of the native libraries. The page uses
the same script as on iOS and Android (`window.CYLJSBridge`), so one page runs everywhere.
The bridge is a port of [KKJSBridge](https://github.com/karosLi/KKJSBridge) (MIT, see LICENSE).

**[CN]** CYLWebViewController 的 Flutter 组件：带原生库 JSBridge 的 WebView。页面使用与 iOS、Android 相同的脚本
（`window.CYLJSBridge`），同一个页面可在各平台运行。桥移植自
[KKJSBridge](https://github.com/karosLi/KKJSBridge)（MIT，见 LICENSE）。

## Status / 状态

| | |
|:---|:---|
| Android | **[EN]** built and run on an emulator (2026-12-13, API 37): the example reports every check true, also over http with `cookie`; the address field, the HUD, the error page and pull to refresh were seen (docs/Lifecycle.md, log). The Dart side is unit-tested (`flutter test`). **[CN]** 已构建并在模拟器上运行（2026-12-13，API 37）：示例的各项检查均为 true，经 http 加载时含 `cookie`；地址栏、HUD、错误页与下拉刷新均已看到（docs/Lifecycle.md 的记录）。Dart 侧有单元测试（`flutter test`）。 |
| iOS | **[EN]** TODO: `ios/` has a plugin class that registers nothing; the widget shows a text. Written by the Mac session after the iOS rename (docs/CrossPlatform.md, decision 4). **[CN]** TODO：`ios/` 中的插件类不注册任何内容，组件只显示一段文字。iOS 重命名后由 Mac 会话编写（docs/CrossPlatform.md 决策 4）。 |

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
  (`CYLJSBridgeConfig.enableAjaxHook` of the Android library). No same-origin / CORS check: trusted pages only.
- The widget shows the container of the Android library (`CYLWebViewContainer`): above the page the native address field
  (CYLSearch's `CYLSearchBarView`: URL keyboard, Go loads the text, a text without a scheme gets one, the text follows the
  page), over the page the progress HUD and, after a failed load, the error page with Retry; a pull at the top reloads.
  `CYLWebView(addressBarVisible: false, refreshEnabled: false)` switches the field and the pull off (both default true; they
  may change while the widget lives). There is no switch for the HUD and the error page.
  `addressBarPlaceholder` is the field's placeholder text. `addressBarOpensPage: true` uses the field as a button: a tap
  does not edit it and calls `controller.onAddressBarTap`; `controller.submitAddress(text)` then loads what was chosen
  on your page, as Go in the field does (both parameters are read once, when the native view is created).
- `controller.address` and `controller.onAddressChanged` follow the address the field shows; `controller.loadState` and
  `controller.onLoadStateChanged` give every step of a load (`CYLWebViewLoadState`: `started`, `progress` with 0 to 100,
  `finished`, `failed` with a description; `finished` also follows `failed`).
- Calls on the controller before the native view exists are kept and sent when it does: the modules first, then the
  last `loadUrl`. Events sent without a native view are dropped.

**[CN]**

- 方法收到调用中的 `data` 对象，返回值即应答（map；返回 null 表示无数据的应答）。可以是 `async`。方法抛出异常或模块没有该方法时，带回调的页面调用会收到
  `{"error": "failed" | "methodNotFound", "message": 文本}`（docs/CrossPlatform.md「失败」）。
- 宿主在 Kotlin 中以同名注册的模块保留其方法，且优先于 Dart 方法。
- `methodInvokeMapper` 把方法映射到其他模块（`{'old': 'other.new'}`），只映射一层，与 iOS、Android 相同。映射由原生分发器执行，
  所以目标模块可以是 Dart 模块，也可以是原生模块。
- `CYLWebView(allowedOriginRules: {'https://example.com'})` 把桥限制在这些来源
  （Android 库的 `CYLJSBridgeConfig.allowedOriginRules`，生效条件相同：`isOriginScoped`）。
- `CYLWebView(enableAjaxHook: true)` 让原生代码发送页面的 `XMLHttpRequest` 与 `fetch`
  （Android 库的 `CYLJSBridgeConfig.enableAjaxHook`）。不做同源 / CORS 检查：仅用于受信任的页面。
- 组件展示 Android 库的容器（`CYLWebViewContainer`）：网页上方是原生地址栏（CYLSearch 的 `CYLSearchBarView`：URL 键盘、“前往”加载输入的文本、
  没有协议的文本自动补上、文本跟随页面），网页之上是进度 HUD，加载失败后是带“重试”的错误页；在顶部下拉会重新加载。
  `CYLWebView(addressBarVisible: false, refreshEnabled: false)` 关闭地址栏与下拉（默认均为 true，组件存在期间可更改）。HUD 与错误页没有开关。
  `addressBarPlaceholder` 是地址栏的占位文字。`addressBarOpensPage: true` 把地址栏当作按钮：点击不进入编辑，而是调用
  `controller.onAddressBarTap`；随后 `controller.submitAddress(text)` 加载在你的页面中选定的内容，与在地址栏中按“前往”相同
  （两个参数仅在创建原生视图时读取一次）。
- `controller.address` 与 `controller.onAddressChanged` 跟随地址栏显示的地址；`controller.loadState` 与 `controller.onLoadStateChanged`
  给出加载的每一步（`CYLWebViewLoadState`：`started`、带 0 到 100 的 `progress`、`finished`、带原因的 `failed`；`failed` 之后也会有 `finished`）。
- 原生视图创建之前对 controller 的调用会被保留，创建后发送：先模块，后最近一次 `loadUrl`。没有原生视图时发送的事件会被丢弃。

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

## Limits / 限制

**[EN]**

- Android build: the plugin compiles `Example-Android/cylwebview` of this repository (`android/build.gradle.kts`). The
  library is not on Maven yet, so the plugin builds only inside the repository or with `-PcylAndroidRoot=<Example-Android>`.
- Native modules are registered for the whole process (every `CYLWebView` of every Flutter engine).
- No Ajax hook, Cookie sync or web view pool (docs/CrossPlatform.md). `CYLWebViewActivity` of the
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
- 没有 Ajax hook、Cookie 同步与 WebView 复用池（docs/CrossPlatform.md）。Android 库的 `CYLWebViewActivity`
  会被编译，但未在插件的 manifest 中声明。
- App 的 Android 构建须提供 CYLSearchViewController（核心的依赖），做法见示例（`example/android/settings.gradle.kts`）。
  原生视图使用 `Theme.AppCompat.DayNight.NoActionBar`：跟随系统的深色模式，而不是 Flutter App 的亮度。
- 容器的页面生命周期（`CYLWebViewPageLifecycle`）没有 Dart API。
- 演示页面作为 Android asset 加载（`file:///android_asset/...`），而不是 Flutter asset。

## Method channel / 通道协议

**[EN]** For the iOS side. Platform view `com.cyl.webview/CYLWebView`, creation parameters `allowedOriginRules` (list of
strings or null), `enableAjaxHook` (boolean, default false), `addressBarVisible` and `refreshEnabled` (booleans, default true), `addressBarPlaceholder` (string or null) and `addressBarOpensPage` (boolean, default false); one method channel per view, `com.cyl.webview/CYLWebView/<viewId>`. `data` is JSON text or null.

**[CN]** 供 iOS 侧参考。平台视图 `com.cyl.webview/CYLWebView`，创建参数 `allowedOriginRules`（字符串列表或 null）、
`enableAjaxHook`（布尔值，默认 false）、`addressBarVisible` 与 `refreshEnabled`（布尔值，默认 true）、`addressBarPlaceholder`（字符串或 null）与 `addressBarOpensPage`（布尔值，默认 false）；
每个视图一个 method channel：`com.cyl.webview/CYLWebView/<viewId>`。`data` 为 JSON 文本或 null。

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
