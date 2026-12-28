# Page load lifecycle, its visuals and its libraries (tag: `lifecycle`)

Full text of the `lifecycle` rules. [AGENTS.md](../../AGENTS.md) keeps the summary. Added 2026-12-12 by the owner. Read this
file when a task touches what the web view shows while a page loads, fails or refreshes, the lifecycle of a page or of
its JavaScript, or the dependencies of the core on CYLSearch, CYLTableViewPlaceHolder and CYLDeallocBlockExecutor.

- Prompt (verbatim, 2026-12-12): "webview 里面的网页加载生命周期， 视觉展示， 包括进度应使用 cylplaceholder 库， 如有必要修改，  cylplaceholder 库里的样式以满足该项目需求。
  最优解为使用CYLSearch库，协调webview搜索（CYLSearchBarView），以及加载进度提示（使用 cylplaceholder 库HUD）， 以及webview加载异常（使用 cylplaceholder 库异常页面展示），以及webiew支持下拉刷新（使用 cylplaceholder 库CYLRefresh），
  webview 里面的网页加载生命周期 ， html JS 生命周期， 应通过CYLDealloc库进行管理， 如有必要更新 CYLDealloc 来支持 对 html JS 生命周期的管理。
  所以为了更新cylplaceholder 以支持webview的视觉展示， 应先后更新， cylplaceholder  与CYLSearch。 而本项目core代码库直接依赖的应该是 CYLSearch， 而CYLSearch core内部依赖了 cylplaceholder  。"
- Prompt (English): "What the web view shows during the load lifecycle of a page, progress included, uses the cylplaceholder
  library (CYLTableViewPlaceHolder); change its styles if this project needs it. The best solution uses the CYLSearch library to
  coordinate the search of the web view (CYLSearchBarView), the loading progress (the HUD of cylplaceholder), a failed load
  (the error page of cylplaceholder) and pull to refresh (CYLRefresh of cylplaceholder). The load lifecycle of the page and
  the lifecycle of its HTML and JavaScript are managed through the CYLDealloc library (CYLDeallocBlockExecutor); update
  CYLDealloc if that is needed to manage the HTML and JavaScript lifecycle. So, to make cylplaceholder support the visuals of
  the web view, update cylplaceholder first and CYLSearch second. The core of this project depends directly on CYLSearch;
  CYLSearch's core depends on cylplaceholder."
- Added 2026-12-14 by the owner (rules 9-15); the verbatim prompt is in [docs/Lifecycle.md](../Lifecycle.md), task of
  2026-12-14.
- Skill: `cyl-webview-lifecycle` (`docs/instructions/skills`).

## Rules

1. **Visuals of the load lifecycle come from CYLTableViewPlaceHolder** (cylplaceholder), never from a system control or a
   view of your own: loading progress is its HUD, a failed load is its error page, pull to refresh is its CYLRefresh.
2. **CYLSearch coordinates them.** The search and address field (`CYLSearchBarView`), the progress HUD, the error page and
   pull to refresh are driven together through CYLSearch's core, so an app gets one consistent behaviour.
3. **A style the web view needs and cylplaceholder lacks is added in cylplaceholder**, in its core, with its tests and a
   pull request there. It is not drawn in this project.
4. **Order of updates: cylplaceholder first, then CYLSearch** (which pins the new cylplaceholder commit and exposes what
   the web view needs), then this project pins CYLSearch. Each by commit (`examples`, rule 5).
5. **Lifecycles go through CYLDeallocBlockExecutor** (CYLDealloc): the load lifecycle of a page, and the lifecycle of its
   HTML and JavaScript (what is registered for a page is released when the page goes away: navigation, reload, the web
   view's destruction). What CYLDealloc lacks for the HTML and JavaScript lifecycle is added in CYLDealloc, with a pull
   request there.
6. **The core of this project depends directly on CYLSearch and on CYLTabBarController** (the flat tab bar of
   `CYLWebBrowserViewController`, `traits: []`, no Lottie; owner, 2026-12-13, docs/TabBar-Navigation.md), and only through
   CYLSearch on cylplaceholder (CYLSearch's core depends on it). The core does not name cylplaceholder as a dependency of
   its own, and CYLSearch never depends on CYLTabBarController.
7. **Every platform**, in the order core first, then example. A platform where a library has no such part yet stays
   `TODO` in the status table of [docs/Lifecycle.md](../Lifecycle.md); it is not faked. iOS is the Mac session's.
8. **Other repositories**: work there on a new branch and worktree, follow that repository's own instruction files, tell
   the session that works there, push before pinning.
9. **One progress value drives the whole load UI.** From the start of a URL load to its end there is one value from 0 to 1
   (the web view's `estimatedProgress`, held by CYLSearch's page load state). Every piece of loading UI is bound to it and
   triggered by it; none keeps a timer or a progress of its own.
10. **Top HUD bar**: a thin bar at the top edge whose width follows that value.
11. **The search icon of `CYLSearchBarView` animates while the page loads** and stops when the load ends.
12. **Built-in animated search icons for every engine**: Lottie, GIF, Rive, PAG and SVGA, each a magnifier that moves,
    shipped inside CYLSearch. The Rive one is the `SEARCH` artboard of `icons.riv` in the CollectionViewClassifyMenu
    example (state machine `SEARCH_Interactivity`, input `active`; white strokes, so tint or background must be checked).
13. **The engine the app loaded decides the icon.** Exactly one engine present: its resource. Several: the app names the
    one to use (`preferredSearchIconEngine`); while none is named, the frame animation of rule 14 plays.
14. **No engine: the static image of today, animated frame by frame** so that the motion matches the Rive one.
15. **Ownership**: icon resources, engine choice and the frame animation belong to CYLSearch (rule 3 applies: not drawn
    in this project). This project passes the progress value and the app's choice through.

Amendment to rule 6 (owner, 2026-12-15): the core may also depend on our own network library CYLCURLNetworking (pinned by commit until it tags a version): product `CYLLocalProxy` (HTTPDNS for web pages, `CYLWebHostMapping`, no Cronet binary) and, for the requests the JavaScript bridge takes over, product `CYLCronet` (opt-in). See docs/TabBar-Navigation.md, "TODO (2026-12-15): our own network library".
