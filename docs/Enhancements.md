# Enhancements from the owner's WKWebView notes / 来自 WKWebView 分享笔记的改进

- **[EN]** Source: `issues/enhancement/` (the owner's Notion export of the iTeaTime WKWebView talks; private, not in
  git, never rewritten). One row per to-fix or optimization item found there. Tests:
  `Tests/CYLWebViewControllerTests/CYLWebViewControllerIssueTests.swift`.
- **[CN]** 来源：`issues/enhancement/`（负责人的 Notion 导出，私有，不入库，不改写）。其中每个待修复或优化项一行。
- **[EN]** Attachments follow the Obsidian setting "attachments in a subfolder of the current folder", named `assets`: a
  page that has images sits in a folder of its own name (`<page>/<page>.md`) and links them as `assets/<file>`, the
  shortest relative path, so the README renders them anywhere. `WKWebView吐槽大会.md` moved into its own folder for that
  (its link in `技术分享.md` follows). Still missing from the export, so their links show no image: the ten images of
  `WKWebView吐槽大会/assets/` (`Untitled.png`, `Untitled 1.png` … `Untitled 9.png`) and `iOS内存管理/assets/Untitled.png`
  (it pointed at `字幕归档/assets/`, a page that is not in the export).
- **[CN]** 附件遵循 Obsidian 的“当前文件夹下的子文件夹”设置，名称为 `assets`：带图片的页面放在同名文件夹中
  （`<页面>/<页面>.md`），以 `assets/<文件名>` 引用，即最短相对路径，这样 README 在任何位置都能显示图片。为此
  `WKWebView吐槽大会.md` 移入了同名文件夹（`技术分享.md` 中的链接已同步）。导出中仍缺少的图片（链接不显示图片）：
  `WKWebView吐槽大会/assets/` 的十张图（`Untitled.png`、`Untitled 1.png` … `Untitled 9.png`）与
  `iOS内存管理/assets/Untitled.png`（原指向导出中没有的 `字幕归档/assets/`）。

| Note / 笔记 | Item / 条目 | Status | What was done / 处理 | Test |
|:---|:---|:---|:---|:---|
| Ajax hook待解决问题总计 | A form sent by `<input type="submit">` loses its body (only `form.submit()` was hooked) | done | `CYLJSBridgeAjaxProtocolHook.ts`: a `submit` listener on `window` (last in the bubble phase, so the page's listeners run first) takes over POST forms nobody prevented, adds the clicked button's name and value, and sends them through the hooked submit. GET forms and buttons with `formaction` / `formmethod` are left to the browser | `testSubmitButtonFormIsTakenOverByTheHook` |
| Ajax hook待解决问题总计 | 307 redirect must keep the body | done (upstream behaviour kept, now tested) Superseded 2026-12-17: the file `CYLJSBridgeAjaxURLProtocol.swift` was removed with the NSURLProtocol road (#25); the redirect chains of 301 / 302 / 303 / 307 / 308 are covered by `CYLWebViewControllerLoginRedirectTests` on the native road. | `CYLJSBridgeAjaxURLProtocol.swift`: 307 / 308 are followed inside the session, which sends the body again; 301 / 302 / 303 go back to the web view (issue #66) | `testRedirect307KeepsTheBody` (local HTTP server) |
| Ajax hook待解决问题总计 | An iframe appended by JS loses its POST body | already solved | marked solved in the note; the bridge script is injected into all frames, and callback ids are now unique per frame (issue #79) | none |
| Ajax hook待解决问题总计 | A synchronous request is not strictly synchronous (`onreadystatechange` runs after the code that follows `send`) | done (fixed 2026-12-13) Superseded 2026-12-17: the `prompt` hand-over and the second synchronous request no longer exist; the only hook sends synchronous requests natively (`testSynchronousRequestOrderInTheDefaultMode`, `testSynchronousRequestEventsArriveOnceBeforeSendReturns`). | Cause, found by test: the default mode handed the body to native code through `window.prompt`, and WebKit holds back the events of every XMLHttpRequest that exists while a prompt is open, so the callback ran late (order 2, 3, 1). Fix: the body of a synchronous request now goes in a header of a second synchronous request (`/CYLJSBridgeBodyCache`), which `CYLJSBridgeAjaxURLProtocol` answers itself; no prompt, so the order is 1, 2, 3. A body over 512 KB after encoding still uses `prompt` (late callback). `.ajaxHook` mode and the Android native module were already in order | `testSynchronousRequestOrderInTheDefaultMode`, `testSynchronousRequestEventsArriveOnceBeforeSendReturns`, `testSynchronousRequestWithALargeBodyKeepsItsBody`, `testAjaxHookSynchronousRequestOrder`, `testSynchronousRequestOrderInAPlainWebView` (control) |
| Ajax hook待解决问题总计 | A `Set-Cookie` that deletes a cookie in the web view is not mirrored in the app | done, opt-in | `CYLWebViewCookieManager.removesCookiesMissingInWebView` (default NO): when YES, cookies of the page's URL that the web view no longer has are removed from `NSHTTPCookieStorage`. Off by default because, with the Ajax hook on, cookies set by intercepted responses exist only in `NSHTTPCookieStorage` | `testCookiesMissingInWebViewAreRemovedWhenEnabled` |
| Ajax hook待解决问题总计 | A request `Cookie` header wins over the response's `Set-Cookie` of the same name | not changed | it is how HTTP works; the intercepted response's `Set-Cookie` is stored by `NSURLSession` in `NSHTTPCookieStorage` and used by the next request | none |
| WKWebView吐槽大会 | Duplicate cookies while syncing | done | the cookie script is no longer added again on every `loadRequest` (see [Issues.md](Issues.md)) | `testCookieScriptIsNotDuplicated` |
| WKWebView吐槽大会 | `NSURLProtocol` interception is global, pages that must not be hooked | done 2026-12-13 (one limit open) Superseded 2026-12-17: there is no process-wide registration any more; interception is per web view (see the FAQ). | The registration is for the whole process: a page without the hook lost its POST bodies while a hooked web view was alive (found by test). A `CYLWebView` whose hook is off now pauses the interception while it is in a window; `CYLJSBridgeConfig.pauseAjaxHookInterception()` / `resumeAjaxHookInterception()` do it for a plain `WKWebView`; the registration ends with the last hooked web view. Open: a hooked and an un-hooked web view on one screen. [FAQ](FAQ.md#hook-only-some-domains--只-hook-部分域名) | `testAPageThatIsNotHookedKeepsItsBodyWhileAHookedWebViewIsAlive`, `testAPlainWKWebViewKeepsItsBodyWhileTheInterceptionIsPaused` |
| WKWebView吐槽大会 | Binary upload by passing a disk path instead of base64 | out of scope | the note explains why it does not work (the page cannot read a native path); no change | none |
| 基于磁盘文件系统的 Cookie Hook 方案 | Sync cookies through `Cookies.binarycookies` and the private `_saveCookies` | out of scope | it exists for iOS 10 and earlier; the library now requires iOS 15, where `WKHTTPCookieStore` (public API) does both directions. No new private API was added | none |
| 基于磁盘文件系统的 Cookie Hook 方案 | Hook `document.cookie` set / get | already there | `CYLJSBridgeCookieHook.ts` with `enableCookieSetHook` / `enableCookieGetHook` | none |
| WK启动加速, 离屏幕预加载技术 | Faster first load | done (third pass, 2026-12-13: see "Third pass" below); before: web view made ahead of time, no measurement, no preload of a page | `CYLWebViewPool` creates the next web view ahead of time. It does not load a page in it (`webViewReuseLoadUrlStr` is loaded only when a web view goes back into the pool; an earlier version of this row said it preloads a page, which was wrong). Nothing measures the gain. The native "preloader page" of the note (a hidden web view that fills the HTTP cache) is not implemented. Resource prefetch (`<link rel="prefetch">`) is a page-side technique | `testFirstPageTimeWithAndWithoutThePool`, `testThePreloaderFillsTheCacheForTheFirstPage`, `testAPrerenderedPageIsHandedOutLoaded` |
| WKWebView 高度判断KVO法与JS脚本法对比 | Content height by KVO or by script | documented recipe | a technique for the hosting view controller, so no API was added; the recipe per platform is in [FAQ.md](FAQ.md#content-height--内容高度) (observe `scrollView.contentSize`; the script method is weak with iframes) | `testObservedContentHeightGrowsWithThePage` |
| Ajax hook待解决问题总计, WKWebView吐槽大会 | The Ajax body cache has no limit: a body whose request never reaches `URLProtocol` stays in memory | done Superseded 2026-12-17: the body cache was removed with the NSURLProtocol road (#25); nothing is left to bound. | `CYLJSBridgeXMLBodyCacheRequest.maximumCachedBodyAge` (300 s) and `maximumCachedBodyCount` (256): older or extra bodies are dropped when the next body is cached; `cachedBodyCount` shows how many wait | `testBodyCacheDropsOldAndExtraBodies` |
| Ajax hook待解决问题总计 | A form in an iframe the page appended by script | tested | the bridge script runs in every frame, so the form is taken over there too | `testFormInAScriptAppendedIframeKeepsItsBody` |
| ajax hook 补充, WKWebView吐槽大会 | The switch across pages and across web views | done 2026-12-13 | Found by test: a value of `enableAjaxHook` set after the first page was ready was lost on the next page (the page ran the user script of the old value), and removing one user script emptied the whole list (WebKit hands out its live array), so the bridge script was lost. Both fixed in `CYLJSBridgeConfig` / `CYLWebView` | `testTheSwitchTurnedOffHoldsOnTheNextPage`, `testTheSwitchTurnedOnAfterAPageHoldsOnTheNextPage`, `testTheBridgeSurvivesRepeatedLoadsWithTheHookOff`, `testRequestsLeaveURLProtocolWhenTheHookIsSwitchedOff` |
| ajax hook 补充 | Fallback plan 1: the page itself turns the hook off | done (third pass, 2026-12-13: see "Third pass" below); before: | `CYLJSBridgeConfig.enableAjaxHook(0)` called by the page changes the flag in the page only; the app keeps intercepting and the body is lost | `testThePageTurnsTheHookOffAndKeepsItsBody` (passes; no longer an expected failure), `testAPageCannotTurnOnAHookTheAppHasOff` |
| ajax hook 补充 | Request flow: `fetch`, the request id never reaches the server, many requests at once, a synchronous GET while the page is parsed | tested 2026-12-13 | no code change was needed | `testFetchPostBodyReachesTheServer`, `testTheRequestIdNeverReachesTheServer`, `testManyRequestsAtOnceEachKeepTheirOwnBody`, `testASynchronousGetWhileThePageIsParsedAnswersInPlace` |
| ajax hook 补充 | Not implemented: white / black lists by URL for the hooks, a switch that turns the cookie reading of proxied requests off, a notification entry, exception reporting and event tracking, the app's network library on Android, a body size limit with reporting, a console-debugging note, remote delivery of the script | done (third pass, 2026-12-13: see "Third pass" below), except remote delivery of the script (not built: the script is part of the package; lists and switches can come from the app's server) | the note describes them as the production design; the core has one switch per web view and the pause calls, nothing else. Before: cross-origin POST with a preflight was not tested | see "Third pass" |
| ajax hook 补充, 吐槽大会 | `document.cookie` hook driven from a page; default path of a cookie | done 2026-12-13 | a cookie set without a path got "/" in the app and the page's directory in WebKit: two cookies of one name after the next copy. The module now uses the directory (RFC 6265 5.1.4). Open: inside an iframe the top page's address is used; frames outside `allowedOriginRules` are not tested | `testCookieSetByThePageReachesTheAppStoreThroughTheHook`, `testCookieSetByTheAppIsReadByThePageThroughTheHook`, `testCookieSetInASubdirectoryGetsThatDirectoryAsItsPath` |
| ajax hook 补充 | Offline packages and the browser cache | answered | a resource the browser still holds as fresh is never requested, so native code cannot serve the newer package: [FAQ.md](FAQ.md#offline-resources--离线资源) | none |
| ajax hook 补充 | Redirects in `WKURLSchemeHandler` need a private call | not used Superseded 2026-12-17: offline packages are now `CYLOfflinePackage`, a `WKURLSchemeHandler` on its own scheme (CHANGELOG, #25); the redirect statement above is about the removed road. | the core intercepts with `NSURLProtocol`, not `WKURLSchemeHandler`; no private redirect call was added (private API stays behind an opt-in switch, [AGENTS.md](../AGENTS.md)) | none |
| ajax hook 补充 | Body size across the bridge | recorded | bodies cross the bridge as base64; the notes measured about 30 ms for 1 MB on an old phone and advise to keep bodies near 1 MB: [AjaxHook.md](AjaxHook.md#limits--限制) | none |
| 基于磁盘文件系统的 Cookie Hook 方案 | Session cookies must get a made-up expiry date to be synced, and be cleaned at exit | not needed | that was for the cookie file on disk; `WKHTTPCookieStore` hands session cookies over as they are | `testSessionCookieSetByThePageReachesTheAppStore` |
| sso问题 | Cookies of a single sign-on page | replayed and fixed 2026-12-13 | A login chain over two hosts is replayed against the local server in both hook modes for 301 / 302 / 303 / 307 / 308. Two defects found and fixed: the `Cookie` header of the first URL stayed on the redirected request (a cookie of the identity provider went to the app's site; the hop after a redirect missed the cookies the redirect set), and in the `.ajaxHook` mode cookies of a native XMLHttpRequest did not reach the web view's store. Also: when the hook is switched off, the app's cookies are copied to the web view's store. Open: `Secure` cookies over https; the note's exact failing variant cannot be replayed without that login system. [FAQ](FAQ.md#single-sign-on-pages--单点登录页面) | `CYLWebViewControllerLoginRedirectTests` (7), `CYLWebViewControllerLoginRedirectAjaxHookModeTests` (7), `testCookiesWithAndWithoutTrailingSlashPathAreSent` |
| 面试题4 | Cookie limits of WKWebView (hidden `Set-Cookie`, the observer fires for the first HTML request only, "a callback may never come", "the copy fails in 10 %") | recorded; the copy now completes once with a timeout (third pass, 2026-12-13: see "Third pass" below); the observer claim stays the note's (the core does not use the observer) | the core does not use the observer; it copies the store when a navigation response is decided (not awaited) and hooks `document.cookie`: [FAQ.md](FAQ.md#cookie-sync-limits--cookie-同步的限制). The observer claim is the note's and is not tested. `copyNSHTTPCookieStorageToWKHTTPCookieStore` waits for every `setCookie` completion without a timeout | cookie hook tests above; `testCookieCopyCompletionIsCalledOnceEvenWithoutAnAnswer` |
| 面试题5 | Read the user agent synchronously | answered; fixed (third pass, 2026-12-13: see "Third pass" below) | [FAQ.md](FAQ.md#user-agent--用户代理). Before: `cylConfigCustomUA(.append)` reads the default value through a private selector without an opt-in switch, and registers only the custom text when that selector is missing | `testCustomUserAgentWithAndWithoutThePrivateAPI` |
| WKWebView分享QA环节问题收集 | White screen after the app comes back | iOS: tested for a killed process (with and without a delegate that handles it); Android: done 2026-12-13; the background case replayed with a hidden web view (third pass, 2026-12-13: see "Third pass" below) | iOS: WebKit loads the page again by itself when the navigation delegate does not implement `webViewWebContentProcessDidTerminate:`; a delegate that implements it is called once and reloads. Android: `CYLWebViewContainer` now destroys the dead web view, makes a new one and loads the address that was shown; `CYLWebViewPool` drops dead web views (`CYLWebView.isRenderProcessGone`). [FAQ](FAQ.md#white-screen--白屏) | `testKilledWebContentProcessReloadsThePage`, `testADelegateThatHandlesTheEndOfTheProcessIsCalledOnce`; Android (emulator): `theContainerShowsThePageAgainAfterTheRenderProcessIsGone`, `aWebViewWhoseRenderProcessIsGoneIsNotUsedAgain` |
| WKWebView分享QA环节问题收集 | Many bridge methods; web views in list cells; screenshots from the page; another rendering engine | answered; list cells tested 2026-12-13 | [FAQ.md](FAQ.md#questions-from-the-talk--分享答疑). A web view taken again from the pool has no page, history, `sessionStorage` or modules of the last user (Android did not clear `sessionStorage`: fixed). The note's answer for screenshots is a local server; the FAQ advises a bridge module instead. Another rendering engine and server-side rendering are outside the library | `testAWebViewTakenAgainFromThePoolIsClean`; Android (emulator): `aWebViewGivenBackComesOutClean` |
| 离屏幕预加载技术 | Web views created ahead of time on Android | done | `CYLWebViewPool` (Kotlin): `prepare`, `take`, `give`, `clear`; the logic is `CYLReusePool` | `CYLReusePoolTest` (8 pool tests), `CYLWebViewPoolInstrumentedTest` (3, emulator) |
| 离屏幕预加载技术 | Resource prefetch needs one origin; preload by rule | measured (third pass, 2026-12-13: see "Third pass" below) | [FAQ.md](FAQ.md#prefetch--预取). Whether this WebKit honours `rel="prefetch"`, and the same-origin rule, are the note's statements; before: no test checked them | `testWhatWebKitDoesWithPrefetchAndPreloadLinks`, `testNoCacheResourcesAreRequestedEveryTimeAndCachedOnesAreNot` |
| 知识点 | Three ways to switch to the main thread | in use, partly tested | "run now on main, else async": `CYLJSBridgeJSExecutor` (inline; the Swift helper `cylSafeDispatchAsyncMain` has no caller). "Always async": the cookie module. "Sync when off main": `CYLJSBridgeStreamingMultipartFormData` uses `DispatchQueue.main.sync` off the main thread, the form the executor warns against: removed (third pass, 2026-12-13: see "Third pass" below) | `testIssue75CookieModuleSurvivesBadURLs` (async path) |
| iOS内存管理, iOS面试题奇葩排行榜, 面试题2, 面试题3, WWDC2021, 字节跳动技术沙龙 | Items found when the notes were read again (2026-12-13): the memory article has a WKWebView white-screen section (covered by the white-screen row); a retain-cycle check of the web view and engine; a screenshot of the WebKit media-permission enum; "web view debugging", packet capture and HTTPDNS; threading risks (`ajaxDelegateManager` is an unprotected global, the engine can be released on a module queue, `CYLJSBridgeSafeDictionary` hands out a live enumerator) | done (third pass, 2026-12-13: see "Third pass" below) | Release: a web view with its engine, a module call and the hook on is released. Media permission: the host sets its own `uiDelegate` (not tested). Web view debugging (`isInspectable`), packet capture and HTTPDNS through `ajaxDelegateManager`: no document and no test yet. The three threading risks are read from code, not reproduced | `testAWebViewAndItsEngineAreReleased` |

## All platforms / 所有平台

- **[EN]** Added 2026-12-13 (task 17). One row per item, one column per package. "n/a" means the problem does not
  exist on that platform; the reason is in the cell. Flutter and React Native use the Android core on Android; their
  iOS sides are not written ([CrossPlatform.md](CrossPlatform.md)).
- **[CN]** 2026-12-13 新增（任务 17）。每个条目一行，每个包一列。“n/a” 表示该平台不存在此问题，原因写在单元格内。
  Flutter 与 React Native 在 Android 上使用 Android 内核；它们的 iOS 侧尚未编写。

| Item / 条目 | iOS | Android | HarmonyOS | Flutter | React Native | Mini Program |
|:---|:---|:---|:---|:---|:---|:---|
| Request body lost after interception (XHR, fetch, forms, iframes) | hook, done | n/a: WebView sends bodies itself; opt-in native `ajax` module | n/a: ArkWeb sends bodies itself; opt-in native `ajax` module | Android core | Android core | n/a: the page in `web-view` cannot be scripted |
| 307 / 308 keep the body | done | done in the native module (20 hops at most) | n/a | Android core | Android core | n/a |
| Synchronous requests | done: callback order kept in both modes (bodies over 512 KB: late callback in the default mode) | works in the native module (60 s at most) | sync calls through `onPrompt`; with the hook on, a synchronous `XMLHttpRequest` ends with an error | Android core | Android core | n/a |
| Ajax body cache limit | done (age and count) | n/a: no body cache, the body travels with the bridge call | n/a | n/a | n/a | n/a |
| Pages that must not be hooked | per web view switch; page-side switch; white / black lists of pages; pause while an un-hooked web view is shown; all tested | hook is off by default; `CYLJSBridgeEngine.isAjaxHookEnabled` changes it at run time (from the next page), tested; white / black lists of pages, decided per frame | hook is off by default (`enableAjaxHook`, read when the engine is created); white / black lists of pages, decided per frame | per widget (`enableAjaxHook`) | one setting for the process (`CYLWebViewHost.config`) | n/a |
| Cookie sync between the page and the app | `WKHTTPCookieStore` copy and the `document.cookie` hook | n/a: `CookieManager` is one store; the native module writes to it and flushes | n/a: `WebCookieManager` is one store | Android core | Android core | n/a: cookies belong to WeChat |
| Session cookies | synced as they are, tested | one store | one store | Android core | Android core | n/a |
| Cookie that is deleted in the page | opt-in `removesCookiesMissingInWebView` | one store | one store | Android core | Android core | n/a |
| Single sign-on cookies (redirect chain, paths, HttpOnly) | replayed in both modes, two defects fixed | native module stores and reads `CookieManager` at every hop (unit test with a fake store; a chain over two hosts on a real WebView, tested 2026-12-13) | ArkWeb sends cookies itself; no cookie code in the package; one store for page and server, run on the emulator | Android core | Android core | n/a |
| White screen (render process ended) | WebKit reloads by itself; a delegate that handles it is called once; both tested with a killed process | `CYLWebViewContainer` makes a new web view and loads the page again; the pool drops dead web views; tested on an emulator | `CYLWebView` handles `onRenderExited`: it loads the address of the page again (`loadUrl`, so a form POST is not sent again; Retry on the error page does the same); a second loss within 10 seconds goes to `onPageLoadFailed` (the error page of `CYLWebViewContainer`); callback `onRenderProcessGone`; not run on an emulator or a device | Android core; modules are put on the new web view again (fixed and run 2026-12-13) | Android core; the same (fixed and run 2026-12-13) | n/a: WeChat owns the process |
| Web view created ahead of time; clean on reuse | `CYLWebViewPool`, reuse tested; `CYLWebViewPreloader` (preload, prerender), tested | `CYLWebViewPool`, reuse tested on an emulator; `CYLWebViewPreloader.preload`, tested over two processes; `prerender`, tested | preloading only: `CYLWebViewPreloader` (`prepareForPageLoad`, `prefetchPage`), compiled, not run; no pool of web views | `useWebViewPool`; prerender: `CYLWebViewPreloader.prerender`, `usePrerenderedPage` (run 2026-12-13) | `CYLWebViewHost.usesWebViewPool`; prerender: `usesPrerenderedPages` (run 2026-12-13) | n/a |
| Content height | recipe in the FAQ, tested (`CYLWebViewControllerContentHeightTests`) | recipe in the FAQ, tested on a real WebView (`CYLWebViewContentHeightInstrumentedTest`) | recipe in the FAQ; run on the emulator: 3000 for a page 3000 px high, 1811 for a short page (not its content height) | height reported by the page through a module; run on an emulator (3000, then 4500 after the page grew) | height reported by the page through a module; run on an emulator (3000, then 4500) | n/a: `web-view` fills the page |
| User agent, read synchronously | answer in the FAQ | answer in the FAQ | answer in the FAQ | Android core | Android core | n/a: set by WeChat |
| Offline package and browser cache, prefetch | answers in the FAQ | the same advice; `shouldInterceptRequest` is the app's | the same advice; `onInterceptRequest` is the app's | Android core | Android core | n/a |
| One bridge script for all platforms | `TS/src` | generated by `scripts/sync-bridge-js.js` | generated | generated | generated | the page loads the script itself |
| Notes that are mostly not about web views (main-thread switch, memory, interview questions, conference notes, slides, the index page) | release tested; debugging, HTTPDNS, media permission and threading risks done (third pass) | main-thread switch in use (`CYLJSBridgeEngine.kt`) | nothing found | nothing found | nothing found | nothing found |

### Fourth pass / 第四轮 (2026-12-17, task 30)

- **[EN]** Owner prompt: update the TODO markers of `issues/enhancement`, compare with the current implementation, score
  them against the earlier TODOs, and judge whether a TODO can be removed. Result: **no TODO marker can be removed.**
  Every open step is a HarmonyOS step (the package is unchanged since the third pass, grep finds no `onRenderExited`,
  `saveCookieAsync`, `prefetchPage`, `prepareForPageLoad`), a video that nobody could watch, or the original login
  system of the sso note. **New finding:** 16 "done" rows cited code that #25 removed (`CYLJSBridgeAjaxURLProtocol`, the
  body cache, the pause API, `syncsCookiesForInterceptedRequests`, `ajaxHookMode`) and five tests that no longer exist
  (`testAPlainWKWebViewKeepsItsBodyWhileTheInterceptionIsPaused`, `testBodyCacheDropsOldAndExtraBodies`,
  `testRequestsLeaveURLProtocolWhenTheHookIsSwitchedOff`, `testRequestsPassThroughURLProtocol`,
  `testTheCookieStepOfInterceptedRequestsCanBeSwitchedOff`). Each such row now says what replaced it or that it is
  superseded; their status stays `done` (the behaviour is covered on the native road, see the table of
  [AjaxHook.md](AjaxHook.md) "Behaviours of the old protocol road"). Of the 101 test names the notes cite, the other 96 were searched in
  the test targets: all present. Evidence was checked by search and by the full iOS CI run of `fb41298`; the tests were not run again.
- **[CN]** 负责人要求：更新 `issues/enhancement` 的 TODO 标记，对照当前实现、按原 TODO 打分，并判断能否移除。结果：
  **没有任何 TODO 标记可以移除。** 所有未完成步骤都是 HarmonyOS 步骤（该包自第三轮起没有改动，grep 找不到
  `onRenderExited`、`saveCookieAsync`、`prefetchPage`、`prepareForPageLoad`）、无法观看的视频，或 sso 笔记所需的原登录系统。
  **新发现：** 16 行“done”引用了 #25 已移除的代码（`CYLJSBridgeAjaxURLProtocol`、body 缓存、暂停 API、
  `syncsCookiesForInterceptedRequests`、`ajaxHookMode`）和 5 个已不存在的测试；这些行现在都写明了替代方式或“已被取代”，
  状态保持 `done`（行为已由原生方案覆盖，见 [AjaxHook.md](AjaxHook.md) 的“旧协议方案的行为在原生方案上的对应”）。笔记共引用 101 个测试名，其余 96 个已在测试目标中搜索，均存在。
  证据靠搜索与 `fb41298` 的完整 iOS CI 运行核对；没有重新运行测试。

| Note / 笔记 | Steps done / 完成 | Score / 分数 | TODO removable? / 可移除 TODO？ | Why not / 原因 |
|:---|:---:|---:|:---|:---|
| Ajax hook待解决问题总计 | 16 of 16 | 100 | already DONE / 已是 DONE | evidence re-checked; rows annotated where they cited removed code / 已复核，引用已移除代码的行已加注 |
| sso问题 | 15 of 17 | 88 | No / 否 | step 17: the original login system is not available (cannot replay); step 12 waits for it |
| WKWebView 高度判断KVO法与JS脚本法对比 | 10 of 12 | 83 | No / 否 | step 12: HarmonyOS `FIT_CONTENT` not run (package unchanged) |
| WKWebView分享QA环节问题收集 | 13 of 15 | 87 | No / 否 | step 15: HarmonyOS has no `onRenderExited` (2026-12-24: handled in `CYLWebView`, not run; not scored again) |
| WKWebView吐槽大会 | 15 of 15 | 100 | already DONE / 已是 DONE | evidence re-checked; rows annotated where they cited removed code / 已复核，引用已移除代码的行已加注 |
| WKWebView适配-基于磁盘文件系统的  Cookie Hook  方案@iTeaTime | 12 of 14 | 86 | No / 否 | step 14: HarmonyOS has no `saveCookieAsync` |
| WK启动加速 | 8 of 10 | 80 | No / 否 | step 5: HarmonyOS has no pool, preconnect or prefetch (2026-12-24: preconnect and prefetch are written in `CYLWebViewPreloader`, not run; no pool; not scored again) |
| WWDC2021 吃饭、睡觉和敲代码 | 10 of 10 | 100 | already DONE / 已是 DONE | evidence re-checked; rows annotated where they cited removed code / 已复核，引用已移除代码的行已加注 |
| ajax hook 补充 | 29 of 29 | 100 | already DONE / 已是 DONE | evidence re-checked; rows annotated where they cited removed code / 已复核，引用已移除代码的行已加注 |
| iOS内存管理 | 7 of 10 | 70 | No / 否 | step 3: video not watched, images missing; step 5: HarmonyOS `onRenderExited` (2026-12-24: handled in `CYLWebView`, not run; not scored again) |
| iOS面试题奇葩排行榜 | 10 of 10 | 100 | already DONE / 已是 DONE | evidence re-checked; rows annotated where they cited removed code / 已复核，引用已移除代码的行已加注 |
| 技术分享-面试题3 | 10 of 10 | 100 | already DONE / 已是 DONE | evidence re-checked; rows annotated where they cited removed code / 已复核，引用已移除代码的行已加注 |
| 技术分享-面试题4 | 13 of 15 | 87 | No / 否 | step 15: HarmonyOS `saveCookieAsync` |
| 技术分享-面试题5 | 12 of 12 | 100 | already DONE / 已是 DONE | evidence re-checked; rows annotated where they cited removed code / 已复核，引用已移除代码的行已加注 |
| 知识分享-面试题2 | 10 of 10 | 100 | already DONE / 已是 DONE | evidence re-checked; rows annotated where they cited removed code / 已复核，引用已移除代码的行已加注 |
| 「字节跳动技术沙龙」第三期讲师PPT汇总 | 9 of 11 | 82 | No / 否 | step 11: the 3 h 54 min video not watched |
| 技术分享 | 9 of 10 | 90 | No / 否 | index note: closes when its sub-notes close / 索引笔记，子笔记关闭后才能关闭 |
| 知识点 | 10 of 10 | 100 | already DONE / 已是 DONE | evidence re-checked; rows annotated where they cited removed code / 已复核，引用已移除代码的行已加注 |
| 离屏幕预加载技术 | 15 of 17 | 88 | No / 否 | step 17: HarmonyOS has no `prepareForPageLoad` / `prefetchPage` (2026-12-24: both are written in `CYLWebViewPreloader`, not run; not scored again) |

### Third pass / 第三轮 (2026-12-13, task 21)

- **[EN]** Every iOS item of the "open after the second pass" list below, what was done, and the test that ran
  (`CYLWebViewControllerSecondPassTests`, iOS 26.5 simulator). Private WebKit API is now behind switches that are off
  by default.
- **[CN]** 下方“第二轮之后仍未完成”列表中的每个 iOS 条目、处理方式与实际运行过的测试（`CYLWebViewControllerSecondPassTests`，
  iOS 26.5 模拟器）。WebKit 私有 API 现在都在默认关闭的开关之后。

| Item / 条目 | What was done / 处理 | Test |
|:---|:---|:---|
| A page turns the hook off by itself / 页面自己关闭 hook | `enableAjaxHook(0)` called by the page is sent to the app (`ajax.setAjaxHookEnabled`); the app turns the page flag off, waits until the bodies already cached are used (2 s at most), then stops intercepting this web view. A page cannot turn on a hook the app has off | `testThePageTurnsTheHookOffAndKeepsItsBody`, `testAPageCannotTurnOnAHookTheAppHasOff` |
| White / black lists of pages, cookie black list / 页面黑白名单、cookie 黑名单 | `CYLJSBridgeConfig.ajaxHookIncludedPageRules`, `ajaxHookExcludedPageRules`, `cookieHookExcludedPageRules` (origin rules, changeable at run time, checked for every main-frame navigation) | `testAPageOnTheBlackListIsNotHooked`, `testOnlyPagesOnTheWhiteListAreHooked`, `testAPageOnTheCookieBlackListDoesNotReachTheAppStore` |
| Reporting, body size limit with reporting / 上报、body 大小上报 | `CYLJSBridgeConfig.ajaxHookEventHandler` with `CYLJSBridgeAjaxHookEvent` (body missing, body dropped, body over `ajaxHookBodySizeReportThreshold`, request failed, page switched the hook) | `testTheHookReportsItsEvents` |
| Switch for the cookie step of intercepted requests / 被拦截请求 cookie 步骤的开关 | `CYLJSBridgeConfig.syncsCookiesForInterceptedRequests` (default on; covers requests with a request id) | `testTheCookieStepOfInterceptedRequestsCanBeSwitchedOff` |
| The app's network library / App 的网络库 | `ajaxDelegateManager` (now read and written under a lock); `sessionConfigurationHandler` puts another stack (for example Cronet) under the built-in session and keeps its redirect handling (2026-12-14) | `testTheNetworkLibraryDelegateSendsTheRequest`, `testTheSessionConfigurationHandlerCustomizesTheSharedSession` |
| Cross-origin POST, preflight, iframes, file fields / 跨域 POST、预检、iframe、文件字段 | Defect found and fixed: a preflight (OPTIONS with `Access-Control-Request-Method`) carries the request id of the real request and took its body away. It now sends no body and leaves the cache alone | `testCrossOriginPostWithAPreflightKeepsItsBody`, `testCrossOriginSimplePostKeepsItsBody`, `testXHRInACrossOriginAndInASandboxedIframeKeepsItsBody`, `testAFileInFormDataReachesTheServer` |
| Synchronous body over 512 KB / 超过 512 KB 的同步请求 body | The body goes in parts (64 at most) through the carrier request; no `prompt`, so the callback order holds | `testSynchronousRequestOver512KBKeepsItsOrderAndBody` |
| Many requests at once / 大量并发请求 | Defect found and fixed: one `URLSession` per request allowed 40 connections to one host at once. One shared session with `maximumConnectionsPerHost` (6) | `testFortyRequestsAtOnceStayWithinTheConnectionLimitOfWebKit` |
| `Secure` cookies, two cookies of one name / `Secure` cookie、同名 cookie | The request header carries each name once; a `Secure` cookie is not sent over http. A real TLS login is not replayed (needs a certificate the simulator trusts): the FAQ says so | `testSecureCookieAndTwoCookiesOfOneNameInTheRequestHeader` |
| A cookie set inside an iframe / iframe 内设置的 cookie | Defect fixed: the cookie module used the top page's address; the engine now passes the frame's address | `testACookieSetInsideAnIframeBelongsToTheIframe` |
| Cookie copy that never completes / cookie 复制不回调 | `cookieCopyTimeout` (5 s); the completion runs once | `testCookieCopyCompletionIsCalledOnceEvenWithoutAnAnswer` |
| Pool timing, preloader, prerender / 复用池耗时、预加载、预渲染 | New `CYLWebViewPreloader` (`preload`: a hidden web view fills the HTTP cache; `prerender` / `takePrerenderedWebView`). Measured: first page 431–462 ms with a new web view, 21–25 ms from the pool | `testFirstPageTimeWithAndWithoutThePool`, `testThePreloaderFillsTheCacheForTheFirstPage`, `testAPrerenderedPageIsHandedOutLoaded` |
| Prefetch, browser cache / 预取、浏览器缓存 | Measured on WebKit of iOS 26.5: `rel="prefetch"` sends no request, `rel="preload"` sends one; a fresh cached resource is not requested again, `no-cache` is | `testWhatWebKitDoesWithPrefetchAndPreloadLinks`, `testNoCacheResourcesAreRequestedEveryTimeAndCachedOnesAreNot` |
| White screen in the background / 后台白屏 | `CYLWebView` implements `webViewWebContentProcessDidTerminate`: marks the web view invalid, forwards to the app's delegate, else reloads; the pool never hands out an invalid web view | `testAHiddenWebViewWhoseProcessEndedShowsItsPageAgain`, `testAWebViewWhoseProcessEndedIsNotHandedOutByThePool`, `testMemoryWarningEmptiesThePoolAndAReleasedPoolDoesNotListen` |
| Private selectors without a switch / 未加开关的私有 selector | `WKWebView.cylAllowsPrivateWebKitAPI` (default off) guards `_userAgent`, `_removeAllItems`, `_clear`. Off: a web view that has shown a page is not reused, and the user agent is read with `navigator.userAgent` | `testWithoutThePrivateAPIAUsedWebViewIsNotHandedOutAgain`, `testCustomUserAgentWithAndWithoutThePrivateAPI` |
| Threading risks / 线程风险 | `DispatchQueue.main.sync` removed from the multipart builder; `CYLJSBridgeSafeDictionary` enumerates a copy of its keys; the engine removes its handler on the main thread; the pool calls web views outside its lock | `testMultipartBodyIsReadWhileTheMainThreadWaits`, `testSafeDictionaryIsEnumeratedWhileItIsWritten`, `testAnEngineReleasedOnABackgroundThreadCleansUpOnTheMainThread`, `testThePoolDoesNotHoldItsLockWhileItCallsAWebView` |
| Media permission, debugging, console / 媒体权限、调试、console | `CYLWebView.mediaCapturePermissionHandler`; FAQ sections for web view debugging, packet capture, HTTPDNS; `console` is not hooked | `testThePermissionHandlerDecidesAMediaCaptureRequest`, `testConsoleIsNotHooked` |

- **[EN]** Android, Flutter and React Native in the third pass (API 35 emulator, WebView 124): 34 instrumented
  cases on `4badc01` (30 run, 4 are the two-process phases run by `scripts/android-cookie-restart-test.sh`; 28 before the
  Flutter / React Native prerender work and the pool refill), 63 JVM tests.
- **[CN]** 第三轮中的 Android、Flutter 与 React Native（API 35 模拟器，WebView 124）：`4badc01` 上 34 项仪器测试（运行 30 项，另外 4 项是由
  `scripts/android-cookie-restart-test.sh` 运行的跨进程阶段；接入 Flutter / React Native 预渲染与复用池自行补充之前为 28 项），63 项 JVM 测试。

| Item / 条目 | What was done / 处理 | Test |
|:---|:---|:---|
| Redirect chain over two hosts on a real WebView / 真实 WebView 上跨两个主机的重定向链 | no core change; needs `withCredentials = true` | `aRedirectChainOverTwoHostsSendsAndStoresTheCookiesOfEachHop` |
| `flush()` across a restart / 重启后的 `flush()` | no core change; the process is killed, a new one reads the cookie (a device reboot was not tried) | `CYLWebViewCookieRestartInstrumentedTest` through `scripts/android-cookie-restart-test.sh` |
| The `ajax` module driven from a page; run-time switch / 页面驱动 `ajax` 模块；运行期开关 | `CYLJSBridgeEngine.isAjaxHookEnabled` | `aPagesPostFetchAndSynchronousRequestAreSentByNativeCode`, `theAjaxHookIsTurnedOnAndOffWhileTheAppRuns`, `aPooledWebViewGetsThePoolsAjaxHookSettingBack` |
| Camera and microphone / 摄像头与麦克风 | refused by default; `onPermissionRequest` hook (the grant path was not run) | `aPageThatAsksForTheMicrophoneIsRefusedByDefault` |
| Pool timing / 复用池耗时 | first web view of a process 210–302 ms, later 11–25 ms, a prepared one 0–1 ms | `takingAPreparedWebViewIsNotSlowerThanMakingOne` |
| Main-thread switch / 切回主线程 | no change | `workFromAnotherThreadRunsOnTheMainThreadAndWorkOnTheMainThreadRunsAtOnce` |
| HTTPDNS entry point / HTTPDNS 接入点 | `CYLJSBridgeAjaxConnectionFactory` (https to an IP address is the app's work, not tested) | `theConnectionFactoryOpensEveryHopAndCookiesKeepThePageUrl`, `withoutAConnectionFactoryAnUnknownHostFails` |
| Pooled container, preloader / 使用复用池的容器、预加载 | `CYLWebViewContainer.usesWebViewPool` (since the review of 2026-12-12 the core refills the pool by itself, `CYLWebViewPool.refillsWhenIdle`, default true: the examples call no `prepare`), `CYLWebViewPreloader.preload`, `prerender` / `takePrerenderedWebView`. On WebView 124 a page of another site also got the cached script (the note's "one site" rule was not confirmed) | `aContainerTakesItsWebViewFromThePoolAndGivesItBack`, `aResourceThePreloaderFetchedIsNotFetchedAgainByTheRealPage`, `anEmptyListPreloadsNothing`, `aPrerenderedPageIsHandedOutLoaded` |
| Flutter, React Native: pool and lost render process / 复用池与渲染进程丢失 | `useWebViewPool`, `CYLWebViewHost.usesWebViewPool`; defect fixed: modules and callbacks were only on the first web view | both example apps on the emulator: six checks true before and after `kill -9` of the render process; prerender: one page request, the prerendered web view shown (`aContainerShowsThePrerenderedPageWithoutASecondRequest` in the core); content height: 3000, then 4500; `flutter test` 19, `npm test` 11 |

- **[EN]** iOS limits that stay (documented, no code): a hooked and an un-hooked web view on one screen (the
  registration is for the whole process); the note's exact single-sign-on failure and a real TLS login (they need the
  original login system); remote delivery of the bridge script.
- **[CN]** iOS 仍保留的限制（已写入文档，无代码）：同一屏内同时存在 hook 与未 hook 的 WebView（注册对整个进程生效）；笔记中单点登录的
  原始失败场景与真实 TLS 登录（需要原登录系统）；远程下发 bridge 脚本。

- **[EN]** Open after the third pass (2026-12-13, task 21; 253 note steps, 20 open: these 10 and the 10 rows that
  close their notes). The second pass left 90 open.
  - HarmonyOS (7 steps; the package belongs to another session, nothing was committed there). Run on the Mate 70 Pro
    emulator with an unsigned HAP: page and server share one cookie store, `HttpOnly` is hidden from the page, POST
    bodies of XHR, fetch and forms arrive with the hook off, `getPageHeight()` gives 3000 for a page 3000 px high.
    Open: `onRenderExited` is not handled (white page, no callback; a temporary handler with `loadUrl` recovered) (2026-12-24: handled in `CYLWebView`, not run; not scored again);
    cookies are gone after `aa force-stop` (cause not established); no pool, `prepareForPageLoad` or `prefetchPage` (2026-12-24: the last two are written in `CYLWebViewPreloader`, not run);
    `getPageHeight()` gave 1811 for a short page and `FIT_CONTENT` was not run. The package has no permission,
    debugging or HTTPDNS code: those are the host app's calls (2026-12-24: HTTPDNS is now in the package: `CYLWebHostMapping`).
  - Flutter and React Native: closed in this pass (prerender wiring and a content-height case, both run on the
    emulator). Their iOS sides are not written (package scope, [CrossPlatform.md](CrossPlatform.md)).
  - Two videos the notes link (2 steps): not watched; the captions could not be downloaded.
  - Single sign-on (1 step): the note's own failing variant needs the original login system.
- **[CN]** 第三轮（2026-12-13，任务 21）之后仍未完成：笔记共 253 步，20 步未完成（以下 10 步，加上 10 个“关闭本笔记”的行）；第二轮为 90 步。
  - HarmonyOS（7 步；该包属于另一个会话，未在其中提交任何改动）。已用未签名 HAP 在 Mate 70 Pro 模拟器上运行：页面与服务端共用一个
    cookie 存储，`HttpOnly` 对页面不可见；hook 关闭时 XHR、fetch、表单的 POST body 均到达；3000 px 高的页面 `getPageHeight()` 为 3000。
    未完成：`onRenderExited` 未处理（白屏、无回调；临时加入处理并 `loadUrl` 后可恢复）（2026-12-24：已在 `CYLWebView` 中处理，未运行；未重新评分）；`aa force-stop` 之后 cookie 丢失（原因未确定）；
    没有复用池、`prepareForPageLoad`、`prefetchPage`（2026-12-24：后两项已写在 `CYLWebViewPreloader` 中，未运行）；短页面的 `getPageHeight()` 为 1811，`FIT_CONTENT` 未运行。包内没有权限、调试、
    HTTPDNS 代码：这些由宿主 App 调用（2026-12-24：HTTPDNS 现已在包内：`CYLWebHostMapping`）。
  - Flutter 与 React Native：本轮已关闭（接入预渲染、内容高度用例，均已在模拟器上运行）。两者的 iOS 侧尚未编写（属于包的范围，见 CrossPlatform.md）。
  - 笔记链接的两个视频（2 步）：未观看；字幕无法下载。
  - 单点登录（1 步）：笔记自身的失败变体需要原登录系统。

## Review of pull request 6: code moved from the examples into the core (2026-12-12) / PR 6 评审：示例代码移入核心

- **[EN]** Owner prompt (verbatim): "review https://github.com/ChenYilong/CYLWebViewController/pull/6 give comment ,
  move code To core to fix issues by default as many as possible instead of Example". The only work the examples
  did for the core was the pool warm-up: `CYLWebViewPool.prepare` in three app entry points (Android demo, Flutter
  and React Native examples). The core now does it: a pooled `CYLWebViewContainer` (and so Flutter's
  `useWebViewPool` and React Native's `CYLWebViewHost.usesWebViewPool`) that leaves the pool empty makes a spare when
  the main thread is idle (`CYLWebViewPool.refillsWhenIdle`, default true; `clear()` drops a pending refill). The
  three `prepare` calls are gone from the examples. Kept opt-in, with the reason:
  - `usesWebViewPool` stays false: a pooled web view keeps the `settings` (and a module that replaced a built-in one)
    of its last screen, and its `sessionStorage` is cleared on reuse; on by default this would carry one screen's
    settings into another without the app knowing.
  - `cylAllowsPrivateWebKitAPI` stays false: private API stays behind an opt-in switch (AGENTS.md, `code`).
  - `removesCookiesMissingInWebView` stays NO: with the Ajax hook on, cookies set by intercepted answers exist only in
    `NSHTTPCookieStorage`.
  - Android `enableAjaxHook` stays false: native requests run outside WebView's own checks; trusted pages only.
  Score 70 / 100: TODO (-30): the Android build and unit tests of the change are CI's; the new instrumented test and
  the three example apps were not run on an emulator in this Linux session.
- **[CN]** 负责人原话见上。示例替核心做的唯一工作是复用池预热：三个 App 入口（Android demo、Flutter 与 React Native 示例）中的
  `CYLWebViewPool.prepare`。现在由核心完成：使用复用池的 `CYLWebViewContainer`（因此也包括 Flutter 的 `useWebViewPool` 与 React Native
  的 `CYLWebViewHost.usesWebViewPool`）在取用使复用池变空时，会在主线程空闲时补充一个（`CYLWebViewPool.refillsWhenIdle`，默认 true；
  `clear()` 会取消尚未执行的补充）。示例中的三处 `prepare` 已删除。仍保持需手动开启的项及原因：`usesWebViewPool` 默认 false（复用的
  WebView 保留上一个页面的 `settings` 与替换了内置模块的模块，复用时清空 `sessionStorage`，默认开启会在 App 不知情时把一个页面的设置
  带到另一个页面）；`cylAllowsPrivateWebKitAPI` 默认 false（私有 API 必须由开关开启，见 AGENTS.md `code`）；
  `removesCookiesMissingInWebView` 默认 NO（Ajax hook 开启时，被拦截应答设置的 cookie 只存在于 `NSHTTPCookieStorage`）；Android
  `enableAjaxHook` 默认 false（原生请求不经过 WebView 自身的检查，只用于受信任页面）。评分 70 / 100：TODO（−30）：Android 构建与单元测试
  由 CI 验证；新的仪器测试与三个示例 App 未在本 Linux 会话中的模拟器上运行。
- **[EN]** Run by the Mac session, 2026-12-13, on `4badc01` (API 35 emulator, WebView 124): 34 instrumented tests
  (30 run, the new refill test among them; 4 two-process phases run by the restart script), twice, 0 failures; 63
  JVM tests; the Android demo builds. Flutter and React Native examples, no `prepare` call: six bridge checks true,
  the prerendered page requested once and shown, content height 3000 then 4500; `flutter test` 19, `npm test` 11.
  The refill has no log line of its own in the two examples; `dumpsys meminfo` showed `WebViews: 2` with one web
  view on screen, which is indirect evidence only. The Android demo app was built, not opened by hand.
- **[CN]** Mac 会话于 2026-12-13 在 `4badc01` 上运行（API 35 模拟器，WebView 124）：34 项仪器测试（运行 30 项，包含新的补充测试；
  另 4 项双进程阶段由重启脚本运行），连续两次 0 失败；63 项 JVM 测试；Android demo 可构建。Flutter 与 React Native 示例（不调用
  `prepare`）：六项 bridge 检查为 true，预渲染页面只请求一次并被显示，内容高度先 3000 后 4500；`flutter test` 19 项，`npm test`
  11 项。两个示例中补充动作没有自己的日志行；`dumpsys meminfo` 显示 `WebViews: 2` 而屏幕上只有一个 WebView，仅为间接证据。
  Android demo 只做了构建，未手动打开。
