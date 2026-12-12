# Upstream issues / 上游 issue 处理表

- **[EN]** One row per open issue of [karosLi/KKJSBridge](https://github.com/karosLi/KKJSBridge/issues) saved in
  `issues/` (22 pages, 2026-12). Status: **fixed** (code change and a test), **hardened** (a likely cause fixed, the
  report itself not reproduced), **answered** (no defect; the answer is in [FAQ.md](FAQ.md)), **not reproduced**
  (needs a live third-party site or more detail). Tests: `Tests/CYLWebViewControllerTests/CYLWebViewControllerIssueTests.swift`.
- **[CN]** 每个上游 issue 一行。状态：已修复（有代码与测试）、已加固（修了可能原因，未复现原问题）、已解答（见 FAQ）、未复现（需要第三方网站或更多信息）。

| # | Title (short) / 标题 | Status | Fix / Answer | Test |
|:---|:---|:---|:---|:---|
| [87](https://github.com/karosLi/KKJSBridge/issues/87) | iOS 18 cannot get `browsingContextController` | fixed | `NSURLProtocol+…WKWebView.swift`: look up `WKBrowsingContextController` by name, KVC as fallback | `testIssue87SchemeRegistrationClassIsFound`, `testRequestsPassThroughURLProtocol` (iOS 26 simulator) |
| [86](https://github.com/karosLi/KKJSBridge/issues/86) | Offline loading does not work after going offline | answered | [FAQ: offline resources](FAQ.md#offline-resources--离线资源) | none |
| [84](https://github.com/karosLi/KKJSBridge/issues/84) | Calendar JS call fails with KKWebView (`EKSource`) | not reproduced | `EKSource` comes from EventKit permission or store state on the native side, not from the web view; no sample was given | none |
| [83](https://github.com/karosLi/KKJSBridge/issues/83) | news.qq.com does not open with the hook | retested 2026-12-12: opens | `https://news.qq.com` opens in the demo with the hook on (protocol mode, iOS 26.5 simulator, commit `0e31aa8`): [screenshot](https://raw.githubusercontent.com/ChenYilong/ChenYilong/master/CYLWebViewController/docs/assets/ios-26.5-iphone-17-pro-simulator-demo-issue83-news-qq-0e31aa8-20261212.png); the redirect fix of #66 removes one known cause of blank pages | manual, demo `-CYLDemoOpenURL` |
| [82](https://github.com/karosLi/KKJSBridge/issues/82) | Google reCAPTCHA fails to load | retested 2026-12-12: widget loads | `https://www.google.com/recaptcha/api2/demo` shows the reCAPTCHA widget with the hook on (same setup): [screenshot](https://raw.githubusercontent.com/ChenYilong/ChenYilong/master/CYLWebViewController/docs/assets/ios-26.5-iphone-17-pro-simulator-demo-issue82-recaptcha-0e31aa8-20261212.png); the challenge itself was not solved; [FAQ: exclude domains](FAQ.md#hook-only-some-domains--只-hook-部分域名) | manual, demo `-CYLDemoOpenURL` |
| [81](https://github.com/karosLi/KKJSBridge/issues/81) | `-[__NSArrayM bytes]` crash | fixed | `KKJSBridgeAjaxBodyHelper.m`: arrays and numbers are serialized; base64 padding fixed | `testIssue81…`, `testUnpaddedBase64BlobIsDecoded` |
| [80](https://github.com/karosLi/KKJSBridge/issues/80) | WebSocket cannot be intercepted | answered | [FAQ: WebSocket](FAQ.md#websocket) | none |
| [79](https://github.com/karosLi/KKJSBridge/issues/79) | iframe request body is empty | hardened | callback ids are now unique per frame (`KKJSBridge.ts`), so the main page and an iframe no longer consume each other's callbacks; no sample page was given | none |
| [78](https://github.com/karosLi/KKJSBridge/issues/78) | Reused web view: back goes to a blank page | fixed | `WKWebView+…Reusable.m` + `KKWebView.m`: the pool's placeholder page is removed from the back list when the first new page commits | `testIssue78ReusedWebViewHasNoPlaceholderInBackList` |
| [77](https://github.com/karosLi/KKJSBridge/issues/77) | App Store review with Ajax hook + `NSURLProtocol` | answered | [FAQ: App Store review](FAQ.md#app-store-review--审核) | none |
| [75](https://github.com/karosLi/KKJSBridge/issues/75) | Crash in `cookiesForURL:` | fixed | `KKJSBridgeModuleCookie.m`: the url is checked and percent-encoded; nil never reaches `cookiesForURL:` | `testIssue75CookieModuleSurvivesBadURLs` |
| [73](https://github.com/karosLi/KKJSBridge/issues/73) | Demo source code | answered | the demo is `KKJSBridgeDemo/` in this repository | none |
| [71](https://github.com/karosLi/KKJSBridge/issues/71) | Wrong cookies after a 302 redirect | hardened | 302 responses inside the protocol now go back to the web view with their `Set-Cookie` saved (#66 fix); the cookie script is no longer added again on every `loadRequest` (duplicate cookies); the ad-tracker URL of the report was not retested | `testCookieScriptIsNotDuplicated`, `testIssue66Redirect302IsFollowedByTheWebView` (the `Set-Cookie` of the 302 is saved) |
| [70](https://github.com/karosLi/KKJSBridge/issues/70) | Baidu news videos do not load in the demo | retested 2026-12-12: page opens | `https://news.baidu.com` opens in the demo with the hook on (same setup): [screenshot](https://raw.githubusercontent.com/ChenYilong/ChenYilong/master/CYLWebViewController/docs/assets/ios-26.5-iphone-17-pro-simulator-demo-issue70-baidu-news-0e31aa8-20261212.png); video playback was not checked (no video on the page that loaded) | manual, demo `-CYLDemoOpenURL` |
| [69](https://github.com/karosLi/KKJSBridge/issues/69) | Offline package on a virtual domain | answered | [FAQ: offline resources](FAQ.md#offline-resources--离线资源) | none |
| [67](https://github.com/karosLi/KKJSBridge/issues/67) | `xhr.upload` progress events no longer fire | answered | known limit: the body is read in JS and sent in one piece; [FAQ: upload progress](FAQ.md#upload-progress--上传进度) | none |
| [66](https://github.com/karosLi/KKJSBridge/issues/66) | 302 redirect does not navigate | fixed | `CYLJSBridgeAjaxURLProtocol.swift`: 301/302/303 are reported with `wasRedirectedToRequest:`; 307/308 keep the body and are followed | `testIssue66Redirect302IsFollowedByTheWebView`, `testRedirect307KeepsTheBody` (local HTTP server, 2026-12-12) |
| [65](https://github.com/karosLi/KKJSBridge/issues/65) | Chinese query parameters break the request id | fixed | `KKJSBridgeAjaxProtocolHook.ts`: use the anchor's serialized `href` | `testIssue65RequestIdIsAddedOnceToChineseQuery` |
| [64](https://github.com/karosLi/KKJSBridge/issues/64) | `window.prompt` sync call returns null in the first web view | fixed | `KKWebView.m`: the sync call is handled before the "can show a panel" check, which refused every prompt while the holder view controller was being pushed (the first web view loads during the push) | `testIssue64SyncCallWorksDuringPush` |
| [60](https://github.com/karosLi/KKJSBridge/issues/60) | Intercept only some domains | answered | [FAQ: hook only some domains](FAQ.md#hook-only-some-domains--只-hook-部分域名) | none |
| [43](https://github.com/karosLi/KKJSBridge/issues/43) | `ajax async:false` | answered | synchronous text requests are supported since 1.3.2 (kept when upstream PR #72 was ported); [FAQ: sync calls](FAQ.md#synchronous-calls--同步调用) | none |
| [33](https://github.com/karosLi/KKJSBridge/issues/33) | Own `NSURLProtocol` with minimal changes | answered | [FAQ: own NSURLProtocol](FAQ.md#your-own-nsurlprotocol--自定义-nsurlprotocol) | none |

## Upstream pull requests / 上游 PR

| # | Title | Decision |
|:---|:---|:---|
| [72](https://github.com/karosLi/KKJSBridge/pull/72) | refactor + `sendBeacon` hook | ported: the `sendBeacon` hook (`KKJSBridgeSendBeaconHook.ts`), `URLSearchParams` and `Document` bodies. Not ported: its `send` rewrite drops the synchronous `async:false` path (#43). Test: `testSendBeaconIsHooked` |

## Other defects found while reading the code / 阅读代码时发现的缺陷

| Defect | Fix |
|:---|:---|
| One `NSURLSession` per intercepted request was never invalidated (session and delegate leaked) | `finishTasksAndInvalidate` after the task is created |
| Base64 bodies whose length % 4 was 1 or 3 were padded to the wrong length | pad to a multiple of 4 |
| `syncAjaxCookie` added a new cookie script on every `loadRequest` | the previous script is removed first |
