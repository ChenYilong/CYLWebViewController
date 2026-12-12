# Enhancements from the owner's WKWebView notes / 来自 WKWebView 分享笔记的改进

- **[EN]** Source: `issues/enhancement/` (the owner's Notion export of the iTeaTime WKWebView talks; private, not in
  git, never rewritten). One row per to-fix or optimization item found there. Tests:
  `Tests/CYLWebViewControllerTests/CYLWebViewControllerIssueTests.swift`.
- **[CN]** 来源：`issues/enhancement/`（负责人的 Notion 导出，私有，不入库，不改写）。其中每个待修复或优化项一行。

| Note / 笔记 | Item / 条目 | Status | What was done / 处理 | Test |
|:---|:---|:---|:---|:---|
| Ajax hook待解决问题总计 | A form sent by `<input type="submit">` loses its body (only `form.submit()` was hooked) | done | `CYLJSBridgeAjaxProtocolHook.ts`: a `submit` listener on `window` (last in the bubble phase, so the page's listeners run first) takes over POST forms nobody prevented, adds the clicked button's name and value, and sends them through the hooked submit. GET forms and buttons with `formaction` / `formmethod` are left to the browser | `testSubmitButtonFormIsTakenOverByTheHook` |
| Ajax hook待解决问题总计 | 307 redirect must keep the body | done (upstream behaviour kept, now tested) | `CYLJSBridgeAjaxURLProtocol.swift`: 307 / 308 are followed inside the session, which sends the body again; 301 / 302 / 303 go back to the web view (issue #66) | `testRedirect307KeepsTheBody` (local HTTP server) |
| Ajax hook待解决问题总计 | An iframe appended by JS loses its POST body | already solved | marked solved in the note; the bridge script is injected into all frames, and callback ids are now unique per frame (issue #79) | none |
| Ajax hook待解决问题总计 | A synchronous request is not strictly synchronous (`onreadystatechange` runs after the code that follows `send`) | not solvable | the note's own conclusion: `window.prompt` blocks only the bridge call, not the page's network task. Recorded as a limit in [FAQ.md](FAQ.md#synchronous-calls--同步调用) | none |
| Ajax hook待解决问题总计 | A `Set-Cookie` that deletes a cookie in the web view is not mirrored in the app | done, opt-in | `CYLWebViewCookieManager.removesCookiesMissingInWebView` (default NO): when YES, cookies of the page's URL that the web view no longer has are removed from `NSHTTPCookieStorage`. Off by default because, with the Ajax hook on, cookies set by intercepted responses exist only in `NSHTTPCookieStorage` | `testCookiesMissingInWebViewAreRemovedWhenEnabled` |
| Ajax hook待解决问题总计 | A request `Cookie` header wins over the response's `Set-Cookie` of the same name | not changed | it is how HTTP works; the intercepted response's `Set-Cookie` is stored by `NSURLSession` in `NSHTTPCookieStorage` and used by the next request | none |
| WKWebView吐槽大会 | Duplicate cookies while syncing | done | the cookie script is no longer added again on every `loadRequest` (see [Issues.md](Issues.md)) | `testCookieScriptIsNotDuplicated` |
| WKWebView吐槽大会 | `NSURLProtocol` interception is global, pages that must not be hooked | answered | per web view switch, [FAQ: hook only some domains](FAQ.md#hook-only-some-domains--只-hook-部分域名) | none |
| WKWebView吐槽大会 | Binary upload by passing a disk path instead of base64 | out of scope | the note explains why it does not work (the page cannot read a native path); no change | none |
| 基于磁盘文件系统的 Cookie Hook 方案 | Sync cookies through `Cookies.binarycookies` and the private `_saveCookies` | out of scope | it exists for iOS 10 and earlier; the library now requires iOS 15, where `WKHTTPCookieStore` (public API) does both directions. No new private API was added | none |
| 基于磁盘文件系统的 Cookie Hook 方案 | Hook `document.cookie` set / get | already there | `CYLJSBridgeCookieHook.ts` with `enableCookieSetHook` / `enableCookieGetHook` | none |
| WK启动加速, 离屏幕预加载技术 | Faster first load | already there | `CYLWebViewPool` creates the next web view ahead of time and can preload a page (`webViewReuseLoadUrlStr`). Resource prefetch (`<link rel="prefetch">`) is a page-side technique, not a library feature | none |
| WKWebView 高度判断KVO法与JS脚本法对比 | Content height by KVO or by script | not a library feature | a technique for the hosting view controller; the note recommends KVO on `scrollView.contentSize` | none |
| 知识点 | Three ways to switch to the main thread | already there | `CYLJS_SAFE_DISPATCH_ASYNC_MAIN` runs directly on the main thread and dispatches asynchronously otherwise | none |
| iOS内存管理, iOS面试题奇葩排行榜, WWDC2021, 字节跳动技术沙龙 | not about web views | out of scope | interview questions and slide collections | none |
