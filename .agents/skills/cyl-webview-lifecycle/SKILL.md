---
name: cyl-webview-lifecycle
description: "Use when a task touches what the web view shows while a page loads, fails or refreshes (progress HUD, error page, pull to refresh), the lifecycle of a page or of its HTML and JavaScript, or the core's dependencies on CYLSearch, CYLTableViewPlaceHolder (cylplaceholder) and CYLDeallocBlockExecutor (CYLDealloc)."
---

# Page load lifecycle through CYLSearch, cylplaceholder and CYLDealloc

Full rule: [docs/instructions/lifecycle.md](../../../docs/instructions/lifecycle.md) (tag: `lifecycle`). Status: [docs/Lifecycle.md](../../../docs/Lifecycle.md).

## Steps

1. Read the tag file in full. For an example, also read [docs/instructions/examples.md](../../../docs/instructions/examples.md) in full first.
2. For the platform, look up the public API of each part: the HUD, the error page and CYLRefresh in CYLTableViewPlaceHolder;
   what CYLSearch's core exposes of them; CYLDeallocBlockExecutor. Write down what exists and what does not.
3. A gap is closed in the library that owns it, in this order: cylplaceholder, then CYLSearch, then CYLDealloc where the
   gap is about lifecycles. New branch and worktree there, its own instruction files, a pull request, tell its session.
4. Pin the new commits (never a version, branch or tag), CYLSearch only in this project's core.
5. Wire the core: the address field, progress, failure and refresh through CYLSearch; page and JavaScript lifecycle
   through CYLDealloc. Then the example.
6. Build every package that compiles the core's sources again (the Flutter and React Native plugins).
7. Verify on an emulator: a slow page shows the HUD, an unreachable address shows the error page, a pull reloads, and what
   a page registered is released when it goes away. Update the status table only for what was seen.

## Loading UI (rules 9-15 of the tag file)

1. Take one value: `WKWebView.estimatedProgress` into CYLSearch's `CYLSearchPageLoadState.progressChanged(_:)`.
2. Bind the top HUD bar and the search icon animation to that state; start on load, stop on finish, failure and leave.
3. Icon: the loaded engine's built-in resource (the app names one when several are loaded); without an engine, the static
   image with frame animation. Missing pieces go into CYLSearch.
4. Verify with `/slow.html` of the demo server: the bar moves with the value and the icon moves only while loading.
