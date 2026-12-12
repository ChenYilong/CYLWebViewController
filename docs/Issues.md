# Upstream issues / 上游 issue 处理表

- **[EN]** One row per open issue of [karosLi/KKJSBridge](https://github.com/karosLi/KKJSBridge/issues) saved in
  `issues/` (22 pages, 2026-12). Status: **fixed** (code change and a test), **hardened** (a likely cause fixed, the
  report itself not reproduced), **answered** (no defect; the answer is in [FAQ.md](FAQ.md)), **not reproduced**
  (needs more detail), **retested** (the live site was opened in the demo on the date given; what was and was not
  checked is in the row). Tests: `Tests/CYLWebViewControllerTests/CYLWebViewControllerIssueTests.swift`.
- **[CN]** 每个上游 issue 一行。状态：已修复（有代码与测试）、已加固（修了可能原因，未复现原问题）、已解答（见 FAQ）、未复现（需要更多信息）、已复测（在所列日期用示例 App 打开了线上网站，检查范围见该行）。

| # | Title (short) / 标题 | Status | Fix / Answer | Test |
|:---|:---|:---|:---|:---|
| [87](https://github.com/karosLi/KKJSBridge/issues/87) | iOS 18 cannot get `browsingContextController` | fixed | `NSURLProtocol+…WKWebView.swift`: look up `WKBrowsingContextController` by name, KVC as fallback | `testIssue87SchemeRegistrationClassIsFound`, `testRequestsPassThroughURLProtocol` (iOS 26 simulator) |
| [86](https://github.com/karosLi/KKJSBridge/issues/86) | Offline loading does not work after going offline | answered | [FAQ: offline resources](FAQ.md#offline-resources--离线资源) | none |
| [84](https://github.com/karosLi/KKJSBridge/issues/84) | Calendar JS call fails with CYLWebView (`EKSource`) | not reproduced | `EKSource` comes from EventKit permission or store state on the native side, not from the web view; no sample was given | none |
| [83](https://github.com/karosLi/KKJSBridge/issues/83) | news.qq.com does not open with the hook | retested 2026-12-12: opens | `https://news.qq.com` opens in the demo with the hook on (protocol mode, iOS 26.5 simulator, commit `0e31aa8`): [screenshot](https://raw.githubusercontent.com/ChenYilong/ChenYilong/master/CYLWebViewController/docs/assets/ios-26.5-iphone-17-pro-simulator-demo-issue83-news-qq-0e31aa8-20261212.png); the redirect fix of #66 removes one known cause of blank pages | manual, demo `-CYLDemoOpenURL` |
| [82](https://github.com/karosLi/KKJSBridge/issues/82) | Google reCAPTCHA fails to load | fixed | reproduced 2026-12-12 on `https://www.google.com/recaptcha/api2/demo`: with the hook on, tapping the checkbox gave "Invalid API parameter(s)" ([before](https://raw.githubusercontent.com/ChenYilong/ChenYilong/master/CYLWebViewController/docs/assets/ios-26.5-iphone-17-pro-simulator-demo-issue82-recaptcha-tapped-before-fix-0e31aa8-20261212.png)); without the hook it passed. Cause: a `Uint8Array` body was sent as text. `CYLJSBridgeAjaxProtocolHook.ts`, `CYLJSBridgeAjaxHook.ts`, `CYLJSBridgeSendBeaconHook.ts`: typed arrays and `DataView` are sent as bytes ([after](https://raw.githubusercontent.com/ChenYilong/ChenYilong/master/CYLWebViewController/docs/assets/ios-26.5-iphone-17-pro-simulator-demo-issue82-recaptcha-tapped-after-fix-94e38c2-20261212.png)). The enterprise endpoint of the report was not opened | `testIssue82TypedArrayBodyReachesTheServerAsBytes`, `testIssue82TypedArrayBodyIsSentByNativeCode` |
| [81](https://github.com/karosLi/KKJSBridge/issues/81) | `-[__NSArrayM bytes]` crash | fixed | `CYLJSBridgeAjaxBodyHelper.m`: arrays and numbers are serialized; base64 padding fixed | `testIssue81…`, `testUnpaddedBase64BlobIsDecoded` |
| [80](https://github.com/karosLi/KKJSBridge/issues/80) | WebSocket cannot be intercepted | answered | [FAQ: WebSocket](FAQ.md#websocket) | none |
| [79](https://github.com/karosLi/KKJSBridge/issues/79) | iframe request body is empty | hardened | callback ids are now unique per frame (`CYLJSBridge.ts`: a random prefix per frame plus a counter), so the main page and an iframe no longer consume each other's callbacks; no sample page was given | none |
| [78](https://github.com/karosLi/KKJSBridge/issues/78) | Reused web view: back goes to a blank page | fixed | `WKWebView+…Reusable.swift` + `CYLWebView.swift`: the pool's placeholder page is removed from the back list when the first new page commits | `testIssue78ReusedWebViewHasNoPlaceholderInBackList` |
| [77](https://github.com/karosLi/KKJSBridge/issues/77) | App Store review with Ajax hook + `NSURLProtocol` | answered | [FAQ: App Store review](FAQ.md#app-store-review--审核) | none |
| [75](https://github.com/karosLi/KKJSBridge/issues/75) | Crash in `cookiesForURL:` | fixed | `CYLJSBridgeModuleCookie.m`: the url is checked and percent-encoded; nil never reaches `cookiesForURL:` | `testIssue75CookieModuleSurvivesBadURLs` |
| [73](https://github.com/karosLi/KKJSBridge/issues/73) | Demo source code | answered | the demo is `CYLJSBridgeDemo/` in this repository | none |
| [71](https://github.com/karosLi/KKJSBridge/issues/71) | Wrong cookies after a 302 redirect | hardened | 302 responses inside the protocol now go back to the web view with their `Set-Cookie` saved (#66 fix); the cookie script is no longer added again on every `loadRequest` (duplicate cookies); the ad-tracker URL of the report was not retested | `testCookieScriptIsNotDuplicated`, `testIssue66Redirect302IsFollowedByTheWebView` (the `Set-Cookie` of the 302 is saved) |
| [70](https://github.com/karosLi/KKJSBridge/issues/70) | Baidu news videos do not load in the demo | retested 2026-12-12: pages open | with the hook on (protocol mode, iOS 26.5 simulator, commit `94e38c2`) `https://news.baidu.com` ([screenshot](https://raw.githubusercontent.com/ChenYilong/ChenYilong/master/CYLWebViewController/docs/assets/ios-26.5-iphone-17-pro-simulator-demo-issue70-baidu-news-0e31aa8-20261212.png)), `http://v.baidu.com/` and `https://haokan.baidu.com` ([screenshot](https://raw.githubusercontent.com/ChenYilong/ChenYilong/master/CYLWebViewController/docs/assets/ios-26.5-iphone-17-pro-simulator-demo-issue70-baidu-haokan-video-site-94e38c2-20261212.png)) open with their video lists. Not observed: a playing video (on haokan a tapped video opened the site's app download page; on `v.baidu.com` tapping a thumbnail did nothing, with and without the hook). The "视频" link of the news page gave a blank page with and without the hook | manual, demo `-CYLDemoOpenURL` |
| [69](https://github.com/karosLi/KKJSBridge/issues/69) | Offline package on a virtual domain | answered | [FAQ: offline resources](FAQ.md#offline-resources--离线资源) | none |
| [67](https://github.com/karosLi/KKJSBridge/issues/67) | `xhr.upload` progress events no longer fire | answered | known limit: the body is read in JS and sent in one piece; [FAQ: upload progress](FAQ.md#upload-progress--上传进度) | none |
| [66](https://github.com/karosLi/KKJSBridge/issues/66) | 302 redirect does not navigate | fixed | `CYLJSBridgeAjaxURLProtocol.swift`: 301/302/303 are reported with `wasRedirectedToRequest:`; 307/308 keep the body and are followed. Not covered: with `CYLJSBridgeConfig.ajaxDelegateManager` set, the external library follows redirects | `testIssue66Redirect302IsFollowedByTheWebView`, `testRedirect307KeepsTheBody` (local HTTP server, 2026-12-12) |
| [65](https://github.com/karosLi/KKJSBridge/issues/65) | Chinese query parameters break the request id | fixed | `CYLJSBridgeAjaxProtocolHook.ts`: use the anchor's serialized `href` | `testIssue65RequestIdIsAddedOnceToChineseQuery` |
| [64](https://github.com/karosLi/KKJSBridge/issues/64) | `window.prompt` sync call returns null in the first web view | fixed | `CYLWebView.m`: the sync call is handled before the "can show a panel" check, which refused every prompt while the holder view controller was being pushed (the first web view loads during the push) | `testIssue64SyncCallWorksDuringPush` |
| [60](https://github.com/karosLi/KKJSBridge/issues/60) | Intercept only some domains | answered | [FAQ: hook only some domains](FAQ.md#hook-only-some-domains--只-hook-部分域名) | none |
| [43](https://github.com/karosLi/KKJSBridge/issues/43) | `ajax async:false` | answered | synchronous text requests are supported since 1.3.2 (kept when upstream PR #72 was ported); [FAQ: sync calls](FAQ.md#synchronous-calls--同步调用) | none |
| [33](https://github.com/karosLi/KKJSBridge/issues/33) | Own `NSURLProtocol` with minimal changes | answered | [FAQ: own NSURLProtocol](FAQ.md#your-own-nsurlprotocol--自定义-nsurlprotocol) | none |

## Upstream pull requests / 上游 PR

| # | Title | Decision |
|:---|:---|:---|
| [72](https://github.com/karosLi/KKJSBridge/pull/72) | refactor + `sendBeacon` hook | ported: the `sendBeacon` hook (`CYLJSBridgeSendBeaconHook.ts`), `URLSearchParams` and `Document` bodies. Not ported: its `send` rewrite drops the synchronous `async:false` path (#43). Test: `testSendBeaconIsHooked` |

## Other defects found while reading the code / 阅读代码时发现的缺陷

| Defect | Fix |
|:---|:---|
| One `NSURLSession` per intercepted request was never invalidated (session and delegate leaked) | `finishTasksAndInvalidate` after the task is created |
| Base64 bodies whose length % 4 was 1 or 3 were padded to the wrong length | pad to a multiple of 4 |
| `syncAjaxCookie` added a new cookie script on every `loadRequest` | the previous script is removed first |
