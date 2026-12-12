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
| Ajax hook待解决问题总计 | A synchronous request is not strictly synchronous (`onreadystatechange` runs after the code that follows `send`) | done (fixed 2026-12-13) | Cause, found by test: the default mode handed the body to native code through `window.prompt`, and WebKit holds back the events of every XMLHttpRequest that exists while a prompt is open, so the callback ran late (order 2, 3, 1). Fix: the body of a synchronous request now goes in a header of a second synchronous request (`/CYLJSBridgeBodyCache`), which `CYLJSBridgeAjaxURLProtocol` answers itself; no prompt, so the order is 1, 2, 3. A body over 512 KB after encoding still uses `prompt` (late callback). `.ajaxHook` mode and the Android native module were already in order | `testSynchronousRequestOrderInTheDefaultMode`, `testSynchronousRequestEventsArriveOnceBeforeSendReturns`, `testSynchronousRequestWithALargeBodyKeepsItsBody`, `testAjaxHookSynchronousRequestOrder`, `testSynchronousRequestOrderInAPlainWebView` (control) |
| Ajax hook待解决问题总计 | A `Set-Cookie` that deletes a cookie in the web view is not mirrored in the app | done, opt-in | `CYLWebViewCookieManager.removesCookiesMissingInWebView` (default NO): when YES, cookies of the page's URL that the web view no longer has are removed from `NSHTTPCookieStorage`. Off by default because, with the Ajax hook on, cookies set by intercepted responses exist only in `NSHTTPCookieStorage` | `testCookiesMissingInWebViewAreRemovedWhenEnabled` |
| Ajax hook待解决问题总计 | A request `Cookie` header wins over the response's `Set-Cookie` of the same name | not changed | it is how HTTP works; the intercepted response's `Set-Cookie` is stored by `NSURLSession` in `NSHTTPCookieStorage` and used by the next request | none |
| WKWebView吐槽大会 | Duplicate cookies while syncing | done | the cookie script is no longer added again on every `loadRequest` (see [Issues.md](Issues.md)) | `testCookieScriptIsNotDuplicated` |
| WKWebView吐槽大会 | `NSURLProtocol` interception is global, pages that must not be hooked | answered | per web view switch, [FAQ: hook only some domains](FAQ.md#hook-only-some-domains--只-hook-部分域名) | none |
| WKWebView吐槽大会 | Binary upload by passing a disk path instead of base64 | out of scope | the note explains why it does not work (the page cannot read a native path); no change | none |
| 基于磁盘文件系统的 Cookie Hook 方案 | Sync cookies through `Cookies.binarycookies` and the private `_saveCookies` | out of scope | it exists for iOS 10 and earlier; the library now requires iOS 15, where `WKHTTPCookieStore` (public API) does both directions. No new private API was added | none |
| 基于磁盘文件系统的 Cookie Hook 方案 | Hook `document.cookie` set / get | already there | `CYLJSBridgeCookieHook.ts` with `enableCookieSetHook` / `enableCookieGetHook` | none |
| WK启动加速, 离屏幕预加载技术 | Faster first load | already there | `CYLWebViewPool` creates the next web view ahead of time and can preload a page (`webViewReuseLoadUrlStr`). Resource prefetch (`<link rel="prefetch">`) is a page-side technique, not a library feature | none |
| WKWebView 高度判断KVO法与JS脚本法对比 | Content height by KVO or by script | documented recipe | a technique for the hosting view controller, so no API was added; the recipe per platform is in [FAQ.md](FAQ.md#content-height--内容高度) (observe `scrollView.contentSize`; the script method is weak with iframes) | `testObservedContentHeightGrowsWithThePage` |
| Ajax hook待解决问题总计, WKWebView吐槽大会 | The Ajax body cache has no limit: a body whose request never reaches `URLProtocol` stays in memory | done | `CYLJSBridgeXMLBodyCacheRequest.maximumCachedBodyAge` (300 s) and `maximumCachedBodyCount` (256): older or extra bodies are dropped when the next body is cached; `cachedBodyCount` shows how many wait | `testBodyCacheDropsOldAndExtraBodies` |
| Ajax hook待解决问题总计 | A form in an iframe the page appended by script | tested | the bridge script runs in every frame, so the form is taken over there too | `testFormInAScriptAppendedIframeKeepsItsBody` |
| ajax hook 补充, WKWebView吐槽大会 | Pages that must not be hooked | tested | `enableAjaxHook = false` on the last engine that had it on unregisters `http` / `https`; WebKit then loads the pages itself | `testRequestsLeaveURLProtocolWhenTheHookIsSwitchedOff` |
| ajax hook 补充 | Offline packages and the browser cache | answered | a resource the browser still holds as fresh is never requested, so native code cannot serve the newer package: [FAQ.md](FAQ.md#offline-resources--离线资源) | none |
| ajax hook 补充 | Redirects in `WKURLSchemeHandler` need a private call | not used | the core intercepts with `NSURLProtocol`, not `WKURLSchemeHandler`; no private redirect call was added (private API stays behind an opt-in switch, [AGENTS.md](../AGENTS.md)) | none |
| ajax hook 补充 | Body size across the bridge | recorded | bodies cross the bridge as base64; the notes measured about 30 ms for 1 MB on an old phone and advise to keep bodies near 1 MB: [AjaxHook.md](AjaxHook.md#limits--限制) | none |
| 基于磁盘文件系统的 Cookie Hook 方案 | Session cookies must get a made-up expiry date to be synced, and be cleaned at exit | not needed | that was for the cookie file on disk; `WKHTTPCookieStore` hands session cookies over as they are | `testSessionCookieSetByThePageReachesTheAppStore` |
| sso问题 | Cookies of a single sign-on page | path matching tested; the note's failure not reproduced | The note compares two variants of an old implementation: cookies chosen by URL (the login failed) and all cookies (it worked). Reproducing it needs that login system. Tested here: `fixRequest` asks `HTTPCookieStorage` for the request URL, and a cookie for `/cas` and one for `/cas/` both go to `/cas/login`. HttpOnly cookies go into the request header and are never given to `document.cookie`. If a login fails with the hook on: [FAQ.md](FAQ.md#single-sign-on-pages--单点登录页面) | `testCookiesWithAndWithoutTrailingSlashPathAreSent` |
| 面试题4 | Cookie limits of WKWebView (hidden `Set-Cookie`, the observer fires for the first HTML request only) | recorded | the core does not use the observer; it copies the store when a response is decided and hooks `document.cookie`: [FAQ.md](FAQ.md#cookie-sync-limits--cookie-同步的限制) | none |
| 面试题5 | Read the user agent synchronously | answered | [FAQ.md](FAQ.md#user-agent--用户代理) | none |
| WKWebView分享QA环节问题收集 | White screen after the app comes back | iOS: checked, nothing to add; Android: done | iOS: WebKit loads the page again by itself when the navigation delegate does not implement `webViewWebContentProcessDidTerminate:`; a test kills the web content process and sees the page requested again through `CYLWebView`, so no switch was added. A delegate that implements the callback must reload by itself (the demo does). Android: `CYLWebViewClient.onRenderProcessGone` keeps the app alive and calls `CYLWebView.onRenderProcessGone` | `testKilledWebContentProcessReloadsThePage`; Android `aGoneRenderProcessIsHandledOnlyForTheLibrarysWebView` |
| WKWebView分享QA环节问题收集 | Many bridge methods; web views in list cells; screenshots from the page; another rendering engine | answered | [FAQ.md](FAQ.md#questions-from-the-talk--分享答疑); another rendering engine and server-side rendering are outside the library | none |
| 离屏幕预加载技术 | Web views created ahead of time on Android | done | `CYLWebViewPool` (Kotlin): `prepare`, `take`, `give`, `clear`; the logic is `CYLReusePool` | `CYLReusePoolTest` (7 tests) |
| 离屏幕预加载技术 | Resource prefetch needs one origin; preload by rule | answered | [FAQ.md](FAQ.md#prefetch--预取) | none |
| 知识点 | Three ways to switch to the main thread | already there | `CYLJS_SAFE_DISPATCH_ASYNC_MAIN` runs directly on the main thread and dispatches asynchronously otherwise | none |
| iOS内存管理, iOS面试题奇葩排行榜, WWDC2021, 字节跳动技术沙龙 | not about web views | out of scope | interview questions and slide collections | none |

## All platforms / 所有平台

- **[EN]** Added 2026-12-13 (task 17). One row per item, one column per package. "n/a" means the problem does not
  exist on that platform; the reason is in the cell. Flutter and React Native use the Android core on Android; their
  iOS sides are not written ([CrossPlatform.md](CrossPlatform.md)).
- **[CN]** 2026-12-13 新增（任务 17）。每个条目一行，每个包一列。“n/a” 表示该平台不存在此问题，原因写在单元格内。
  Flutter 与 React Native 在 Android 上使用 Android 内核；它们的 iOS 侧尚未编写。

| Item / 条目 | iOS | Android | HarmonyOS | Flutter | React Native | Mini Program |
|:---|:---|:---|:---|:---|:---|:---|
| Request body lost after interception (XHR, fetch, forms, iframes) | hook, done | n/a: WebView sends bodies itself; opt-in native `ajax` module | n/a: ArkWeb sends bodies itself; hook not ported | Android core | Android core | n/a: the page in `web-view` cannot be scripted |
| 307 / 308 keep the body | done | done in the native module (20 hops at most) | n/a | Android core | Android core | n/a |
| Synchronous requests | done: callback order kept in both modes (bodies over 512 KB: late callback in the default mode) | works in the native module (60 s at most) | sync calls through `onPrompt`; no request hook | Android core | Android core | n/a |
| Ajax body cache limit | done (age and count) | n/a: no body cache, the body travels with the bridge call | n/a | n/a | n/a | n/a |
| Pages that must not be hooked | per web view switch, tested | hook is off by default, per `CYLJSBridgeConfig` | hook not ported | per widget (`enableAjaxHook`) | one setting for the process (`CYLWebViewHost.config`) | n/a |
| Cookie sync between the page and the app | `WKHTTPCookieStore` copy and the `document.cookie` hook | n/a: `CookieManager` is one store; the native module writes to it and flushes | n/a: `WebCookieManager` is one store | Android core | Android core | n/a: cookies belong to WeChat |
| Session cookies | synced as they are, tested | one store | one store | Android core | Android core | n/a |
| Cookie that is deleted in the page | opt-in `removesCookiesMissingInWebView` | one store | one store | Android core | Android core | n/a |
| Single sign-on cookies (paths) | path matching tested; the note's failure not reproduced | `CookieManager` matches the path | ArkWeb matches the path | Android core | Android core | n/a |
| White screen (render process ended) | WebKit reloads by itself, tested with a killed process | `onRenderProcessGone` handled, listener on `CYLWebView` | TODO for that package: `onRenderExited` | Android core; the widget does not rebuild the view yet | Android core; the view manager does not rebuild the view yet | n/a: WeChat owns the process |
| Web view created ahead of time | `CYLWebViewPool` | `CYLWebViewPool`, 2026-12-13 | TODO for that package: `prepareForPageLoad` / `prefetchPage` | not wired: the platform view creates its own web view | not wired: the view manager creates its own web view | n/a |
| Content height | recipe in the FAQ, tested (`CYLWebViewControllerContentHeightTests`) | recipe in the FAQ, tested on a real WebView (`CYLWebViewContentHeightInstrumentedTest`) | recipe in the FAQ, API from the SDK, not run | height reported by the page through a module, not run | height reported by the page through a module, not run | n/a: `web-view` fills the page |
| User agent, read synchronously | answer in the FAQ | answer in the FAQ | answer in the FAQ | Android core | Android core | n/a: set by WeChat |
| Offline package and browser cache, prefetch | answers in the FAQ | the same advice; `shouldInterceptRequest` is the app's | the same advice; `onInterceptRequest` is the app's | Android core | Android core | n/a |
| One bridge script for all platforms | `TS/src` | generated by `scripts/sync-bridge-js.js` | generated | generated | generated | the page loads the script itself |
| Notes that are not about web views (main-thread switch, memory, interview questions, conference notes, slides, the index page) | nothing to add | nothing to add | nothing to add | nothing to add | nothing to add | nothing to add |

- **[EN]** Open after this pass: the HarmonyOS cells marked TODO (that package is another session's), rebuilding the
  view after a lost render process in the Flutter widget and the React Native view manager, and taking a pooled web
  view in those two packages; on iOS, cases of the Ajax hook note that are not replayed by
  `CYLWebViewControllerAjaxNoteCaseTests`: cross-origin and sandboxed iframes, file inputs, HttpOnly cookies; on
  Android, `CYLWebViewContainer` sets no
  `onRenderProcessGone` listener, so the screen stays blank after the render process is lost (the app keeps running:
  checked with `chrome://crash` on an emulator) until the host builds a new web view.
- **[CN]** 本轮之后仍未完成：标记为 TODO 的 HarmonyOS 单元格（该包由另一个会话负责）；Flutter widget 与 React Native
  view manager 在渲染进程丢失后重建视图；这两个包从复用池取 WebView；iOS 上 `CYLWebViewControllerAjaxNoteCaseTests` 未重放的 Ajax hook 笔记用例：跨域与 sandbox iframe、文件字段、HttpOnly cookie；Android 的 `CYLWebViewContainer` 未设置
  `onRenderProcessGone` 监听，渲染进程丢失后页面保持空白（应用继续运行：已在模拟器上用 `chrome://crash` 验证），需要宿主重建 WebView。
