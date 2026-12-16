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

By  @ChenYilong <luohanchenyilong@163.com>
