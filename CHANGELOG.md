# Changelog

## Unreleased

- **[EN]** Renamed the remaining `KKJSBridge` names to `CYLJSBridge` on every platform: `window.CYLJSBridge`, `window.CYLJSBridgeConfig`,
  `window._CYLJSBridgeXHR`, the handler `CYLJSBridgeMessage`, the prompt key, `CYLJSBridge-RequestId` and the event `CYLJSBridgeReady`.
  `window.KKJSBridge` and `KKJSBridgeReady` stay as aliases. A page that talks to the bridge through its own handler name or URL key must change.
- **[CN]** 各平台剩余的 `KKJSBridge` 名称统一改为 `CYLJSBridge`：`window.CYLJSBridge`、`window.CYLJSBridgeConfig`、`window._CYLJSBridgeXHR`、
  消息处理器 `CYLJSBridgeMessage`、prompt 键、`CYLJSBridge-RequestId` 与事件 `CYLJSBridgeReady`。保留 `window.KKJSBridge` 与 `KKJSBridgeReady` 作为别名。
  自行使用处理器名或 URL 键的页面需要修改。

- **[EN]** CYLWebViewController is now based on KKJSBridge 1.3.9 (karosLi, MIT): JSBridge, Ajax / Fetch / form body
  hooks, offline resources, Cookie sync and a web view pool. The 2015 demo moved to `CYLWebViewControllerExample/`.
  Details: `docs/CYLWebViewController-Port.md`.
- **[CN]** CYLWebViewController 改为基于 KKJSBridge 1.3.9（karosLi，MIT）：JSBridge、Ajax / Fetch / 表单 body hook、
  离线资源、Cookie 同步与 WebView 复用池。2015 年的示例移到 `CYLWebViewControllerExample/`。详见
  `docs/CYLWebViewController-Port.md`。
- **[EN]** The whole project is Swift now (core, tests, demo; the 2015 example is `CYLBrowserViewController` in the
  demo). Installation is Swift Package Manager only; the podspec and CocoaPods support are removed. The two Ajax
  variants are chosen with `CYLJSBridgeEngine.ajaxHookMode`. Objective-C class names and selectors are unchanged.
- **[CN]** 整个项目改为 Swift（核心、测试、示例；2015 年的示例成为示例 App 中的 `CYLBrowserViewController`）。仅支持
  Swift Package Manager 安装；podspec 与 CocoaPods 支持已移除。两种 Ajax 方案通过 `CYLJSBridgeEngine.ajaxHookMode`
  选择。Objective-C 类名与 selector 保持不变。
- **[EN]** Fix (KKJSBridge #66): a 301 / 302 / 303 redirect of a hooked request could be dropped, ending the
  XMLHttpRequest with status 0; the protocol no longer reports a failure after reporting the redirect.
- **[CN]** 修复（KKJSBridge #66）：被 hook 的请求遇到 301 / 302 / 303 重定向时可能被丢弃，XMLHttpRequest 以 status 0
  结束；协议在报告重定向之后不再报告失败。
