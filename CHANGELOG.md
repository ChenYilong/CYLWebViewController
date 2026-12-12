# Changelog

## Unreleased

- **[EN]** Breaking: removed the legacy alias `window.KKJSBridge` and the event `KKJSBridgeReady` on every platform. Only
  `window.CYLJSBridge` and `CYLJSBridgeReady` exist; a page written for KKJSBridge must switch to them.
- **[CN]** 破坏性变更：各平台删除旧别名 `window.KKJSBridge` 与事件 `KKJSBridgeReady`，只保留 `window.CYLJSBridge` 与
  `CYLJSBridgeReady`；为 KKJSBridge 编写的页面需改用新名称。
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
- **[EN]** Fix (KKJSBridge #82): a typed array or `DataView` request body (`XMLHttpRequest.send`, `sendBeacon`) was
  sent as text; it is sent as bytes now, in both hook modes. Google reCAPTCHA works with the hook on.
- **[CN]** 修复（KKJSBridge #82）：类型化数组或 `DataView` 的请求 body（`XMLHttpRequest.send`、`sendBeacon`）曾被当作
  文本发送；现在两种 hook 模式下都按字节发送。开启 hook 时 Google reCAPTCHA 可正常使用。
- **[EN]** Tests: an Objective-C caller test and a weak proxy test; GitHub workflow `ios.yml` (package tests, demo
  build). The demo gif files moved to the image repository. Demo launch argument `-CYLDemoOpenBrowser <url>`.
- **[CN]** 测试：新增 Objective-C 调用方测试与弱引用代理测试；新增 GitHub workflow `ios.yml`（包测试、示例构建）。
  示例 gif 文件移到图片仓库。示例启动参数 `-CYLDemoOpenBrowser <url>`。
- **[EN]** Fix (KKJSBridge #66): a 301 / 302 / 303 redirect of a hooked request could be dropped, ending the
  XMLHttpRequest with status 0; the protocol no longer reports a failure after reporting the redirect.
- **[CN]** 修复（KKJSBridge #66）：被 hook 的请求遇到 301 / 302 / 303 重定向时可能被丢弃，XMLHttpRequest 以 status 0
  结束；协议在报告重定向之后不再报告失败。
