# CYLWebViewController port of KKJSBridge / KKJSBridge 移植任务

Branch: `feat/cylwebview-port`. Task log (AGENTS.md, tag `task-workflow`): every task is written here before it starts,
and turned into `DONE` with its evidence at the end.

## Context / 背景

- **[EN]** The repository used to hold the 2015 CYLWebViewController demo (Safari-like toolbar, PureLayout). The owner
  copied in KKJSBridge 1.3.9 (karosLi/KKJSBridge, MIT, upstream HEAD `477e62e`, byte-identical except `README.md`), the
  old demo now lives in `CYLWebViewControllerExample/`, and the instruction files (`AGENTS.md`, `CLAUDE.md`, `docs/`)
  were copied from CYLTabBarController. `issues/` holds 22 saved upstream issue pages and a Notion export of the
  owner's WKWebView talks (`issues/enhancement/`); it stays out of git (personal export, third-party slides).
- **[CN]** 仓库原为 2015 年的 CYLWebViewController 示例。负责人拷入了 KKJSBridge 1.3.9（MIT），旧示例移到
  `CYLWebViewControllerExample/`，说明文件从 CYLTabBarController 拷来。`issues/` 不入库。

## Owner prompt (verbatim) / 负责人原话

> 任务1 ， 将从CYLTabBarController copy  过来的docs 以及instructions相关文件（agents claude ）将其改造为CYLWebViewController 专属。 任务2 ， 根据 issues 文件夹， 修复里面所有的issues。 任务3， 根据命名规范， 完成文件名， 方法名的修改。任务4， 更具 enhancement/Volumes/obsidian/chenyilong/chenyilong/CYLWebViewController/issues/enhancement 文件夹完成里面的待修复部分。以及优化部分。

English: Task 1, turn the docs and instruction files (AGENTS, CLAUDE) copied from CYLTabBarController into
CYLWebViewController-specific ones. Task 2, fix all issues in the `issues` folder. Task 3, rename files and methods
by the naming rules. Task 4, implement the to-fix and optimization parts of `issues/enhancement`.

## Decisions (owner may overrule) / 决策

1. Work on `feat/cylwebview-port`, never on `master`; one pull request.
2. Baseline commit = upstream code unchanged + upstream `LICENSE` (MIT, Copyright (c) 2019 Karosli) kept verbatim.
3. Tab-bar documents copied into `docs/` (202 MB with images) are not committed; they stay in CYLTabBarController.
4. ~~The core stays Objective-C (surgical port); no Swift rewrite was asked for.~~ Overruled by the owner on
   2026-12-12: see task 5 (all Objective-C becomes Swift) and task 6 (Swift Package Manager replaces CocoaPods).
5. Renaming `KK` to `CYL` keeps the old JS global `window.KKJSBridge` as an alias so existing H5 pages keep working.
6. The iOS deployment target is raised from 8.0 to 15.0: current Xcode cannot build below it.
7. Wire strings (`KKJSBridgeMessage` handler, `window.prompt` key `KKJSBridge`, `KKJSBridge-RequestId`, the
   `window.KKJSBridge` global) stay unchanged in the rename; `window.CYLJSBridge` is added as an alias.
8. Private-API Cookie Hook ideas from `issues/enhancement` ship opt-in, off by default.

## Rubric / 评分

| Task | 100 | 60 |
|:---|:---|:---|
| 1 docs + instructions | AGENTS/CLAUDE/instructions describe this library only; every path they name exists; no tab-bar terms left | AGENTS/CLAUDE rewritten; tab-bar docs removed |
| 2 issues | every one of 22 issues has a row: fixed with a test, or answered in FAQ, or not reproducible with reason | every real defect (#65 #75 #81 #87 #79 #67 #71) fixed or documented |
| 3 naming | no `KK` prefix in file, class, method names; builds; JS global aliased | core classes and files renamed; builds |
| 4 enhancement | each to-fix item implemented or recorded as out of scope with reason | form-submit body loss + cookie notes handled |

## TODO

- [x] Task 1 DONE (score 90): `AGENTS.md`, `docs/instructions.md`, `docs/README.md`, `CHANGELOG.md` and the tag files
  rewritten for this library; 9 tab-bar tag files and every tab-bar document / image removed (all were byte-identical
  copies of `CYLTabBarController/docs` and `CYLTabBarController/assets`, checked with `diff -rq` and `cmp`).
  Missing 10: `docs/Issues.md`, `docs/FAQ.md`, `docs/Enhancements.md` named by the rules are written in tasks 2 and 4;
  `README.md` is rewritten after the rename (task 3).
- [x] Task 2 DONE (score 100; Evidence 2026-12-12: `xcodebuild test`, scheme `CYLWebViewController-Unit-Tests`, iPhone 17 Pro simulator, 13 tests, 0 failures. End to end, same day: `Tests/CYLWebViewControllerEndToEndTests.m` runs a local HTTP server; 17 tests, 0 failures: requests pass through `NSURLProtocol` on the iOS 26 runtime (#87), the POST body arrives, 302 goes back to the web view with its cookie saved (#66, #71), 307 keeps the body): 9 code fixes (#64 #65 #66 #75 #78 #81 #87, plus
  #71 / #79 hardening), upstream PR #72 ported, 3 more defects; every issue has a row in `docs/Issues.md`; answers in
  `docs/FAQ.md`; tests in `Tests/CYLWebViewControllerIssueTests.m`. TypeScript toolchain pinned (TypeScript 4.9,
  rollup 2.79, plugin-typescript 8.5; the 2020 versions no longer build), `TS/dist` and `JS/` rebuilt from `TS/src`.
- [ ] Task 3 (score 90; the test batch above passed after the rename. Missing 10: the `CYLWebViewControllerDemo` app scheme is not built yet): `scripts/rename-kk-to-cyl.py` (re-runnable) renamed 79
  paths; no `KK` identifier is left in `.h` / `.m` / project files; see "Rename map" below.
- [x] Task 4 DONE (score 100; the test batch above passed; the 307 item is verified by `testRedirect307KeepsTheBody`): every item of `issues/enhancement` has a row in
  `docs/Enhancements.md`; two code changes (submit-event form hook, opt-in cookie deletion sync) with tests.
- [ ] Task 5 (added 2026-12-12)
- [ ] Task 6 (added 2026-12-12)
- [x] Task 7 DONE (score 100, added 2026-12-12). Owner prompt (verbatim): "创建 https://github.com/ChenYilong/ChenYilong/CYLWebViewController/docs/assets 附件存这里。 微微调整 instructions中相关的附件描述， 指向该文件夹". [EN] Create the folder
  `CYLWebViewController/docs/assets` in the image repository `ChenYilong/ChenYilong`, store attachments there, and
  adjust the attachment lines of the instruction files to point at it. Rubric: 100 = folder exists on `master` of the
  image repository and every attachment line (`AGENTS.md`, `docs/instructions.md`, `documentation.md`, `git.md`)
  names it; 60 = folder exists. Done: image repository commit `b20bd22` (folder with a `README.md`), four files
  updated. Not part of this task: the six demo `.gif` files in the repository root stay where they are.

## Tasks 5 and 6 (added 2026-12-12) / 任务 5 与 6

Owner prompts (verbatim) / 负责人原话:

> 变成语言， 选择上， 参考 CYLTabBarController 的选型， 将本项目现有的所有objc全部修改为Swift。 Android用kotlin ，

> iOS端上 移除 cocoapods 改为spm

English: (5) For the programming languages, follow CYLTabBarController's choices: change all existing Objective-C of
this project to Swift; Android uses Kotlin. (6) On iOS remove CocoaPods and use Swift Package Manager.

Order: after tasks 2 to 4 (tasks run in the owner's order). Context: the core is about 5,500 lines of Objective-C in
`CYLJSBridge/CYLJSBridge` (after the rename), the demo and `CYLWebViewControllerExample/` are Objective-C too, the pod
has three subspecs (`Core`, `AjaxHook`, `AjaxProtocolHook`) chosen by a preprocessor macro, and the tests run through a
CocoaPods test spec. There is no Android code in this repository yet.

| Task | 100 | 60 |
|:---|:---|:---|
| 5 Swift / Kotlin | no `.m` / `.h` left in the core, demo and example; Objective-C callers keep working (`@objc` names); all tests pass; the Android library exists in Kotlin with the same JSBridge API | the core is Swift and its tests pass |
| 6 SPM | `Package.swift` builds and tests with `swift build` / `xcodebuild`; the demo uses the local package; podspec, Podfile and the upload scripts removed; README install section rewritten | `Package.swift` builds the core and the tests run through it |

Open points to settle when the tasks start (recorded, not yet decided):

- "Android uses Kotlin": this repository has no Android code. Reading: an Android version of the library is to be
  written in Kotlin (as CYLTabBarController has one), not only a language rule for later.
- The two Ajax variants are picked by a macro today; Swift has no preprocessor macros across package boundaries, so
  they become two library products (or a runtime option).
- `+load`-time swizzling and `NSProxy` subclasses have no Swift form; CYLTabBarController keeps such pieces in a small
  Objective-C target with the reason written down.

## Rename map (task 3) / 改名对照表

| Before | After | Scope |
|:---|:---|:---|
| `KKJSBridge…` (classes, protocols, functions, constants, files, folders) | `CYLJSBridge…` | Objective-C, project files, podspec, JS file names |
| `KKWebView…` | `CYLWebView…` | same |
| `KKJSBridgeDemo` | `CYLWebViewControllerDemo` | demo project and folder |
| `KKAjaxHook`, `KKAjaxProtocolHook` (preprocessor macros) | `CYLAjaxHook`, `CYLAjaxProtocolHook` | podspec and sources |
| `KKJS_LOCK`, `KKJS_UNLOCK`, `KKJS_SAFE_DISPATCH_ASYNC_MAIN` | `CYLJS_…` | macros |
| `kk_engine` | `cyl_engine` | category property |
| `holderObject`, `reusedTimes`, `invalid` (category properties on `WKWebView`) | `cyl_holderObject`, `cyl_reusedTimes`, `cyl_invalid` | category properties |
| `_clearBackForwardList`, `handleSyncCallWithPrompt:…`, `configCustomUAWithType:…`, `safeClearAllCacheIncludeiOS8:` | `cyl_clearBackForwardList`, `cyl_handleSyncCallWithPrompt:…`, `cyl_configCustomUAWithType:…`, `cyl_safeClearAllCacheIncludeiOS8:` | category methods |
| `+KKJSBridgeRegisterScheme:`, `+KKJSBridgeUnregisterScheme:` | `+cyl_registerScheme:`, `+cyl_unregisterScheme:` | category methods on `NSURLProtocol` |
| pod `KKJSBridge` | pod `CYLWebViewController` | podspec |

Not renamed, on purpose / 有意保留:

- Wire strings shared by the built JS and native code, and globals that existing H5 pages call: the message handler
  name `KKJSBridgeMessage`, the `window.prompt` key `KKJSBridge`, the URL key `KKJSBridge-RequestId`,
  `window.KKJSBridge`, `window.KKJSBridgeConfig`, `window._KKJSBridgeXHR`. `window.CYLJSBridge` is added as an alias.
- Identifiers inside `TS/src` (they produce those globals); only the TypeScript file names changed.
- `componentViewWillLeavePool` / `componentViewWillEnterPool`: protocol methods that subclasses override.
- `CYLWebViewControllerExample/` (the 2015 demo: `BackArrowButton`, `CustomButton`, PureLayout) is renamed with the
  Swift rewrite of task 5, not twice.
