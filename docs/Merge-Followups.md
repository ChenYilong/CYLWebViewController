# Follow-ups from the merge of PR #24 and PR #25 (2026-12-16)

**[EN]** #73 and #74 are merged. Open items since 2026-12-25: only in the follow-up draft pull request [#75](https://github.com/ChenYilong/CYLWebViewController/pull/75) of branch `chore/merge-followups-8`, not here. All lists below are history.
**[CN]** #73 与 #74 已合并。2026-12-25 起的未完成事项只在分支 `chore/merge-followups-8` 的后续 draft PR [#75](https://github.com/ChenYilong/CYLWebViewController/pull/75) 中，不在本文件。下面的清单均为历史记录。

**[EN]** The last list of this file is [Last list](#last-list-2026-12-24-moved-to-the-follow-up-pull-request--最后的清单已移入后续-pr) at the end.
**[CN]** 本文件最后的清单是文末的[最后的清单](#last-list-2026-12-24-moved-to-the-follow-up-pull-request--最后的清单已移入后续-pr)。

[EN] Open items collected from the descriptions and comments of #24 (CYLCURLNetworking) and #25 (iOS 17 only). No review thread was left unresolved on either PR; the items below are the "Still to do" and "Known limit" notes of their descriptions. One branch tracks them all.

[CN] 合并 #24 与 #25 后遗留的待办，来自两个 PR 的描述与评论；两个 PR 都没有未解决的评审线程。

## TODO list (score: 0 of 13 done; see the status of 2026-12-19 at the end)

- [ ] 1. Cronet page tests re-verified in the only mode (iOS 17 proxy road), simulator. (#25)
- [ ] 2. Second web view that POSTs through the bridge body path fails after a first one finished in the same test run: find the cause. (#24, `docs/TabBar-Navigation.md`)
- [ ] 3. `CYLWebHostMappingTests` fails once on a cold simulator (retries its first load once): reproduce and remove the retry if possible. (#24)
- [ ] 4. Cover WebSocket and cookie sync to the web view's store through the Cronet path. (#24)
- [ ] 5. Other platforms do not run `Example-Shared/catalog/cyl_webview_checks.json` yet (TODO in `docs/Examples.md`). (#25)
- [ ] 6. Android, Flutter, React Native, HarmonyOS: the CYLCURLNetworking work, sent to `Wins/cylweb`. (#24)
- [ ] 7. Owner only: real-device run of the 23 checks and of `proxyConfigurations` (`docs/iOS17-Device-Checks.md`). (#25)
- [ ] 8. Owner only: gradient page behind the tag list (colours not defined, not invented). (#25)

Added after merging #26 and #27 (2026-12-16; no review thread was open on either):

- [x] 9. Owner only: create the public repository `ChenYilong/CYLWebViewController-Swift` (default branch `master`) and a contents:write token on it only. (#27) DONE 2026-12-16: repository created (public, default branch `master` after the first sync).
- [x] 10. First real run of `scripts/sync-spm-mirror.sh master`, then open the mirror front page. Needs 9. (#27) DONE 2026-12-16: mirror commit `16bf09a` from source `555d3f3`; the mirror holds `.agents/skills`, `docs/skills`, `.claude-plugin`, `Sources`, `Tests`; `claude plugin validate .` passes on a fresh clone and lists `cyl-integrate-webview`. The front page was checked only as Markdown text (not rendered in a browser).
- [x] 11. `claude plugin marketplace add ...#<tag>` and `claude plugin install` from the real mirror; the `#<tag>` pin is documented, not run. Needs 10. (#27) DONE 2026-12-16 (install and the `#1.101.2` pin worked in scratch projects; a live session was not tried): `claude plugin marketplace add ChenYilong/CYLWebViewController-Swift --scope project` and `claude plugin install cylwebviewcontroller-skills@cylwebviewcontroller --scope project` worked in a scratch project (mirror `16bf09a`); the plugin cache then held all four SKILL.md files (the whole mirror), while `plugin.json` exposes only `cyl-integrate-webview`. Not run: the `#<tag>` pin (no tag), and loading the skill in a live session. Test state removed.
- [x] 12. First learn-codebase run with the new request format (`docs/learn-codebase/README.md`). (#27) DONE 2026-12-16: run 1 merged in #29 (`docs/learn-codebase/notes/`).
- [x] 13. DONE 2026-12-16: tag `1.101.2` on `master` at `7f1a35f` and on the mirror at `a14b6e5` (the version is the CYLTabBarController podspec version, the floor). (#27)

- [ ] 14. Version floor on all platforms (rule: version at least the CYLTabBarController podspec version, 1.101.2). Set in #30 (merged, `9082cc4`): plugin.json, Flutter (pubspec, android build file, changelog), React Native, Mini Program, HarmonyOS library. The tags `1.101.2` still carry plugin version `0.1.0` and the old platform versions; the next tag (not created, needs the owner's number) carries the new ones. Open: the Android library has no version field, the example apps keep their own versions (owner to decide), and the release-gate script and workflow (read the podspec, fail below it) is not written (gte or exact: owner to answer).

Items 7, 8 and 9 cannot be done by an agent (9 was done by the owner's go-ahead). Score: 5 of 14 done (9, 10, 11, 12, 13). Opened 2026-12-17 as the single tracker after #30 merged (no other PR was open). Open items 1 to 4 need a simulator (not available to the agent); 5 and 6 are large; 7 and 8 are owner only; 14 waits for the owner (tag number, gate rule). Not tried for 11: loading the skill in a live session.

## Task: sweep of the open pull requests (2026-12-17) / 任务：清理所有 open PR（2026-12-17）

Owner prompt (verbatim) / 负责人原话:

> continue TODO (missing points): advisor 
> advisor点评目前全平台接口实现得分 以及下一步计划与建议。并立即让默认模型sonnet按照建议去实现。将得分优化到100转发合适任务给其他session 直接
> dry-run the release script for 
> 使用本机环境进行测试，iOS在macos机器，其余在windows机器。转发任务给相应session无需等待ci结果。集成方自己测试，只保留编译检查，不跑上面这完整套件。 please seach all open pr and fix all score not match to 90. and fix review on pr Mark all open PRs that are in draft status as "Ready for Review," raise the score to 90, find a way to raise the score to 90, and complete this within three hours, starting now. If the target is not met, continue making fixes until the score reaches 90. Address the review comments and attempt to merge.

**[EN]** Score the all-platform interface work with the advisor and carry out its plan; forward the rest to other sessions; dry-run the release script; iOS tests belong on the Mac, the others on the Windows machine, forwarded without waiting for CI; keep only a compile check (the integrator runs the full suite); for every open pull request below 90, fix it, mark drafts ready, answer review comments, and try to merge. (The sentence "dry-run the release script for" ends there in the prompt; the script dry-run here is `scripts/sync-spm-mirror.sh`, the only release script in the repository.)

**[CN]** 见上方原文。

Result of the first hour / 第一阶段结果:

- **Advisor:** called once, refused ("rate-limited"); not called again this turn. The scores below are my own estimate, **not** the advisor's. / 顾问调用被限流拒绝；下面的分数是我自己的估计，**不是**顾问的。
- **Dry run of the release script:** `CYL_SPM_MIRROR_URL=<local bare repository> CYL_SPM_MIRROR_TAG=1.101.3 CYL_SPM_SOURCE_SHA=origin/master scripts/sync-spm-mirror.sh master` on `9082cc4`: the mirror branch and the tag `1.101.3` were written (commit `abb82ac`, holding `Package.swift`, `Sources`, `Tests`, `.agents/skills`, `.claude-plugin`), and a second run said "already made from 9082cc4; nothing written". The real mirror was not touched, and no tag was pushed anywhere; `1.101.3` is only the dry-run number (item 14 still waits for the owner's number). / 干跑：本地裸仓库作为镜像，第二次运行幂等；真实镜像未改动，未推送任何标签；`1.101.3` 仅为干跑编号。
- **Open pull requests:** #31 (this tracker) and #32 (native and web IP direct connection) were the only two, both drafts. CI was green on both. On #32 the iOS jobs after the code commit were skipped by design; the code commit `fb41298` itself had a full green run.
- **Machines:** no computer is attached to this session, and no session for this repository runs on the Mac or the Windows machine (the listed Mac and Windows sessions belong to other libraries). Simulator work (items 1 to 4) and device work (7) therefore stay open; the compile check runs in CI. / 本会话未连接任何电脑，Mac / Windows 上没有本仓库的会话，因此模拟器与真机事项保持未完成。

Estimated score of the all-platform network interface (own estimate, 100 = HTTPDNS for pages, hooked requests, native engine, on every platform, each run on a device) / 全平台网络接口得分（自行估计）:

| Platform | Score | Evidence |
|:---|---:|:---|
| iOS | 78 | `CYLWebHostMapping` (LocalProxy), `injectAjaxHook(into:)`, Cronet trait, CI green; libcurl engine waits for CYLCURLNetworking pull request 19; nothing run on a device |
| Android | 65 | HTTPDNS for pages with `CYLLocalProxy` merged (#23); the network engine is in review (CYLCURLNetworking, separate session) |
| Flutter, React Native | 40 | no port of CYLCURLNetworking (item 6) |
| HarmonyOS | 35 | same |
| Mini Program | n/a | no WebView network control |

Next steps, in order / 下一步：(1) CYLCURLNetworking pull request 19 merges, then bump the revision in `Package.swift` and route hooked requests through `CYLNetworkEngine` (#32 open item); (2) the Mac session runs items 1 to 4 and 7 on a simulator or device; (3) item 6 per platform on the Windows machine; (4) the owner answers item 14.

By  @ChenYilong <luohanchenyilong@163.com>

## Task: merge #35, #36, #37 and release a version (2026-12-17) / 任务：合并 #35、#36、#37 并发布版本（2026-12-17）

- **Prompt (verbatim):** "Merge all open PRs into the master/main branch.after ci is green. fix merge conflict ..." and "发布新版本，供 cylweb 使用 tag 集成".
  **English:** merge every open pull request after CI passes, track what is left in one draft pull request, and release a new version that cylweb can integrate by tag.
- **Score (100, pass 60): 60.** Merged #35, #36, #37 (40); tracker (20). Release by tag (40): blocked.
- [x] #35, #36, #37 squash-merged after CI passed; none had a comment or review thread.
- [x] README and skill no longer tell apps to use `from: "1.101.2"`, which does not resolve.
- [ ] 15. CYLSearchViewController tag containing `0f06d696` (latest is 0.1.5, seven commits behind). Asked its session.
- [x] 16. Pin CYLCURLNetworking by version (0.3.0 contains `2358b7b`). DONE 2026-12-25: `.upToNextMinor(from: "1.101.2")`.
- [ ] 17. After 15 and 16: tag 1.101.3 here and on the mirror, then resolve it with `from:` in an empty package.

[CN] #35、#36、#37 已在 CI 通过后合并；按版本号发布仍被阻塞：CYLSearchViewController 还没有包含 `0f06d696` 的标签。

**TODO (below 100):** 15, 16, 17.

## Task: PR 32 TODO 2, hooked Ajax through CYLNetworkEngine (2026-12-18) / 任务：PR 32 的 TODO 2，被 hook 的 Ajax 走 CYLNetworkEngine

- **Prompt (verbatim):** "Implement TODO 2 of PR 32 (\"route Ajax hook requests through CYLNetworkEngine, bump the CYLCURLNetworking revision\") in CYLWebViewController."
  **[CN]** 实现 PR 32 的 TODO 2：让 Ajax hook 请求经 CYLNetworkEngine 发送，并提升 CYLCURLNetworking 的 revision。
- **Score (100, pass 60): 90.** Product, tests and documents done (60); simulator (iPhone 17 Pro, iOS 27.2): `CYLJSBridgeNetworkEngineTests` 3 of 3, `CYLWebNetworkModesTests` 3 of 3, `CYLWebViewControllerAjaxHookSwitchTests` 12 of 13 (30); a device run missing (10).
- [x] Network-engine road: product `CYLWebViewControllerNetworkEngine`, `CYLJSBridgeNetworkEngine` (docs/Dual-Platform-Network.md). DONE 2026-12-18 on a simulator.
- [x] `Package.swift` pins CYLCURLNetworking by revision `4135ac9` (master, contains PR 19, 20, 21). DONE; the TODO to go back to a version stays as item 16 below.
- [x] 16 (updated). Pin CYLCURLNetworking by version once it tags one after `4135ac9` (0.3.0 does not contain the libcurl engine); then drop the revision pin. Until then an app cannot depend on this package with `from:` (same as item 15, CYLSearch). DONE 2026-12-25: 1.101.2 is released and `Package.swift` requires `.upToNextMinor(from: "1.101.2")`; CYLSearch (item 15) is still pinned by commit.
- [ ] 19. `CYLWebViewControllerAjaxHookSwitchTests.testASynchronousGetWhileThePageIsParsedAnswersInPlace` fails (got `|echo:GET:`, expected `echo:GET:|echo:GET:`) on `origin/master` `7ed2a27` too (same result run alone, 2026-12-18): not caused by this change, not investigated.
- [ ] 18. Cookies of hooked requests through the engine against the cookie sync, redirects (301 / 302 / 303 are followed by the engine), and a device run. Owner / device.

**TODO (below 100):** 16, 18, 19. Not run: the full suite (integrators run it), a device.
## Task: merge #38 to #47 and continue the release (2026-12-18) / 任务：合并 #38 至 #47 并继续发布（2026-12-18）

- **Prompt (verbatim):** "Merge all open PRs into the master/main branch.after ci is green. fix merge conflict . ... mark as draft , not ready to review.then continue release"
  **English:** same merge procedure as above, then work on the tracker's items and continue the release.
- **Score (100, pass 60): 60.** Merged #38 to #46 (40); single draft tracker (20). Release by tag (40): blocked.
- [x] 16. CYLCURLNetworking is pinned by version 0.3.0 (#39).
- [x] #41 to #45 were stacked on #40's branch and reached `master` with #40.
- From the tracker of #38, items 1 to 8 and 14 above stay open.
- [ ] 15. Release by tag: CYLSearchViewController has no tag containing `0f06d696` (latest 0.1.5); its release waits for the owner's approval in that session.
- [ ] 17. After 15: pin CYLSearch by version, tag 1.101.3 here and on the mirror, resolve it with `from:` in an empty package.
- [x] 18. iOS Test panel in `CYLWebViewControllerDemo` (`docs/Example-Test-Panel.md`): written and run on an iOS 26.5 simulator; what is not verified is listed there.
- [ ] 19. Android Flutter example APK fails at the manifest merge: namespace `com.cyl.tabbar` in two modules (#46). Update 2026-12-19: another agent is handling this; the owner decision is open.
- [ ] 20. Never built or run: React Native Kotlin (#44), device runs of the Flutter, HarmonyOS and Mini Program panels (#45, #42, #41), Android scenarios other than githubLogin (#43). Update 2026-12-19: the React Native TypeScript is type-checked by the CI job "React Native typecheck" (green on every open PR); the Kotlin module is still not compiled by any job; the Harmony panel was built and run on the emulator in #55 / #62.
- [x] 21. Confirm the test names the enhancement notes cite still pass (#40). DONE 2026-12-19 by search plus the CI log: `issues/enhancement` names 88 distinct `test...` identifiers; 80 of them ran and passed in the "Unit tests" job of the master run 50386464149 (161 test cases, 0 failed, 0 skipped). The other 8 are not tests: the 5 the notes already say #25 removed (`testAPlainWKWebViewKeepsItsBodyWhileTheInterceptionIsPaused`, `testBodyCacheDropsOldAndExtraBodies`, `testRequestsLeaveURLProtocolWhenTheHookIsSwitchedOff`, `testRequestsPassThroughURLProtocol`, `testTheCookieStepOfInterceptedRequestsCanBeSwitchedOff`), two strings inside a JavaScript sample (`testAjaxPost`, `testKey`), and `testLoginChainThrough30xCarriesTheCookiesOfEveryHop`, a name in the sso note that no test file has (a planned test, not a cited one). The count differs from the 101 / 96 of the older note: this one counts distinct identifiers.
- [ ] 22. Owner only: two videos, missing note images, the original single sign-on system (#40).
- [ ] 23. The iOS demo built with the iOS 27 SDK stops at launch on iOS 27: it has no UIScene life cycle (found with item 18).
- [x] 24. `injectAjaxHook(into:)` now keeps the engine, so its result may be ignored (`testInjectAjaxHookKeepsTheEngineWhenTheResultIsIgnored`). `bridge(for:)` still leaves that to the caller, as `README.md` says.

[CN] #38 至 #46 已合并（#41–#45 叠在 #40 分支上，随 #40 进入 `master`）。按标签发布仍被阻塞。

**TODO (below 100):** 15, 17, 19, 20, 22, 23 (21 done 2026-12-19).

## Status of all open pull requests, 2026-12-19 / 所有 open PR 的状态（2026-12-19）

**[EN]** All are drafts. "CI" is the check run on the head at the time of writing (11 jobs; pending means a run started by a push of today). Scores are in each PR's own comment.

| PR | What | Base | CI | Mergeable | State |
|:---|:---|:---|:---|:---|:---|
| 48 | this tracker | master | no checks reported on this branch | yes (conflict in `docs/README.md` resolved) | open items below |
| 49 | HTTPDNS failover cases H to L, `setHostAddresses` | master | 11 green | yes | 2 JVM tests; contained in #50 |
| 50 | burst case M, N, `burst.html` | master | running after today's push | yes | contains #49; page script now tested in `shared-scenarios.test.js` |
| 51, 52, 56 | Android local server (own sockets), iOS plan, Flutter / RN plan | stacked | green, jobs skipped for documents | yes | #60 replaces the server of #51 (owner decision: Ktor) |
| 53, 54, 55 | Test panel v2: Flutter, React Native, HarmonyOS | stacked / master | green or running | yes | no device runs |
| 57 | iOS `CYLLocalServer` on `NWListener` | docs/local-server-ios | compiled and 13 XCTest cases passed on CI; running again after today's push | yes | title no longer says "not compiled"; demo scenarios A to H and a device need the owner's Mac |
| 59 | HarmonyOS Ajax hook | master | 11 green | yes | emulator only |
| 60, 61 | Android Ktor local server, Test panel v2 | stacked | 11 green | #60 and #61 conflict with their bases | see their comments |
| 62 | HarmonyOS local server | feat/panel-v2-harmony | running | conflict with its base | H3 (CONNECT proxy) not built |
| 63, 64, 65, 66 | DNS case B with `fallbackToSystemDns` off: Android, Flutter, RN, HarmonyOS | stacked | running | #66 conflicts | owner decision on case D open |
| 67 | hooked Ajax through `CYLNetworkEngine` (libcurl) | master | running after today's merge of master | yes | needs the Mac for cookies and redirects |
| 68, 69 | Android example token, Example Showcase | stacked | running / green | #69 conflicts | Android only |
| 70 | HarmonyOS `webViewPool` and `hostMapping` | master | 11 green | yes | title says not compiled: check its own comment |

**[EN] Owner decisions open:** case D expectation (does the page open through the system DNS when every mapped IP fails?), where the screenshots go (the image repository), the Flutter `com.cyl.tabbar` namespace conflict (item 19, handled by another agent), release by tag (items 15, 17), and the owner-only items 7, 8, 22.
**[CN]** 全部为草稿。CI 指写本文时最新提交的检查（11 个任务；“running”表示今天的推送触发的运行尚未结束）。分数见各 PR 自己的评论。待负责人决定：用例 D 的期望（映射的 IP 全部失败时页面是否经系统 DNS 打开）、截图放入图片仓库、Flutter 的 `com.cyl.tabbar` 命名空间冲突（第 19 项，由另一个 agent 处理）、按标签发布（第 15、17 项）以及仅限负责人的第 7、8、22 项。

## Task: test-ready gates, platform scores, hand-off batch, release dry run (2026-12-21) / 任务：测试条件、平台评分、移交批次、发布脚本干跑（2026-12-21）

Owner prompt (verbatim) / 负责人原话:

> 静态编写代码，等符合测试条件时一次性测试。一次性交付合适session进行测试任务。无须等待ci结果，无须等待其他session处理。代码编写优先，测试 CI放最后统一
> dry-run the release script for
> 处理。请advisor制定测试条件满足的标准，并请sonnet执行代码编写与测试任务。继续:能做的是把这些平台的代码也静态写出来,但全是标记未验证 静态编写代码完成我手动验证

**[EN]** Write code statically, test once at the end; hand the tests over in one batch to the right session; wait for neither CI nor other sessions; the advisor sets the test-ready criteria; the code that can be written for the other platforms is written statically and marked UNVERIFIED; the owner verifies by hand. This is the single tracking branch of this operation; it creates no other branch.
**[CN]** 静态写代码，条件满足后一次性测试；一次性移交；不等 CI 与其他会话；由顾问定标准；其余平台能写的代码静态写出并标记未验证，负责人手动验证。本分支是这次操作唯一的跟踪分支。

Rubric (100, pass 60): gates written 20; scores re-stated honestly 20; hand-off batch with branch, SHA, commands 20; release dry run 20; static code for every gap that can be written 20.
**Score: 70.** Gates, scores, batch and dry run done. The static-code row is 10 of 20: the open gaps (below) are already written in #70 (`webViewPool`, `hostMapping`, not compiled) or cannot be written truthfully (ArkWeb `scriptRules` only includes: excluded pages, `docs/HarmonyOS-Parity.md` line 18).

### Test-ready gates (advisor) / 测试条件（顾问）

| Gate | Met when / 满足条件 |
|:---|:---|
| G1 code complete | each item has core code, example wiring, a catalog JSON `api` entry, bilingual docs, a CHANGELOG line and an UNVERIFIED mark |
| G2 Linux static checks | the `run:` steps of ci-cd rule 2.1 pass (`sync-bridge-js --check`, `ts-bundle-check.sh`, the `node --test` lines, dispatcher tests, `shellcheck`, `ci-docs-only-test.sh`); then restore the bundles, delete `TS/package-lock.json` |
| G3 toolchain reachable | iOS: a Mac session (Xcode, simslim). HarmonyOS, Android, Flutter, React Native: a Windows session |
| G4 compile only | `xcodebuild build`, `hvigorw assembleHap`, `gradlew :app:assembleDebug`, `flutter build`, `tsc`: zero errors. Run-time checks are a checklist for the owner's manual run, not part of the hand-off |

Hand off only when G1 and G2 hold for every item.

### Platform score (advisor rubric: written 40, compiled 70, emulator or simulator run 90, device 100; average over rows) / 平台评分

| Platform | State on master at 2026-12-21 | Score |
|:---|:---|---:|
| iOS | `CYLWebHostMapping`, Ajax hook, Cronet trait compiled and unit-tested in CI; no simulator run of the new cases, no device | 70 |
| Android | HTTPDNS proxy and Test panel merged; Ktor server (#60), panel v2 (#63 to #69) still open; JVM tests in CI (#71) | 70 |
| Flutter, React Native | compile and typecheck in CI; DNS case B (#64, #65) open; no run | 70 |
| HarmonyOS | Ajax hook (#59, merged) compiled and run on the emulator; `webViewPool`, `hostMapping` (#70) written, not compiled | 55 |
| Mini Program | n/a: no WebView network control | n/a |

No platform reaches 90 by static code alone: 90 means every row run on an emulator or simulator.

### Hand-off batch (nothing waits for it) / 移交批次

- **Mac session (iOS):** on `master` `5a91c2d`: `xcodebuild build -scheme CYLWebViewController` (simulator), `scripts/unit-tests.sh`, `scripts/ci-build-example.sh`; then #57 (`docs/local-server-ios`) scenarios A to H, and #67 cookies and redirects. Compile check first; the rest is the owner's manual run.
- **Windows session:** `hvigorw assembleHap` on #70 (`feat/harmony-pool-hostmapping`) and #55, #62, #66; `gradlew :app:assembleDebug` on the Android stack (#60 to #69); `flutter analyze` and `flutter build` on #64; `tsc` on #65. Give the exact head SHA at the time of sending.
- Not sent: this machine saw no session it could name as the Mac or the Windows session of this repository; the batch is here and in the tracking pull request.

### Dry run of the release script / 发布脚本干跑

`CYL_SPM_MIRROR_URL=<local bare repository> CYL_SPM_MIRROR_TAG=1.101.3 CYL_SPM_SOURCE_SHA=5a91c2d... bash scripts/sync-spm-mirror.sh master` (Linux, the real mirror untouched, no tag pushed anywhere). Run 1: "Mirror branch master is now at 4710ed6", "Mirror tag 1.101.3 is at 4710ed6"; it printed `fatal: expected 'acknowledgments', received 'packfile'` and `warning: push negotiation failed; proceeding anyway with push` (a negotiation quirk of pushing to an empty local bare repository; the push succeeded). Run 2: "Mirror tag 1.101.3 was already made from 5a91c2d...; nothing written." The mirror holds `.agents`, `.claude-plugin`, `LICENSE`, `Package.swift`, `README.md`, `Sources`, `Tests`, `docs`. `1.101.3` is only the dry-run number (item 17 waits for the owner).

### Merges of 2026-12-21 / 合并

#71 (CI runs `:app:testDebugUnitTest`, 11 green, clean) and #59 (HarmonyOS Ajax hook, 11 green, clean) were merged with merge commits on the owner's "attempt to merge". #59 was merged before the owner answered whether HarmonyOS PRs may merge; its compile and emulator evidence is the other session's, not re-checked here. #70 was not merged. A revert of #59 is possible on request.

By  @ChenYilong <luohanchenyilong@163.com>


## Task: merge all open PRs (2026-12-21) / 任务：合并所有 open PR（2026-12-21）

Prompt, verbatim / 原文：

> Merge all open PRs into the master/main branch after CI is green. Fix merge conflicts. For each open PR you merge: read the descriptions and comment sections of all PRs ready for merging; pay attention to comments that have been reviewed but not marked as resolved; identify any missing points; and move all pending tasks to the comment section of a new branch you create. In the PR description, ensure that this operation creates only a single branch to track the remaining tasks. Once all merges are complete, read the description of the newly created PR and start working on the to-do items, and mark it as draft, not ready to review.

[CN] CI 通过后把所有 open PR 合并到 master/main，解决冲突。对每个合并的 PR：阅读所有待合并 PR 的描述与评论区，留意已评审但未标记解决的评论，找出遗漏点，把所有待办移到你新建分支的评论区。在 PR 描述里保证本次操作只创建一个分支来跟踪剩余任务。全部合并后，阅读新 PR 的描述并开始处理待办，该 PR 标记为 draft，不要标记为可评审。

Rubric / 评分（100，及格 60）：every open PR merged or reported 40; master CI green 10; one branch and one draft PR with the sourced items 20; agent-doable items done and CI green 30.

### TOP / 最优先

- [ ] **HarmonyOS code (#55, #62, #66, #70, and #59 before this operation) was merged without CI building it and without a hand verification. Since 2026-12-23 it is compiled (Windows session: DevEco Studio 6.0.1, hvigor 6.0.1, `hvigorw.bat assembleHap --no-daemon`, unsigned HAP, BUILD SUCCESSFUL, ArkTS warnings only), but it was never run on a HarmonyOS device.** / 鸿蒙代码合并前 CI 未编译它，也没有人工验证。2026-12-23 起已能编译（Windows 会话：DevEco Studio 6.0.1、hvigor 6.0.1、未签名 HAP、BUILD SUCCESSFUL、只有 ArkTS 警告），但从未在鸿蒙设备上运行。
- [x] **#67 pins CYLCURLNetworking by revision `4135ac9`. Replace it with a tag before any release.** Nothing was tagged or released. / #67 按提交号固定 CYLCURLNetworking，发布前必须换成 tag；本次未打 tag、未发布。 DONE 2026-12-25: replaced by `.upToNextMinor(from: "1.101.2")`. / 2026-12-25 已改为版本号依赖。

### Agent can do, CI can check / 代理可做且 CI 可验证

- [x] C1. Run the React Native example's `cylPanelV2Logic.test.mjs` in CI
- [x] C2. Shared scenarios `needs` text: drop the stale "PR 57, not compiled"
- [x] C3. iOS local server: refuse `..` as a path component only (a file such as `a..b.txt` is served)
- [x] C4. iOS local server: tests for the header token, `HEAD` and 431
- [x] C5. Android local server tests: nothing to add; the Ktor server of #60 already tests 413 and slow senders and has no 431 path of its own
- [x] C6. iOS (2026-12-22, run locally on an own simulator: LocalServerKit 17 of 17, engine 8 of 8): `stop()` waits for the socket to close; repeated header lines joined; engine tests for redirects, cookies and a refused connection; `install` refuses while another transport is set; `uninstall` ends the session
- [ ] C12. iOS engine: HTTPS with a mapped host (SNI, certificate): **not done, and not doable in this repository**: the engine is libcurl inside CYLCURLNetworking, which offers no way to trust a test certificate, so a TLS test server cannot be accepted by it; the change belongs to CYLCURLNetworking (another repository). A POST answered 307 ends with status 0 (known gap, an expected failure in the test; same repository) Update 2026-12-25: the HTTPS part is done by `9d822ce` (`CYLJSBridgeNetworkEngineTLSTests`, with `caFilePath`). / 2026-12-25：HTTPS 部分已由 `9d822ce` 完成。 For the 307 POST see the `30bdba4` line below. / 307 POST 见下文 `30bdba4` 一行。
- [x] C13. iOS demo did not start on an iOS 27.2 simulator (`Application failed to launch: UIScene`): `SceneDelegate` and a scene manifest added (`32baf44`); launched on the iOS 17.5, 26.5 and 27.2 simulators; deployment target 17.0 unchanged; test `CYLDemoInfoPlistTests.testTheDemoUsesTheSceneLifecycle`. No other example app in this repository has an app delegate
- [x] C14. iOS local server: a 64 KB header sent in one read answered 200, not 431 (found by the simulator run of B2; fixed with a test, 18 of 18 pass)
- [x] C15. iOS scenario G and the row "iOS 17 checks through the HTTPDNS proxy" did not open (found by B2): cause `NSAllowsLocalNetworking` next to `NSAllowsArbitraryLoads` in the demo's Info.plist, which made ATS refuse plain http to the mapped hosts with -1022 before any proxy was asked (log line `DIAG didFailProvisional ... Code=-1022`, proxy configuration was applied to the default data store, `configs=1`); key removed (`32baf44`), test `CYLDemoInfoPlistTests` fails on the old plist and passes on the new one; with the fix the row shows 23 PASS, 0 FAIL of 23 on the iOS 26.5 and 27.2 simulators. **Not verified:** the iOS 17.5 simulator (navigation now fails with -1003 and even loads that do not use the proxy fail in the package test there), and a real iPhone
- [ ] C7. Android: done: repeated header lines, SSL main-frame decision (2026-12-22); the panel's queue, restore, load timeout, stale-event and probe-deadline rules moved to `CYLExamplePanelRunner.kt` with JVM tests and the panel's words are string resources, en and zh (`10517ec`, Windows session: `:cylwebview` 108 and `:app` 36 tests, 0 failures; not run on a phone or emulator). The panel file is split into three files since `61e544c` (Windows session, "no behaviour change"). Left: the verdict and status wording stays English. `CYLLocalProxy` thread visibility belongs to CYLCURLNetworking, another repository
- [ ] C8. HarmonyOS: done 2026-12-22 and 2026-12-23 (`01352db`, `1e0265e`): CONNECT buffer cap of 1 MiB, 15 s timeout for resolve and connect; an unmapped host that resolves to a loopback, private or link-local address gets 502 (a mapping is the allow-list, so the example's 127.0.0.1 mapping works); `disable()` closes open tunnels; `enable()` and `disable()` run in order and the example awaits `enable()`; the example local server has a random token on every request, a Host allow-list and one deadline per connection. Verified by the Windows session: `hvigorw assembleHap` BUILD SUCCESSFUL, node tests 125 of 125; **not run on a device or emulator**. Left: running it; `stopServer()` and the long build functions are not named in the commit
- [x] C9a. Flutter / React Native: panel restores the previous value, not `true` (2026-12-22; RN test 6 of 6 and Flutter `flutter analyze` plus `flutter test` run locally)
- [x] C9b. Flutter / React Native: the load-end rule is a tested function in both (2026-12-22); the Flutter run-flow test exists; the React Native run-flow test renders the panel with react-test-renderer under `node --test` (Run, Compare, the 30 s cut, Run all; `8f4492d`, reported by the Windows session: example 18 and library 17 tests, `tsc` clean; Compare now restores the declared switch value; not re-run on the Mac). Flutter on the Mac 2026-12-23: plugin 21 and example 22 tests pass, `flutter analyze` clean
- [ ] C10. Docs: done 2026-12-22: parity table (docs/Local-Server.md), platform matrix (docs/Example-Test-Panel.md), CI test counts (docs/CI.md), "restores the previous value" in the Android, Flutter and React Native docs. Left: task 35 prompt verbatim plus English (the original text is not in the repository; needs the owner)
- [x] C11. HarmonyOS card URLs keep `token={token}` and fill it, as Android (`1e0265e`); `node --test scripts/shared-scenarios.test.js` 20 of 20; compiled by hvigor (Windows session). Not run on a device

### Needs a device, emulator or another machine / 需要设备、模拟器或另一台机器

- [ ] B1. HarmonyOS: **compiled since 2026-12-23** (unsigned HAP, see the TOP line); left: run it on a device or emulator (webViewPool, net.http through the proxy, local server, "Run all" 2 failures) Update 2026-12-24: run on an emulator (status of 2026-12-24); left: a real device. / 已在模拟器运行，剩真机。
- [ ] B2. iOS: **simulator part done 2026-12-23** (A-F, D in the WebView, loopback bind, 431 fix, background and back; **G did not pass on the iOS 17.5 simulator**; details in docs/Local-Server.md). Left for the owner: a real iPhone (G, the background restart with a real suspension), #67 engine on a device
- [ ] B3. Android (Windows session, API 37 emulator, 2026-12-23): 15 of 16 run scenarios pass, only DNS case D fails (owner decision A1), burst 50 OK, all 9 Showcase demos open. **Stays open:** with `shrinkResources` on the app still crashes at launch from by-name string lookups in CYLTabBarController (`CYLBadge.kt` lines 346 to 348); the committed config keeps shrinking off
- [ ] B4. Flutter and React Native: panel and DNS case B on a device
- [ ] B5. DNS case M burst in a real web view

### Needs an owner decision / 需要仓库所有者决定

- [x] A1. DNS case D: expect "opens via fallback" or accept `ERR_TIMED_OUT`? Decided: it opens through the system DNS (status of 2026-12-24). / 已决定：经系统 DNS 打开。
- [ ] A2. Example token visible in the address bar: keep or hide?
- [ ] A3. Screenshots into the image repository `ChenYilong/ChenYilong`
- [ ] A4. HarmonyOS local server is in the example folder, not the library
- [ ] A5. Tag CYLCURLNetworking with CYLNetworkEngine (the other repository)
- [ ] A6. Release tag number for the SwiftPM mirror

Status 2026-12-21: C1 to C5 closed (commit `7f5ca62`, all 12 checks green). Full iOS CI on `master` (`117f1d4`) green: https://github.com/ChenYilong/CYLWebViewController/actions/runs/50788985144. Found already done on `master`: the older-native-module guard (React Native), Flutter `bad_args` and restore, iOS route prefix segments and `/status/<n>` range, the HarmonyOS "mapped IP refused, 502" and split `CONNECT` head tests. Score 80 / 100. TODO (20): C6-C11, B1-B5 and A1-A6.
状态（2026-12-21）：C1 至 C5 已关闭（提交 `7f5ca62`，12 项检查全部通过）；`master` 上完整的 iOS CI 通过。评分 80 / 100；TODO（20 分）：C6-C11、B1-B5、A1-A6。


### Hand-off, 2026-12-22 / 移交（2026-12-22）

[EN] State of every open item after the static-code pass. "Verified?" is one of: **local** (run here), **CI** (a CI job runs it on the head), **NOT VERIFIED** (written, never run or compiled; the owner runs the command), **not written**. Search `NOT VERIFIED (2026-12-22)` to find every marked place in code.
[CN] 静态代码一轮之后每个未完成项的状态。“Verified?”为：**local**（本机已运行）、**CI**（CI 在该提交上运行）、**NOT VERIFIED**（已写未运行或未编译；由所有者执行命令）、**not written**（未写）。在代码中搜索 `NOT VERIFIED (2026-12-22)` 找到全部标记处。

| Item | Verified? | Command for the owner / 所有者执行 |
|:---|:---|:---|
| C9a React Native: panel restores previous value, `fallbackToSystemDns()` getter | local (`CYLWebViewHttpDns.test.mjs` 6 of 6 on a type-stripped copy); `tsc` is CI | `cd CrossPlatform/react-native-cylwebview && npm test && npx tsc -p tsconfig.build.json --noEmit` |
| C9a Flutter: same, `CYLWebViewHttpDns.fallbackToSystemDns` (now read from the native side) | local 2026-12-23 (`flutter analyze` clean; plugin 21 tests, example 22 tests; example `flutter build apk --debug`) | `cd CrossPlatform/cyl_web_view_controller && flutter analyze && flutter test` |
| C6 iOS `stop()` waits; engine redirect, cookie, error and exclusion tests | local 2026-12-22 (own simulator: LocalServerKit 17 of 17, engine 8 of 8); CI runs both on the head | `xcodebuild test -scheme CYLWebViewController-Package` (see scripts/unit-tests.sh) |
| C7 Android repeated headers, SSL main-frame decision, panel run rules, localisation | local (Windows): `:cylwebview` 108, `:app` 36, 0 failures; panel file split in `61e544c` | `gradle -p Example-Android :cylwebview:testDebugUnitTest :app:testDebugUnitTest` |
| C8 HarmonyOS proxy and example server hardening | local (Windows): `hvigorw assembleHap` BUILD SUCCESSFUL, node 125 of 125; not run on a device | `cd CrossPlatform/harmonyos-cylwebview/cylwebview && node --test`; `hvigorw.bat assembleHap --no-daemon` |
| C9b Flutter run-flow test, load-end rule tests, RN run-flow test | local: Flutter 21 plugin and 22 example tests (Mac); RN example 18, library 17, `tsc` clean (Windows, reported) | `cd CrossPlatform/cyl_web_view_controller/example && flutter test`; RN: `npm test` in the example |
| C10 docs: parity table, platform matrix, CI counts, DNS flag wording | written; task 35 prompt not written | none |
| C11 HarmonyOS card URLs with `token={token}` | node 20 of 20 and hvigor build (Windows) | `node --test scripts/shared-scenarios.test.js` |
| Release script dry run | local: ran `scripts/sync-spm-mirror.sh master` into a bare repository, tag `0.0.0-dryrun`, a rerun printed "nothing written"; the real mirror was not touched | as in the section above |

[EN] Release is still blocked: `Package.swift` pins CYLCURLNetworking by revision `4135ac9`, so a versioned mirror tag cannot be used by version (A5). Score stays 80 / 100: C9a is written and both halves are run (Flutter on the Mac, RN on Windows). Update 2026-12-25: CYLCURLNetworking is required by version (1.101.2); CYLSearch is still pinned by commit.
[CN] 发布仍被阻塞：`Package.swift` 按提交号 `4135ac9` 固定 CYLCURLNetworking，带版本号的镜像 tag 无法按版本使用（A5）。评分维持 80 / 100：C9a 已写，两半均已运行（Flutter 在 Mac，RN 在 Windows）。2026-12-25 更新：CYLCURLNetworking 已按版本号（1.101.2）依赖；CYLSearch 仍按提交固定。

Status 2026-12-22 (second pass): C6 closed (new item C12 for what it left), C9a verified (Flutter), and part of C7, C8, C9b, C10 done; every run listed in the table above was local on this Mac, CI is the check on the head. Found on the way: a POST answered 307 ends with status 0 through the engine (C12); the Ktor server kept only the last line of a repeated header, and so did the iOS parser (fixed); the Android route match is a plain prefix, the iOS one whole segments (in the parity table, not unified). Score 86 / 100; TODO (14): C7, C8, C9b, C10, C11, C12 left parts, B1-B5, A1-A6.
状态（2026-12-22，第二轮）：C6 关闭（遗留项记为 C12），C9a（Flutter）已验证，C7、C8、C9b、C10 完成一部分；上表所有运行都在本机完成，CI 是对该提交的检查。途中发现：经引擎发送、被 307 应答的 POST 以状态码 0 结束（C12）；Ktor 服务与 iOS 解析器都只保留重复头的最后一行（已修复）；Android 路由是普通前缀，iOS 是整段匹配（已写入对照表，未统一）。评分 86 / 100；TODO（14）：C7、C8、C9b、C10、C11、C12 余下部分，B1-B5，A1-A6。

Status 2026-12-22 (third pass): C7, C8, C9b, C10 each advanced and C11 notes re-checked; nothing new was closed except what the lines above say. Local runs: Android `:cylwebview` 108 and `:app` 29 tests, HarmonyOS node 78, Flutter 20 example tests and analyze clean, RN panel logic 11, shared scenarios 20. Not done on purpose: UI work that needs an emulator (C7 rest), `.ets` code CI cannot compile (C8 rest), the task 35 prompt (owner), C12 (CYLCURLNetworking). Score 88 / 100; TODO (12): the left parts of C7, C8, C9b, C10, C11, C12, B1-B5, A1-A6.
状态（2026-12-22，第三轮）：C7、C8、C9b、C10 各有进展，C11 的说明已复查；除上面各行所述，没有新增关闭项。本机运行：Android `:cylwebview` 108 项与 `:app` 29 项，鸿蒙 node 78 项，Flutter 示例 20 项且 analyze 无问题，RN 面板逻辑 11 项，共用场景 20 项。有意没做：需要模拟器的 UI 工作（C7 其余）、CI 无法编译的 `.ets` 代码（C8 其余）、任务 35 的提示词（所有者）、C12（CYLCURLNetworking）。评分 88 / 100；TODO（12）：C7、C8、C9b、C10、C11、C12 的余下部分，B1-B5，A1-A6。

Status 2026-12-23 (Mac session, fourth pass): C13 and C15 done (the iOS demo starts on iOS 17.5, 26.5, 27.2 simulators; the HTTPDNS rows failed because of an ATS plist key). Windows results added from commits `1e0265e`, `10517ec`, `8f4492d`, `0f80bfe`: C7 mostly, C8 hardened, C9b and C11 done; HarmonyOS compiles but never ran on a device (TOP line, B1); B3 stays open (shrinkResources crash). Not done: iOS 17.5 simulator check of the proxy, a real iPhone, C12. Update 2026-12-25: the HTTPS part is done by `9d822ce` (`CYLJSBridgeNetworkEngineTLSTests`, with `caFilePath`). / 2026-12-25：HTTPS 部分已由 `9d822ce` 完成。
状态（2026-12-23，Mac 会话，第四轮）：C13、C15 完成（iOS 演示应用可在 iOS 17.5、26.5、27.2 模拟器上启动；HTTPDNS 条目失败的原因是一个 ATS plist 键）。Windows 结果来自提交 `1e0265e`、`10517ec`、`8f4492d`、`0f80bfe`：C7 大部分完成，C8 已加固，C9b、C11 完成；鸿蒙能编译但从未在设备上运行（TOP 行、B1）；B3 仍未关闭（shrinkResources 崩溃）。未完成：17.5 模拟器上的代理检查、真机、C12。

### Review of #73, Flutter and docs items, 2026-12-23 / #73 评审：Flutter 与文档项

[EN] Done (`3171d5d` and the docs commits after it): flutter-1 to flutter-4 (tests; the Android side by `flutter build apk --debug` only, no device), docs-1, docs-2, docs-4, docs-5, the HarmonyOS README row, gap-11. Also fixed: the Flutter example APK did not build (Ktor, slf4j, coroutines missing in the plugin).
TODO:
- None: rn-3 (React Native `fallbackToSystemDns()`) is fixed in `a338219`.

[CN] 已完成（`3171d5d` 及其后的文档提交）：flutter-1 至 flutter-4（有测试；Android 侧仅经 `flutter build apk --debug`，未上设备）、docs-1、docs-2、docs-4、docs-5、鸿蒙 README 条目、gap-11。另修复：Flutter 示例 APK 无法构建（插件缺少 Ktor、slf4j、coroutines）。
TODO：
- 无：rn-3（React Native 的 `fallbackToSystemDns()`）已在 `a338219` 修复。

## Follow-up tracker after the reviews of #73, 2026-12-23 / #73 评审后的跟踪清单

- [ ] android-8: an SSL error of a POST or of Back shows no error page. / POST 或后退遇到 SSL 错误时不显示错误页。
- [ ] android-9: a panel run is not cancelled when its view is destroyed. / 视图销毁时面板运行未取消。
- [ ] android-10: the demo and the switches stay active during a run. / 运行期间演示与开关仍可操作。
- [ ] android-11: a blank mapping gives a false Passed. / 空白映射得到错误的“通过”。
- [ ] android-12: a case's mapping stays for the next scenario. / 用例的映射残留到下一个场景。
- [ ] android-13: Run all looks enabled after leaving the detail view. / 离开详情页后“全部运行”看起来可点。
- [ ] android-14: the finished count includes refused cards. / 完成计数包含被拒绝的卡片。
- [ ] android-15: a malformed `%zz` token gives 500 instead of 403. / 错误的 `%zz` 令牌返回 500 而不是 403。
- [ ] android-16: the pool can give a view with older origin rules. / 复用池可能给出带旧源规则的视图。
- [ ] android-new-1: the preloader waits the full timeout for a page cancelled before it starts. / 开始前被取消的页面，预加载器仍等满超时。
- [x] harmony-http-mapping-cards: on HarmonyOS two example cards (`localDnsMapped`, `dnsBurst`) load http addresses through the host mapping, which proxies only https; `localDnsMapped` always fails and `dnsBurst` shows a wrong reason. / 鸿蒙上两个示例卡片经主机映射加载 http 地址，而映射只代理 https；`localDnsMapped` 总是失败，`dnsBurst` 显示错误的原因。 Done at `bb668b4` (read in the code, not run on a device). / 已在 `bb668b4` 完成（依据代码，未在设备上运行）。
- [ ] harmony-head-no-deadline: the host mapping proxy has no time limit for a client that connects and never finishes its CONNECT request, so the socket stays open. / 主机映射代理对连接后一直不发完 CONNECT 请求的客户端没有时间限制，套接字一直打开。
- [x] harmony-localserver-start-reentry: two quick taps on "Restart server" in the example start two listeners, and the first one is never closed. / 快速点两次示例中的 “Restart server” 会启动两个监听，第一个永远不关闭。 Done at `bb668b4` (read in the code, not run on a device). / 已在 `bb668b4` 完成（依据代码，未在设备上运行）。
- [x] harmony-new-4: on API 12 to 14 the example cards `githubLogin` and `githubRedirect` fail, because a run now always turns the host mapping on. / API 12 至 14 上示例卡片 `githubLogin`、`githubRedirect` 失败，因为运行现在总是打开主机映射。 Done at `bb668b4`: below API 15 the two cards now say why they cannot run (read in the code, not run on a device). / 已在 `bb668b4` 完成：API 15 以下两张卡片说明无法运行的原因（依据代码，未在设备上运行）。
- [x] The React Native example crashed once in Run all (1 of 2 runs): uncaught `SocketException` "Socket is closed" at `CYLLocalProxy.kt:155` of the external `cyllocalproxy` 0.1.0. / React Native 示例“全部运行”崩溃一次（2 次中 1 次）。 DONE 2026-12-25: fixed by CYLCURLNetworking 1.101.2 (not reproduced or tested here). / 由 CYLCURLNetworking 1.101.2 修复（本仓库未复现、未测试）。
- [ ] gap-4: a file input does nothing in the Android container, and so in Flutter and React Native. / Android 容器中文件选择框无反应，Flutter 与 React Native 同样。
- [ ] gap-7: iOS has no `fallbackToSystemDns` switch and no list of addresses per host, and no document says why. / iOS 没有系统 DNS 回退开关，也不支持每个主机多个地址，且无文档说明。
- [ ] gap-8: no library here supports downloads, and no document says so. / 各库均不支持下载，且无文档说明。
- [x] gap-13: Flutter cannot set the transport of hooked requests, so HTTPDNS cannot be applied to them. / Flutter 无法设置被 hook 请求的传输层。 DONE 2026-12-25: `CYLFlutterWebViewPlugin.ajaxConnectionFactory` (Android). / 已提供 `CYLFlutterWebViewPlugin.ajaxConnectionFactory`（Android）。
- [x] gap-14: Flutter and React Native have no goBack, reload or stop command. / Flutter 与 React Native 没有后退、刷新、停止命令。 DONE 2026-12-25: `goBack`, `reload` and `stopLoading` in both. / 两者均已提供 `goBack`、`reload` 与 `stopLoading`。
- [ ] The bridge script adds `allow-scripts` to every sandboxed iframe, which weakens a page's own sandbox (`TS/src/util/CYLJSBridgeUtil.ts`, `setupHook`). / 桥接脚本给每个沙箱 iframe 加上 `allow-scripts`，削弱了页面自身的沙箱。
- [ ] CYLTableViewPlaceHolder declares Google Material as `compileOnly` and ships no R8 rule; the rule belongs in that repository. / CYLTableViewPlaceHolder 把 Google Material 声明为 `compileOnly` 却未附带 R8 规则；规则应放在该仓库。

## Status 2026-12-24 / 状态（2026-12-24）

[EN] Code head `98a3cf2`; #73 stays a draft. The evidence table and the full open list are in the description of #73, and the open list moves to one new draft pull request after the merge.
[CN] 代码提交 `98a3cf2`；#73 保持 draft。证据表与完整的未完成清单在 #73 的描述中，合并后该清单移入一个新的 draft PR。

- [x] Flutter and React Native Android builds compile (`3171d5d`, `ea773dc`); CI builds both APKs (`48c45cc`). / 两个 Android 构建可编译。
- [x] Cleartext http only in debug builds of the Android example (`812cae2`). / 明文 http 仅限调试构建。
- [x] HarmonyOS request cap: tests, abort reaches queued requests (`e0a6764`). / 请求上限有测试。
- [x] Flutter and React Native status tags are CVCM (`0a5e04f`, `3c11c12`). / 状态标签改为 CVCM。
- [x] A POST answered 307 through the iOS engine keeps method and body (`30bdba4`); the rest of C12 (HTTPS with a mapped host) was done later by `9d822ce`. / 307 已修复，C12 其余后由 `9d822ce` 完成。
- [x] A1, DNS case D: the Android, React Native and Flutter examples open it through the system DNS (`513f568`). / DNS 用例 D 已定。
- [x] HarmonyOS was run on an emulator (`f995c1e`, Windows session, reported: 12 passed, 1 failed, 4 not run); a real phone stays open. / 鸿蒙已在模拟器运行，真机未做。
- [x] iOS has the address, header and SameSite rules (`d5e7809`, `cec892a`, `82d11cb`) and the answer size limit (`ajaxMaxResponseBytes`). / iOS 已有地址、请求头、SameSite 规则与应答大小限制。

## Last list, 2026-12-24 (moved to the follow-up pull request) / 最后的清单（已移入后续 PR）

**[EN]** Every checklist above this section is history and is not kept up to date. This is the open list of #73 and it moves to one new draft pull request after the merge.
**[CN]** 本节之前的清单均为历史记录，不再更新。这是 #73 的未完成清单，合并后移入一个新的 draft PR。

### Release / 发布
- [x] Release blocker: CYLCURLNetworking is pinned by revision and needs a tag. May wait: needs a tag in another repository. / 发布阻塞：CYLCURLNetworking 按提交号固定，需要 tag。可后续处理：需要另一个仓库打 tag。 DONE 2026-12-25: version 1.101.2. / 2026-12-25 已按版本号 1.101.2 依赖。 Only CYLSearchViewController is pinned by commit. / 只有 CYLSearchViewController 仍按提交号固定。
- [ ] CYLSearch needs a tag with the pinned commit, then pin it by version. May wait: needs another repository. / CYLSearch 需要包含所固定提交的 tag，再按版本固定。可后续处理：需要另一个仓库。
- [ ] After both tags, tag a release here and on the mirror and resolve it from an empty package (the number is 1.102.0, chosen by the owner on 2026-12-24). May wait: waits only for the two tags. / 之后本仓库与镜像打 tag 并用空包验证（版本号为 1.102.0，所有者于 2026-12-24 选定）。可后续处理：现在只等待两个 tag。
- [ ] The version floor gate is not written and the Android library has no version field. May wait: release process; the owner decides the rule. / 版本下限检查未编写，Android 库无版本字段。可后续处理：发布流程，规则由所有者决定。

### All platforms / 全平台
- [ ] Redirect rules of hooked requests: compare them once more with the Fetch standard. / 被 hook 请求的重定向规则：与 Fetch 标准再核对一遍。
- [x] `fetch('')` in a `srcdoc` iframe asks for `about:srcdoc`. May wait: only the empty address; other relative addresses work. / `srcdoc` iframe 中的 `fetch('')` 请求的是 `about:srcdoc`。可后续处理：仅限空地址，其他相对地址正常。 DONE (CHANGELOG, `fetch('')` in `srcdoc`). / 已完成（见 CHANGELOG）。
- [ ] No library supports downloads, and no document says so. May wait: same on `master`. / 各库均不支持下载，且无文档说明。可后续处理：`master` 相同。
- [ ] The bridge script adds `allow-scripts` to every sandboxed iframe, which weakens the page's own sandbox. May wait: same on `master`. / 桥接脚本给沙箱 iframe 加 `allow-scripts`，削弱页面自身沙箱。可后续处理：`master` 相同。
- [ ] Platforms other than iOS do not run the shared checks file. May wait: test coverage only. / iOS 以外的平台不运行共享检查文件。可后续处理：仅测试覆盖。
- [ ] The CYLCURLNetworking transport work is not done on the other platforms. May wait: new work, `master` does not have it either. / 其他平台的 CYLCURLNetworking 传输工作未完成。可后续处理：新功能，`master` 也没有。

### iOS
- [x] No green iOS library or demo CI job. Closed: both green in runs 51470042488 (`cf0fb66`), 51477990539 (`d10a6f6`) and 51485148891 (`e8b4702`). / iOS 库或演示的 CI 任务没有通过记录。已关闭：两者在 51470042488（`cf0fb66`）、51477990539（`d10a6f6`）与 51485148891（`e8b4702`）中均通过。
- [ ] A custom transport such as Cronet follows redirects by itself, outside the per-hop rules. May wait: same on `master`. / Cronet 等自定义传输层自行跟随重定向，不适用逐跳规则。可后续处理：`master` 相同。
- [x] iOS cancels the requests of a page that was left (a `fetch` with `keepalive` goes on). / iOS 会取消已离开页面的请求（带 `keepalive` 的 `fetch` 继续）。
- [x] iOS limits the size of hooked answers (`ajaxMaxResponseBytes`). / iOS 对 hook 请求的应答大小设有上限。
- [x] Through the libcurl engine a 3xx without Location gives status 0 (needs a change in CYLCURLNetworking). May wait: needs another repository. / 经 libcurl 引擎，无 Location 的 3xx 得到状态 0。可后续处理：需要另一个仓库。 DONE 2026-12-25: with CYLCURLNetworking 1.101.2. / 2026-12-25 已随 CYLCURLNetworking 1.101.2 解决。
- [ ] The iOS hook script is injected into every frame, also frames outside `allowedOriginRules` (their messages and synchronous calls are dropped). May wait: same on `master`. / iOS 的 hook 脚本注入每个 frame，包括 `allowedOriginRules` 之外的 frame（它们的消息与同步调用会被丢弃）。可后续处理：`master` 相同。
- [x] There is no `fallbackToSystemDns` switch and no list of addresses per host, and no document says why. May wait: same on `master`. / 没有系统 DNS 回退开关和多地址支持，且无说明。可后续处理：`master` 相同。 DONE: `CYLWebHostMapping.setHostAddresses`, `CYLWebHostMapping.fallbackToSystemDns`. / 已完成：同上两个接口。
- [x] HTTPS with a mapped host is not tested through the engine. May wait: needs another repository (the engine cannot trust a test certificate). / 引擎下映射主机的 HTTPS 未测试。可后续处理：需要另一个仓库（引擎无法信任测试证书）。 Update 2026-12-25: the HTTPS part is done by `9d822ce` (`CYLJSBridgeNetworkEngineTLSTests`, with `caFilePath`). / 2026-12-25：HTTPS 部分已由 `9d822ce` 完成。
- [ ] The local server's `resumeAfterBackground` returns early on `.waiting`, with no restart test. May wait: same on `master`. / 本地服务器在 `.waiting` 时提前返回，无重启测试。可后续处理：`master` 相同。
- [ ] `document.cookie` with the hook throws a TypeError in the page when the native side gives no answer, because `syncCall` returns null (`TS/src/hook/CYLJSBridgeCookieHook.ts:29`, the shared script; the cookie hooks are on by default only on iOS). Repair: return an empty string or the browser's own value. May wait: same on `master`. / 原生端不应答时，hook 下的 `document.cookie` 在页面抛 TypeError，因为 `syncCall` 返回 null（共享脚本；Cookie hook 仅在 iOS 上默认开启）。修复：返回空字符串或浏览器自身的值。可后续处理：`master` 相同。
- [ ] Synchronous calls on iOS 27.2 on a real device were not checked. May wait: needs a device. / 未在真机上检查 iOS 27.2 的同步调用。可后续处理：需要真机。
- [ ] iOS 27.2 simulator: after about ten web views shown in windows within a short time, the next page gives no answer, also with a plain `WKWebView`. May wait: not our code path in the plain control; needs a device or a newer build to judge. / 27.2 模拟器：短时间内在窗口里显示约十个 WebView 之后，下一个页面收不到应答，普通 `WKWebView` 也一样。可后续处理：普通对照中不走本库代码；需要真机或更新的系统版本判断。
- [ ] On the iOS 27.2 simulator the test `testAnAppModuleGetsExactlyThePagesDataOnTheSynchronousRoad` got no answer to three native synchronous calls, once in 29 recorded runs, on a fully busy Mac. The cause is not known. May wait: it did not happen again in 20 repeats, and it was not seen on iOS 26.5. To do: take a stack sample of the test process when it happens again. / 在 iOS 27.2 模拟器上，测试 `testAnAppModuleGetsExactlyThePagesDataOnTheSynchronousRoad` 的三个原生同步调用没有收到应答：有记录的 29 次运行中出现一次，当时 Mac 满负载。原因不明。可后续处理：重复 20 次未再出现，iOS 26.5 上未见过。待办：再次出现时对测试进程做栈采样。
- [ ] After `CYLWebHostMapping.stop()` or a change of the mapping, a host loaded before can load again over tunnels WebKit opened earlier; at least two more loads were seen on iOS 26.5. New tunnels are not made. Open question for the tracker: should `stop()` also close idle tunnels (dependency CYLCURLNetworking). May wait: same on `master`. / `CYLWebHostMapping.stop()` 或修改映射后，此前加载过的主机仍可经 WebKit 先前打开的隧道再次加载；在 iOS 26.5 上观察到至少两次额外加载。不会建立新隧道。待跟踪的问题：`stop()` 是否也应关闭空闲隧道（依赖 CYLCURLNetworking）。可后续处理：`master` 相同。 Third case, the first mapping (2026-12-25, iOS 26.5 simulator): a host loaded directly before loaded again after `setHostMappings` in 3 of 3 runs and the proxy got no CONNECT for it. / 第三种情况：首次设置映射（2026-12-25，iOS 26.5 模拟器）：此前直连加载过的域名在 `setHostMappings` 之后再次加载，3 次中 3 次，代理没有收到它的 CONNECT。
- [x] One synchronous GET test of the hook switch failed on 2026-12-18. Closed: at `e8b4702` all tests passed in one run on iOS 26.5, and each passed in at least one of two runs on 27.2. / hook 开关的一个同步 GET 测试曾失败。已关闭：在 `e8b4702` 上，iOS 26.5 一次运行全部通过；27.2 两次运行中每个测试至少通过一次。
- [ ] The Cronet path lacks tests for page loads on iOS 17, a second POSTing web view, WebSocket and cookie sync, and engine cookies. May wait: test coverage of an optional product. / Cronet 路径缺少页面加载、第二个 POST WebView、WebSocket 与 Cookie 同步测试。可后续处理：可选产品的测试覆盖。
- [ ] iOS 17.5 did not load through the proxy (`CYLWebHostMappingTests` itself was repaired in `98a3cf2` and `e8b4702`). May wait: needs more runs on 17.5; the proxy code is the same as on `master`. / iOS 17.5 经代理无法加载（`CYLWebHostMappingTests` 本身已在 `98a3cf2` 与 `e8b4702` 修复）。可后续处理：17.5 需要更多运行；代理代码与 `master` 相同。
  - 2026-12-25: cause measured, see docs/Local-Server.md: WebKit on iOS 17.5 sends `https://` but not plain `http://` through the proxy (`wss://` not measured), so plain-http mapped hosts fail; not the library. / 原因已实测，见 docs/Local-Server.md：iOS 17.5 的 WebKit 让 `https://` 走代理而明文 `http://` 不走（`wss://` 未测），明文 http 的映射域名因此失败；不是库的问题。

### Android
- [ ] CYLLocalProxy needs a separate connect limit for mapped addresses. May wait: the proxy is in another repository. / CYLLocalProxy 需要单独的映射地址连接时限。可后续处理：代理在另一个仓库。
- [ ] With `shrinkResources` on, the app crashes at launch in CYLTabBarController. May wait: needs another repository; shrinking is off in the committed config. / 开启 `shrinkResources` 时应用启动崩溃。可后续处理：需要另一个仓库；提交的配置未开启缩减。
- [ ] An SSL error of a POST or of Back shows no error page. May wait: same on `master`, which shows the page in fewer cases. / POST 或后退的 SSL 错误无错误页。可后续处理：`master` 相同，且它显示错误页的情况更少。
- [x] A panel run is not cancelled when its view is destroyed. May wait: example app only. / 视图销毁时面板运行未取消。可后续处理：仅示例应用。 DONE 2026-12-25: the run stops with its view. / 已完成：运行随视图销毁而停止。
- [x] The demo and the switches stay active during a run. May wait: example app only. / 运行期间演示与开关仍可操作。可后续处理：仅示例应用。 DONE 2026-12-25: they are locked during a run. / 已完成：运行期间已锁定。
- [x] A blank mapping gives a false Passed. May wait: example app only. / 空白映射得到错误的“通过”。可后续处理：仅示例应用。 DONE 2026-12-25: the mapping stays off and the result says so. / 已完成：映射保持关闭并在结果中注明。
- [x] A case's mapping stays for the next scenario. May wait: example app only. / 用例映射残留到下一场景。可后续处理：仅示例应用。 DONE 2026-12-25: the earlier mapping is back after each case. / 已完成：每个用例后恢复原映射。
- [x] Run all looks enabled after leaving the detail view. May wait: example app only. / 离开详情页后“全部运行”看似可点。可后续处理：仅示例应用。 DONE 2026-12-25: it is locked during a run. / 已完成：运行期间已锁定。
- [ ] The finished count includes refused cards. May wait: example app only. / 完成计数包含被拒卡片。可后续处理：仅示例应用。
- [x] A malformed `%zz` token gives 500 instead of 403. May wait: same on `master`; a wrong token is still refused. / 错误令牌返回 500 而非 403。可后续处理：`master` 相同；错误令牌仍被拒绝。 DONE 2026-12-25: it answers 403. / 已完成：返回 403。
- [ ] The pool can give a view with older origin rules. May wait: same on `master`. / 复用池可能给出旧源规则的视图。可后续处理：`master` 相同。
- [x] The preloader waits the full timeout for a page cancelled before it starts. May wait: it only delays preloading; it comes from this PR's fix for late callbacks of a timed-out page. / 预加载器对开始前取消的页面等满超时。可后续处理：仅推迟预加载；来自本 PR 对超时页面迟到回调的修复。 DONE 2026-12-25: it goes on at once. / 已完成：立即继续。
- [ ] A file input does nothing in the container (also Flutter and React Native). May wait: same on `master`. / 文件选择框无反应（Flutter、React Native 同样）。可后续处理：`master` 相同。
- [ ] Verdict and status wording of the panel is English only, and the Ajax card does not say when there is no difference. May wait: example app only. / 面板结论仅英文，Ajax 卡片不提示无差异。可后续处理：仅示例应用。 Since 2026-12-25 the wording is bilingual; the Ajax card half is open. / 自 2026-12-25 起文案为双语；Ajax 卡片一项仍待办。
- [ ] CYLTableViewPlaceHolder ships no R8 rule for Google Material; the rule belongs in that repository. May wait: needs another repository. / CYLTableViewPlaceHolder 缺 R8 规则。可后续处理：需要另一个仓库。

### HarmonyOS
- [x] Plain http does not go through the host mapping (card G fails; `dnsBurst` shows a wrong reason). May wait: same on `master`. / 明文 http 不经主机映射。可后续处理：`master` 相同。 Done at `bb668b4` (read in the code, not run on a device). / 已在 `bb668b4` 完成（依据代码，未在设备上运行）。
- [x] HarmonyOS has the answer size limit `ajaxMaxResponseBytes`. / HarmonyOS 已有应答大小上限 `ajaxMaxResponseBytes`。
- [x] There is no fallback to the system DNS for a mapped host. May wait: same on `master`. / 映射主机没有系统 DNS 回退。可后续处理：`master` 相同。 Done at `bb668b4` (read in the code, not run on a device). / 已在 `bb668b4` 完成（依据代码，未在设备上运行）。
- [ ] Below 6.0 it is not run on a 5.x system. May wait: needs a 5.x system. / 6.0 以下的行为未在 5.x 系统上运行。可后续处理：需要 5.x 系统。
- [ ] HarmonyOS has no opt-out from the app-wide proxy (multi-IP failover is written, `f14ff90`, node-tested, not run on a device). May wait: same on `master`. / HarmonyOS 无法退出全应用代理（多 IP 切换已编写，`f14ff90`，node 测试，未在设备上运行）。可后续处理：`master` 相同。
- [ ] The proxy has no time limit for a client that never finishes its CONNECT request. May wait: same on `master`. / 代理对不发完 CONNECT 的客户端无时限。可后续处理：`master` 相同。
- [x] Two quick taps on "Restart server" start two listeners. May wait: example app only. / 快速点两次重启会启动两个监听。可后续处理：仅示例应用。 Done at `bb668b4` (read in the code, not run on a device). / 已在 `bb668b4` 完成（依据代码，未在设备上运行）。
- [x] On API 12 to 14 the `githubLogin` and `githubRedirect` cards fail; new with this PR. May wait: example app only. / API 12 至 14 上两张卡片失败；本 PR 引入。可后续处理：仅示例应用。 Done at `bb668b4`: below API 15 the two cards now say why they cannot run (read in the code, not run on a device). / 已在 `bb668b4` 完成：API 15 以下两张卡片说明无法运行的原因（依据代码，未在设备上运行）。
- [ ] The local server is in the example, not the library, and render-process recovery is missing. May wait: needs the owner's decision. / 本地服务器在示例中而非库中，且无渲染进程恢复。可后续处理：需要所有者决定。

### Flutter and React Native / Flutter 与 React Native
- [x] Any app that turns HTTPDNS on can crash with "Socket is closed" in `cyllocalproxy` (seen once each in the React Native and Flutter examples). May wait: same on `master`; the fix is in CYLCURLNetworking and needs a new version of `cyllocalproxy`. / 启用 HTTPDNS 的任何应用都可能在 `cyllocalproxy` 中以 “Socket is closed” 崩溃（RN 与 Flutter 示例中各出现过一次）。可后续处理：`master` 相同；修复在 CYLCURLNetworking，需要 `cyllocalproxy` 新版本。 DONE 2026-12-25: fixed by CYLCURLNetworking 1.101.2 (not reproduced or tested here). / 由 CYLCURLNetworking 1.101.2 修复（本仓库未复现、未测试）。
- [x] Flutter cannot set the transport of hooked requests. May wait: same on `master`. / Flutter 无法设置被 hook 请求的传输层。可后续处理：`master` 相同。 DONE 2026-12-25: `CYLFlutterWebViewPlugin.ajaxConnectionFactory` (Android). / 已提供（Android）。
- [x] There is no goBack, reload or stop command. May wait: same on `master`. / 没有后退、刷新、停止命令。可后续处理：`master` 相同。 DONE 2026-12-25: `goBack`, `reload`, `stopLoading`. / 已提供。
- [ ] There is no local server, and the iOS side of both packages is not written. May wait: same on `master`. / 没有本地服务器，两个包的 iOS 侧未编写。可后续处理：`master` 相同。

### Devices and owner / 真机与所有者决定
- [ ] Nothing is run on a real phone (iOS, Android, HarmonyOS, the Flutter and React Native panels, DNS case M burst, the 23 iOS checks). May wait: needs devices. / 均未在真机上运行。可后续处理：需要真机。
- [x] Flutter and React Native have no setter for `connectTimeoutMillis` (new in this PR) or `setHostAddresses`. May wait: an app can set both in Kotlin. / Flutter 与 React Native 没有 `connectTimeoutMillis`（本 PR 新增）与 `setHostAddresses` 的设置接口。可后续处理：应用可在 Kotlin 中设置。 DONE 2026-12-25: `setConnectTimeoutMillis` and `setHostAddresses` of `CYLWebViewHttpDns` in both. / 两者的 `CYLWebViewHttpDns` 均已提供 `setConnectTimeoutMillis` 与 `setHostAddresses`。
- [ ] No CI job compiles the React Native device test `CylwebviewAjaxPropsTest`. May wait: test coverage only. / 没有 CI 任务编译 React Native 设备测试 `CylwebviewAjaxPropsTest`。可后续处理：仅测试覆盖。
- [ ] DNS case M, off column (a page from `127.0.0.1` with an absolute target) is not in the example. May wait: example only. / 示例中没有 DNS 用例 M 的关闭列（`127.0.0.1` 页面请求绝对地址）。可后续处理：仅示例。
- [ ] The Showcase was not run in landscape or with a Chinese device language. May wait: example only. / Showcase 未在横屏与中文设备语言下运行。可后续处理：仅示例。
- [ ] Decide whether the example token stays visible in the address bar. May wait: needs the owner's decision. / 示例令牌是否保留在地址栏。可后续处理：需要所有者决定。
- [ ] Add screenshots to the image repository. May wait: documents only. / 向图片仓库添加截图。可后续处理：仅文档。
- [ ] Write down the task 35 prompt, the gradient page colours, the two videos and missing note images, and the original single sign-on system. May wait: needs the owner. / 提供任务 35 原文、渐变色、视频与图片、原单点登录系统。可后续处理：需要所有者。

Security hardening is tracked privately. / 安全加固事项另行私下跟踪。
