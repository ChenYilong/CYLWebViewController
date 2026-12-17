# Follow-ups from the merge of PR #24 and PR #25 (2026-12-16)

[EN] Open items collected from the descriptions and comments of #24 (CYLCURLNetworking) and #25 (iOS 17 only). No review thread was left unresolved on either PR; the items below are the "Still to do" and "Known limit" notes of their descriptions. One branch tracks them all.

[CN] 合并 #24 与 #25 后遗留的待办，来自两个 PR 的描述与评论；两个 PR 都没有未解决的评审线程。

## TODO list (score: 0 of 13 done)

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
- [ ] 16. Pin CYLCURLNetworking by version (0.3.0 contains `2358b7b`).
- [ ] 17. After 15 and 16: tag 1.101.3 here and on the mirror, then resolve it with `from:` in an empty package.

[CN] #35、#36、#37 已在 CI 通过后合并；按版本号发布仍被阻塞：CYLSearchViewController 还没有包含 `0f06d696` 的标签。

**TODO (below 100):** 15, 16, 17.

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
- [ ] 19. Android Flutter example APK fails at the manifest merge: namespace `com.cyl.tabbar` in two modules (#46).
- [ ] 20. Never built or run: React Native TypeScript and Kotlin (#44), device runs of the Flutter, HarmonyOS and Mini Program panels (#45, #42, #41), Android scenarios other than githubLogin (#43).
- [ ] 21. Confirm the 96 test names the enhancement notes cite still pass (#40).
- [ ] 22. Owner only: two videos, missing note images, the original single sign-on system (#40).
- [ ] 23. The iOS demo built with the iOS 27 SDK stops at launch on iOS 27: it has no UIScene life cycle (found with item 18).
- [ ] 24. `CYLJSBridgeEngine.bridge(for:)` / `injectAjaxHook(into:)`: the web view holds the engine weakly, so a caller that
  drops the returned engine has no bridge (seen in the demo while writing item 18). `injectAjaxHook` is
  `@discardableResult` and README and `Dual-Platform-Network.md` show it that way: fix in the core or in the docs.

[CN] #38 至 #46 已合并（#41–#45 叠在 #40 分支上，随 #40 进入 `master`）。按标签发布仍被阻塞。

**TODO (below 100):** 15, 17, 19 to 24.
