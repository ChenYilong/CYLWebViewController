# Follow-ups from the merge of PR #24 and PR #25 (2026-12-16)

[EN] Open items collected from the descriptions and comments of #24 (CYLCURLNetworking) and #25 (iOS 17 only). No review thread was left unresolved on either PR; the items below are the "Still to do" and "Known limit" notes of their descriptions. One branch tracks them all.

[CN] 合并 #24 与 #25 后遗留的待办，来自两个 PR 的描述与评论；两个 PR 都没有未解决的评审线程。

## TODO list (score: 0 of 8 done)

- [ ] 1. Cronet page tests re-verified in the only mode (iOS 17 proxy road), simulator. (#25)
- [ ] 2. Second web view that POSTs through the bridge body path fails after a first one finished in the same test run: find the cause. (#24, `docs/TabBar-Navigation.md`)
- [ ] 3. `CYLWebHostMappingTests` fails once on a cold simulator (retries its first load once): reproduce and remove the retry if possible. (#24)
- [ ] 4. Cover WebSocket and cookie sync to the web view's store through the Cronet path. (#24)
- [ ] 5. Other platforms do not run `Example-Shared/catalog/cyl_webview_checks.json` yet (TODO in `docs/Examples.md`). (#25)
- [ ] 6. Android, Flutter, React Native, HarmonyOS: the CYLCURLNetworking work, sent to `Wins/cylweb`. (#24)
- [ ] 7. Owner only: real-device run of the 23 checks and of `proxyConfigurations` (`docs/iOS17-Device-Checks.md`). (#25)
- [ ] 8. Owner only: gradient page behind the tag list (colours not defined, not invented). (#25)

Items 7 and 8 cannot be done by an agent.

By  @ChenYilong <luohanchenyilong@163.com>
