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
| Android | done: `:cylwebview` names CYLSearch only; built | done: `CYLWebViewContainer.createAddressBar()` (shown by `CYLWebViewActivity` and `CYLWebViewFragment`); on the emulator | done: `CYLPlaceholderHUD.showProgress`; on the emulator | done: `CYLPlaceholderStackView`, `RetryOutlinedButton`; connection refused and HTTP 404, Retry; on the emulator | done: `CYLSearchView.setRefreshHandler`; only a drag that started with the page at its top reloads (the container's guard, see the `OnEdge` gap); on the emulator | done in `CYLWebViewContainer` (`CYLWebViewPageLifecycle`): JVM unit tests; not observed on the emulator |
| HarmonyOS | done: the HAR `cylwebview` names `cyl-search-view-controller` only (`file:` under `vendor/`, by commit); built | done: `cylWebViewAddressBar()` in `CYLWebViewContainer` (URL keyboard, Go, scheme, Cancel, the text follows the page); on the emulator | TODO, nothing drawn: `CYLPlaceholderHUD` cannot be reached through CYLSearch's HarmonyOS library (gap below); `/slow.html` showed a blank page for 4 seconds | done with the "no results" look: `CYLSearchTableView.showEmptyView` with Retry; connection refused and HTTP 404, Retry; on the emulator | done: `CYLSearchView.setRefreshHandler` and `CYLSearchRefreshComponent`; a pull at the top reloads; on the emulator | TODO, nothing implemented: `LifecycleRegistry` cannot be reached through CYLSearch's HarmonyOS library (gap below) |
| Flutter (Android side) | done: the plugin compiles the core's sources and names CYLSearch only; built | done: the platform view hosts `CYLWebViewContainer` (widget parameter `addressBarVisible`, default true); a typed address loaded; on the emulator | done (the container's); `/slow.html`; on the emulator | done (the container's); connection refused; on the emulator. Retry not tapped | done (the container's; widget parameter `refreshEnabled`, default true); a pull at the top of `/tall.html` made a second request; on the emulator | the container's (`CYLWebViewPageLifecycle`); no Dart API; not observed |
| React Native (Android side) | done: the package compiles the core's sources and names CYLSearch only; built | done: the Fabric view hosts `CYLWebViewContainer` (prop `addressBarVisible`, default true); a typed address loaded; on the emulator | done (the container's); `/slow.html`; on the emulator | done (the container's); connection refused; on the emulator. Retry not tapped | done (the container's; prop `refreshEnabled`, default true); a pull at the top of `/tall.html` made a second request; on the emulator | the container's (`CYLWebViewPageLifecycle`); no JavaScript API; not observed |
| Mini Program | written, not run: `cyl-web-address-bar` of the package uses CYLSearch's `cyl-search-bar` (commit key in `package.json`, optional peer dependency); `cyl-web-view` names no library | written, not run: `cyl-web-address-bar`, on a page before the page of the web-view (a `web-view` fills its page) | impossible on the page of the web-view, and a `web-view` reports no progress; not used | written, not run: `binderror` replaces the page with a page that holds `cyl-placeholder` and Retry | impossible for the web page; written, not run on the error page only (`cyl-refresh`, a pull retries) | written, not run in WeChat: `withLifecycle` on the example's pages; node tests with the library's JavaScript |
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

**[EN]** `Example-Android/cylwebview`. Only `CYLWebViewContainer.kt` and `CYLWebViewPageLifecycle.kt` import the libraries' lifecycle parts
(`CYLWebViewActivity.kt` names `CYLSearchBarView` only, to forward the hooks); `CYLJSBridgeEngine`, `CYLJSBridgeMessageDispatcher` and `CYLWebView` import none of them.
Since 2026-12-12 (the tab bar example) the container is a plain class, `CYLWebViewContainer(context)`: `createView()` builds the web view and returns
`contentView`, `goBack()` goes back in the page's history, `destroy()` ends it. Two hosts show it: `CYLWebViewActivity` (a whole screen: window insets, Back,
the action bar's title; its protected open methods are the container's, forwarded, so a subclass of the activity works as before) and `CYLWebViewFragment`
(a page of CYLTabBarController, whose pages are fragments; `createContainer(context)` returns the container or a subclass of it; the host keeps insets and Back).
**[CN]** 只有 `CYLWebViewContainer.kt` 与 `CYLWebViewPageLifecycle.kt` 引用这些库的生命周期部分（`CYLWebViewActivity.kt` 仅为转发钩子而引用 `CYLSearchBarView`）；
引擎、分发器与 `CYLWebView` 不引用。自 2026-12-12（TabBar 示例）起，容器是普通类 `CYLWebViewContainer(context)`：`createView()` 创建 WebView 并返回 `contentView`，
`goBack()` 在网页历史中后退，`destroy()` 结束。两种宿主展示它：`CYLWebViewActivity`（整屏：窗口 insets、返回键、ActionBar 标题；其 protected open 方法即容器的方法（转发），
子类照旧可用）与 `CYLWebViewFragment`（CYLTabBarController 的页面是 Fragment；`createContainer(context)` 返回容器或其子类；insets 与返回键由宿主负责）。

| Part | API of the library used | In `CYLWebViewContainer` (protected open, for a subclass; `CYLWebViewActivity` forwards each to a method of the same name) |
|:---|:---|:---|
| Address field | `CYLSearchBarView`, navigation preset, in a toolbar (`embedInToolbar`) | `createAddressBar()` (null hides it), `addressForInput(text)` (scheme), `onAddressChanged(url)`, the `CYLSearchBarViewDelegate` methods (Go, Cancel, end of editing) |
| Progress | `CYLPlaceholderHUD(context, pageContainer)`: `showProgress(progress / 100f)`, `dismiss()` | `onLoadProgressChanged(progress)`; the old `ProgressBar` is removed |
| Failed main-frame load | `CYLPlaceholderStackView(context, CYLPlaceholderScenario.RetryOutlinedButton, mapOf(CYLPlaceholderAction.Retry to …))` over the page | `onPageLoadFailed(url, description)` (from `onReceivedError` and `onReceivedHttpError`, main frame only), `onRetryLoad()` (`reload()`) |
| Pull to refresh | `CYLSearchView.setRefreshHandler(handler, webView)`, `endRefreshing(webView)`, `isRefreshing(webView)` | `onPullToRefresh()` (`reload()`); the HUD is not shown during a pull. Only a drag that started with the page scrolled to its top may become a pull: the container records `!webView.canScrollVertically(-1)` at `ACTION_DOWN` (in the frame around the refresh layout) and answers the layout's public `CYLRefreshLayout.setScrollBoundaryDecider` (`canRefresh` = started at the top and at the top now) |
| Page lifecycle | `LifecycleRegistry.of(page).addDeallocCallback`, `cancelDeallocCallback`, `runDealloc()`, `blockCount` | `pageLifecycle` (`CYLWebViewPageLifecycle`): `addPageCleanup(key) { … }`, `cancelPageCleanup`, `currentPage`; run from `onPageStarted(url)` and `onDestroy`. The activity registers `engine.releasePageResources()` for every page: the dispatcher drops the answers of calls a page made once that page is gone (`releasePageCallbacks()`) |

The web view's `WebViewClient` and `WebChromeClient` are now the container's; a subclass overrides `onPageStarted`, `onPageFinished`,
`onLoadProgressChanged`, `onPageLoadFailed` instead of replacing them (the example did replace the client before).

## Mini Program (2026-12-12) / 微信小程序

**[EN]** Package `CrossPlatform/wechat-miniprogram-cylwebview`. Written, not run in WeChat: a `web-view` needs a real AppID and a
business domain, and WeChat DevTools was not started. What ran is `npm test` (node) and the install script; see the log.
Statements about WeChat itself (what a `web-view` covers, when `bindmessage`, `bindload` and `binderror` fire, the types of `input`) are
from memory of its documentation: the page `developers.weixin.qq.com/miniprogram/dev/component/web-view.html` was fetched once on
2026-12-12 and came back without its body. CYLTableViewPlaceHolder's own example says the same about the layout
(`example/miniprogram/refresh-demos/refresh-web/refresh-web.js` at `37c52061`: "A mini program <web-view> covers the whole page,
cannot host a pull-to-refresh header or overlays").
**[CN]** 包 `CrossPlatform/wechat-miniprogram-cylwebview`。已编写，未在微信中运行：`web-view` 需要真实的 AppID 与业务域名，且未启动微信开发者工具。
实际运行的只有 `npm test`（node）与安装脚本，见记录。关于微信自身行为的说法均凭对其文档的记忆（文档页面抓取一次，未取到正文）。

### Inventory of the libraries' Mini Program packages / 各库小程序包的清单

Read at the pinned commits (the READMEs, then every name below found in the sources): CYLSearchViewController `76024bdb` (`master`), CYLTableViewPlaceHolder
`37c52061` (`master`; its newer branch `ci-screenshots` holds screenshots only), CollectionViewClassifyMenu `596bf98d` (`feat/api-parity`),
CYLDeallocBlockExecutor `91fcc49f` (`feat/weak-object-container`): the newest commit on any branch of each, by committer date, read from
GitHub on 2026-12-12 at about 10:07 UTC.

| Library, package (folder) | Components and modules | Properties (the ones a web view host needs; the full lists are in each README) | Events | Methods |
|:---|:---|:---|:---|:---|
| CYLSearchViewController, `cyl-search-view-controller-miniprogram` (`CrossPlatform/wechat-miniprogram-cylsearch/src`) | `cyl-search-bar` (iOS `CYLSearchBarView`) | `value`, `placeholder`, `focus`, `focusesOnAppear`, `returnKeyType` (`search`, `done`, `go`, `next`, `send`: the `confirm-type` of its `input`), `showsCancelButton`, `showsCancelButtonWhenEditing`, `cancelButtonTitle`, `navigationFieldStyle` (default true), `preset`, `showsSearchButton` (default true), `showsClearButton`, `editable`, `pushesOnTap`, `items`, `navigationIcon`, `maximumTextLength`, `secure`, the look (`fieldHeight`, `fieldCornerRadius`, colours, `appearance`), `mode` | `textchange` {text}, `submit` {text}, `focuschange` {focused}, `cancel`, `itemselect`, `navigationtap`, `voicetap`, `tapwhilenoteditable`, `iconifiedchange`, `scopechange` | `setText(text, submit)`, `showKeyboard()`, `hideKeyboard()`, `setIconified`, `applyNavigationFieldStyle()`, `setShowsCancelButton(shows, animated)` |
| the same | `cyl-search` (iOS `CYLSearchView`): suggestions, results, placeholders, refresh | `suggestions`, `suggestionStyle`, `cacheName`, `results`, `refresherEnabled`, `inline`, `showsEmptyResultsPlaceholder`, `emptyResultsScenario`, `showsContent` | `show`, `close`, `submit`, `textchange`, `suggestionselect`, `selectresult`, `refresh`, `historychange` | `showSearch`, `closeSearch`, `setQuery`, `beginRefreshing()`, `endRefreshing()`, `showEmptyView(text, detailText, buttonTitle, buttonAction)`, `history()`, `clearHistory()` |
| the same | module `CYLSearchResources`: `suggestionCache(policy, name, storage)` (a store of texts, newest first, no duplicates, 20 at most; `CYLSearchSuggestionCachePolicy`), `observeHistory`; protocol `CYLSearchSuggestionCache` (`cachedQueries`, `addQuery`, `removeQuery`, `removeAllQueries`) | | | |
| CollectionViewClassifyMenu, `cyl-collection-view-classify-menu-miniprogram` (`CrossPlatform/wechat-miniprogram/packages/cyl-tag-list-miniprogram/miniprogram_dist`; CYLSearch's components name the folder `cyl-tag-list-miniprogram`) | `cyl-tag-list` (iOS `CYLTagListView`), `cyl-tag-button`, `cyl-tag-image` | `configuration` (sections) or flat `tags` (tag: `identifier`, `title`, `isEnabled`, `isDeletable`, `image`, `subtitle`), `listStyle`, `colorTheme`, `longPressAction` (`callout` shows the subtitle), `allowsTapping`, `selectionMode`, `showsSectionHeaders`, `sectionTitle`, `showsClearButton`, `defaultVisibleRows`, `foldControlContent`, `editing`, `cachePolicy`, `userInterfaceStyle` | flat tags: `tagtap` {position, tag}, `taglongpress`, `tagdelete`, `tagmove`, `selectionchange`, `foldchange`, `clearbuttontap`, `contentchange`; sections: `tagtap` {section, item, title, …}, `contentheightchange` | `replaceTags`, `addTag`, `removeTag`, `getTags`, `setExpanded`, `onScroll()`, `dismissCallout()` |
| CYLTableViewPlaceHolder, `cyl-table-view-place-holder-miniprogram` (`CrossPlatform/wechat-miniprogram-cylplaceholder/src`; CYLSearch's components name the folder `cyl-placeholder-miniprogram`) | `cyl-placeholder` (35 scenarios; `CYLPlaceholderScenarioCatalog.componentsForScenario`) | `scenario`, `components` (`icon`, `hint`, `button`, `separator`, `item`), `configuration`, `language`, `interactive`, `backgroundAction`, `badgeValue` | `action` {action, scenario, index} (`CYLPlaceholderAction.Retry` …), `configerror` | `playAll()` |
| the same | `cyl-placeholder-hud` (`CYLPlaceholderHUD`, the object `.hud` of the component) | `language`; on the object: `style`, `maskType`, `graceTimeInterval` | `appear`, `disappear`, `action`, `touch` | `show`, `showWithStatus`, `showProgress(progress, status)`, `showSuccessWithStatus`, `showErrorWithStatus`, `showScenario`, `dismiss`, `dismissWithDelay` |
| the same | `cyl-refresh` (CYLRefresh; a `scroll-view` of its own around the default slot), `cyl-refresh/trailer`, `cyl-placeholder-status` (the "network unavailable" bar) | `header` (`normal`, `animation`, `cupertino`, `listener`, `diy`, `none`), `footer`, `headerTrigger`, `headerTitles`, `headerIcons`, `lastUpdatedTimeHidden` | `refresh`, `loadmore`, `statechange`, `pull`, `secondary`, `scroll` | `beginRefreshing()`, `endRefreshing()` |
| CYLDeallocBlockExecutor, `cyl-dealloc-block-executor-miniprogram` (`MiniProgram`, plain JavaScript, no component) | `LifecycleRegistry.of(owner)`, `LifecycleController(owner)`, `withLifecycle(pageOptions)`, `LifecycleCenter`, `WeakObjectContainer` | | events of `LifecycleEvent` (`viewDidLoad`, `viewWillAppear`, `viewDidAppear`, `viewDidDisappear`, …), custom events by name | `addDeallocCallback(callback, {key})`, `cancelDeallocCallback`, `runDealloc()`, `addLifecycleCallback`, `addCustomCallback`, `postLifecycleEvent`; the controller's `onLoad` … `onUnload` (`onUnload` runs the teardown blocks); `withLifecycle` wraps the handlers of `Page({...})` (a Component's lifetimes are not wrapped) and gives the page `this.cylController` |

CYLDeallocBlockExecutor has a JavaScript part for Mini Programs, so nothing is missing for a page's teardown. Copies of it at `7c636dde` are
also inside `cyl-tag-list-miniprogram` and `cyl-placeholder-miniprogram` (their `cyl-dealloc-block-executor` folders), for their own use:
each copy keeps its own registries.

### What `<web-view>` makes impossible / `<web-view>` 的限制

A `web-view` fills its page and covers every other component of it, so nothing native can be drawn above, below or over it on the same
page. `cyl-web-view` renders the `web-view` only once `src` is set; from then on the page is the web page.

| Part | On the SAME page as the web-view | Needs a page BEFORE the page of the web-view (or another page) | In this package |
|:---|:---|:---|:---|
| Address field | Impossible | Yes: a page before it | `cyl-web-address-bar` (core) on `pages/address`; Go opens `pages/index` with the address |
| Progress HUD | Impossible to draw; and there is nothing to show: no start event, no progress, only `bindload` once the page is there | A HUD on the page before would not know when the load ends until `bindload`, which arrives while the other page covers it | Not used. TODO only if WeChat gives a progress signal |
| Error page (`binderror`) | Impossible to draw over the web-view | Another page: the page of the web-view is replaced (`wx.redirectTo`), so Back returns to the address page | `pages/error`: `cyl-placeholder` with the components of `RetryOutlinedButton` and a `hint` with the address; Retry replaces it with `pages/index` again |
| Pull to refresh | Impossible: no native header can be drawn over the web-view, and (from memory) the page gets no touch or scroll event from it, so a pull cannot be seen | Possible only for native content | `cyl-refresh` on `pages/error` only: a pull retries. The web page itself has no pull to refresh |
| Check list | Impossible | The page before, after the user came back: `bindmessage` hands over the page's queue (with `report`) when the page of the web-view is left | `cyl-tag-list` on `pages/address`; the report goes to an object of the app, read in `onShow` and on a later arrival |
| Page lifecycle | Possible (code, no view) | | `withLifecycle` on `pages/address` and `pages/index` |

### What was written / 已编写的内容

| Part | Public API of the library used | Where |
|:---|:---|:---|
| Dependencies by commit | The mechanism of CYLSearchViewController's `scripts/sync-example.js` (its `checkout()`: sparse, shallow, one commit, HTTP/1.1; copies with licenses; its folder names) | Keys `cylSearchViewControllerCommit`, `cylTableViewPlaceHolderCommit`, `collectionViewClassifyMenuCommit`, `cylDeallocBlockExecutorCommit` in the package's `package.json`; `example/scripts/cyl_install_components.js`; `example/vendor/` and `miniprogram_npm/` git-ignored |
| Address field (core) | `cyl-search-bar`: `value`, `placeholder`, `return-key-type="go"`, `shows-cancel-button-when-editing`, its default navigation field look and search button; events `submit`, `cancel`; methods `setText`, `hideKeyboard` | `src/cyl-web-address-bar` (properties `address`, `placeholder`; event `go` {url}); `src/core/cyl_web_address.js` (`cylAddressForInput`, `cylAddressOfPage`) |
| History of addresses | `CYLSearchResources.suggestionCache(CYLSearchSuggestionCachePolicy.database, 'CYLWebViewAddress')`; `cyl-tag-list` flat `tags`, `shows-section-headers`, `section-title`, `shows-clear-button`, `default-visible-rows`, events `tagtap`, `clearbuttontap` | `src/core/cyl_web_address_history.js` (`CYLWebAddressHistory`, any cache with the four methods); `pages/address` |
| Load and failure | `cyl-web-view`'s `bind:load` and `bind:error`; `cyl-placeholder` `components`, event `action`, `CYLPlaceholderScenarioCatalog.componentsForScenario`, `CYLPlaceholderAction.Retry`; `cyl-refresh` `footer="none"`, event `refresh` | `pages/index` (`onPageLoad`: the address for the field; `onPageError`: `wx.redirectTo` the error page; which field of `binderror`'s detail names the address is unverified, the page takes `url`, `fullUrl` or `src`), `pages/error` |
| Check list (rule 14 of `examples`) | `cyl-tag-list` flat `tags` with `image` and `subtitle`, `long-press-action="callout"`, `section-title` with the pass count | `example/miniprogram/utils/cyl_demo_tags.js` (`cylReportTags`), `utils/cyl_demo_session.js`, `pages/address` |
| Page lifecycle | `withLifecycle`, `this.cylController.registry.addDeallocCallback` | `pages/address`: the listener of the session is removed on unload. `pages/index`: `engine.reset()` on unload (Android: `releasePageResources()`); the modules stay, so a queue handed over after the unload still delivers `report` |

The address field against rule 11 of `examples`:

| Item | Mini Program |
|:---|:---|
| The field is CYLSearch's | `cyl-search-bar`, default navigation field look and default search button |
| URL keyboard | Gap, two layers: `cyl-search-bar` passes no `type` to its `input`; and (from memory) `input` has no URL type |
| No autocorrection, no capitalisation | No such setting on a Mini Program `input` (from memory); nothing to set |
| Return key is Go and loads the text | `return-key-type="go"`; `submit` → `go` {url} |
| A text without a scheme gets one | None in CYLSearch: `cylAddressForInput` of this package's core (the Android rule) |
| The text follows the page | Only after the return: `bind:load` reports `detail.src`, the address page shows it. Not while the page is shown (another page) |
| Focus selects the whole text | Gap: `cyl-search-bar` passes no `selection-start` / `selection-end` to its `input` |
| Cancel puts the current address back | `shows-cancel-button-when-editing`, `cancel` → `setText(address, false)`. Leaving the field in another way does not put it back |
| Loading state with a way to stop | None in `cyl-search-bar`; and a `web-view` cannot be stopped |

### Gaps, Mini Program / 小程序的缺口

- TODO (CYLSearch): a URL field style for `cyl-search-bar`: scheme completion, select all on focus (`selection-start`, `selection-end` of
  `input`), a loading state. The same items as on Android (`docs/Examples.md`, TODO).
- TODO (CYLSearch): nothing in its mini program package coordinates field, failure and refresh for a page that loads (rule 2); the three
  pages of the example wire them. `cyl-search`'s placeholders and `showEmptyView` are for empty results.
- TODO (cylplaceholder): no scenario for a page that could not be loaded; the example adds a `hint` component with the address to the
  components of `RetryOutlinedButton` ("Something went wrong").
- TODO (CYLDealloc): `withLifecycle` wraps a Page only. The core's `cyl-web-view` is a Component and names no lifecycle library: it clears
  `engine.onHashChange` in its own `detached`. No event names for a web page (as on Android).
- TODO (this package): the core depends on CYLSearch only through `cyl-web-address-bar`; `cyl-placeholder`, `cyl-refresh`, `cyl-tag-list` and
  CYLDeallocBlockExecutor are used by the example's pages, not by the core (a component cannot own the other pages). CYLSearch's package
  pulls the first three in; CYLDeallocBlockExecutor is pinned by a key of its own.
- TODO (pins): CYLSearchViewController at `76024bdb` names `8af9bfcc` (CYLTableViewPlaceHolder) and `c8e913ff` (CollectionViewClassifyMenu) in its own
  `package.json`; this package pins the newer `37c52061` and `596bf98d` (rule 5 of `examples`). Between them (`git diff --stat`):
  `cyl-tag-button` is unchanged; `cyl-tag-list`, `cyl-placeholder` and `cyl-refresh` are among the folders that changed. Every path resolves; not rendered in WeChat.
- TODO: run in WeChat DevTools and on a phone with a real AppID and a business domain; rules 1 to 4 of `examples` (tab bar, Demos tab,
  second-level page, glass tags on the gradient whose colours come from the Mac session) are not started on this platform.

## HarmonyOS (2026-12-12) / 鸿蒙

**[EN]** Package `CrossPlatform/harmonyos-cylwebview`. Built, unit tests run, and run on the HarmonyOS emulator (`127.0.0.1:5555`, API 21; log below). Two parts
are not implemented, because the one library the core may depend on does not expose them on HarmonyOS: the progress HUD and the page
lifecycle through CYLDealloc. Nothing was written in their place.
**[CN]** 包 `CrossPlatform/harmonyos-cylwebview`。已构建、已运行单元测试，并在鸿蒙模拟器（`127.0.0.1:5555`，API 21）上运行（见记录）。有两部分未实现：进度 HUD
与经由 CYLDealloc 的页面生命周期，原因是核心唯一可依赖的库在鸿蒙上没有公开它们；也没有另写替代实现。

### Inventory of the libraries' HarmonyOS packages / 各库鸿蒙包的清单

Read at the commits CYLSearchViewController `76024bdb` builds its own HarmonyOS library with (the commit keys of its `harmonyos/oh-package.json5`): CYLTableViewPlaceHolder `7dbe5e1f`, CollectionViewClassifyMenu `c8e913ff`, CYLTabBarController `b10d4702`. They
are not Android's pins (`37c52061`, `e9d73509`, `d4d9f76c`): `cylsearch/oh-package.json5` at `76024bdb` names its dependencies as
`file:../vendor/…`, so this is the set it was built with. CYLDeallocBlockExecutor: the copy inside CYLTabBarController at `b10d4702`.

| Part | Library, module (ohpm name; folder in its repository) | Exists (public API, exported by the module's `Index.ets`) | Missing |
|:---|:---|:---|:---|
| (a) Loading HUD, progress | CYLTableViewPlaceHolder, `cyl-table-view-place-holder` (`CrossPlatform/harmonyos-cylplaceholder/cylplaceholder`) | `CYLPlaceholderHUD`: `show`, `showWithStatus`, `showProgress(progress)`, `showProgressStatus`, `setStatus`, `showInfoWithStatus`, `showSuccessWithStatus`, `showErrorWithStatus`, `showImageStatus`, `showComponentsActions`, `showScenarioActions`, `popActivity`, `dismiss`, `dismissWithDelay`, `dismissWithCompletion`, `sharedHUD`, `initWithContainerView(UIContext)`; the component `CYLPlaceholderHUDView`, `CYLPlaceholderHUDInstallOverlayPresenter` | Not reachable from this core: see (d). Not tried with a `Web` component |
| (b) Error page with retry | the same | `CYLPlaceholderStackView` and `CYLPlaceholderStackViewModel` (`initWithScenario`, `initWithComponents`, `setHandler`); `CYLPlaceholderScenario` (`RetryButton`, `RetryOutlinedButton`, `RetryWithHint`, `RetryOrContactSupport`, `IllustrationRetry`, `TapToReload`, `LoadFailedWithHint`, `TapToReconnect`, `NetworkUnavailable`, `ServerError`, …); `CYLPlaceholderActions.Retry`; `CYLPlaceholderComponent` | Not reachable from this core except through CYLSearch's empty view: see (d) |
| (c) Pull to refresh | the same (CYLRefresh) | `CYLRefreshContainer`, `CYLRefreshScrollViewModel`, `CYLRefreshNormalHeaderModel` (`refreshingBlock`, `beginRefreshing`, `endRefreshing`, `refreshing`) | It reads the position from an ArkUI `Scroller`; a `Web` component has none |
| (d) What CYLSearch's library exposes | CYLSearchViewController, `cyl-search-view-controller` (`harmonyos/cylsearch`); depends on `cyl-table-view-place-holder`, `cyl-collection-view-classify-menu`, `cyl-badge` | The field: `CYLSearchBarView` (`applyPreset(CYLSearchBarPreset.navigationField)`, `keyboardType`, `returnKeyType`, `showsCancelButtonWhenEditing`, `placeholder`, `text`, `setText(text, submit)`, `isActive`, `hideKeyboard()`, `textField` (a `TextInputController`), `delegate`: `CYLSearchBarViewDelegate`), drawn by `CYLSearchBarComponent`. Refresh for a scroller of the app: `CYLSearchView.setRefreshHandler(handler, scroller)`, `beginRefreshingIn`, `endRefreshingIn`, `isRefreshingIn`, drawn by `CYLSearchRefreshComponent({ scroller }) { content }`. A placeholder with a button: `CYLSearchTableView.showEmptyView(text, detailText, buttonTitle, buttonAction)`, `hideEmptyView()`, drawn by `CYLSearchTableComponent`. A scenario: `CYLSearchTableView.showEmptyViewScenario(scenario)`, `CYLSearchView.showEmptyViewScenario`, `emptyResultsScenario` | Its `Index.ets` re-exports nothing of `cyl-table-view-place-holder`: no `CYLPlaceholderHUD`, no `CYLPlaceholderStackView`, and not the type `CYLPlaceholderScenario` that its own `showEmptyViewScenario` takes, so a module that declares CYLSearch only cannot name a scenario. No error state (the empty view of `showEmptyView` has the "no results" icon; `showEmptyViewScenario` takes no handler for Retry). No component for the empty view alone (`CYLSearchEmptyViewComponent` is not exported). The field has no select-all-on-focus, no scheme completion, no autocorrection or autocapitalisation property, no loading state, no URL preset |
| (e) CYLDeallocBlockExecutor | `cyl-dealloc-block-executor` 1.4.0 (in CYLTabBarController: `CrossPlatform/harmonyos-cyltabbar/cyldeallocblockexecutor`), reached by `cyl-search-view-controller` only through `cyl-badge` → `cyl-utils` | `LifecycleRegistry.of(owner)`, `blockCount`, `cancelDeallocCallback`, `cancelAllDeallocCallbacks`, `runDealloc()`, `postLifecycleEvent`, `forwardLifecycleEvents`, `performLifecycle`; `LifecycleController`, `LifecycleCenter`, `LifecycleEvent`, `LifecycleTiming`, `CYLLifecycleBridge` (for an ArkUI page) | Not reachable from this core: see the gaps. No event names for a web page, no binding for a `Web` component |
| (f) Tag list (the example only) | CollectionViewClassifyMenu, `cyl-collection-view-classify-menu` (`harmony/classifymenu`) | `CYLTagListView({ tagList })`, `CYLTagListState` (`title`, `selectionMode`, `isScrollEnabled`, `longPressAction`, `menuDataSource`, `menuDelegate`, `reloadMenuData()`), `CYLMenuDataSource`, `CYLMenuDelegate.menuDidChangeContentHeight`, `CYLTagLongPressActions.callout`, `CYLMenuSelectionMode.none`, `CYLImage` | Nothing found missing. An SVG image is drawn with `fillColor` (one tint); by the comment in `CYLTagButton.ets` a bitmap keeps its colours unless the style sets an icon colour (not tried) |

### What the HarmonyOS core does / 鸿蒙核心的实现

**[EN]** `cylwebview/oh-package.json5` has one dependency, `cyl-search-view-controller`. Only `CYLWebViewContainer.ets` imports it;
`CYLWebView`, `CYLJSBridgeEngine` and the dispatcher import no library, and `CYLWebView` is still usable alone.
**[CN]** `cylwebview/oh-package.json5` 只有一个依赖 `cyl-search-view-controller`，且只有 `CYLWebViewContainer.ets` 引用它；`CYLWebView`、引擎与分发器
不引用任何库，`CYLWebView` 仍可单独使用。

| Part | API of the library used | In `CYLWebViewContainer` (a `@Component`; the counterpart of Android's `CYLWebViewActivity`) |
|:---|:---|:---|
| Address field | `CYLSearchBarView` with the navigation preset, `InputType.URL`, `EnterKeyType.Go`, `showsCancelButtonWhenEditing`; `CYLSearchBarComponent`; `CYLSearchBarViewDelegate` | `addressBar` (default `cylWebViewAddressBar()`, null hides it), `addressForInput` (default `cylAddressForInput`, plain TypeScript with node tests: `https://`, or `http://` for `localhost` and `127.0.0.1`), `onAddressChange`. Go loads the text; Cancel or the end of editing puts the page's address back; focus selects all through `textField.setTextSelection`, 100 ms after the focus |
| Progress | none | nothing is drawn; `onProgressChange` still reports the number |
| Failed main-frame load | `CYLSearchTableView.showEmptyView(title, description, 'Retry', action)`, `hideEmptyView()`, `CYLSearchTableComponent` over the page | `onPageLoadFailed(url, description)` (from `Web.onErrorReceive` and, for a status of 400 or more, `Web.onHttpErrorReceive`; main frame only), `retryLoad()` (`controller.refresh()`), `loadFailedTitle`, `retryTitle` |
| Pull to refresh | `CYLSearchView.setRefreshHandler(handler, scroller)`, `isRefreshingIn`, `endRefreshingIn`, `CYLSearchRefreshComponent` | The `Web` is inside a `Scroll` that never moves and exists only to give the library its `Scroller`. The handler is set while the page is at its top (`Web.onScroll`, `yOffset` 0) and removed otherwise; a pull calls `controller.refresh()`; the header ends at the page end or at a failure |
| Page lifecycle | none | nothing; `onPageBegin`, `onPageEnd` are plain callbacks of `CYLWebView` |

New optional callbacks of `CYLWebView` (no library): `onPageBegin`, `onPageEnd`, `onAddressChange`, `onPageLoadFailed`, `onPageScroll`.

### Gaps, HarmonyOS / 鸿蒙的缺口

- TODO (CYLSearch): the HUD. `CYLPlaceholderHUD` exists in `cyl-table-view-place-holder`, but `cylsearch/Index.ets` at `76024bdb` does not
  re-export it, and a HAR cannot import a module it does not declare: a probe file in `cylwebview` with
  `import { CYLPlaceholderHUD } from 'cyl-table-view-place-holder'` failed in `hvigorw assembleHap` with
  `Cannot find module 'cyl-table-view-place-holder'`. Rule 6 allows one dependency, so nothing is drawn while a page loads. Closing it:
  a loading / progress API in CYLSearch's HarmonyOS library, or a re-export of the HUD.
- TODO (CYLSearch): the page lifecycle. The same probe with `import { LifecycleRegistry } from 'cyl-dealloc-block-executor'` failed with
  `Cannot find module 'cyl-dealloc-block-executor'`. On Android the jar comes along through `api` dependencies; here the import of a
  module that the HAR does not declare failed in the build.
  So no page scope and no teardown blocks exist on HarmonyOS, and the dispatcher's `releasePageCallbacks()` of Android has no
  counterpart here. Closing it: a re-export in CYLSearch's library (or the owner allows this core a second dependency).
- TODO (CYLSearch): no failure state. The error page is the empty view of `CYLSearchTableView`: the "no results" magnifier icon, the
  core's own title "The page could not be loaded", the error text of ArkWeb (`ERR_CONNECTION_REFUSED`, `HTTP 404`) and Retry. `CYLSearchTableView.showEmptyViewScenario(scenario)` exists,
  but its parameter type `CYLPlaceholderScenario` (`LoadFailedWithHint`, `RetryOutlinedButton`, …) is not re-exported, so this core cannot
  name one, and the method takes no Retry handler. Closing it: re-export the type, and a failure state with a retry handler.
- TODO (CYLSearch, cylplaceholder): refresh for content without a `Scroller`. `CYLSearchRefreshComponent` decides "at the top" from
  `scroller.currentOffset()`. The core gives it a `Scroll` that never moves and switches the handler from `Web.onScroll`. A drag that
  starts with the page scrolled down and goes past the top ends in a reload (seen on the emulator; the Android `OnEdge` gap).
  Closing it: an "is at the top" callback in the refresh API, and the start of the drag recorded.
- TODO (CYLSearch): the field has no select-all-on-focus property. The core calls `textField.setTextSelection` 100 ms after
  `searchBarViewDidBeginEditing`: at once, the selection was dropped and typed text was inserted into the old address (seen on the
  emulator: `http://localholocalhost:8766/tall.htmlst:8766/missing.html`). Also missing, as on Android: scheme completion (in the core),
  a loading state with a way to stop, one URL preset; and on HarmonyOS only, properties for autocorrection and autocapitalisation.
- TODO (the example, not a library): the two check images are SVG, which the tag list draws in one tint, so a passed and a failed
  check differ by shape only. Bitmaps (PNG) should keep a green and a red mark; not tried.
- The pins differ from Android's (above). Closing it: one set of commits for all platforms once CYLSearch's HarmonyOS library builds
  with the newer ones.

### Limits, HarmonyOS / 鸿蒙的已知限制

- `Web.onPageBegin` arrives when the response is committed: during the 4 seconds of `/slow.html` the page was blank, and the field
  showed its placeholder (first load) with no sign of loading.
- For a refused connection the order was `onPageBegin`, `onErrorReceive`, `onPageEnd`; for HTTP 404 it was `onHttpErrorReceive`,
  `onPageBegin`, `onPageEnd`. The container keeps the error page through a page start that follows a failure of the same address.
- ArkWeb loads its own error page under the placeholder, and the bridge script runs in it (`bridge ready` in the log).
- An HTTP error (status 400 or more) of the main frame shows the error page too, and so covers the server's own error page.
- The refresh header's texts come from cylplaceholder and were Chinese on the emulator (system language Chinese).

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
  on into the pull (seen on the emulator). Closing it: record the start of a drag for any content view. Still open in the library. Until then
  the core guards it itself, with public API only (`CYLWebViewContainer`: the scroll position of the web view at `ACTION_DOWN` and
  `CYLRefreshLayout.setScrollBoundaryDecider`; on the emulator the same drag reloads when it starts at the top and does not when it starts after the page was scrolled down);
  when `OnEdge` works for any content view the guard becomes `header.triggerMode = OnEdge`, which `CYLSearchView.setRefreshHandler` would have to expose.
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

- The engine alone (a `CYLWebView` outside `CYLWebViewContainer`, and so the Flutter and React Native plugins) does not run the page cleanup:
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
- 2026-12-12, Android, two small issues and the container as a class (branch `feat/cross-platform`, not committed by this session).
  **[CN]** Android：两个小问题，以及把容器改为普通类（本会话未提交）。
  - Core: `CYLWebViewContainer` (new) holds what `CYLWebViewActivity` did; `CYLWebViewActivity` hosts it and forwards its protected open methods;
    `CYLWebViewFragment` (new) hosts it for CYLTabBarController, whose pages are fragments ([Examples.md](Examples.md), log). No new dependency.
  - Pull to refresh: a drag that started mid-page and passed the top reloaded (the `OnEdge` gap). That limit is what blocked it:
    `CYLRefreshTriggerMode.OnEdge` never learns where a drag starts on a WebView. The container now records the scroll position at `ACTION_DOWN`
    and answers `CYLRefreshLayout.setScrollBoundaryDecider` (public). The gap stays listed for the library.
  - Check list: the example's `CYLTagListView` showed an empty rounded bar before the first report. It is now `GONE` until there are tags (the
    Self-check page of the example; an empty `CYLTagListView` with no title still draws its board, not looked into in CollectionViewClassifyMenu).
  - Ran (Gradle 9.4.1, JDK 17): `gradle -p Example-Android :cylwebview:testDebugUnitTest :app:assembleDebug`: `BUILD SUCCESSFUL in 1m 2s`; 26 tests,
    0 failed (13, 6, 7). `./gradlew :app:assembleDebug -PreactNativeArchitectures=x86_64` in the React Native example: `BUILD SUCCESSFUL in 12s`
    (`CYLWebViewFragment.class` is in the plugin's build folder). `flutter build apk --debug`: `√ Built build\app\outputs\flutter-apk\app-debug.apk`.
  - Emulator (`emulator-5558`, the Browser tab of the new example, `scripts/origin-test-server.js`, count of `REQUEST GET /tall.html`):
    typed `localhost:8765/tall.html`, 1; a 500 px swipe up, then `input swipe 540 500 540 2000 2500` (down, past the top), 1; a pull at the top, 2;
    a 400 px slow swipe up, then the same long drag, 2; the same long drag again, now starting at the top, 3. So that drag reloads when it starts at
    the top and not when it starts with the page scrolled down (the pull past the top is shorter then, by what the page was scrolled). How far the page
    was scrolled before each drag was not measured (a screenshot after the first swipe shows the top line gone).
  - Emulator, the check list: two screenshots taken within about a second of opening the Self-check page (before the report) show the page down to the
    tab bar and no bar; after the report the six tags.
  - Emulator, the container inside the tab (`CYLWebViewFragment`), after the move: `--es url http://localhost:8765/slow.html`: the HUD box with its
    progress bar after 3 seconds, then the page; `localhost:8799/`: "Something went wrong" with Retry over the page; `localhost:8765/missing.html`
    (404) and Retry: `REQUEST GET /missing.html` 1, then 2; `localhost:8765/tall.html` after it: the page, no placeholder; typing `example.org`, then
    Cancel: the field shows `http://localhost:8765/tall.html` again; no `AndroidRuntime` line.
  - Not run: the Flutter and React Native examples on the emulator; a pull on a page that scrolls an inner element; a fling that ends at the top
    followed at once by a pull; the header during a pull on `/slow.html` again; `CYLWebViewActivity` with a theme that has an action bar; a phone.
- 2026-12-12, Mini Program (`CrossPlatform/wechat-miniprogram-cylwebview`; branch `feat/cross-platform`, not committed by this session).
  Written, not run in WeChat; details in "Mini Program" above. The score line is unchanged: nothing here reaches a level that needs an emulator.
  **[CN]** 小程序：已编写，未在微信中运行（本会话未提交）；细节见上文“Mini Program”一节。评分不变。
  - Added: `src/core/cyl_web_address.js`, `src/core/cyl_web_address_history.js`, `src/cyl-web-address-bar` (core); the example's `pages/address`,
    `pages/error`, `utils/`, two check images; `pages/index` now takes `url`, binds `load` and `error`, hands `report` to the session; four
    commit keys in `package.json`; `example/scripts/cyl_install_components.js` installs the four libraries by commit.
  - Ran (Windows, Node, in the package folder): `npm test` with the libraries installed: `# tests 72`, `# pass 72`, `# fail 0`, `# skipped 0`,
    and `resolved: 16 components (pages included), 113 scripts` (every `usingComponents`, generic default and `require` the three pages reach).
    Without `miniprogram_npm`: `# pass 68`, `# skipped 4`. Before this change the package had 52 tests; they still pass.
  - Ran: `node scripts/cyl_install_components.js` in `example/`, once with the four `CYL_*_DIR` variables (local extractions of the pinned
    commits) and once over the network with `CYL_VENDOR_DIR` outside the worktree: 19 seconds, five `installed:` lines, and `git rev-parse HEAD`
    of the four checkouts gave `76024bdb…`, `37c52061…`, `596bf98d…`, `91fcc49f…`. The default location `example/vendor/` was not used in a run.
  - The four tests that need the libraries run the pages with `Page()` and `wx` replaced by stubs and the libraries' real JavaScript
    (`withLifecycle`, the suggestion cache, the placeholder catalog, `tag-model.makeTag`): Go and a history tag call `wx.navigateTo`; a report set
    after `onShow` gives "Self-check: 1 of 2 passed" and two tags; `onUnload` removes the session listener (`cylController.isDetached` true); on
    `pages/index` the unload resets the engine and a queue handed over after it still delivers `report`; `onPageError` calls `wx.redirectTo` the
    error page; Retry redirects back.
  - Not run: anything in WeChat or its DevTools (no real AppID, no business domain; DevTools not started). So unverified: every template
    (`.wxml`), the libraries' components at these commits, the attribute spellings in the templates, the keyboard, Go, Cancel, the order of
    `bindmessage`, `onUnload` and `onShow`, `binderror`, the pull on the error page, the colours of the check images in a tag, whether DevTools accepts the object spread and `WeakRef` in
    CYLDeallocBlockExecutor's files at `91fcc49f`, and whether a
    Mini Program that uses only `cyl-web-view` compiles without CYLSearchViewController installed.
- 2026-12-12, HarmonyOS, core then example (`CrossPlatform/harmonyos-cylwebview`; branch `feat/cross-platform`, not committed by this session).
  Details in "HarmonyOS" above. The score line is unchanged: it is another session's to recount.
  **[CN]** 鸿蒙：先核心，后示例（本会话未提交）；细节见上文“HarmonyOS”一节。评分行未改动。
  - Dependency: `scripts/sync-sub-repositories.sh` (new) checks the commits written in the root `oh-package.json5`
    (`cylSearchViewControllerCommit` `76024bdb`, `cylTabBarControllerCommit` `b10d4702`, `cylTableViewPlaceHolderCommit` `7dbe5e1f`,
    `collectionViewClassifyMenuCommit` `c8e913ff`) out into the git-ignored `vendor/CYLSearchViewController/`, in the shape of that
    repository's `harmonyos/` folder. `cylwebview/oh-package.json5`: `cyl-search-view-controller` only. `entry`: also
    `cyl-collection-view-classify-menu`. Run with the four `CYL_*_DIR` variables (local clones): seven lines such as
    `cylsearch 76024bdb9 -> vendor/CYLSearchViewController/cylsearch`. The fetch over the network was not run.
  - Added: `CYLWebViewContainer.ets`, `CYLWebViewAddress.ts` and its test; five optional callbacks in `CYLWebView.ets`. Example:
    `pages/Index.ets` uses the container and shows the report as a `CYLTagListView` below it; `DemoModule` hands the report to the page.
  - Ran (Windows, DevEco Studio's hvigor and ohpm, Node 22.23): `ohpm install --all`, then
    `hvigorw assembleHap --mode module -p product=default -p buildMode=debug --no-daemon`: `BUILD SUCCESSFUL` (warnings from the vendored
    modules only). `node --test` in `cylwebview`: `# tests 33`, `# pass 33`, `# fail 0` (29 before, 4 new for `cylAddressForInput`).
  - Emulator (`127.0.0.1:5555`, API 21, started by another session; `scripts/origin-test-server.js` on 8766 with `hdc rport tcp:8766 tcp:8766`,
    because 8765 was in use by another session's server; hilog tag `CYLWebViewDemo`; input with `uitest uiInput`):
    - The bundled page: `report {"globals":true,"syncCall":true,"ajaxHookOff":true,"promptCancelled":true,"call":true,"failure":true,"event":true}`;
      the field shows `resource://rawfile/web/index.html`; "Self-check: 7 of 7 passed" and seven tags (screenshot).
    - `--ps url http://localhost:8766/slow.html`: after 2.5 seconds a blank page, no HUD, the field shows its placeholder (screenshot);
      after 7 seconds the page, the field shows the address. Log: `progress 10`, then `page begin`, `address`, `progress 70`, `page end`.
    - Typing `localhost:8766/tall.html` (URL keyboard with `www.` and `.com` keys, Cancel shown; screenshot) and Enter: the field shows
      `http://localhost:8766/tall.html`, one `REQUEST GET /tall.html`.
    - `/tall.html`, the count of `REQUEST GET /tall.html` after each step: loaded, 1; a pull at the top, 2; scrolled down, then a short
      drag down, 2 (no reload). In a second run: loaded, 3; one long drag down that started with the page scrolled down and went past
      the top, 4 (the gap above).
    - `/slow.html`, a pull at the top: the refresh header (Chinese texts, screenshot), a third `REQUEST GET /slow.html` (2 before), the
      header gone after the load.
    - `--ps url http://localhost:8799/` (nothing listens): `load failed http://localhost:8799/ ERR_CONNECTION_REFUSED`; "The page could not be
      loaded", `ERR_CONNECTION_REFUSED`, Retry over the page (screenshot). The same after typing `localhost:8799/`.
      `/missing.html` (404): `load failed … HTTP 404`, the placeholder; Retry: `REQUEST GET /missing.html` 2 to 3, the placeholder again.
    - After the error, typing `localhost:8766/index.html`: the placeholder is gone,
      `report {"globals":true,"cookie":true,"syncCall":true,"ajaxHookOff":true,"promptCancelled":true,"call":true,"failure":true,"event":true}`,
      eight tags (screenshot). Then the system Back key: the page before it (`localhost:8799`) and its error page again.
    - Typing `example.org` without Enter, then Cancel: the field shows the page's address again.
    - `--ps origins http://localhost:8766`: `http://localhost:8766/index.html` reports all eight true; `http://127.0.0.1:8766/index.html`
      shows "no bridge in this web view" and logs no `bridge ready`.
    - Found and fixed on the way: an HTTP error arrives before `onPageBegin`, which removed the error page (`failedBeforeBegin`);
      select-all at the moment of focus was dropped (now 100 ms later).
  - Mistake of this session: in one run a tap, a text and an Enter key were sent while another session's example was in the
    foreground of the shared emulator, so they went to that app. Every later run started this example first.
  - Screenshots (local, not in the image repository): `life-harmony-default.jpeg`, `-slow-2s`, `-slow-7s`, `-typing`, `-typed-loaded`,
    `-refresh`, `-error`, `-error-404`, `-error-retry`, `-error-recovered`, `-back`, `-cancel`, `-origin-denied`.
  - Not run: a phone; a release build; a signed HAP; dark mode; a redirect; a page that scrolls an inner element; `addressBar: null`;
    `CYLWebViewContainer` in another app; the sync script over the network; the workflow on GitHub. The steps before the last build
    (HTTP 404 with Retry) were not repeated with the final build; the change after them is the 100 ms delay of the selection only.

- 2026-12-13, Flutter and React Native, Android side (`CrossPlatform/flutter_cylwebview`, `CrossPlatform/react-native-cylwebview`; branch `feat/cross-platform`, not committed by this session; `Example-Android` unchanged).
  **[CN]** Flutter 与 React Native 的 Android 侧：两个插件的平台视图改为承载核心的容器 `CYLWebViewContainer`（地址栏、进度 HUD、错误页、下拉刷新、页面生命周期），
  并提供开关与事件；两个示例用 CollectionViewClassifyMenu 的 Flutter / React Native 包把自检结果显示为标签列表。以下各项均在模拟器上看到；未运行的列在最后。
  - Plugins: the platform view of each is the container's view instead of the bare `CYLWebView`. Flutter: `CYLFlutterWebView` holds a subclass of the container; the
    widget has `addressBarVisible` and `refreshEnabled` (both default true, may change later), the controller has `address`, `onAddressChanged`, `loadState` and
    `onLoadStateChanged` (`CYLWebViewLoadState`: started, progress, finished, failed). React Native: `CylwebviewView` is now a `FrameLayout` that holds the container
    (it was a subclass of `CYLWebView`; `CYLWebViewHost.onWebViewCreated` still gets the `CYLWebView`); the codegen spec has the props `addressBarVisible` and
    `refreshEnabled` (`WithDefault<boolean, true>`) and the events `onAddressChange` and `onLoadStateChange`. The address field is hidden by hiding its toolbar; refresh
    is switched with `CYLRefreshLayout.setEnableRefresh`. No change in the core.
  - Flutter keeps its sync-call guard (`inJsPrompt`) by setting a `CYLWebChromeClient` of its own in `onWebViewCreated`; it forwards progress and title to the same
    container hooks as the container's client. React Native lays the container's views out itself (`requestLayout` posts a measure and layout), because React Native
    does not lay out native children. Both wrap a context without an AppCompat theme in `Theme.AppCompat.DayNight.NoActionBar`.
  - Ran: `flutter test` 17 pass, `flutter analyze` clean (package and example); `npm test` 11 pass, `yarn tsc` clean; `flutter build apk --debug` (built; the APK that ran was built again with `--target-platform android-x64`);
    `./gradlew :app:assembleDebug -PreactNativeArchitectures=x86_64`: `BUILD SUCCESSFUL in 57s`.
  - Emulator (`emulator-5558`, API 37; `scripts/origin-test-server.js 8791`, `adb reverse`; addresses typed into the native field with `adb shell input text` and Enter), the same in both examples:
    - Launch, the bundled page: Flutter `CYLWebViewDemo report {globals: true, syncCall: true, ajaxHookOff: true, call: true, failure: true, event: true}`; React Native
      `CYLWebViewDemo report {"globals":true,"syncCall":true,"ajaxHookOff":true,"failure":true,"call":true,"event":true}`. After a tap on the page's own input and `input text hello`: `textInput` true in both.
    - `localhost:8791/index.html`: the field shows `http://localhost:8791/index.html`, the events `address`, `load started`, `load finished` arrive, and the report has `cookie` true (seven checks true).
    - `localhost:8791/slow.html`: the HUD with its progress bar is over the old page until the answer arrives. `load started` arrives only then (`WebViewClient.onPageStarted`
      is called when the response is committed), so until then the old page's check list stays.
    - `http://localhost:8799/`: the error page ("Something went wrong", Retry) and `load failed http://localhost:8799/ net::ERR_CONNECTION_REFUSED`, then `load finished`.
    - `localhost:8791/tall.html`, a swipe down from the top: the server printed a second `REQUEST GET /tall.html`.
    - Screenshots (local): `life-flutter-1-launch.png` to `life-flutter-7-tall-after-pull.png`, `life-rn-1-launch.png` to `life-rn-6-tall-after-pull.png`.
  - Not run: `addressBarVisible` false and `refreshEnabled` false on the emulator (unit tests cover only the Dart calls); Retry; an HTTP 404; a pull that starts in the middle of the page;
    Back; a redirect; a sync call to a Dart or JavaScript module (the guard); dark mode; the lifecycle cleanups (no Dart or JavaScript API for them); a release build; a phone; anything on iOS.
