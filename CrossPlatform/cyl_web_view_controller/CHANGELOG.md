## Unreleased

* [EN] iOS side: `CYLWebView` shows a page of the iOS library (Swift Package Manager only, iOS 17, Flutter 3.41). Native hook `CYLFlutterWebViewPlugin.onWebViewCreated`. Not yet: HTTPDNS, local server, preloader, pool, `ajaxSameSiteHosts`, `ajaxMaxResponseBytes`, Ajax hook events. The package folder is now `cyl_web_view_controller`.
* [CN] iOS 侧：`CYLWebView` 显示 iOS 库的页面（仅 Swift Package Manager，iOS 17，Flutter 3.41）。原生钩子 `CYLFlutterWebViewPlugin.onWebViewCreated`。尚未支持：HTTPDNS、本地服务器、预加载、复用池、`ajaxSameSiteHosts`、`ajaxMaxResponseBytes`、Ajax hook 事件。包目录现名为 `cyl_web_view_controller`。
* [EN] `CYLWebView(ajaxSameSiteHosts:, ajaxMaxResponseBytes:)` (Android): the two Ajax hook settings of the core. From the core's SameSite rule on, a request to another site no longer carries Strict or Lax cookies unless the hosts are listed.
* [CN] `CYLWebView(ajaxSameSiteHosts:, ajaxMaxResponseBytes:)`（Android）：核心的两项 Ajax hook 设置。按核心的 SameSite 规则，发往其他站点的请求不再携带 Strict 或 Lax Cookie，除非列出了这些主机。
* [EN] Android plugin: passes the core's consumer R8 rules to the app.
* [CN] Android 插件：把核心的 consumer R8 规则交给 App。
* [EN] Example Test panel (#53): the status of a card is a CVCM tag, not a chip of its own, and the list builds only the visible cards. A Kotlin test checks that the Android plugin forwards `setFallbackToSystemDns` and `getFallbackToSystemDns` to the native class (#64).
* [CN] 示例测试面板（#53）：卡片状态改用 CVCM 标签，不再自绘 chip；列表只构建可见的卡片。新增 Kotlin 测试，检查 Android 插件把 `setFallbackToSystemDns` 与 `getFallbackToSystemDns` 转发给原生类（#64）。
* [EN] Android build: the plugin compiles the core's `CYLLocalServer`, so it now declares Ktor, slf4j-nop and kotlinx.coroutines; without them the example APK did not build.
* [CN] Android 构建：插件会一并编译核心的 `CYLLocalServer`，因此声明 Ktor、slf4j-nop 与 kotlinx.coroutines；缺少它们时示例 APK 无法构建。
* [EN] `CYLWebViewHttpDns.fallbackToSystemDns` is now a `Future<bool>` that reads the native value (it was a Dart copy that started at true, so a value set in Kotlin or before a hot restart was overwritten by the example panel). The example panel limits `about:blank` to 5 s and all probes of a run to 10 s, so a probe that never answers no longer leaves the panel busy. Dart tests with a mocked channel.
* [CN] `CYLWebViewHttpDns.fallbackToSystemDns` 改为读取原生值的 `Future<bool>`（原来是初始为 true 的 Dart 副本，示例面板会覆盖在 Kotlin 中或热重启前设置的值）。示例面板把 `about:blank` 限时 5 秒、一次运行的全部检查限时 10 秒，一直不应答的检查不再让面板一直忙碌。Dart 测试使用模拟 channel。
* [EN] Android plugin (review of #64): `setFallbackToSystemDns` without a boolean answers `bad_args` instead of silently setting `true`; `enable` puts the flag back when it returns false or throws (`enable_failed`). Needs Dart 3.8 for the `?value` map element (pubspec: ^3.13.7). Not run on a device; the Kotlin plugin is compiled by CI only.
* [CN] Android 插件（#64 评审）：`setFallbackToSystemDns` 缺少布尔参数时返回 `bad_args`，而不是悄悄设为 `true`；`enable` 返回 false 或抛错时恢复开关（`enable_failed`）。`?value` 映射元素需要 Dart 3.8（pubspec：^3.13.7）。未在设备上运行；Kotlin 插件只由 CI 编译。
* [EN] `CYLWebViewHttpDns.setFallbackToSystemDns(bool)` and the optional `enable(..., fallbackToSystemDns:)` (Android: `CYLWebViewHttpDns.fallbackToSystemDns`, default true); the example panel sets the DNS case field `fallbackToSystemDns` before a run (case B: off) and restores the default after it. Dart test with a mocked channel; the Kotlin plugin was not compiled here.
* [CN] `CYLWebViewHttpDns.setFallbackToSystemDns(bool)` 与可选的 `enable(..., fallbackToSystemDns:)`（Android：`CYLWebViewHttpDns.fallbackToSystemDns`，默认 true）；示例面板在运行前设置 DNS 用例字段 `fallbackToSystemDns`（用例 B：关闭），运行后恢复默认值。Dart 测试使用模拟 channel；Kotlin 插件在此未编译。

## 1.101.2

* Version follows the CYLTabBarController podspec (release rule); no code change.

## 0.1.0

* [EN] First version: the Android side (the JSBridge of `Example-Android/cylwebview` in a platform view). The iOS side is not written yet.
* [CN] 首个版本：Android 侧（平台视图中使用 `Example-Android/cylwebview` 的 JSBridge）。iOS 侧尚未编写。
* [EN] `CYLWebView.addressBarOpensPage`, `addressBarPlaceholder`, `CYLWebViewController.onAddressBarTap` and `submitAddress`: a tap on the address field can open a page of the app instead of editing in place.
* [CN] `CYLWebView.addressBarOpensPage`、`addressBarPlaceholder`、`CYLWebViewController.onAddressBarTap` 与 `submitAddress`：点击地址栏可以打开 App 的页面，而不是原地编辑。
