## Unreleased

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
