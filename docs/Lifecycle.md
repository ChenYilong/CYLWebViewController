# Page load lifecycle: visuals and libraries / 网页加载生命周期：视觉展示与依赖库

Rules: [docs/instructions/lifecycle.md](instructions/lifecycle.md) (tag `lifecycle`), with the owner's prompt of 2026-12-12 verbatim.

## Task (2026-12-12)

| | 100 | 60 |
|:---|:---|:---|
| Rules written (15) | tag file, `AGENTS.md` heading and table row, skill, this document | tag file |
| Core depends on CYLSearch (25) | every non-iOS platform, the Flutter and React Native plugins build | Android core, the plugins still build |
| Progress, error page, pull to refresh from cylplaceholder through CYLSearch (35) | every non-iOS platform, gaps closed in cylplaceholder then CYLSearch, shown on emulators | Android, with what the libraries have today; gaps listed |
| Page and JavaScript lifecycle through CYLDealloc (25) | every non-iOS platform, gaps closed in CYLDealloc, shown by a test | Android; gaps listed |

## Status per platform / 各平台状态

| Platform | Core depends on CYLSearch | Address field in the core | Progress HUD | Error page | Pull to refresh | Lifecycle through CYLDealloc |
|:---|:---|:---|:---|:---|:---|:---|
| Android | done: `:cylwebview` names CYLSearch only; built | done: `CYLWebViewActivity.createAddressBar()`; on the emulator | done: `CYLPlaceholderHUD.showProgress`; on the emulator | done: `CYLPlaceholderStackView`, `RetryOutlinedButton`; connection refused and HTTP 404, Retry; on the emulator | done: `CYLSearchView.setRefreshHandler`; a pull at the top reloads; on the emulator | done in `CYLWebViewActivity` (`CYLWebViewPageLifecycle`): JVM unit tests; not observed on the emulator |
| HarmonyOS | TODO | TODO | TODO | TODO | TODO | TODO |
| Flutter | TODO | TODO | TODO | TODO | TODO | TODO |
| React Native | TODO | TODO | TODO | TODO | TODO | TODO |
| Mini Program | TODO | TODO | TODO | TODO | TODO | TODO |
| iOS | TODO (Mac) | TODO (Mac) | TODO (Mac) | TODO (Mac) | TODO (Mac) | TODO (Mac) |

Score (2026-12-12, after the Android task below): rules 15 of 15; core depends on CYLSearch 15 of 25 (the 60 level: Android core,
the plugins build); progress, error page, pull to refresh 21 of 35 (the 60 level: Android, gaps listed); lifecycle through CYLDealloc
15 of 25 (the 60 level: Android, gaps listed). 66 of 100. TODO: the other platforms, and the gaps below.

## Inventory, Android (2026-12-12) / Android 现有 API 清单

**[EN]** Read from the pinned checkouts (CYLSearchViewController `76024bdb`, CYLTableViewPlaceHolder `37c52061`,
CYLTabBarController `d4d9f76c`, CollectionViewClassifyMenu `e9d73509`) and from CYLDeallocBlockExecutor `c85c10c0` (the JitPack
commit CYLSearchViewController's `android/merged/gradle/libs.versions.toml` names; its sources read at that commit in the local clone).
**[CN]** 读自各固定提交的检出，以及 CYLDeallocBlockExecutor `c85c10c0`（CYLSearchViewController 的版本目录所指的 JitPack 提交）。

| Part | Library, module | Exists (public API) | Missing |
|:---|:---|:---|:---|
| (a) Loading HUD, progress | CYLTableViewPlaceHolder, `:placeholder` (`com.cyl.placeholder`) | `CYLPlaceholderHUD(context, containerView)`: `show()`, `showWithStatus`, `showProgress(progress)`, `showProgress(progress, status)`, `setStatus`, `showSuccessWithStatus`, `showErrorWithStatus`, `showInfoWithStatus`, `showImage`, `showScenario`, `showComponents`, `popActivity`, `dismiss`, `dismissWithDelay`, `dismissWithCompletion`; `state`, `visible`, `progress`, `maskType` (`CYLPlaceholderHUDMaskType`), `style`, `graceTimeInterval`, `sharedHUD(containerView)`. It covers any `ViewGroup`, so a frame around a WebView works. | A thin bar at the top edge (the usual look of a browser); a grace time for `showProgress` (`graceTimeInterval` only delays `showWithStatus`) |
| (b) Error page with retry | CYLTableViewPlaceHolder, `:placeholder` | `CYLPlaceholderStackView(context, scenario, actions)` and `(context, components, actions)`; `CYLPlaceholderScenario` with a Retry action: `RetryButton`, `RetryOutlinedButton`, `RetryWithHint`, `RetryOrContactSupport`, `IllustrationRetry` (by their comments, `TapToReload`, `TapToReconnect` and `RefreshIcon` retry on a tap of the background or the icon); `CYLPlaceholderAction.Retry`, `CYLPlaceholderActionHandler`, `setHandler`, `performAction`; `CYLPlaceholderComponent` (`buttonComponentWithTitle`, `hintComponentWithText`, …). A plain `FrameLayout`: it can cover a WebView. | A scenario for a page that failed to load (a text that names the address or the error); `RetryOutlinedButton` says "Something went wrong" |
| (c) Pull to refresh | CYLTableViewPlaceHolder, `:placeholder-refresh` (`com.cyl.refresh`) | `CYLRefreshLayout(context)`, `setRefreshContent(view)`; `cyl_header` / `cyl_footer`; `CYLRefreshNormalHeader(context)` (and `CYLRefreshStateHeader`, `CYLRefreshGifHeader`, …) with `refreshingBlock`, `beginRefreshing()`, `endRefreshing()`, `isRefreshing`, `triggerMode`. It wraps any scrolling child: `CYLRefreshUtil.isScrollableView` names `WebView`, and a pull may start only while the child's `canScrollVertically(-1)` is false. | `CYLRefreshTriggerMode.OnEdge` (only a drag that started at the edge) records the start of a drag for a `RecyclerView` only; no test with a WebView as the content was found in its unit tests |
| (d) What CYLSearch's core exposes | CYLSearchViewController, `:cylsearch` (`com.cyl.search`); `api` on `:placeholder`, `:placeholder-refresh`, `:classifymenu` | The field: `CYLSearchBarView` (`applyPreset`, `keyboardType`, `autocapitalizationType`, `autocorrectionType`, `returnKeyType`, `showsCancelButtonWhenEditing`, `text`, `isActive`, `hideKeyboard()`, `embedInToolbar`, `CYLSearchBarViewDelegate`). Refresh for any scroll view of the app: `CYLSearchView.setRefreshHandler(handler, scrollView)`, `beginRefreshing(scrollView)`, `endRefreshing(scrollView)`, `isRefreshing(scrollView)` (a `CYLRefreshLayout` with a `CYLRefreshNormalHeader`); it takes a WebView (not named in its comment). Placeholders: `CYLSearchView.emptyResultsScenario`, `emptyResultsView`, `emptySuggestionsScenario`, `showEmptyView(scenario)`, `CYLSearchView.emptyPlaceholder(context, text, detailText, buttonTitle, buttonAction)`. `CYLSearchView.contentView` takes any view, so a WebView can be its content. | No HUD API at all; no error state (the placeholders are for empty results, with the "no results" animation); no coordination of field, progress, failure and refresh for a page that loads; the field has no loading state, no scheme completion, no select-all-on-focus, no URL preset (`docs/Examples.md`, TODO) |
| (e) CYLDeallocBlockExecutor | `com.github.ChenYilong.CYLDeallocBlockExecutor:cyl-dealloc-block-executor-core` (a JVM jar, JitPack), reached through `:cylsearch` → `:classifymenu` → `:cylanimateditem` → `:cylbadge` → `:cylutils` (`api` at each step) | `LifecycleRegistry.of(owner)`: `addDeallocCallback(key, callback)`, `cancelDeallocCallback(identifier, key)`, `cancelAllDeallocCallbacks()`, `runDealloc()`, `blockCount`, `addLifecycleCallback`, `addCustomCallback`, `postLifecycleEvent`, `forwardLifecycleEvents`, `performLifecycle`; `LifecycleController(owner)` (`create`, `start`, …, `destroy`); `LifecycleCenter` (global observers, `addDeallocObserver`); `LifecycleEvent`, `LifecycleTiming`, `LifecycleInfo`. Enough for a page scope: one owner object per page, its teardown blocks run by `runDealloc()`. | No event names for a web page (page started, finished, failed, left); no binding that fires a page's teardown from a `WebView` (its `binding` module has `AndroidBinding` and `observeScrolling` for a `RecyclerView` or a view; nothing names a WebView) |

## What the Android core does (2026-12-12) / Android 核心的实现

**[EN]** `Example-Android/cylwebview`. Only `CYLWebViewActivity.kt` and `CYLWebViewPageLifecycle.kt` import the libraries; `CYLJSBridgeEngine`,
`CYLJSBridgeMessageDispatcher` and `CYLWebView` import none of them.
**[CN]** 只有 `CYLWebViewActivity.kt` 与 `CYLWebViewPageLifecycle.kt` 引用这些库；引擎、分发器与 `CYLWebView` 不引用。

| Part | API of the library used | In `CYLWebViewActivity` (protected open, for a subclass) |
|:---|:---|:---|
| Address field | `CYLSearchBarView`, navigation preset, in a toolbar (`embedInToolbar`) | `createAddressBar()` (null hides it), `addressForInput(text)` (scheme), `onAddressChanged(url)`, the `CYLSearchBarViewDelegate` methods (Go, Cancel, end of editing) |
| Progress | `CYLPlaceholderHUD(context, pageContainer)`: `showProgress(progress / 100f)`, `dismiss()` | `onLoadProgressChanged(progress)`; the old `ProgressBar` is removed |
| Failed main-frame load | `CYLPlaceholderStackView(context, CYLPlaceholderScenario.RetryOutlinedButton, mapOf(CYLPlaceholderAction.Retry to …))` over the page | `onPageLoadFailed(url, description)` (from `onReceivedError` and `onReceivedHttpError`, main frame only), `onRetryLoad()` (`reload()`) |
| Pull to refresh | `CYLSearchView.setRefreshHandler(handler, webView)`, `endRefreshing(webView)`, `isRefreshing(webView)` | `onPullToRefresh()` (`reload()`); the HUD is not shown during a pull |
| Page lifecycle | `LifecycleRegistry.of(page).addDeallocCallback`, `cancelDeallocCallback`, `runDealloc()`, `blockCount` | `pageLifecycle` (`CYLWebViewPageLifecycle`): `addPageCleanup(key) { … }`, `cancelPageCleanup`, `currentPage`; run from `onPageStarted(url)` and `onDestroy`. The activity registers `engine.releasePageResources()` for every page: the dispatcher drops the answers of calls a page made once that page is gone (`releasePageCallbacks()`) |

The web view's `WebViewClient` and `WebChromeClient` are now the activity's; a subclass overrides `onPageStarted`, `onPageFinished`,
`onLoadProgressChanged`, `onPageLoadFailed` instead of replacing them (the example did replace the client before).

## Gaps to close in the libraries (order: cylplaceholder, CYLSearch, CYLDealloc) / 各库待补的缺口

**cylplaceholder (CYLTableViewPlaceHolder)**

- TODO: `CYLPlaceholderScenario` has no scenario for a page that could not be loaded. The core uses `RetryOutlinedButton` ("Something went
  wrong", Retry). Closing it: a scenario (or a component factory) whose title can carry the failing address or the error text, with the
  Retry action.
- TODO: `CYLPlaceholderHUD.showProgress` has no grace time (`graceTimeInterval` is read by `showWithStatus` only), so a page that loads
  at once still shows the box for a moment. Closing it: apply `graceTimeInterval` to `showProgress` as well.
- TODO: `CYLPlaceholderHUD` has one look, a box in the centre. A thin progress bar at the top edge of the container (the usual look in a
  browser) does not exist. Closing it: a HUD style or mask type for an edge bar. The core shows the centred box.
- TODO: `CYLRefreshTriggerMode.OnEdge` is implemented for a `RecyclerView` only (`CYLRefreshBridge.dragStart` is a
  `RecyclerView.SimpleOnItemTouchListener`). With a WebView, a drag that starts in the middle of the page and reaches the top carries
  on into the pull (seen on the emulator). Closing it: record the start of a drag for any content view.
- TODO: no unit test of `CYLRefreshLayout` with a WebView as the content was found; a page that scrolls an inner element (not the
  document) reports `canScrollVertically(-1)` false, so a pull would start there. Not tried.

**CYLSearch (CYLSearchViewController)**

- TODO: `:cylsearch` exposes no HUD API. The core calls `CYLPlaceholderHUD` itself (a class of `:placeholder`, reached through
  `:cylsearch`'s `api` dependency). Closing it: a loading / progress API in CYLSearch's core that drives the HUD.
- TODO: `:cylsearch` has no error state for content that failed to load: `emptyResultsScenario`, `showEmptyView` and `emptyPlaceholder`
  are for empty results. The core builds the `CYLPlaceholderStackView` itself. Closing it: an API such as "show this failure scenario
  over the content, with a retry handler".
- TODO: nothing in `:cylsearch` coordinates the four parts (rule 2): the field, progress, failure and refresh are wired together in
  `CYLWebViewActivity`. Closing it: one object in CYLSearch's core that takes "started, progress, finished, failed" and drives the field's
  loading state, the HUD, the error page and the end of the refresh.
- TODO: `CYLSearchView.setRefreshHandler(handler, scrollView)` works with a WebView, but its comment names `RecyclerView`, `ScrollView`,
  `ListView` and `NestedScrollView` only, and no test covers a WebView.
- TODO (already in `docs/Examples.md`): the URL field style: scheme completion, select all on focus, a loading state with a way to
  stop, one URL preset. The first two are done in the core today (`addressForInput`, `textField.setSelectAllOnFocus`).

**CYLDealloc (CYLDeallocBlockExecutor)**

- No gap blocked this task: a page is an owner object, its cleanups are teardown blocks, `runDealloc()` runs them.
- TODO: no names for the moments of a web page. `LifecycleEvent` is a fixed list of view events; page started, finished, failed and left
  could be custom events (`addCustomCallback`, `postLifecycleEvent`), but no names are defined (as `AnimationEvents` and `BadgeEvents`
  are at `c85c10c0`). The core posts none.
- TODO: no binding for a WebView in its `binding` module; `CYLWebViewPageLifecycle` of this project does it. If CYLDealloc gets one, that class
  becomes a thin wrapper.
- TODO: the JavaScript side (listeners a page registered with `window.CYLJSBridge.on`, timers) lives in the page and goes away with its
  document; nothing native is kept for it today, so nothing is registered for it. A module that keeps native state for a page uses
  `pageLifecycle.addPageCleanup`.

## Limits / 已知限制

- The engine alone (a `CYLWebView` outside `CYLWebViewActivity`, and so the Flutter and React Native plugins) does not run the page cleanup:
  it has `releasePageResources()`, and the host calls it. The plugins do not yet.
- `onPageStarted` arrives when the response is committed on the emulator's WebView (145): during the 4 seconds of `/slow.html` the HUD
  showed (from `onProgressChanged`), the address field still had the old text.
- An HTTP error (status 400 or more) of the main frame shows the error page too, and so covers the server's own error page.

## Log / 记录

- 2026-12-12: rules written (15 of 15). Nothing implemented yet.
- 2026-12-12, Android, core then example (branch `feat/cross-platform`, not committed by this session).
  **[CN]** Android：先核心，后示例（本会话未提交）。
  - Dependency: `Example-Android/cylwebview/build.gradle.kts` has `api("io.github.chenyilong:cyl-search-view-controller:pinned")` and
    nothing else new. `:cylwebview:dependencies --configuration debugCompileClasspath` shows `project :merged:cylsearch`, under it
    `:merged:placeholder`, `:merged:placeholder-refresh`, `:merged:classifymenu` and
    `com.github.ChenYilong.CYLDeallocBlockExecutor:cyl-dealloc-block-executor-core:c85c10c0…`.
  - `Example-Android/cyl-search.settings.gradle.kts` (new) holds `pinnedCheckout` and the `includeBuild`; `Example-Android/settings.gradle.kts`
    and the Android projects of the Flutter and React Native examples apply it (rule 13 of `examples`). The commits come from
    `Example-Android/gradle.properties`, the checkouts go to `Example-Android/.cyl-deps/` for all three. After the three builds the four
    checkouts were at the pinned commits.
  - Flutter and React Native: the dependency chain was added, no file is excluded. Flutter: the plugin's `buildscript` block is removed (a
    second AGP in a composite build), the example uses AGP 9.2.1 (was 9.1.1) and Gradle 9.4.1 (was 9.3.1). React Native: one dependency line,
    the settings line, JitPack for the example.
  - Ran (Gradle 9.4.1, JDK 17, Windows):
    `gradle -p Example-Android :cylwebview:testDebugUnitTest :app:assembleDebug`: `BUILD SUCCESSFUL`; 26 tests, 0 failed
    (`CYLJSBridgeMessageDispatcherTest` 13, `CYLJSBridgeOriginRulesTest` 6, `CYLWebViewPageLifecycleTest` 7).
    `yarn install` in `CrossPlatform/react-native-cylwebview`, then `./gradlew :app:assembleDebug -PreactNativeArchitectures=x86_64` in
    `example/android`: `BUILD SUCCESSFUL in 2m 2s`. `flutter build apk --debug` in `CrossPlatform/flutter_cylwebview/example`:
    `√ Built build\app\outputs\flutter-apk\app-debug.apk` (Flutter warns that Gradle 9.4.1 and AGP 9.2.1 will soon be too old for it).
  - Emulator (`emulator-5558`, API 37, WebView 145; `scripts/origin-test-server.js` on 8765 with `adb reverse`; it now has `/slow.html`,
    `/tall.html` and prints every request):
    - The bundled page: `report {"globals":true,"syncCall":true,"ajaxHookOff":true,"call":true,"failure":true,"event":true}`, six tags.
    - `--es url http://localhost:8765/slow.html`: after 2 seconds the HUD box with its progress bar at about 10 % (screenshot); after 6
      seconds the page, no HUD, the field shows the address.
    - Typing `localhost:8765/tall.html` and Enter: the field shows `http://localhost:8765/tall.html`, one `REQUEST GET /tall.html`.
    - `/tall.html`, the count of `REQUEST GET /tall.html` read after each step: loaded, 1; scrolled down, then a short pull down, 1 (no
      reload); one long drag down that started with the page scrolled down and went past the top, 2 (the `OnEdge` gap above); a pull at
      the top, 3.
    - `/slow.html`, a pull at the top: the header "Refreshing…" (screenshot), a second `REQUEST GET /slow.html`, no HUD box; the header
      went away after the load.
    - Typing `localhost:8799/` (nothing listens): the placeholder "Something went wrong" with Retry over the page (screenshot); the field
      shows `http://localhost:8799/`. Retry: the placeholder is there again (nothing listens, so no request can show it). `localhost:8765/missing.html` (404): the placeholder;
      Retry: a second `REQUEST GET /missing.html`, the placeholder again.
    - After the error, typing `localhost:8765/index.html`: the placeholder is gone,
      `report {"globals":true,"cookie":true,"syncCall":true,"ajaxHookOff":true,"call":true,"failure":true,"event":true}`, seven tags.
    - Typing `example.org` without Enter, then Cancel: the field shows `http://localhost:8765/index.html` again.
    - Back until the activity finished: no `AndroidRuntime` line in logcat.
    - Found and fixed on the way: the HUD never showed when `getProgress()` was still 100 at the page start; an HTTP error arrives before
      `onPageStarted`, which removed the error page (`failedBeforeStart`).
  - Between two runs the example was no longer installed on the shared emulator (not removed by this session); it was installed again
    and the `/tall.html` and `localhost:8799` steps above are from that last run, with the final build.
  - Flutter and React Native rows of the status table stay TODO: their Android plugins have the dependency and their examples build, but
    their own web view hosts use none of the parts yet.
  - Screenshots (local, not in the image repository): `life-android-hud.png`, `life-android-error.png`, `life-android-refresh.png`.
  - Not run: the Flutter and React Native examples on the emulator after this change (built only); the page cleanup on the emulator (unit
    tests only: no module of the demo keeps a late answer); a redirect; a theme with an action bar (the field then goes into the action
    bar's toolbar); dark mode; a release build; the workflow on GitHub; a phone.
