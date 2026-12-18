## Unreleased

* [EN] `CYLWebViewHttpDns.setFallbackToSystemDns(bool)` and the optional `enable(..., fallbackToSystemDns:)` (Android: `CYLWebViewHttpDns.fallbackToSystemDns`, default true); the example panel sets the DNS case field `fallbackToSystemDns` before a run (case B: off) and restores the default after it. Dart test with a mocked channel; the Kotlin plugin was not compiled here.
* [CN] `CYLWebViewHttpDns.setFallbackToSystemDns(bool)` 与可选的 `enable(..., fallbackToSystemDns:)`（Android：`CYLWebViewHttpDns.fallbackToSystemDns`，默认 true）；示例面板在运行前设置 DNS 用例字段 `fallbackToSystemDns`（用例 B：关闭），运行后恢复默认值。Dart 测试使用模拟 channel；Kotlin 插件在此未编译。

## 1.101.2

* Version follows the CYLTabBarController podspec (release rule); no code change.

## 0.1.0

* [EN] First version: the Android side (the JSBridge of `Example-Android/cylwebview` in a platform view). The iOS side is not written yet.
* [CN] 首个版本：Android 侧（平台视图中使用 `Example-Android/cylwebview` 的 JSBridge）。iOS 侧尚未编写。
* [EN] `CYLWebView.addressBarOpensPage`, `addressBarPlaceholder`, `CYLWebViewController.onAddressBarTap` and `submitAddress`: a tap on the address field can open a page of the app instead of editing in place.
* [CN] `CYLWebView.addressBarOpensPage`、`addressBarPlaceholder`、`CYLWebViewController.onAddressBarTap` 与 `submitAddress`：点击地址栏可以打开 App 的页面，而不是原地编辑。
