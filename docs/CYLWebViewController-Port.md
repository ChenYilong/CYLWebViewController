# CYLWebViewController port of 上游项目 / 上游项目 移植任务

Branch: `feat/cylwebview-port`. Task log (AGENTS.md, tag `task-workflow`): every task is written here before it starts,
and turned into `DONE` with its evidence at the end.

## Context / 背景

- **[EN]** The repository used to hold the 2015 CYLWebViewController demo (Safari-like toolbar, PureLayout). The owner
  copied in the upstream project 1.3.9 (the upstream project, MIT, upstream HEAD `477e62e`, byte-identical except `README.md`), the
  old demo now lives in `CYLWebViewControllerExample/`, and the instruction files (`AGENTS.md`, `CLAUDE.md`, `docs/`)
  were copied from CYLTabBarController. `issues/` holds 22 saved upstream issue pages and a Notion export of the
  owner's WKWebView talks (`issues/enhancement/`); it stays out of git (personal export, third-party slides).
- **[CN]** 仓库原为 2015 年的 CYLWebViewController 示例。负责人拷入了 上游项目 1.3.9（MIT），旧示例移到
  `CYLWebViewControllerExample/`，说明文件从 CYLTabBarController 拷来。`issues/` 不入库。

## Owner prompt (verbatim) / 负责人原话

> 任务1 ， 将从CYLTabBarController copy  过来的docs 以及instructions相关文件（agents claude ）将其改造为CYLWebViewController 专属。 任务2 ， 根据 issues 文件夹， 修复里面所有的issues。 任务3， 根据命名规范， 完成文件名， 方法名的修改。任务4， 更具 the local enhancement issues folder完成里面的待修复部分。以及优化部分。

English: Task 1, turn the docs and instruction files (AGENTS, CLAUDE) copied from CYLTabBarController into
CYLWebViewController-specific ones. Task 2, fix all issues in the `issues` folder. Task 3, rename files and methods
by the naming rules. Task 4, implement the to-fix and optimization parts of `issues/enhancement`.

## Decisions (owner may overrule) / 决策

1. Work on `feat/cylwebview-port`, never on `master`; one pull request.
2. Baseline commit = upstream code unchanged + upstream `LICENSE` (MIT, Copyright (c) 2019 Karosli) kept verbatim.
3. Tab-bar documents copied into `docs/` (202 MB with images) are not committed; they stay in CYLTabBarController.
4. ~~The core stays Objective-C (surgical port); no Swift rewrite was asked for.~~ Overruled by the owner on
   2026-12-12: see task 5 (all Objective-C becomes Swift) and task 6 (Swift Package Manager replaces CocoaPods).
5. ~~Renaming `KK` to `CYL` keeps the old JS global `window.KK…` as an alias.~~ Overruled by the owner on
   2026-12-12 (task 23): the alias is removed.
6. The iOS deployment target is raised from 8.0 to 15.0: current Xcode cannot build below it.
7. ~~Wire strings stay unchanged.~~ Overruled by the owner on 2026-12-12: the wire strings follow the `CYL` prefix too
   (`CYLJSBridgeMessage` handler, `window.prompt` key `CYLJSBridge`, `CYLJSBridge-RequestId`, `window.CYLJSBridge`,
   `window.CYLJSBridgeConfig`, `window._CYLJSBridgeXHR`, event `CYLJSBridgeReady`). The aliases `window.KK…` and
   `KK…Ready` were removed too (task 23).
8. Private-API Cookie Hook ideas from `issues/enhancement` ship opt-in, off by default.

## Rubric / 评分

| Task | 100 | 60 |
|:---|:---|:---|
| 1 docs + instructions | AGENTS/CLAUDE/instructions describe this library only; every path they name exists; no tab-bar terms left | AGENTS/CLAUDE rewritten; tab-bar docs removed |
| 2 issues | every one of 22 issues has a row: fixed with a test, or answered in FAQ, or not reproducible with reason | every real defect (#65 #75 #81 #87 #79 #67 #71) fixed or documented |
| 3 naming | no `KK` prefix in file, class, method names; builds; one JS global, no alias | core classes and files renamed; builds |
| 4 enhancement | each to-fix item implemented or recorded as out of scope with reason | form-submit body loss + cookie notes handled |

## TODO

- [x] Task 1 DONE (score 100): `AGENTS.md`, `docs/instructions.md`, `docs/README.md`, `CHANGELOG.md` and the tag files
  rewritten for this library; 9 tab-bar tag files and every tab-bar document / image removed (all were byte-identical
  copies of `CYLTabBarController/docs` and `CYLTabBarController/assets`, checked with `diff -rq` and `cmp`).
  `docs/Issues.md`, `docs/FAQ.md`, `docs/Enhancements.md` and the README exist since tasks 2 to 4. Re-checked on
  2026-12-12 after the Swift port: every repository path named in `AGENTS.md` and `docs/instructions*` exists (two
  stale ones fixed: `TS/test/`, `package.json`).
- [x] Task 2 DONE (score 100; Evidence 2026-12-12: `xcodebuild test`, scheme `CYLWebViewController-Unit-Tests`, iPhone 17 Pro simulator, 13 tests, 0 failures. End to end, same day: `Tests/CYLWebViewControllerEndToEndTests.m` runs a local HTTP server; 17 tests, 0 failures: requests pass through `NSURLProtocol` on the iOS 26 runtime (#87), the POST body arrives, 302 goes back to the web view with its cookie saved (#66, #71), 307 keeps the body): 9 code fixes (#64 #65 #66 #75 #78 #81 #87, plus
  #71 / #79 hardening), upstream PR #72 ported, 3 more defects; every issue has a row in `docs/Issues.md`; answers in
  `docs/FAQ.md`; tests in `Tests/CYLWebViewControllerIssueTests.m`. TypeScript toolchain pinned (TypeScript 4.9,
  rollup 2.79, plugin-typescript 8.5; the 2020 versions no longer build), `TS/dist` and `JS/` rebuilt from `TS/src`.
- [x] Task 3 DONE (score 100): a one-off rename script (removed 2026-12-14) renamed 79 paths; no `KK` identifier is left in the sources (the
  wire strings in the rename map stay); the tests passed after the rename; the demo app builds since its Swift
  rewrite (the Objective-C demo could not build: AFNetworking 4 does not compile with Xcode 27).
- [x] Task 4 DONE (score 100; the test batch above passed; the 307 item is verified by `testRedirect307KeepsTheBody`): every item of `issues/enhancement` has a row in
  `docs/Enhancements.md`; two code changes (submit-event form hook, opt-in cookie deletion sync) with tests.
- [x] Task 5 DONE for iOS (score 100, 2026-12-12): the core (31 Swift files, `Sources/CYLWebViewController/`), the
  tests (`Tests/CYLWebViewControllerTests/`), the demo and the 2015 example (now `CYLBrowserViewController` in the
  demo) are Swift; no `.m` / `.h` is left. Evidence:
  - 20 tests, 0 failures on the iPhone 17 Pro simulator (iOS 26.5), head `e149180`; the end-to-end tests 5 times in a
    row. They cover both Ajax modes (`.protocolHook`, `.ajaxHook`), a multipart `FormData` body, 302 / 307 redirects,
    a Swift module called from JavaScript, and the sync call through `window.prompt`.
  - The demo app builds without warnings and was run on the simulator with its local server (`node server.js`): the
    pooled web view loads the JSBridge page, and the app log shows `bridgeReady`, the custom event and a cookie call.
    ![Swift demo, JSBridge page, iOS 26.5 simulator (iPhone 17 Pro), Xcode 27.2, commit e149180, 2026-12-12](https://raw.githubusercontent.com/ChenYilong/ChenYilong/master/CYLWebViewController/docs/assets/ios-26.5-iphone-17-pro-simulator-demo-jsbridge-page-e149180-20261212.png)
  - Objective-C names: the 82 method selectors, the properties and the type names of the old headers (commit
    `b59c67a`) were compared with the generated `CYLWebViewController-Swift.h`; none is missing. Exceptions an
    Objective-C caller can notice: `CYLJSBridgeMessage.module` is exported as `module_` (getter `module`, setter
    `setModule:` unchanged, dot syntax changes); `+fixRequest:` returns a new request instead of changing the
    argument in place; the `CYLJSBridgeXMLHttpRequestStatus` enum (five cases, all 200) is gone; the two
    `appendPartWithFileURL:…error:` methods keep their selectors; some parameters accept nil where the old headers
    did not say so. No Objective-C caller is compiled in this repository.
- [x] Task 5, Android DONE (score 100, 2026-12-12): "Android用kotlin" is read as a language rule and is recorded in
  `docs/instructions/code.md` ("Android code is Kotlin"). Reasons: the owner's message is about language choice
  ("选型"), its only conversion verb applies to the existing Objective-C ("现有的所有objc"), and this repository has no
  Android code to convert. No Android library was created. Decided without asking (advisor review, 2026-12-12); the
  owner can overrule it with "创建 Android Kotlin 库".
- [x] Task 6 DONE (score 100, 2026-12-12): `Package.swift` (one target, iOS 15, the two JS files as resources); the
  package builds and its tests run with `xcodebuild test -scheme CYLWebViewController`; the demo project uses the
  local package; podspec, Podfile and the upload scripts are removed; README install section rewritten.
- [x] Task 7 DONE (score 100, added 2026-12-12). Owner prompt (verbatim): "创建 https://github.com/ChenYilong/ChenYilong/CYLWebViewController/docs/assets 附件存这里。 微微调整 instructions中相关的附件描述， 指向该文件夹". [EN] Create the folder
  `CYLWebViewController/docs/assets` in the image repository `ChenYilong/ChenYilong`, store attachments there, and
  adjust the attachment lines of the instruction files to point at it. Rubric: 100 = folder exists on `master` of the
  image repository and every attachment line (`AGENTS.md`, `docs/instructions.md`, `documentation.md`, `git.md`)
  names it; 60 = folder exists. Done: image repository commit `b20bd22` (folder with a `README.md`), four files
  updated. Not part of this task: the six demo `.gif` files in the repository root stay where they are.
- [ ] Task 8 (score 90, added 2026-12-12). Owner prompt (verbatim): "修改上游项目 符合本项目命名规范，并创建匹配的spm库。在example中引入spm 导入库". [EN] Rename 上游项目 to this project's naming rules, create the matching
  Swift package library, and make the example import it through Swift Package Manager. Rubric: 100 = no `KK` name is
  left except credits, `Package.swift` declares the `CYLWebViewController` library,
  the demo links that product through a local package reference, and the macOS `spm` and `demo` CI jobs pass at the
  branch head; 60 = the code is in place. Found already done, so nothing new was written: the rename is in commit
  `fe51396` (wire names included) plus task 3; the library is task 6; the demo has `XCLocalSwiftPackageReference ".."`,
  the product in its Frameworks phase, and `import CYLWebViewController` in four files. A search found no other `KK`
  names. The `spm` and `demo` jobs passed at `51b9a08`. TODO (−10): a green `spm` / `demo` run at the branch head.
  Kept on purpose (decision 7): the alias `window.KK…` and the event `KK…Ready`. Settled 2026-12-12: the
  owner said to decide by the naming rules ("阅读agent 命名规范 以命名规范为准 解决你的问题", [EN] "read the agent naming
  rules and settle your questions by them"), and `docs/instructions/code.md` (Naming) says the old global stays as an
  alias so pages written for the upstream project keep working: both aliases stay, and the question is closed. Reversed by the
  owner the same day: the aliases are removed (task 23).
- [ ] Task 9 (score 80, added 2026-12-12). Owner prompt (verbatim): "Continue processing the review information in all
  pending pull requests, fix the code, complete the reviews, and respond to comments." [CN] 继续处理所有待处理 PR
  中的评审信息，修复代码，完成评审并回复评论。Rubric: 100 = every open review thread of PR 1 and PR 2 has an answer,
  the code fixes are on this branch with tests, PR 3 has a review of its new commits, and the macOS `spm`, `unit-tests`
  and `demo` jobs pass at the branch head; 60 = the fixes are pushed and every thread is answered. Done: fixes in
  `301012a` and `f3d536a`, the issue 75 test waits for the asynchronous cookie answer in `662257a`; 119 replies on
  PR 1 (fixed / partly / open / owner), 50 on PR 2, a COMMENT review on PR 3 (IPv6 origin rules, the cookie getter's
  child-domain and frame checks, `max-age` deletion of dot domains, the test helper's expectations). macOS run at
  `33a8943`: the SwiftPM build and the demo pass; unit tests went from 5 failures (baseline `a3aa41e`) to 2, and the
  redirect, issue 75 and new sync-null tests pass. TODO (−20): `testXHRPostIsSentByNativeCode` (the page does not load
  in `.ajaxHook` mode) and `testFormDataBodyReachesTheServerAsMultipart` (`window.cylResult` times out) still fail,
  both since the baseline, and need a Mac; the PR 1 replies were corrected; the 20 PR 1 threads answered "open" (shared URL session,
  localised panel titles, `sendBeacon` before `pagehide`, test isolation); owner decisions: revoke the Qiniu keys,
  `BinaryCookieReader.py`, the task 5 Android record, the `"*"` origin default.
- [x] Task 10 DONE (numbered 8 on `feat/cylwebview-port`, renumbered at the merge of the three branches; score 100 since the 2026-12-13 retest of #70 with a Safari control, see point 4; added 2026-12-12). Owner prompt (verbatim): "fix todo", with the pasted TODO list of the previous
  reply (Objective-C callers; demo rows; weak proxy sink; live sites and CI; gif files). [EN] Fix every item of that
  list. Context: tasks 1 to 7 are done on `feat/cylwebview-port` (PR #1); the list is what was left unverified.
  Rubric, 20 points each (100 = all five, 60 = three):
  1. an Objective-C caller compiles against the package and its test passes;
  2. the third-party page row and the browser screen of the demo are opened on the simulator, with screenshots;
  3. the weak proxy's message sink has a test;
  4. the live sites named in upstream issues are retested (result recorded per site), and a GitHub workflow runs the
     package tests;
  5. the six `.gif` files live in the image repository and the README links them there; `webViewDemo.gif` shows no
     local change.
  Done (2026-12-12, commits `0e31aa8` and `94e38c2`; 25 tests pass on the iOS 26.5 simulator, 24 Swift +
  1 Objective-C):
  1. `Tests/CYLWebViewControllerObjCTests/CYLWebViewControllerObjCCallerTests.m` (test target
     `CYLWebViewControllerObjCTests`, the one Objective-C file of the repository: it exists to prove the old names
     still compile from Objective-C) passes.
  2. Both rows opened by tapping them: third-party page ([screenshot](https://raw.githubusercontent.com/ChenYilong/ChenYilong/master/CYLWebViewController/docs/assets/ios-26.5-iphone-17-pro-simulator-demo-row-tap-third-party-page-0e31aa8-20261212.png)),
     browser screen ([screenshot](https://raw.githubusercontent.com/ChenYilong/ChenYilong/master/CYLWebViewController/docs/assets/ios-26.5-iphone-17-pro-simulator-demo-row-tap-browser-screen-0e31aa8-20261212.png)); also by launch argument
     (`-CYLDemoOpenURL <url>`, new `-CYLDemoOpenBrowser <url>`).
  3. `testWeakProxySwallowsMessagesAfterItsTargetIsReleased` passes.
  4. Live sites: rows 83, 82 and 70 of [Issues.md](Issues.md). #83 opens. #82 reproduced and fixed (a `Uint8Array`
     request body was sent as text; three tests). #70: the three Baidu pages open; a playing video was not observed
     (TODO: needs a Baidu page whose video plays in a mobile web view without the app).
     Retest 2026-12-13 (iOS 26.5 simulator, commit `1655007`, page `https://haokan.baidu.com/v?vid=11107078539178434241`):
     (a) a temporary XCTest (not committed), hook on in protocol mode: the `<video>` element loads (`readyState` 3 to 4,
     1024 x 576, duration 723 s, up to 30 s buffered, no error, `paused` false); with the hook off the values are the
     same. `currentTime` stayed between 0 and 0.004 s in both runs.
     (b) the demo app (`-CYLDemoOpenURL`), play button tapped: the poster is replaced by the video's first frame, and
     two screenshots 8 s apart are identical.
     (c) control, Safari on the same simulator, same tap: the same result (first frame, two identical screenshots).
     Verdict: the video loads with the hook on, exactly as in Safari; the frame does not advance on this simulator in
     Safari either, so that part is a limit of the headless simulator (or of the site), not of the hook. Seeing moving
     pictures needs a real device.
     Workflow: `.github/workflows/ios.yml` (package tests and demo build, runner `vars.MACOS_RUNNER` or `macos-26`);
     first run green on `a9f91ea` (2026-12-12, 18 minutes, 13 of them the package tests):
     [run 48952055426](https://github.com/ChenYilong/CYLWebViewController/actions/runs/48952055426).
  5. Image repository commit `a9a1d92` (`legacy-jsbridge-*.gif`); README links the raw URLs; the six files are
     removed here.
  Found on the way: on a cold simulator of a loaded Mac the first WebKit launch took about 2 minutes and failed the
  first test, and in later runs (also on the GitHub runner) the first page load hung for the whole wait while later
  web views loaded in under a second; `CYLWebKitWarmUp` in the test helpers starts WebKit once per run and retries
  with a new web view every 20 seconds (cold simulator: 30 seconds for all tests instead of 10 minutes). The hang
  happens in a plain `WKWebView` before any library code runs. `npm run build` built only one of
  the two JavaScript files; it builds both now.
- [x] Task 11 DONE (2026-12-13: pull requests 1, 2 and 3 show as merged; added 2026-12-12). Owner prompt (verbatim): "合并三个分支到master". [EN] Merge the three branches
  into `master`: `feat/cylwebview-port` (PR 1), `feat/cross-platform` (PR 2) and `claude/inspiring-heisenberg-jch9mw`
  (PR 3). Rubric: 100 = one merged head holds all three, the package tests, the demo build and the bundle check pass
  locally, both workflows are green on that head, `master` points at it and the three pull requests show as merged;
  60 = the merged head is pushed and tested locally. Conflicts (7) and how they were resolved: `ios.yml` and the test
  helpers from PR 3; the page loads of the end-to-end tests through `loadPage`; the generated bridge copies built again
  from `TS/src`; [Issues.md](Issues.md) rows 83 and 82 from PR 1 with the `CYL` names of PR 3; both task lists kept
  here (PR 1's task 8 is task 10 now). Not squashed: two of the branches belong to other sessions and already hold
  each other's commits.
- Note on task 22, 2026-12-25: the Swift snippets of the skill and of `README.md` were compiled with Xcode 27.2 (27B52) against `8e10dfe` (generic iOS Simulator), not run. Swift 5 mode builds; Swift 6 mode needs the `@preconcurrency` additions the skill names. / [CN] 2026-12-25：skill 与 `README.md` 的 Swift 片段已用 Xcode 27.2 编译过，未运行：Swift 5 模式直接通过；Swift 6 模式需要 skill 中列出的 `@preconcurrency`。
- [ ] Task 22 (score 85, added 2026-12-12; written as task 10 on its branch, then task 12 on `master`; renumbered to 22 when pull request 6 brought its own tasks 12 and 13; first renumbered when `master` already had
  tasks 10 and 11). Owner prompt (verbatim): "advisor 继续 学习 本项目如何应用在CYLTabBar cvcm
  cylplaceholder cylsearchviewController 生成人供第三方使用的skills 文件，生成新的skills文件到docs文件夹，并更新readme
  告知集成方如何使用该skills来集成本仓库。 commit push 创建分支". [EN] With the advisor, learn how this project is used
  together with CYLTabBarController, CollectionViewClassifyMenu, CYLTableViewPlaceHolder and CYLSearchViewController,
  write a skill file for third parties into `docs/`, and update the README to tell integrators how to use it; commit,
  push, on a new branch. Rubric: 100 = `docs/skills/cyl-integrate-webview/SKILL.md` covers install, core code,
  security and the four siblings with symbols checked against their sources, the README and `docs/README.md` link it,
  and the snippets are compiled on a Mac; 60 = the skill and the README section exist. Done: modelled on
  CYLTableViewPlaceHolder's `docs/skills/cyl-integrate-placeholder`; the siblings were read at `4ef01dc` (tab bar),
  `c8e913f` (classify menu), `cc393f6` (search), `ed84673` (placeholder); every sibling symbol in the snippets was
  found in their sources (`CYLTabBarPageRegistry.shared.register(_:forPageIdentifier:)`,
  `tabBarController(withConfigurationFile:)`, `CYLSearchBarView.applyNavigationFieldStyle()` /
  `embedInNavigationBar(of:)`, the four required `CYLMenuDataSource` methods, `cylHeader`, `endRefreshing()`,
  `CYLPlaceholderHUD`). Findings written into the skill: there are no tags, so the install follows `branch: "master"`
  (first written as a pinned `revision:` while `master` had no Swift package; changed after PR 1 and PR 3 merged into
  `master` at `56f41c8`); the siblings need tools 6.1; the web view pool's `_removeAllItems` has no off switch,
  against the `code` rule on private API; the `lifecycle` rule's plan (the core depends on CYLSearch, which coordinates
  the placeholder library) is noted as not implemented. The the upstream project aliases are removed
  (task 23); the skill's migration row says pages must switch to `CYLJSBridge`. TODO (−15): compile the snippets on a Mac; rewrite sections 4.2 and 4.4 once the core depends on CYLSearch; an off switch for the pool's private API call (`cylClearBackForwardList()` runs unconditionally, while
  `docs/FAQ.md` speaks of "the switches that turn the private API off"). None of the four siblings uses
  CYLWebViewController today, so the section on using them together is a design from `docs/Examples.md` and their
  public API, not learned from existing use.
  Follow-up, 2026-12-12. Owner prompt (verbatim): "请确保skills文件已经生成 并加入readme，因为我花了5分钟，在readme中我没找到
  用skills集成，将该章节尽可能往前放置，尽可能放在所有集成方式最前端。作为首选方式。尽可能2分钟内找到该章节。" [EN] Make sure the skill
  file exists and is in the README; the owner spent 5 minutes and did not find it. Put the section as early as possible,
  first of all integration methods, as the recommended way, findable within 2 minutes. Done: the section is now the
  first `##` heading of the README (right after the intro, before Features), marked as the recommended way, with a
  copy-paste install command; the Installation section links back to it. The owner could not find it on `master`
  because PR 5 is not merged yet.
- [ ] Task 23 (score 90, task 13 on `master` until pull request 6 brought its own task 13; added 2026-12-12). Owner prompt (verbatim): "关于你的问题删除删掉别名 保留一份 更规范命名方式".
  [EN] About your question: delete the aliases and keep one name, the more standard naming. Rubric: 100 = no page,
  bundle, platform copy, test or document offers `window.KK…` or `KK…Ready` (credits excepted), the
  tests assert that the alias is gone, the cross-platform node tests and the bundle sync check pass, and the macOS
  `unit-tests` job runs the new Swift test; 60 = the alias is gone from `TS/src` and the shipped bundles. Done:
  `TS/src/index.ts` and `indexold.ts` no longer set the alias or fire `KK…Ready`, the bundles were rebuilt and
  the four platform copies regenerated; `testLegacyKK…AliasIsGone` replaces the alias test; the Mini Program
  test now asserts no `KK` identifier at all; the shared example page checks `!window.KK…`; README, CHANGELOG
  (breaking), the `code` naming rule, the platform READMEs and the skill's migration row are updated. TODO (−10): run
  the new Swift test on macOS CI; PR 4's branch carries its own Android bundle copy with the alias and must be
  regenerated after this lands.
  Progress 2026-12-13: pull request 2 was merged into `master` (merge commit `8809779`) after all 11 checks were green
  on its head `ba1f56a`. Pull request 4 (`feat/ajax-hook-merge`, tasks 12 and 13) now targets `master`; `master` is
  merged into it (`713f469`, no conflict, `git diff origin/master -- cyl-ajax-hook` is empty) and its checks run
  again. `feat/enhancement-notes` holds that merge too: the Android container was rebuilt on the new structure of
  `master` (the page load coordinator of CYLSearch) with the recovery after a lost render process; iOS 94 tests and
  Android 13 instrumented + 56 unit tests pass on the merged tree.
- [x] Task 12 DONE 2026-12-13 (added 2026-12-13; branch `feat/ajax-hook-merge`). Owner prompt (verbatim): "继续尝试合并所有pr， 等待ci 全绿后合并，
  合并后你会发现我们有两个ajax hook 引擎， 一个位于 TS/src/hook/CYLJSBridgeAjaxHook.ts 另一个位于 本项目的cyl-ajax-hook文件夹下的完整，
  请尝试保留不改动 cyl-ajax-hook文件夹 的基础上， 将 cyl-ajax-hook文件夹下的代码， merge到 TS/src/hook/CYLJSBridgeAjaxHook.ts ，
  以保证我们的项目所使用的ajax hook 包含， 将 cyl-ajax-hook文件夹下的代码的所有逻辑， 整体而言， 将 cyl-ajax-hook文件夹下的代码，
  所覆盖的场景更加全面， 我们的 TS/src/hook/CYLJSBridgeAjaxHook.ts 仅仅覆盖了一部分场景， 难免会有疏漏。 当你merge后 ，
  你需要对native端的代码做适配， 以支持该改动。 ts js的代码改动， 会影响全平台的表现， 包括但不限于iOS Android flutter rn 鸿蒙os 小程序。
  注意，我们依然模仿cyltab cyltabbarcontroller 的做法， 主要实现iOS Android， flutter rn应该采用component 的形式集成到里面。"
  [EN] Keep merging every open pull request once its CI is all green. After the merge there are two Ajax hook engines:
  `TS/src/hook/CYLJSBridgeAjaxHook.ts` and the complete one in the folder `cyl-ajax-hook` (ajax-hook 3.1.0 with its
  open issues and pull requests applied). Without changing the folder `cyl-ajax-hook`, merge its code into
  `TS/src/hook/CYLJSBridgeAjaxHook.ts`, so that the hook this project uses holds all of its logic: the folder covers
  more cases, ours covers only a part. Then adapt the native code to the change. A TS / JS change affects every
  platform (iOS, Android, Flutter, React Native, HarmonyOS, Mini Program). As in CYLTabBarController, iOS and Android
  are the main implementations; Flutter and React Native integrate them as components.
  Which bundle the file reaches (decides what "native adaptation" means): `CYLJSBridgeAjaxHook.ts` is built by
  `rollup.old.config.js` into `CYLJSBridgeAJAXHook.js` only, the script of the iOS `.ajaxHook` mode (the request is
  sent by `CYLJSBridgeXMLHttpRequest`). The default iOS mode and every other platform inject
  `CYLJSBridgeAJAXProtocolHook.js` (`scripts/sync-bridge-js.js`), where the real `XMLHttpRequest` sends the request.
  Rubric: 100 = (1) pull request 2 merged with every check green; (2) `git diff master -- cyl-ajax-hook` empty;
  (3) the engine of the folder (`hook`, `proxy`, `version`) is in `CYLJSBridgeAjaxHook.ts` and the folder's own
  `test/unit.js` passes against it; (4) the bridge hook runs on that engine, one test per row of the case table
  (error, timeout, abort, `loadend`, listeners, an xhr used again, `open` with two arguments, header case, json);
  (5) the native `ajax` module sends what the hook needs (error type, timeout), with end-to-end tests on the
  simulator; (6) both bundles and the generated copies rebuilt, `sync-bridge-js.js --check` and `ts-bundle-check.sh`
  clean; (7) the case table has one column per bundle and says what applies to the other platforms; (8) CI green.
  60 = points 2 to 4 done and tested in Node.
  Progress 2026-12-13 (score 85; details and the case table: [AjaxHook.md](AjaxHook.md)): points 2 to 7 done.
  Evidence: `node TS/test/ajax-hook-engine.test.js` 18/18 (the folder's `test/unit.js` on the merged file);
  `node --test TS/test/ajax-hook-bridge.test.js` 22/22; `xcodebuild test` on the iPhone simulator, clean derived data:
  38 tests, 0 failures, with 8 new end-to-end tests of the `.ajaxHook` mode (load / loadend, network error, timeout,
  abort, an xhr used again, a synchronous request, a `FormData` body, a `Blob` body); the demo app builds; `node scripts/sync-bridge-js.js --check` clean; `npm run build`
  without TypeScript diagnostics; `git diff -- cyl-ajax-hook` empty. Missing: point 1 (pull request 2: its iOS checks
  were still queued on GitHub and its branch got a new commit, `1a22453`) and point 8 (CI of pull request 4).
  Finding: Android, HarmonyOS, Flutter, React Native and the Mini Program load the protocol hook bundle and have no
  native `ajax` module (`enableAjaxHook` does nothing there), so no native code of theirs needed a change; running the
  merged hook there is a new feature, listed as TODO in [AjaxHook.md](AjaxHook.md) for the owner to decide.
  Done 2026-12-13: the two missing points are closed. Pull request 2 was merged earlier (`8809779`). Pull request 4:
  all 11 checks green on head `04259ca` (iOS unit tests, demo, SwiftPM, Android unit tests and demo, bundle check,
  bridge script tests, Flutter, React Native, shellcheck), merged into `master` as `27d4b39`; pull request 6
  (`feat/enhancement-notes`) now has `master` as its base. / 2026-12-13 完成：PR 2 此前已合并（`8809779`）；PR 4 在
  `04259ca` 上 11 项检查全绿，已合并入 `master`（`27d4b39`）；PR 6 的 base 改为 `master`。
- [x] Task 13 DONE 2026-12-13 (added 2026-12-13; branch `feat/ajax-hook-merge`, stacked on task 12 because the module implements
  its messages). Owner prompt (verbatim): "Android 也实现原生 ajax 模块". [EN] Implement the native `ajax` module on
  Android too. Decisions (owner may overrule): (1) opt-in, off by default, as `.ajaxHook` on iOS:
  `CYLJSBridgeConfig(enableAjaxHook = true)`; native code then sends the page's requests with the WebView's cookies
  and without a same-origin / CORS check, so it is for pages the app trusts. (2) With the flag on, Android injects a
  second generated script: shim, `CYLJSBridgeAJAXHook.js`, and a tail that turns the hook on
  (`scripts/sync-bridge-js.js`); with the flag off nothing changes, the existing copies stay byte-identical.
  (3) The Kotlin module mirrors the Swift messages (`open`, `send`, `setRequestHeader`, `overrideMimeType`, `abort`;
  `setProperties` with `errorType` and `ajaxType`). (4) Flutter and React Native pass the flag to the Android core;
  HarmonyOS and the Mini Program get a verdict, no code.
  Rubric: 100 = (1) the module and the flag exist, default off; (2) JVM unit tests against a local HTTP server: POST
  body, headers, response headers, error, timeout, abort, redirects 302 / 307, cookies, `FormData`, `Blob`, typed
  array, a synchronous request; (3) the generated script is checked by `sync-bridge-js.js --check` and a Node test;
  (4) one pass on an Android emulator with the demo page, hook on, the report in the task log; (5) Flutter and React
  Native pass the flag; (6) documents updated (tail comment, [CrossPlatform.md](CrossPlatform.md) row,
  [AjaxHook.md](AjaxHook.md), CHANGELOG); (7) CI green. 60 = points 1 to 3.
  Progress 2026-12-13 (score 90): points 1 to 6 done; evidence in [AjaxHook.md](AjaxHook.md), section "Android":
  `gradle :cylwebview:testDebugUnitTest` 45 tests, 0 failures (19 new); `:app:assembleDebug` builds; the Node test of
  the generated script 4/4; the emulator pass (Android 15, WebView 124) 18 of 18 checks true, and the control run
  with the hook off shows `"sentByNative":false`. Missing: point 7 (CI of pull request 4). Flutter: the flag is
  passed in Dart and Kotlin, `flutter analyze` / `flutter test` run in CI only (not run locally). HarmonyOS and the
  Mini Program: verdict in [AjaxHook.md](AjaxHook.md), no code.
  Done 2026-12-13: point 7 is closed. CI of pull request 4 was green on head `04259ca` (Android unit tests, Android
  demo app build, and the nine other checks) and the pull request is merged (`27d4b39`). / 2026-12-13 完成：第 7 点关闭，
  PR 4 在 `04259ca` 上 CI 全绿并已合并（`27d4b39`）。
- [ ] Task 14 TODO (added 2026-12-13). Owner prompt (verbatim): "fix", with the pasted TODO list of the previous
  reply: pull request 2 (merge when its iOS checks are green; task 11), pull request 4 (base `master`, CI; task 12),
  the other platforms' native `ajax` module (task 13), task 10 (issue 70, video playback not observed).
  [EN] Fix every item of that list. Rubric: 100 = tasks 10, 11, 12 and 13 are DONE; 60 = task 13 at 60 or more and
  each of the others either DONE or blocked only by a GitHub runner or a remote site, with the evidence written down.
- [x] Task 15 DONE (added 2026-12-13). Owner prompt (verbatim): "fix", with the pasted Gradle error of the job
  "Android demo app build" ([run 48974586684](https://github.com/ChenYilong/CYLWebViewController/actions/runs/48974586684/job/150632913369),
  pull request 4, commit `73f0037`): "Could not resolve com.github.ChenYilong.CYLDeallocBlockExecutor:cyl-dealloc-block-executor-core:131411e… >
  Could not GET 'https://repo.maven.apache.org/maven2/com/github/ChenYilong/…pom'. Received status code 429 from server: Too Many Requests …
  Maven Central rate limit (attempt 3); retrying in 135 s". [EN] Fix this CI error. Rubric: 100 = the cause is fixed in
  `Example-Android`, checked locally, and the job is green on GitHub; 60 = fixed and checked locally.
  Cause: the artifact is on JitPack only, but Gradle asked the repositories in order (Google, the Maven Central
  mirror, Maven Central) before JitPack; Maven Central answered 429 instead of 404 for a file it never had, which
  Gradle treats as an error, so all three attempts failed at the same file.
  Progress 2026-12-13 (score 60): `Example-Android/settings.gradle.kts` declares JitPack with `exclusiveContent` for the
  groups `com.github.ChenYilong` and `com.github.ChenYilong.*`, so no other repository is asked for them. Local check
  (`--refresh-dependencies --info`): 0 requests to Maven Central, its mirror or Google for these groups; `:app:assembleDebug`
  builds; `:cylwebview:testDebugUnitTest` passes. Missing: the job on GitHub.
  Done 2026-12-13 (score 100, commit `1655007`): the same check on the merge commit GitHub builds (`refs/pull/4/merge`,
  base `31fd419`): 0 requests outside JitPack for these groups, `:app:assembleDebug` builds; the failed artifact
  (`…-core:131411e…`) answers 200 on JitPack; the job "Android demo app build" is green on `1655007`. Other artifacts
  still come from Maven Central (223 requests on a fresh resolve), so the retry on 429 stays.
- [x] Task 16 DONE (added 2026-12-13). Owner prompt (in short; the full prompt is a long style guide for Mermaid
  diagrams): "…/issues/enhancement 遍历该文件夹下所有文件 … 找到 .xmind 相关文件， 尝试将该文件转为mermaid格式代码 … 并将mermaid代码
  追加到同一级文件夹下的上一级的markdown文件中 … 在 mermaid文件所在文件夹下也存在有我的png图片， 每一张图片， 也转换为一张mermaid代码
  … 追加mermaid代码的位置为原图片的正下方。" [EN] Convert every `.xmind` file under `issues/enhancement` to a Mermaid
  diagram (flowchart, left to right, one word per line, vivid colours, rounded corners, English), put it in the
  markdown file one level above, below the embedded file; do the same for the PNG pictures in the same folder.
  Rubric: 100 = every xmind and every picture beside it has a diagram below it that renders; 60 = the xmind files.
  Done: two xmind files and seven pictures, nine diagrams, all rendered with Mermaid 11 in a browser. The folder is
  private and not in git; nothing of it is committed.
- [ ] Task 17 TODO (added 2026-12-13). Owner prompt (verbatim): "等你转换完成mermaid 代码后， 开始…/issues/enhancement
  阅读里面所有的markdown文件， 进行任务汇总， 将每一个文件的顶部， 标记一个todo， 评估如下将文件里的内容， 整合到项目中， 要求是应用到所有平台。
  并列出详细的实施步骤， 要求实施步骤不少于10个， 重点是制作表格， 每一个步骤一行， 最后一列标记todo。对所有文档标记完成后， 将…下面所有的
  文件里的包含todo项的文件， 开始按照步骤实施。 没完成一步骤， 删除一个todo，一直到没有todo为止。" [EN] Read every markdown note
  there, put a TODO at the top of each with an evaluation of how to bring its content into the project on all
  platforms and a table of at least ten steps (one row each, last column TODO); then carry the steps out, deleting a
  TODO per finished step, until none is left.
  Rubric: 100 = no TODO is left in the notes and every deleted TODO has evidence (a test, a build or a document);
  60 = every note is marked and the steps that need no other session, device or runner are done.
  Progress 2026-12-13 (score 70, lowered after the owner's review; the earlier "score 90, 200 of 201 closed" counted
  document-only steps as done): 19 notes marked, 207 steps. About 27 steps have a test or code as evidence, the rest have a
  document only (90 of these are in nine notes with nothing to integrate). 2 steps are open: the cookie cases are not run on a HarmonyOS
  device (task 19); the content-height recipe is not run on HarmonyOS, Flutter and React Native (task 20). A synchronous request in the default hook mode ran its callback after the code that follows
  `send`: fixed and tested (task 18). Not run: GitHub CI (no pull request yet: two are open). The full iOS suite is not stable on this Mac at
  the moment (load average over 200 on 10 cores: the timing tests of the `.ajaxHook` mode pass in one run and fail in
  the next, also on the commit before this branch); the last full run: 56 tests, 0 unexpected failures, 1 expected
  failure (iOS 26.5 simulator). Android: 54 unit tests, 0 failures; on an emulator the pool gave
  the same web view back with its history and added modules cleared, and `chrome://crash` ended the render process
  while the app stayed alive. Recorded as open for other packages: HarmonyOS (`onRenderExited`, preloading), the
  Flutter and React Native wrappers (rebuild after a lost render process, pooled web view), `CYLWebViewContainer`
  (blank after a lost render process). Result per item and per platform: [Enhancements.md](Enhancements.md), section
  "All platforms". Branch `feat/enhancement-notes` (on top of `feat/ajax-hook-merge`).
- [ ] Task 18 TODO (added 2026-12-13). Owner prompt (verbatim): "我不相信你已经全部整合完毕， 举例说明， 如果你整合完毕，
  那么你就更新下面的文件， 在文件中标注你是如何解决这一系列问题的，并且验收标准， 以及代码解释 …/issues/enhancement/Ajax hook待解决问题总计/
  Ajax hook待解决问题总计.md 。 据此你需要重新评估你所谓的， 全部解决， 是否属实。" [EN] The owner does not believe everything
  is integrated: write into the "open problems of the Ajax hook" note how each problem is solved, the acceptance
  standard and the code explanation, and re-evaluate whether "all solved" is true.
  Rubric: 100 = every problem of the note has a test that replays the note's own case, the note states solution,
  acceptance standard, code and real status per problem, and no problem is open; 60 = every case is replayed and the
  real status is written, open ones named.
  Progress 2026-12-13 (score 90): "all solved" was not true. `CYLWebViewControllerAjaxNoteCaseTests` (12 tests)
  replays the cases against the local server in the default mode. Passed at once: submit-button form, multipart
  form, a page that sends the form by XMLHttpRequest itself, a form through a 307, the cookie of a 307 response, an
  XMLHttpRequest in a script-appended iframe, a deleting and an emptying `Set-Cookie`. Failed: the order of a
  synchronous request (a plain WKWebView gave 1, 2, 3; the default mode 2, 3, 1). Cause found by probes: a
  `window.prompt` holds back the events of every XMLHttpRequest that exists during it. Fixed in the core: the body
  goes in a header of a second synchronous request that `CYLJSBridgeAjaxURLProtocol` answers
  (`cacheBodyWithSyncRequest` in `TS/src`, bundle rebuilt). The note has the review section (solution, acceptance
  standard, code, status per problem). Missing for 100: GitHub CI has not run this branch; cross-origin and
  sandboxed iframes, file inputs, HttpOnly cookies and Android on a real WebView are not replayed; bodies over
  512 KB keep the late callback.
- [ ] Task 19 TODO (added 2026-12-13). Owner prompt (verbatim): "…/issues/enhancement/WKWebView适配-基于磁盘文件系统的
  Cookie Hook 方案@iTeaTime.md 该文件里面的代码是iOS端的代码， 那么其他端你怎么处理的， 你需要更新到该文档中，
  补充其他端是否也存在文件中说的问题， 以及你是如何解决的， 需要有代码演示， 以及验收标准， 以及测试用例。" [EN] The code in
  the cookie hook note is iOS code: write into the note how the other platforms are handled, whether they have the
  same problems, how they are solved, with code, acceptance standards and test cases.
  Rubric: 100 = every platform has its answer in the note with code, acceptance standard and a test that ran on that
  platform's real web view; 60 = every platform has its answer, and the ones without a device test say so.
  Progress 2026-12-13 (score 75): the note has the section. Android: `CYLWebViewCookieInstrumentedTest`, 7 tests on
  a real WebView (Android 15 emulator, WebView 124), 0 failures: the page and the app share `CookieManager` in both
  directions, a session cookie stays a session cookie, a request sent by the native `ajax` module shares cookies with
  the page, a deleting `Set-Cookie` works, the cookie hooks of the iOS core are off. HarmonyOS: the API names are
  checked against the local SDK (`fetchCookieSync`, `configCookieSync`, `saveCookieAsync`,
  `clearSessionCookieSync`); nothing was run on a device (the package has no device test project). Flutter and
  React Native: the Android core; their iOS sides are not usable yet. Mini Program: not applicable. Missing for 100:
  the HarmonyOS cases on a device; a restart test for `flush()` on Android; Flutter / React Native tests of their own.
  Progress 2026-12-13, third pass (score 90): Android: the restart test exists and ran
  (`scripts/android-cookie-restart-test.sh`: the cookie of a native request is there in a new process, a cookie that
  was not flushed is gone). HarmonyOS: an unsigned HAP ran on the Mate 70 Pro emulator against a recording server:
  page and server share one store, `HttpOnly` is hidden from the page, hooks off. Flutter and React Native: their
  examples ran on the Android emulator (six checks true). Missing for 100: on HarmonyOS the cookies (also one with
  `max-age=3600`) were gone after `aa force-stop`; the cause is not established (needs a build that calls
  `WebCookieManager.saveCookieAsync()`; that package belongs to another session).
  / 进度 2026-12-13，第三轮（90 分）：Android 重启测试已有并已运行；HarmonyOS 未签名 HAP 在 Mate 70 Pro 模拟器上运行（页面与服务端
  共用一个存储，`HttpOnly` 对页面不可见）；Flutter 与 React Native 示例已在 Android 模拟器上运行。距 100 分：HarmonyOS 上
  `aa force-stop` 之后 cookie 丢失，原因未确定（需要调用 `saveCookieAsync()` 的构建；该包属于另一个会话）。
- [ ] Task 20 TODO (added 2026-12-13). Owner prompt (verbatim): "…/issues/enhancement/WKWebView 高度判断KVO法与JS脚本法对比/
  WKWebView 高度判断KVO法与JS脚本法对比.md 同样要求， 处理该文件。怎么处理的， 代码演示， 验收标准， 所有平台， 你需要更新到该文档中"
  [EN] The same for the content-height note: how it is handled, code, acceptance standards, all platforms, written
  into the note.
  Rubric: 100 = every platform has its answer in the note with code, an acceptance standard and a test that ran on
  that platform's real web view; 60 = every platform has its answer, and the ones without a device test say so.
  Progress 2026-12-13 (score 75): the note has the section. iOS: `CYLWebViewControllerContentHeightTests`, 5 tests
  (the observed height follows the page while a height read once goes stale; a page with an iframe does get
  `didFinish`, and the iframe's own content is not in the page height; the iframe check of the note; the content size
  after going back without moving the offset; a `ResizeObserver` reporting through a module). Android:
  `CYLWebViewContentHeightInstrumentedTest`, 3 tests on a real WebView. One FAQ sentence was wrong (load callbacks of
  a page with iframes) and is corrected. Missing for 100: HarmonyOS, Flutter and React Native are not run on a device.
  Progress 2026-12-13, third pass (score 85): HarmonyOS ran on the Mate 70 Pro emulator: for a page 3000 px high
  `getPageHeight()` at `onPageEnd` gave 3000 (equal to the page's `scrollHeight`); for a short page it gave 1811,
  which is not the content height; `FIT_CONTENT` was not run. Missing for 100: the HarmonyOS recipe checked with
  `FIT_CONTENT` and after late content; Flutter and React Native (the examples have no height case).
  / 进度 2026-12-13，第三轮（85 分）：HarmonyOS 在 Mate 70 Pro 模拟器上运行：3000 px 的页面 `getPageHeight()` 返回 3000；短页面返回
  1811，不是内容高度；`FIT_CONTENT` 未运行。距 100 分：HarmonyOS 的 `FIT_CONTENT` 与内容变化后的取值；Flutter 与 React Native
  （示例中没有高度用例）。
  Progress 2026-12-13, third pass continued (score 92): Flutter and React Native ran on the API 35 emulator: the page
  `Example-Shared/web/height.html` reports `scrollHeight` through the module `demo.contentHeight` with a
  `ResizeObserver`; the Dart and JavaScript modules received 3000 and then 4500. Their iOS sides are not written
  (package scope). Missing for 100: the HarmonyOS recipe checked with `FIT_CONTENT` and after late content.
  / 进度 2026-12-13，第三轮续（92 分）：Flutter 与 React Native 已在 API 35 模拟器上运行：页面用 `ResizeObserver` 经模块
  `demo.contentHeight` 上报 `scrollHeight`，Dart 与 JS 模块先后收到 3000 与 4500。距 100 分：HarmonyOS 的 `FIT_CONTENT` 与内容
  变化后的取值。
- [ ] Task 21 TODO (added 2026-12-13). Owner prompt (verbatim): "…/issues/enhancement 结合我上面的对单个文件的质疑， 遍历该文件夹下
  所有的文件， 重新评估todo 已经全部完成的说法， 要么补充所有细节， 要么继续修复， 并重新标记todo" [EN] With the doubts raised on
  the single notes in mind, go through every note of the folder, re-evaluate the claim that every TODO is done, then
  either add all the details or keep fixing, and mark the TODOs again.
  Rubric: 100 = every note has a review section (each item of the note: how it is handled per platform, code,
  acceptance standard, test), every step whose evidence is not a test or code that ran is marked TODO again or is
  shown to need none, and every defect found is fixed; 60 = every note is reviewed and marked again, open items named.
  - Progress 2026-12-13, score **70 / 100**, not done. / 进度 2026-12-13，**70 / 100**，未完成。
    - **[EN]** Done: all 19 notes have a review section (items, handling per platform, code, acceptance standard, the
      test that ran) and a re-marked step table. Rule: a step is closed only by a test that ran, or by the document row
      for a pure "record" step. Result: 252 steps, 90 open (the first pass claimed 2 open). The tests written to replay
      the notes found 11 defects, all fixed in the core: iOS 8 (stale `Cookie` header across redirects, native XHR
      cookies missing in the web view's store, hook switch lost on the next page, bridge script lost when a user
      script is replaced, un-hooked page loses its body while a hooked web view is alive, registration kept after the
      last hooked web view, cookie default path, first page of a reused web view missing from the back list);
      Android 3 (blank screen after the render process is gone, dead web views handed out by the pool,
      `sessionStorage` kept on reuse). Evidence: iOS 26.5 simulator, 94 tests, 0 failures (1 expected failure);
      Android API 35 emulator, 13 instrumented + 55 unit tests, twice; JS 35 tests.
    - **[CN]** 已完成：19 篇笔记都有“复核”一节（条目、各平台处理、代码、验收标准、实际运行过的测试）和重新标记的步骤表。
      规则：只有实际运行过的测试（或纯“记录”类步骤的文档行）才能关闭步骤。结果：252 步，90 步未完成（第一轮称只剩 2 步）。
      为重放笔记而写的测试发现 11 个缺陷，全部在内核中修复：iOS 8 个（重定向后沿用旧 `Cookie` 头、原生 XHR 的 cookie 不进入
      WebView 存储、hook 开关在下一个页面失效、替换 user script 时 bridge 脚本丢失、未 hook 的页面在已 hook 的 WebView 存活时
      丢 body、最后一个已 hook 的 WebView 释放后注册仍保留、cookie 缺省 path、复用的 WebView 的第一个页面不在返回列表中）；
      Android 3 个（渲染进程退出后白屏、复用池发放失效的 WebView、复用时保留 `sessionStorage`）。证据：iOS 26.5 模拟器 94 项
      测试 0 失败（1 项预期失败）；Android API 35 模拟器 13 项仪器测试 + 55 项单元测试，两次；JS 35 项。
    - TODO (missing 30 points; the full list is "Open after the second pass" in `docs/Enhancements.md`):
      1. iOS, not implemented: a page that turns the hook off by itself (strict expected-failure test
         `testThePageTurnsTheHookOffAndKeepsItsBody`); white / black lists, reporting, remote switch.
      2. iOS, no test yet: cross-origin POST with a preflight, `Secure` cookies over https, the app coming back from
         the background, pool timing and a preloader page, `main.sync` in the multipart builder, threading of
         `ajaxDelegateManager`, private selectors without an opt-in switch (`_userAgent`, `_removeAllItems`, and
         `_clear`, which this pass itself added for the back-list fix).
      3. Android, no test yet: a redirect chain over two hosts on a real WebView, the `ajax` module driven from a
         page, `flush()` across a restart.
      4. HarmonyOS: nothing was run on a device. Flutter and React Native: no run of the note cases; the view is not
         made again after a lost render process.
  - Progress 2026-12-13, third pass, score **92 / 100**, not done. / 进度 2026-12-13，第三轮，**92 / 100**，未完成。
    - **[EN]** 253 steps, 21 open (11 steps and the 10 rows that close their notes); the second pass had 90 open.
      Every iOS and Android row of the second-pass list has code and a test that ran. New defects found by the new
      tests and fixed: a CORS preflight took the cached body of its POST; one session per request (40 connections);
      synchronous bodies over 512 KB through `prompt`; `cylInvalid` never set; a cookie set in an iframe got the top
      page's address; a cookie copy that never completed; `main.sync` in the multipart stream; the safe dictionary's
      enumerator; an engine released off the main thread; the pool calling web views under its lock; the shared tail
      script turned the hook off through native code on the other platforms; Flutter / React Native modules missing
      on the web view made after a lost render process. Private WebKit API is behind
      `WKWebView.cylAllowsPrivateWebKitAPI` (off by default). Evidence on the merged head `f5408c1`: iOS 26.5
      simulator 127 tests, 0 failures, demo builds; Android API 35 emulator 28 instrumented (24 run, 4 two-process
      phases run by `scripts/android-cookie-restart-test.sh`) + 63 JVM, 0 failures; JS 36; Flutter 18, React Native
      11, both examples on the emulator; HarmonyOS unsigned HAP on the Mate 70 Pro emulator (cookies, height, render
      process exit, POST bodies). The five slide files (198 pages) were read as pictures.
    - **[CN]** 253 步，21 步未完成（11 个步骤，加上 10 个“关闭本笔记”的行）；第二轮为 90 步。第二轮列表中 iOS 与 Android 的每一行
      都有代码和实际运行过的测试。新测试发现并已修复的缺陷见上（预检拿走 body、每请求一个 session、大同步 body 走 prompt、
      `cylInvalid` 未设置、iframe cookie 地址、cookie 复制不回调、`main.sync`、安全字典枚举器、engine 后台释放、复用池持锁回调、
      其他平台收尾脚本经原生关闭 hook、Flutter / React Native 渲染进程丢失后模块缺失）。WebKit 私有 API 均在
      `WKWebView.cylAllowsPrivateWebKitAPI`（默认关闭）之后。证据（合并后的 `f5408c1`）：iOS 127 项 0 失败、demo 可构建；Android
      28 项仪器测试 + 63 项 JVM 0 失败；JS 36 项；Flutter 18、React Native 11，两个示例在模拟器上运行；HarmonyOS 未签名 HAP 在
      Mate 70 Pro 模拟器上运行。五个幻灯片文件（198 页）已按图片阅读。
    - TODO (missing 8 points; each row says what it needs / 每一行写明所需):
      1. HarmonyOS (7 steps; the package belongs to another session, so nothing was committed there): `onRenderExited`
         is not handled (measured: white page, no callback; a temporary handler with `loadUrl` recovered); cookies
         are gone after `aa force-stop`; no pool / `prepareForPageLoad` / `prefetchPage`; `FIT_CONTENT` height not run.
      2. Flutter and React Native (2 steps): the widget / component is not wired to a prerendered web view; no
         content-height case in the examples.
      3. Two videos (2 steps): the memory talk (42 min) and the salon recording (3 h 54 min) were not watched; their
         captions could not be downloaded. Needs a person, or a transcript.
      4. Single sign-on (1 step): the note's own failing variant needs the original login system.
  - Progress 2026-12-13, third pass continued, score **93 / 100**, not done. / 进度 2026-12-13，第三轮续，**93 / 100**，未完成。
    - **[EN]** 253 steps, 20 open (10 steps and the 10 rows that close their notes). Row 2 of the list above is
      closed: the Android core has `CYLWebViewContainer.loadPage` and `usesPrerenderedPages`
      (`aContainerShowsThePrerenderedPageWithoutASecondRequest`); Flutter has `CYLWebViewPreloader.prerender` and
      `usePrerenderedPage`; React Native has `CYLWebViewHost.usesPrerenderedPages`. Both examples ran on the API 35
      emulator: the page was requested once and the prerendered web view is the one shown; the content-height page
      (`Example-Shared/web/height.html`) reported 3000 and then 4500 to the Dart and JavaScript modules. Evidence on
      `6850873`: Android 33 instrumented (29 run, 4 two-process phases run by the restart script) + 63 JVM, 0
      failures; Flutter 19, React Native 11, JS 36. iOS sources and tests are unchanged since the 127-test run on
      `f5408c1`. Also fixed: a one-argument `enableAjaxHook(false)` in the shared tail script (CHANGELOG has the
      breaking note).
    - **[CN]** 253 步，20 步未完成（10 个步骤，加上 10 个“关闭本笔记”的行）。上表第 2 行已关闭：Android 内核新增
      `CYLWebViewContainer.loadPage` 与 `usesPrerenderedPages`；Flutter 新增 `CYLWebViewPreloader.prerender` 与
      `usePrerenderedPage`；React Native 新增 `CYLWebViewHost.usesPrerenderedPages`。两个示例已在 API 35 模拟器上运行：页面只请求
      一次，显示的是预渲染出的 WebView；内容高度页面先后向 Dart / JS 模块上报 3000 与 4500。证据（`6850873`）：Android 33 项仪器
      测试（运行 29 项，另 4 项为双进程阶段，由重启脚本运行）+ 63 项 JVM，0 失败；Flutter 19、React Native 11、JS 36。iOS 源码与
      测试自 `f5408c1` 的 127 项测试之后未改动。
    - **[EN]** Merge 2026-12-13: another session pushed `dfc1c8b` to this branch (the Android pool refills itself,
      `CYLWebViewPool.refillsWhenIdle`; the examples call no `prepare`). Merged as `3259bad` (three conflicts, both
      sides kept). The first emulator run on the merged head ended after 27 of 34 tests: a local test server wrote
      to a connection a destroyed web view had closed, and the exception ended the test process. Fixed in the test
      servers (`4badc01`). Evidence on `4badc01`: Android API 35 emulator, 34 instrumented (30 run, 4 two-process
      phases run by the restart script: PASS), twice, 0 failures; 63 JVM; demo builds; JS 36.
    - **[CN]** 合并 2026-12-13：另一个会话向本分支推送了 `dfc1c8b`（Android 复用池自行补充，`CYLWebViewPool.refillsWhenIdle`；示例不再
      调用 `prepare`）。已合并为 `3259bad`（三处冲突，两边内容都保留）。合并后第一次模拟器运行在 34 项中的第 27 项后结束：本地测试
      服务器向已被销毁的 WebView 关闭的连接写入，异常结束了测试进程。已在测试服务器中修复（`4badc01`）。证据（`4badc01`）：Android
      API 35 模拟器 34 项仪器测试（运行 30 项，另 4 项双进程阶段由重启脚本运行：PASS），连续两次 0 失败；63 项 JVM；demo 可构建；JS 36 项。
    - TODO (missing 7 points / 距 100 分还差 7 分): rows 1, 3 and 4 of the list above (HarmonyOS 7 steps, videos 2 steps,
      single sign-on 1 step). / 上表第 1、3、4 行（HarmonyOS 7 步、视频 2 步、单点登录 1 步）。
    - Forward to the HarmonyOS session (the package `CrossPlatform/harmonyos-cylwebview` is that session's; this
      session committed nothing there). Prompt to paste / 转发给 HarmonyOS 会话的提示词：
      "In `CrossPlatform/harmonyos-cylwebview`, on a branch of your own: (1) handle `onRenderExited`: make a new web
      component, register the modules again and load the page again; today the page stays white and the app gets no
      callback. (2) Find why cookies are gone after `aa force-stop` and keep them (save the cookie store before the
      process ends, or state the system limit with the test that shows it). (3) Add a pool of web controllers,
      `prepareForPageLoad` and `prefetchPage`, or write down why the system has no use for them. (4) Content height:
      run `getPageHeight()` with `FIT_CONTENT` layout and after content is added late; for a short page it returned
      1811, the viewport height, so report the page's `scrollHeight` through the bridge when the two differ.
      Acceptance: each item has a test that ran on the Mate 70 Pro emulator with an unsigned HAP, and the seven
      HarmonyOS rows of `docs/Enhancements.md` ('Open after the third pass') are closed with the test names."
- [ ] Task 16 (pull request 4; the Windows session's entry, the number is also used above) TODO (added 2026-12-13; pull request 4, branch `feat/ajax-hook-merge`). Owner prompt (verbatim): "转发任务TODO（−10）
  • 在 macOS CI 上跑通新的 Swift 测试。
  • 重新生成 PR #4 的 Android bundle 副本。", then "记录到文档，commit push 转发任务TODO（−10）…".
  [EN] Forward the task: (1) the new Swift tests pass on macOS CI; (2) regenerate the Android bundle copy of pull request 4.
  Rubric: 100 = both items checked on the head of the pull request and written down here; the owner's −10 is cleared;
  60 = checked on Windows only.
  Windows check 2026-12-13 on head `93dc6fb` (nothing needed changing, nothing was regenerated):
  - macOS CI: the iOS workflow run on `93dc6fb` is green, "Executed 38 tests, with 0 failures"; the iOS failure on this
    branch was on `1655007` (before the fix).
  - Android bundle copies: `node scripts/sync-bridge-js.js --check` passes (`CYLJSBridge.js` and `CYLJSBridgeAjaxHook.js` under
    `Example-Android/cylwebview/src/main/assets/cylwebview/`), and `scripts/ts-bundle-check.sh` passes.
  - Forwarded to the Mac session (`CYLWebViewController`, Remote Control, offline: queued) to say whether the −10 means other Swift
    tests or a newer commit, and to run `xcodebuild test` and `node scripts/sync-bridge-js.js` on the Mac.
  Missing: the Mac session's answer; until then the score stays at 60 (checked on Windows and on GitHub CI, not by the owner's session).
- [ ] Task 24 (score 85, added 2026-12-12). Owner prompt (verbatim): "watch ci for 3hours for all open pr and keep fix ci
  error and fix pr review comments and reply every comment". [CN] 监视所有打开的 PR 的 CI 三小时，持续修复 CI 错误、
  修复 PR 评审意见并回复每一条评论。Rubric: 100 = for three hours every open pull request merges cleanly, its CI is
  green, and every review comment is fixed (or answered with a reason) and replied to; 60 = the conflicts are resolved
  and every comment has a reply. Done: pull requests 4 and 6 had conflicts with `master` (the alias removal of task
  23): `master` was merged into both and the bridge copies regenerated. The six comments of the pull request 4 review
  are fixed on `feat/ajax-hook-merge` (docs/AjaxHook.md, Android section): a new page's cancel sends no message; ids
  start below 10^9; the `ajax` module's sync calls run on its `syncCallExecutor` and the engine confirms the prompt
  later; cookies, CORS and `Authorization` follow the browser's origin rules; `responseBase64` for `arraybuffer` /
  `blob`. Checked here: the 24 JVM tests of `CYLJSBridgeAjaxModuleTest` in a scratch Gradle project, the node suites.
  TODO (−15): the Android build of `CYLJSBridgeEngine.kt` and the emulator page on CI / a device; iOS `.ajaxHook` has
  none of these fixes yet; no CORS preflight.
  End of the watch (2026-12-12 20:38 UTC, score 90): the Android unit tests and build passed at `c46bb3c`; the bridge
  test that compared the `send` message exactly was fixed (`d80835e`); the iOS `.ajaxHook` failures of `d80835e` came
  from a web view in no window (the owner's `9dc546b`; 11 of 11 checks green after it); the same fix for the
  end-to-end class is `7ee2756`, whose iOS run was still going at the end. Pull request 7 (opened during the watch)
  failed only in those end-to-end cases, outside its diff. TODO (−10): the iOS result of `7ee2756`; iOS parity and
  the CORS preflight as above.
- [ ] Task 25 (score 90, added 2026-12-12; was 70 until CI passed). Owner prompt (verbatim): "fix todo 还没完成的 TODO • 这条要你看一下： 7ee2756
  的 iOS 单元测试还没跑完，监视结束后我不会再收到 CI 通知。请看一下它的结果。 • PR #7 要等这个修复合进 master 再合并回来，
  iOS 测试才会稳定。 • iOS 的 .ajaxHook 模式还没有跟进 Android 这次的修复（同源规则、withCredentials、二进制应答）。 •
  跨源请求还没有 CORS 预检。 • Android 的 CORS 和 Cookie 规则是破坏性变更，如果不同意可以否决". English: finish the open
  TODOs: check the iOS result of `7ee2756`; merge `master` back into pull request 7 once the fix is in; bring the
  Android origin rules, `withCredentials` and binary answers to the iOS `.ajaxHook` mode; send a CORS preflight for
  cross-origin requests; the Android CORS and cookie rules are a breaking change the owner may veto. Rubric: 100 =
  `7ee2756` green; `master` merged into pull request 7 with green CI; iOS `.ajaxHook` and Android both follow the
  origin rules, `withCredentials`, binary answers and the preflight, each with tests green on CI; docs, FAQ and
  CHANGELOG updated. 60 = the first two items and either the iOS parity or the preflight on one platform, tested.
  Done: `7ee2756` iOS unit tests green; `master` merged into pull request 7 (`8353467`). Android: CORS preflight
  (`OPTIONS` with `Origin`, `Access-Control-Request-Method` / `-Headers`; method, header and origin checks), `Origin`
  on cross-origin requests; 28 of 28 JVM tests of `CYLJSBridgeAjaxModuleTest` pass in the scratch Gradle project.
  iOS: the same origin rules, `withCredentials`, preflight and `responseBase64` in `CYLJSBridgeXMLHttpRequest.swift`,
  with unit tests and four `.ajaxHook` end-to-end cases; docs/AjaxHook.md, FAQ, CHANGELOG, README updated. The
  Android breaking change stays (the owner did not veto it). CI at `10d7769` (2026-12-12): iOS unit tests, SwiftPM build,
  demo build and Android unit tests all green. TODO (-10): the conflict with pull request 6, which adds its own
  `willPerformHTTPRedirection` to the same file (the merge must keep both: cookie copy to the web view store and
  the origin rules).

- [ ] Task 26 (score 90, added 2026-12-12; the owner sent the article as a PDF, prompt repeated with "（我已经打印为pdf见附件）", "(I printed it to a PDF, see the attachment)"). Owner prompt (verbatim): "新建docs文档调研 下面的ajax hook 基于es6 的proxy方案，集成到本项目后的可行性，以及以什么形式集成，是以不同的hook方式，还是新增hook方式，还是说我们现在的方式与该方案有重叠相似的地方，看看能不能借鉴https://juejin.cn/post/6844903984327557134?from=search-suggest https://github.com/LazyDuke/ajax-proxy". English: research the ES6 Proxy Ajax hook ajax-proxy: can it be integrated, in what form, does it overlap ours, what to borrow. Result, rubric and TODO: [AjaxHook-Proxy-Research.md](AjaxHook-Proxy-Research.md) (verdict: not integrated).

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
| 5 Swift (iOS) | no `.m` / `.h` left in the core, demo and example; Objective-C names kept (`@objc`); all tests pass; the demo runs | the core is Swift and its tests pass |
| 5 Kotlin (Android) | the language rule is recorded (a Kotlin library is a new task if the owner asks for one) | the language rule is recorded |
| 6 SPM | `Package.swift` builds and tests with `swift build` / `xcodebuild`; the demo uses the local package; podspec, Podfile and the upload scripts removed; README install section rewritten | `Package.swift` builds the core and the tests run through it |

Decisions taken (2026-12-12):

- Tasks 5 and 6 land together: a SwiftPM target cannot mix Objective-C and Swift, so the port went straight into the
  package and the Objective-C sources were removed once the Swift tests passed.
- The two Ajax variants are one runtime switch, `CYLJSBridgeEngine.ajaxHookMode` (`.protocolHook` by default).
- No Objective-C target is kept: `NSProxy` / `forwardInvocation:` became `responds(to:)` + `forwardingTarget(for:)`
  (a message sent after the proxy's target is released goes to `CYLJSBridgeMessageSink`, which answers nil);
  `+initialize` became a `static let`; `objc_msgSend` casts became IMP calls.
- Found by the Swift tests and fixed (FIX: issue #66): after reporting a 301 / 302 / 303 redirect to the client the
  protocol no longer sends `didFailWithError`. WebKit handles the two reports in different processes and the failure
  could overtake the redirect, which then was never followed (8 of 8 runs failed without an app host; 24 of 24 pass
  after the change). The Objective-C version had the same order and passed only by timing. Every later callback of
  the cancelled task (response, data, completion) is dropped too.
- `WKProcessPool` sharing is removed (deprecated, no effect since iOS 15, the minimum system).
- The 2015 example uses `CYLWebView` instead of `UIWebView`, anchors instead of the vendored PureLayout, and SF
  Symbols instead of the hand-drawn buttons.
- `TS/` moved to the repository root; `npm run build` copies the two files into the package resources.

Open points recorded before the tasks started (kept for history):

- "Android uses Kotlin": this repository has no Android code. Reading: an Android version of the library is to be
  written in Kotlin (as CYLTabBarController has one), not only a language rule for later. (Superseded on 2026-12-12:
  read as a language rule, see "Task 5, Android" above.)
- The two Ajax variants are picked by a macro today; Swift has no preprocessor macros across package boundaries, so
  they become two library products (or a runtime option).
- `+load`-time swizzling and `NSProxy` subclasses have no Swift form; CYLTabBarController keeps such pieces in a small
  Objective-C target with the reason written down.

## Task 30: re-check the TODO markers of `issues/enhancement` (2026-12-17) / 任务 30：复核 `issues/enhancement` 的 TODO 标记

Owner prompt (verbatim) / 负责人原话:

> 在master分支上更新issues/enhancement 文件中的 todo 标记，对比目前的实现效果，对比原有文档标记的todo 打分，评估是否可以移除todo

**[EN]** Update the TODO markers of `issues/enhancement` on `master`, compare them with the implementation as it is now, score them against the TODOs the documents had, and judge whether a TODO can be removed.
**[CN]** 见上方原文。

Rubric (100; never stop below 60) / 评分（100 分；低于 60 不停止）:

| Item | Points | Got | Evidence |
|:---|---:|---:|:---|
| Every open and every code-citing row compared with the code | 40 | 36 | the 19 notes with a TODO block; every backticked identifier and test name searched in the sources (183 identifiers, 29 not found, each checked); tests were **not** run again (-4) |
| Stale evidence repaired | 30 | 28 | 26 rows annotated in the notes, 5 rows in [Enhancements.md](Enhancements.md); the HarmonyOS rows of Enhancements.md were not re-run (-2) |
| Per note: score and whether the TODO can go | 20 | 20 | table "Fourth pass" in [Enhancements.md](Enhancements.md): none can be removed |
| Task record, changelog | 10 | 10 | this section, CHANGELOG |
| **Total** | **100** | **94** | |

TODO (missing points) / 待办: run the unit tests on a Mac to confirm the 96 cited tests still pass (this environment has no Xcode); HarmonyOS steps, videos and the sso login system need the owner (see the table).

## Task 29: CYLCURLNetworking on the non-iOS platforms (2026-12-15) / 任务 29：非 iOS 平台接入 CYLCURLNetworking

Prompt, design and limits: [HTTPDNS-Android.md](HTTPDNS-Android.md). Rubric (100; never stop below 60): Android `CYLWebViewHttpDns` opt-in, pinned by commit, default unchanged 40; Flutter and React Native Android hosts build with the dependency 20; HarmonyOS and Mini Program stated plainly 10; unit tests 15; docs 15.
Score so far: see the document's TODO. / 评分与待办见该文档。

## Task 28: HTTPDNS and network-library research (2026-12-14) / 任务 28：HTTPDNS 与网络库调研

Result, prompt and rubric: [HTTPDNS-Network-Research.md](HTTPDNS-Network-Research.md). Score 82/100, **TODO open**: Chromium's
SNI behaviour is not stated in the files read, and nothing was run on a device. / 结果、原话与评分见该文档；82 分，有待办：读到的 Chromium 文件没写 SNI 行为，也没有在真机上运行。

## Task 27: WKWebView processes Q&A (2026-12-13) / 任务 27：WKWebView 进程问答

Owner prompt (verbatim) / 负责人原话:

> 更新文档加入以下内容：wkwebview 跟app 是独立的进程？ wkwebview网络通信也是单独的进程？是我理解有问题？WK主要是三个进程，Network、Storage和WebContent，Network和Storage是共享的独立进程，WebContent是用到多少个WKWebView就会有多少WebContent进程一个app有多个webview就有多个webcontent？对，所有的webview都有独立的进程webcontent，这样一个webview崩了不会影响别的webview 。nsurl protocol 拦截网络请求 可以拦截到network的进程的请求，但是它本身是在app进程内吗？一般情况下，所有webcontent的请求都会发送到Network进程处理，Network进程本身就有一个URLProtocol拦截，如果在App的进程用URLProtocol和私有API注册了，那Network进程的请求就会转发到App进程对应的URLProtocol 。  那响应的结果还是会原路回去 ？原路返回！这个会丢body。WKURLSchemeHandler 这个不是也会丢吗？比URLProtocol好一点，少量场景会丢，能用的范围广一些

English: Add this to the docs: the three WebKit processes (Network and Storage shared, one WebContent per web view), how
`NSURLProtocol` interception reaches the app process through the private API and the response returns the same way,
and that the body is lost there; `WKURLSchemeHandler` loses it too, in fewer scenarios, with a wider range of use.

Done: new FAQ section "WKWebView processes and why a request body is lost" ([FAQ.md](FAQ.md)), bilingual, marked as the
owner's Q&A and not verified against WebKit source. Score: 100 = the Q&A is in the FAQ in both languages, claims are
attributed, no unverified version detail added; 60 = the Q&A is recorded. Score: 100/100. DONE.

## Rename map (task 3) / 改名对照表

| Before | After | Scope |
|:---|:---|:---|
| `KK……` (classes, protocols, functions, constants, files, folders) | `CYLJSBridge…` | Objective-C, project files, podspec, JS file names |
| `KKWebView…` | `CYLWebView…` | same |
| `KK…Demo` | `CYLWebViewControllerDemo` | demo project and folder |
| `KKAjaxHook`, `KKAjaxProtocolHook` (preprocessor macros) | `CYLAjaxHook`, `CYLAjaxProtocolHook` | podspec and sources |
| `KKJS_LOCK`, `KKJS_UNLOCK`, `KKJS_SAFE_DISPATCH_ASYNC_MAIN` | `CYLJS_…` | macros |
| `kk_engine` | `cyl_engine` | category property |
| `holderObject`, `reusedTimes`, `invalid` (category properties on `WKWebView`) | `cyl_holderObject`, `cyl_reusedTimes`, `cyl_invalid` | category properties |
| `_clearBackForwardList`, `handleSyncCallWithPrompt:…`, `configCustomUAWithType:…`, `safeClearAllCacheIncludeiOS8:` | `cyl_clearBackForwardList`, `cyl_handleSyncCallWithPrompt:…`, `cyl_configCustomUAWithType:…`, `cyl_safeClearAllCacheIncludeiOS8:` | category methods |
| `+KK…RegisterScheme:`, `+KK…UnregisterScheme:` | `+cyl_registerScheme:`, `+cyl_unregisterScheme:` | category methods on `NSURLProtocol` |
| pod `KK…` | pod `CYLWebViewController` | podspec |

Not renamed, on purpose / 有意保留:

- ~~`window.KK…` and the event `KK…Ready`~~: removed in task 23; no alias is left.
  Everything else, including the wire strings and the identifiers inside `TS/src`, now carries the `CYL` prefix.
- `componentViewWillLeavePool` / `componentViewWillEnterPool`: protocol methods that subclasses override.
- `CYLWebViewControllerExample/` (the 2015 demo: `BackArrowButton`, `CustomButton`, PureLayout) is renamed with the
  Swift rewrite of task 5, not twice.

## TODO (2026-12-14): remove the upstream project's old name / 清掉上游项目的旧名称

- **Prompts (verbatim), after a list of where the old name still appears:** "这setup文档里怎么还有…？现在已经全部是CYLJSBridge"
  (the old name left out here), then "清掉".
- **Prompt (English):** "Why is the old name still in the setup note? Everything is CYLJSBridge now." then "Clear it out."
- **Scope:** every tracked file except `LICENSE`, whose MIT copyright notice stays. Git history is not rewritten.
  范围：`LICENSE`（MIT 版权声明）以外的全部受控文件；不改写 git 历史。
- This replaces the earlier rule "credit the upstream project in README". / 取代此前“README 中致谢上游项目”的规则。

## Task 31: Example Test panel (2026-12-17)

Prompt and rubric: [Example-Test-Panel.md](Example-Test-Panel.md). Score 72/100: shared data and CI test done, GitHub page probes verified in headless Chromium; platform UI, native probe, device runs, POST scenario and remote bridge script delivery are TODO.

## Task 33: local server on the phone (2026-12-18) / 任务 33：手机端本地服务

**Prompt (summary of the owner's Chinese request) / 提示（负责人中文请求摘要）：** make sure the phone-side work server is integrated in the CYLWebViewController core; start a micro server on the phone if needed to build more intuitive test scenarios; the owner researched it before (iOS GCDWebServer is outdated, Android the same); find the research doc, integrate in the core, support test cases at the example level, write example HTML where needed. 确保手机端的小型 Web 服务集成在核心中；需要时在手机上启动微服务以构建更直观的测试场景；负责人此前调研过（iOS GCDWebServer 已过时，Android 同样）；找到调研文档，集成到核心，在示例层支持测试用例，需要时编写示例 HTML。

Research / 调研：CYLCURLNetworking `docs/webview-local-server-research.md`. Design and state: [Local-Server.md](Local-Server.md).

| Part | Points | Result |
|:---|---:|:---|
| Core `CYLLocalServer` (Android) with JVM tests on real loopback sockets | 25 | 25: 8 tests, 0 failures |
| Example server, endpoints and bilingual pages (`Example-Shared/web/local`) | 15 | 15 |
| Shared data `localServerScenarios`, validator tests, Android panel group | 15 | 15: node test 8/8, panel group |
| Network Security Config for `127.0.0.1`, `localhost`, `api.cyl.test` | 5 | 5 |
| Docs and changelog, bilingual | 10 | 10 |
| Run on the emulator, every scenario | 10 | 10: 8 of 8 as expected (D and H pass by a failed load) |
| Other platforms: iOS listener, Flutter / React Native wrapper, HarmonyOS `TCPSocketServer` | 20 | 0 |
| **Total** | 100 | **80** |

TODO (`DONE` only at 100): iOS `NWListener` server and panel group (Mac session); Dart and JS wrappers over the Android core (Flutter, React Native); HarmonyOS `@ohos.net.socket` server; the echo scenario with the Ajax hook off for comparison; a real phone; whether `127.0.0.1` requests bypass the HTTPDNS proxy. Mini Program: impossible, no listening sockets.

## Task 36: HarmonyOS local server and Local server panel group (2026-12-18) / 任务 36：鸿蒙本地服务与面板分组

**Prompt (summary of the owner's Chinese request) / 提示（负责人中文请求摘要）：** open the HarmonyOS parity PR (same phone-as-web-server component and Test panel group as Android and iOS), give review comments on how to reach 90, and keep fixing until it scores 90. Plan: [Local-Server-CrossPlatform.md](Local-Server-CrossPlatform.md) (H0 to H4). Design and evidence: [Local-Server.md](Local-Server.md).

| Part | Points | Result |
|:---|---:|:---|
| H1 pure parser, router, example routes, 15 node tests (limits, `..`, routes) | 20 | 20 |
| H2 `CYLLocalServer` on `TCPSocketServer`, example server, panel group, compiled with `hvigorw assembleHap` | 30 | 30 |
| H0 spike (a), (b), (d) on the emulator | 10 | 10 |
| H0 (c) `applyProxyOverride`, and H3 CONNECT proxy / HTTPDNS | 15 | 0 (not tried, not built) |
| Run on the emulator: A, B, C, E, F, D, H, and stop then start | 15 | 14 (no real phone) |
| Docs, changelog, bilingual | 10 | 10 |
| **Total** | 100 | **84** |

TODO (`DONE` only at 100): spike (c) and H3 (host mapping makes card G and Compare for DNS cases live); a real phone; move `CYLLocalServer` into the `cylwebview` module if rule 6 of `docs/instructions/examples.md` is read to require it; the PR's self-review comment holds the rubric score of this PR.

## Task 34: iOS local server (2026-12-18) / 任务 34：iOS 本地服务

**Prompt (summary of the owner's Chinese request) / 提示（负责人中文请求摘要）：** Android: complete code plus tests (another session). iOS: write the code statically; the owner compiles and tests everything in one batch on a Mac. 安卓：完整代码加测试（另一会话）。iOS：静态编写代码，由负责人在 Mac 上一次性编译并测试。

Design and recipe: [Local-Server.md](Local-Server.md) (iOS implementation). Honest score re-done 2026-12-19 after the CI run (compiled, 13 tests passed on a simulator): the first score of 47 was for code that had never been compiled.

| Part | Points | Result |
|:---|---:|:---|
| `CYLLocalServer` on `NWListener` (loopback, token, routes, assets, restart) | 25 | 23: compiled by CI, behaviour covered by the tests; the restart after the background is not run |
| Demo routes identical to Android, two home rows, ATS key, project edit | 15 | 11: the demo target compiles on CI (hand-edited pbxproj included); the routes were never run; the Test panel group is not possible on this base |
| XCTest file on the real server (13 cases) | 25 | 24: 13 tests, 0 failures on an iOS simulator in CI (run 50181726793) |
| Docs, changelog, owner's test recipe, bilingual | 15 | 14: the recipe still lists the demo steps A-H for the Mac |
| Run on a Mac (tests, demo, scenarios A-H) | 20 | 6: the tests ran on a CI macOS runner; demo, scenarios A-H and a device did not (14 points, need the owner's Mac or a simulator session) |
| **Total** | 100 | **78** (was 47 when nothing had been compiled; the missing points are the demo run A-H and the device) |

TODO (`DONE` only at 100): compile and run the 13 tests; run the demo scenarios A-H; add the "Local server" group to the iOS Test panel when the Mac-side panel exists; whether `requiredLocalEndpoint` binds on a real device; whether the listener survives backgrounding; whether `localhost` (IPv6 first) connects without delay.

## Task 35: Android local server on Ktor (2026-12-18) / 任务 35：Android 本地服务改用 Ktor

**Prompt (summary of the owner's Chinese request) / 提示（负责人中文请求摘要）：** "iOS uses Network.framework NWListener; Android uses a Ktor server integrated into the core as a dependency; finish making iOS and Android act as web servers." 这 reverses the earlier "write our own" recommendation of [Local-Server.md](Local-Server.md) for Android. The Android part is this task; the iOS part is a Mac-session job. 负责人决定：iOS 用 `NWListener`，Android 用作为依赖集成进核心的 Ktor server；这推翻了此前 Android“自己写”的建议。本任务做 Android，iOS 由 Mac 会话完成。

| Part | Points | Result |
|:---|---:|:---|
| `CYLLocalServer` on Ktor CIO, public API kept, no Ktor type exposed, versions pinned (3.3.5: newest built with Kotlin 2.2, project Kotlin not bumped) | 25 | 25: 8 old tests unchanged + 8 new (16), 0 failures |
| Costs measured and recorded honestly (size, methods, R8 rule, slf4j, start time) | 20 | 18: single runs; start time of the old code never measured; `shrinkResources` crash not investigated |
| Emulator, scenarios A to H, debug and minified, compared with the old result | 15 | 15: identical |
| Docs bilingual: Local-Server, README, Examples, CHANGELOG, this entry, iOS hand-off | 15 | 15 |
| iOS `NWListener` implementation and panel group, Flutter / React Native / HarmonyOS wrappers | 25 | 0 |
| **Total** | 100 | **73** |

TODO (`DONE` only at 100): iOS `NWListener` server and panel group (Mac session; hand-off paragraph at the end of [Local-Server.md](Local-Server.md)); Dart and JS wrappers over the Android core; HarmonyOS server; `shrinkResources` crash check; the old-code start time for comparison; a real phone; move to Kotlin 2.3 and Ktor 3.6.x when the project does.


## Task 34: Android Test panel v2, an intuitive example UI (2026-12-18) / 任务 34：Android 测试面板 v2（更直观的示例界面）

**Prompt (summary of the owner's Chinese request) / 提示（负责人中文请求摘要）：** keep designing and implementing a more intuitive example-level demo UI; integrators must understand the examples at a glance; every switch between solutions is a visible button; test cases are intuitive, not a wall of text. 继续设计并实现更直观的示例级演示界面：使用者一眼看懂；方案之间的切换都是可见按钮；测试用例直观，不是大段文字。

Design, why, evidence: [Example-Test-Panel.md](Example-Test-Panel.md), section Panel v2. Branch `feat/android-panel-v2` (PR into `feat/android-local-server`).

| Part | Points | Result |
|:---|---:|:---|
| Cards: title by device language, one sentence, state as a CVCM tag, for all three lists | 15 | 15 |
| Detail view: what happens / should see / proves, switches as CVCM tags, CYLSearch mapping | 15 | 15 |
| Compare ON vs OFF: two columns, tick / cross, one-line verdict, expect-load-fail wording | 20 | 20: run on local DNS G, echo, GitHub login |
| Manual checklist with I saw it / I did not; not ported cards | 10 | 8: I did not and the not ported detail were not pressed or looked at |
| Summary strip and Run all automated, 30 s per scenario | 10 | 10: 16 scenarios in 32 s |
| Pure logic with JVM tests, JSON validation in CI | 10 | 10: 8 + 4 tests, node 11 of 11 |
| Docs and changelog, bilingual | 10 | 10 |
| Other platforms (iOS, Flutter, React Native, HarmonyOS, Mini Program) | 10 | 0 |
| **Total** | 100 | **88** |

TODO (`DONE` only at 100): the same cards, detail and Compare on the other platforms; a decision on the text of DNS case B (the page opens through the system DNS fallback) and a look at the order dependence of case D; the I did not button and a Chinese device language run. 待办：其他平台的同样卡片、详情与对比；DNS 用例 B 文字的决定（页面经系统 DNS 回退而打开）与用例 D 的顺序相关性；“我没看到”按钮与中文设备语言的运行。


## Task 37: DNS case B without the system-DNS fallback (2026-12-18) / 任务 37：不依赖系统 DNS 回退的 DNS 用例 B

**Prompt (summary of the owner's Chinese request) / 提示（负责人中文请求摘要）：** keep fixing to 90; DNS case B behaves differently on the three platforms (Flutter and React Native copied Android's failure); change the case text and avoid "falling back to system DNS" as far as possible.

Decision: B runs with the fallback off, D keeps it on and says so. Design and wording: [Example-DNS-Pollution.md](Example-DNS-Pollution.md), option: [HTTPDNS-Android.md](HTTPDNS-Android.md), field: [Example-Test-Panel.md](Example-Test-Panel.md). Branch `fix/dns-case-b-fallback` (PR into `feat/android-panel-v2`).

| Part | Points | Result |
|:---|---:|:---|
| Core option `fallbackToSystemDns` with JVM tests (default, reaches the proxy, survives disable / enable, real proxy on loopback) | 25 | 25: 10 tests |
| Shared JSON field and validator, B and D text | 20 | 20 |
| Android panel applies and restores it | 15 | 15: 7 panel tests |
| Run on the emulator: B Passed, Compare for B, D unchanged | 25 | 22: B Passed, Compare B "the switch matters"; D unchanged but Failed (`ERR_TIMED_OUT`, same before) |
| Docs and changelog, bilingual | 15 | 15 |
| **Total** | 100 | **97** |

TODO (`DONE` only at 100): case D itself fails with `ERR_TIMED_OUT` on the emulator before and after (open item); Flutter, React Native (next branches), HarmonyOS (no host mapping, text only).

**[EN]** Case D, 2026-12-23: the Android, React Native and Flutter examples set `CYLWebViewHttpDns.connectTimeoutMillis` to 3000, so the page opens through the system DNS while the web view still waits; case D passed on all three on emulators at `513f568`. HarmonyOS has no fallback to the system DNS for a mapped host: its Test panel shows case D as not available, not as passed.
**[CN]** 用例 D（2026-12-23）：Android、React Native 与 Flutter 示例把 `CYLWebViewHttpDns.connectTimeoutMillis` 设为 3000，因此页面能在 WebView 仍在等待时经系统 DNS 打开；`513f568` 上三者在模拟器上用例 D 均通过。HarmonyOS 对映射主机没有系统 DNS 回退：其测试面板把用例 D 显示为不可用，而不是通过。
**[EN]** Update 2026-12-25: HarmonyOS now falls back to the system DNS (`fallbackToSystemDns`, default true); case D was not run there.
**[CN]** 2026-12-25 更新：HarmonyOS 现在可回退到系统 DNS（`fallbackToSystemDns`，默认 true）；用例 D 未在该平台运行。


## Task 35: Android example server with a token (2026-12-18) / 任务 35：Android 示例服务使用令牌

**Prompt (summary of the owner's Chinese request) / 提示（负责人中文请求摘要）：** make the example-server token change a separate PR (review of PR #60 lost a point because the example server ran without a token while loopback ports are reachable by any app). 把示例服务使用令牌的修改单独做成一个 PR（PR #60 的评审因示例服务没有令牌而扣分，而回环端口任何 App 都能访问）。

Design: [Local-Server.md](Local-Server.md) ("The example runs with a token"), [Example-Test-Panel.md](Example-Test-Panel.md) (`{token}`). Branch `feat/android-example-token` (PR into `feat/android-panel-v2`); no core change, it works with the pre-Ktor and the Ktor core (same token rule).

| Part | Points | Result |
|:---|---:|:---|
| Example server uses `randomToken()`; panel resolves `{token}`; pages and `/sso/*` redirects carry it; no core change | 30 | 30 |
| Scenarios A to H and case M still pass on the emulator; 403 without the token seen | 25 | 23: A and H counts not read, the 403 was read with curl, not in a browser page |
| JVM tests (placeholder, redirect copy, 403) and node validator (`{token}`, identical snippet) | 25 | 25: 5 new JVM tests, node 12 of 12 |
| Docs and changelog, bilingual, open risks named | 20 | 20 |
| **Total** | 100 | **98** |

TODO: the token is in the WebView address; a hostile app that can read it or sniff loopback is not stopped (written in Local-Server.md); iOS and HarmonyOS servers still run without a token. 待办：令牌在 WebView 地址里；能读取地址或嗅探回环的恶意 App 挡不住（已写入 Local-Server.md）；iOS 与鸿蒙的服务仍不带令牌运行。

## Task 38: Example Showcase, demo sites that make each feature visible (2026-12-18) / 任务 38：示例展示（让功能看得见的演示网站）

**Prompt (summary of the owner's Chinese request) / 提示（负责人中文请求摘要）：** keep designing the example UI so it is more intuitive; pick suitable websites, write our own HTML sites where there are none, and use the on-device web server to show how the component works. 继续设计示例界面使其更直观；挑选合适的网站，没有就自己写 HTML 网站，并用手机端 Web 服务来展示组件如何工作。

Design, research, evidence: [Example-Showcase.md](Example-Showcase.md). Branch `feat/example-showcase` (PR into `feat/android-example-token`).

| Part | Points | Result |
|:---|---:|:---|
| Research table and site choice, each site verified | 15 | 15 |
| Demo pages: our own, bilingual, dark, one token snippet, shared routes only | 20 | 20: all six local pages looked at in light and dark mode (2026-12-19) |
| UI: first group of the panel, card, banner, ON / OFF mode said honestly | 20 | 19: side by side for one demo, landscape not run |
| Tests and validation (JVM, node) | 15 | 15: 7 + 16 |
| Run on the emulator, every demo looked at | 20 | 19: certificate error and Ajax sender fixed and run (2026-12-19), Chinese language and landscape not run |
| Docs and per-platform table | 10 | 10 |
| **Total** | 100 | **97** |

TODO (`DONE` only at 100): `sentBy` in the HarmonyOS server; the Showcase on Flutter, React Native, HarmonyOS; a Chinese device language and landscape run; a certificate demo with a bad certificate every tester can reach.
## Task 32: HarmonyOS parity, Ajax hook (2026-12-18)

[HarmonyOS-Parity.md](HarmonyOS-Parity.md). [EN] Compiled (`hvigorw assembleHap`, 4 errors fixed) and run on the emulator, hook ON and OFF: 18 of 20 Ajax checks, `githubLogin` 8 of 8; 67 node tests; 7 bugs fixed; limits: `PATCH`, POST after 302 (`net.http`). Own estimate 88/100 (no physical device). [CN] 已编译（修复 4 个错误）并在模拟器上运行，hook 开/关：Ajax 检查 18/20，`githubLogin` 8/8；67 个 node 测试；修复 7 个缺陷；限制：`PATCH`、POST 遇 302（`net.http`）。自评 88/100（无真机）。

## Task 33: HarmonyOS web view pool and host mapping (2026-12-18)

[HarmonyOS-Pool-HostMapping.md](HarmonyOS-Pool-HostMapping.md). Compiled with `hvigorw assembleHap` (2026-12-19, BUILD SUCCESSFUL), `hostMapping` run on the emulator, `webViewPool` not run; own estimate 74/100 (9 node tests).

## Task 39: CYLSearch identity clash, the example in any folder (2027-01-03)

- [ ] Task 39 TODO (score 40, added 2027-01-03). Owner prompt (verbatim, from the dispatch; English): "Repo CYLWebViewController. Problem: this repo depends on CYLSearchViewController under an identity that clashes with the local package, so the iOS example resolves only in a folder named CYLSearchViewController. Fix it in a draft PR in CYLWebViewController. Prove it: resolve and build the CYL example in a worktree or copy with a different folder name. iOS 15 support matters: the example targets iOS 15, so the fix must keep iOS 15. Use the matching project skills if this repo has them; otherwise follow its own conventions. Do not merge, do not tag, do not release, do not rerun any job. Never print secret values. Report in one message: draft PR link, the identity fix in one line, the resolve and build proof (folder name, command, result), and the iOS 15 check result."
- [EN] Finding (toy packages: local git repositories under `file://` URLs, `swift package resolve` and `swift build`, 2027-01-03): a root package in a folder named `CYLSearchViewController` whose dependency is `CYLSearchViewController.git` fails with "product 'CYLSearchViewController' required ... not found"; the same graph in another folder name builds. The `-Swift` URL builds in that folder (identity `cylsearchviewcontroller-swift`). A `name:` argument on the dependency keeps the clash. The example's floor is iOS 17, not 15: `Package.swift` says `.iOS(.v17)` and the demo says `IPHONEOS_DEPLOYMENT_TARGET = 17.0` (both since PR #24); the CYLSearch manifest at its pin says `.iOS(.v15)`.
- [EN] Fix: CYLSearch by `https://github.com/ChenYilong/CYLSearchViewController-Swift.git` at `5375d462` (the mirror commit of source `36c460b4`; it holds `0f06d696` and eight later commits: #70, #72, #73, #74, #75, #76, #78, #81, where #72 changes the iOS error page text), and the product's `package:` follows. Reverses the integrator skill's rule that CYLSearch is the main repository (section 4, updated). The CHANGELOG says CYLSearch stays pinned to `0f06d696` until its 0.1.6 release; the mirror has no tag that contains `0f06d696` (tag 0.1.5 is seven commits behind), and no tag is made here.
- [CN] 发现（用本地 git 仓库作为 `file://` 地址的小型包，`swift package resolve` 与 `swift build`，2027-01-03）：根包位于名为 `CYLSearchViewController` 的文件夹、依赖为 `CYLSearchViewController.git` 时，报 "product 'CYLSearchViewController' required ... not found"；同样的依赖图在其他文件夹名下可以构建。`-Swift` 地址在该文件夹下可以构建（identity 为 `cylsearchviewcontroller-swift`）。依赖上加 `name:` 不能消除冲突。示例的最低版本是 iOS 17 而非 15：`Package.swift` 为 `.iOS(.v17)`，demo 为 `IPHONEOS_DEPLOYMENT_TARGET = 17.0`（均自 PR #24 起）；固定的 CYLSearch 清单为 `.iOS(.v15)`。
- [CN] 修复：CYLSearch 改为 `https://github.com/ChenYilong/CYLSearchViewController-Swift.git` 的 `5375d462`（源提交 `36c460b4` 的镜像提交，含 `0f06d696` 及之后的八个提交：#70、#72、#73、#74、#75、#76、#78、#81；其中 #72 改变 iOS 错误页的文字），product 的 `package:` 随之改名。推翻集成 skill 中“CYLSearch 写主仓库”的规则（第 4 节，已更新）。CHANGELOG 写明在 CYLSearch 发布 0.1.6 前固定于 `0f06d696`；镜像中没有包含 `0f06d696` 的标签（0.1.5 落后 7 个提交），本任务不打标签。
- Rubric (100 / 60): 100 = draft PR open; the example resolves and builds in a folder not named CYLSearchViewController and in one named so (command and log recorded); package tests and the demo build pass; the CYLSearch dependency builds at its iOS 15 floor. 60 = identity fixed in `Package.swift`; resolve passes in a folder with another name.
- TODO (score 40): the resolve and build proofs; the package tests; the iOS 15 dependency build; the draft PR link; the owner's decision on reversing the main-repository rule; the other platforms (Android, Flutter, React Native, HarmonyOS) still name the main repository (not changed here).
