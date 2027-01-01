# CI / 持续集成

## Task / 任务

- Prompt (owner, 2026-12-12), verbatim: "模仿cyltabbarcontroller 结合所有分支的新增功能，追加ci yaml 测试用例"
- **[EN]** Following CYLTabBarController, and combining the new features of all branches, add CI yaml test cases.
- **[CN]** 参照 CYLTabBarController，结合所有分支的新增功能，追加 CI yaml 测试用例。
- Branch: `claude/inspiring-heisenberg-jch9mw`, fast-forwarded to `feat/cross-platform` at `368cdc2`, which contains
  `master`, `feat/cylwebview-port` (the Swift port, pull request 1) and the cross-platform packages (pull request 2).

### Rubric / 评分（100 = DONE, never stop below 60）

| Item / 项目 | Points | Status at the end of this change / 本次改动后的状态 |
|:---|---:|:---|
| Every feature of the branches has a CI job that tests or builds it (table below) | 30 | 25: written; the HarmonyOS ArkTS build, WeChat DevTools and emulator runs have none (TODO) |
| The conventions of CYLTabBarController's CI: `changes` job, per-job concurrency, `MACOS_RUNNER`, retries, bilingual comments | 15 | 15 |
| Test cases for the CI's own rules (`scripts/tests/ci-docs-only-test.sh`) | 10 | 10: 9 of 9 pass |
| Every Linux step was run before it was added; `actionlint` and `shellcheck` clean | 20 | 17: the Android demo build was not run (no Android SDK here) |
| Every job green on GitHub's runners | 25 | 0: no run yet (the workflows run on a pull request or on `master`) |
| **Total** | **100** | **67** |

## Workflows / 工作流

| Workflow | Job | What it checks / 检查内容 | Verified here (Linux) / 本地验证 |
|:---|:---|:---|:---|
| `ios.yml` | `changes` | a push that changed only documents skips the jobs below (`scripts/ci-changes.sh`, `scripts/ci-docs-only.sh`, copied from CYLTabBarController) | ran once: `code=true`, through the fallback for a failed run lookup (this workflow has no run yet); the documents-only skip itself is covered by the test cases of `ci-docs-only.sh` |
| `ios.yml` | `shellcheck` | `shellcheck scripts/*.sh scripts/tests/*.sh`; the 9 test cases of `ci-docs-only.sh` | ran: clean, 9/9 |
| `ios.yml` | `js-bundle` | both bundles (`CYLJSBridgeAJAXProtocolHook.js` from `src/index.ts`, `CYLJSBridgeAJAXHook.js` from `src/indexold.ts`) in `TS/dist` and `Sources/CYLWebViewController/Resources/` are what `TS/src` builds (`scripts/ts-bundle-check.sh`); the copies of the other platforms are up to date (`scripts/sync-bridge-js.js --check`) | ran: passes on `368cdc2`; fails after a code change in `src/index.ts`, and after one in `src/indexold.ts` |
| `ios.yml` | `spm` | `swift package dump-package`; `xcodebuild build -scheme CYLWebViewController` for the iOS simulator; since 2026-12-23 `xcodebuild build-for-testing -scheme CYLWebViewController-Package` (every product and test target, runs nothing) | green on CI for the library build before; the `build-for-testing` step: first run is this pull request |
| `ios.yml` | `unit-tests` | the package tests (`scripts/unit-tests.sh`, 20 tests at `74b97cf` per the port log) on the newest iPhone simulator | macOS only: not run |
| `ios.yml` | `demo` | `CYLWebViewControllerDemo` builds with the local package (`scripts/ci-build-example.sh`) | macOS only: not run |
| `cross-platform.yml` | `bridge-script` | bridge script copies, wire protocol, HarmonyOS, Mini Program and React Native dispatcher tests (pull request 2); since 2026-12-13 also the Ajax hook: the unit tests of `cyl-ajax-hook` on the merged engine (`TS/test/ajax-hook-engine.test.js`, 18 tests) and the bridge hook (`TS/test/ajax-hook-bridge.test.js`), and the generated Ajax hook script of Android (`CrossPlatform/bridge-js/test/ajax-hook-script.test.js`) and the iframe forwarding (`TS/test/iframe-forwarding.test.js`, and since 2026-12-24 `cookie-hook.test.js` and `iframe-sandbox.test.js`), see [AjaxHook.md](AjaxHook.md); the `android` job runs the tests of the native `ajax` module (`CYLJSBridgeAjaxModuleTest`); since 2026-12-24 `scripts/ci-config.test.js` (the device test compile step, the executable bit of `gradlew`, exact tool versions in `TS/package.json`); since 2026-12-24 the Mini Program step installs the component libraries at the pinned commits (`npm run install-components` in `example/`) and fails when a test is skipped (before: 79 passed, 13 skipped; with them: 92 passed, 0 skipped, run on a Mac) | green on GitHub at `368cdc2` |
| `cross-platform.yml` | `android` | `:cylwebview:testDebugUnitTest` (pull request 2); since 2026-12-20 also `:app:testDebugUnitTest` (the example's JVM tests: Test panel model, example server, Showcase), which no job ran before. [CN] 自 2026-12-20 起还运行 `:app:testDebugUnitTest`（示例的 JVM 测试），此前没有任务运行它们 | `:cylwebview` part green on GitHub at `368cdc2`; the `:app` part ran locally on Windows (JDK 17, Gradle 9.4.1, see docs/Examples.md), its first CI run is this pull request |
| `cross-platform.yml` | `android-demo` | `:app:assembleDebug`, and the library's unit and device test sources compiled (nothing runs), retried only on a Maven Central 429 (the JitPack-only groups `com.github.ChenYilong…` are never asked from Maven Central: `exclusiveContent` in `Example-Android/settings.gradle.kts`) | not run (no Android SDK here) |
| `cross-platform.yml` | `android-r8` | `:app:assembleMinified` (R8 on): guards the library's consumer rules | runs on pull requests that change code |
| `cross-platform.yml` | `react-native-types` | `tsc -p tsconfig.build.json` (the library without `example/`); the dispatcher tests on a manual run only | ran: clean, 9/9 |
| `cross-platform.yml` | `flutter` | `flutter pub get`, `flutter analyze`, `flutter test` | ran (Flutter 3.50.3): no issues, 15/15 |
| `cross-platform.yml` | `flutter-example-apk` | `flutter build apk --release` (R8 on) of the Flutter example: the plugin compiles the Android core's sources, so a new core dependency shows up only here; the plugin's Kotlin unit tests are compiled | debug build green in run 51271844596; release build: first run is this pull request |
| `cross-platform.yml` | `react-native-example-apk` | pinned sibling packages, `yarn install`, `./gradlew :app:assembleRelease` with R8 on (x86_64) of the React Native example: the plugin compiles the Android core's sources; since 2026-12-24 `:cyl-web-view-controller-react-native:compileDebugAndroidTestKotlin` (compiles the package's device test, runs nothing) | passed on Windows at `ea773dc`; debug build green in run 51271844596; minified release: first run is this pull request |

**[CN]** `ios.yml` 参照 CYLTabBarController 的 iOS CI：`changes` 任务让只改文档的推送跳过其余任务；`shellcheck` 检查脚本并运行
`ci-docs-only.sh` 的测试用例；`js-bundle` 保证发布的 JavaScript 与 `TS/src` 的构建结果一致；`spm`、`unit-tests`、`demo` 在 macOS
runner 上编译库、运行包测试、编译 Demo。`cross-platform.yml`（PR 2 新增）追加了 Android Demo 构建、React Native 类型检查与 Flutter
的 analyze / test。表中“Verified here”一列说明哪些步骤已在 Linux 上实际运行过。

Not copied from CYLTabBarController: the Carthage, analyzer, release and publish jobs (this package has no
Carthage framework and no release workflow yet). Screenshots: see [PR screenshots](#pr-screenshots-2026-12-30--pr-截图) below.
未照搬：Carthage、静态分析与发布任务（本包尚无 Carthage framework 与发布流程）。截图见下文。

## PR screenshots (2026-12-30) / PR 截图

- Task (owner, 2026-12-30): add a screenshot-comment bot and GitHub Action, modelled on CYLTableViewPlaceHolder
  ([example comment](https://github.com/ChenYilong/CYLTableViewPlaceHolder/pull/119#issuecomment-8142608989)): on pull
  requests that need screenshots, capture them, commit them and post them as a pull request comment.
- **[CN]** 参照 CYLTableViewPlaceHolder 添加截图评论机器人与 GitHub Action：在需要截图的 PR 上截图、提交并以评论发布。
- Owner decision (2026-12-30): the screenshots go to the `ChenYilong/ChenYilong` repository, pushed with the
  `SWIFT_MIRROR_TOKEN` secret, which the owner adds to this repository.
- **[CN]** owner 决定（2026-12-30）：截图放到 `ChenYilong/ChenYilong` 仓库，用 `SWIFT_MIRROR_TOKEN` 密钥推送，由 owner 添加到本仓库。
- **[EN]** `.github/workflows/pr-screenshots.yml` runs on a ready (not draft) pull request that changes `Sources/**`,
  `Package.swift`, `CYLWebViewControllerDemo/**`, `Example-Shared/**`, or the workflow and its scripts. `capture` (macOS,
  read-only token) builds the demo and `scripts/ci-screenshot-demo.sh` saves the home and browser screenshots. `publish`
  (Linux) runs three steps: `scripts/ci-publish-screenshots.sh push` with `SWIFT_MIRROR_TOKEN` (the only step that gets
  it) commits the PNGs to master of `ChenYilong/ChenYilong` as `CYLWebViewController/docs/assets/ci-pr-<N>-<name>.png`,
  without force push; then `comment` creates or updates one comment with `github.token` (`pull-requests: write`). A
  missing secret, a failed git step or a refused push stops with an `::error::` line and fails the job; before the comment,
  `push` checks that every image is in the pushed commit. A pull request from a fork gets no secrets, so `publish` is skipped
  there. The design follows CollectionViewClassifyMenu (see the section below).
- **[CN]** 上述工作流只在非草稿且改动了上列路径的 PR 上运行。`capture`（macOS，只读令牌）构建 Demo 并保存首页与浏览器截图；
  `publish`（Linux）分三步：`scripts/ci-publish-screenshots.sh push` 用 `SWIFT_MIRROR_TOKEN`（唯一拿到它的步骤）把 PNG 以
  `CYLWebViewController/docs/assets/ci-pr-<N>-<名称>.png` 的名字提交到 `ChenYilong/ChenYilong` 的 master（不强制推送）；然后
  `comment` 用 `github.token`（`pull-requests: write`）创建或原地更新一条评论。缺少密钥、某个 git 步骤失败或推送被拒时输出 `::error::` 行并使任务失败；评论之前 `push` 确认每张图片都在所推送的提交中；fork 的 PR 拿不到密钥，
  跳过 `publish`。设计与 CollectionViewClassifyMenu 相同（见下文）。

| Item / 项目 | Points | Status / 状态 |
|:---|---:|:---|
| Workflow and scripts written / 工作流与脚本 | 40 | 40: rewritten to the cvcm design, see the section below / 按 cvcm 设计重写，见下文 |
| Static checks / 静态检查（`actionlint`、`yamllint`、`shellcheck`） | 15 | 15: `actionlint`, `yamllint`, `shellcheck` and the YAML parse, 2027-01-02 |
| Publish script run against a local bare repository / 发布脚本本地裸仓库运行 | 15 | 15: `scripts/tests/ci-publish-screenshots-test.sh`, 13 of 13 pass, 2027-01-02 |
| A run on GitHub: screenshots and comment / GitHub 上实际运行 | 30 | 0 |
| **Total** | **100** | **70** |

TODO: the first run on GitHub waits for the owner's approval of a draft pull request (its head, push and opening) and for
`SWIFT_MIRROR_TOKEN`, which the owner adds. See the section below.
/ 在 GitHub 上首次运行需要 owner 批准草稿 PR（其 head、推送与创建）以及 owner 添加的 `SWIFT_MIRROR_TOKEN`。见下文。

## PR screenshot comments, as CollectionViewClassifyMenu does (2027-01-02) / PR 截图评论对齐 cvcm

- Prompt (owner request, 2027-01-02), verbatim: "CHECK WHY NOT our git-bot append screenshot format in PR as comments. Learn from CollectionViewClassifyMenu (cvcm), which works, and make our PR screenshot comment work the same way."
- **[EN]** Find why the bot's screenshot comment never appeared, then port cvcm's design (`ChenYilong/CollectionViewClassifyMenu`: the `screenshot-comment` job of `ios.yml` and `scripts/ci-screenshot-comment.sh`). Owner decisions: the secret keeps the name `SWIFT_MIRROR_TOKEN`, which the owner adds; the first comment comes from a draft pull request, and its head, push and opening need the owner's approval.
- **[CN]** 查明机器人截图评论没有出现的原因，然后移植 cvcm 的设计（`ChenYilong/CollectionViewClassifyMenu` 的 `ios.yml` 中 `screenshot-comment` 任务与 `scripts/ci-screenshot-comment.sh`）。owner 决定：密钥名保持 `SWIFT_MIRROR_TOKEN`，由 owner 添加；首次评论来自草稿 PR，其 head、推送与创建需要 owner 批准。

Rubric / 评分（100 = DONE，never below 60 / 不低于 60）:

| Item / 项目 | Points | Status / 状态 |
|:---|---:|:---|
| Causes found, with run ids / 原因及运行编号 | 20 | 20 |
| Port matches cvcm (trigger, concurrency, secret step, image path, marker, table, links) / 移植与 cvcm 一致 | 30 | 30: see the differences below / 见下文差异 |
| Local checks: `actionlint`, `shellcheck`, YAML parse, script tests / 本地检查 | 15 | 15 |
| Docs in both languages / 双语文档 | 10 | 10 |
| First real comment from a draft pull request on GitHub / 草稿 PR 上的首次真实评论 | 25 | 0 |
| **Total** | **100** | **75** |

Causes / 原因（checked 2027-01-02, read only, with `gh`）:

- **[EN]** Runs 52675155244 and 52679211191 (branch `chore/pr-screenshot-bot`, PR 83, merged 2026-12-31) have zero steps and no runner. Their jobs (163015584183, 163029273873) say the run was canceled by the owner's account, at 04:29:36 and 04:29:38 UTC: 44 and 46 seconds after run 52679211191 was created. The workflow never cancels a run (`cancel-in-progress: false`, no `gh run cancel` in it), so the cancel came from outside. The API does not give the reason.
- **[CN]** 运行 52675155244 与 52679211191（分支 `chore/pr-screenshot-bot`，PR 83，2026-12-31 合并）没有步骤，也没有 runner。其任务（163015584183、163029273873）显示运行被 owner 的账号取消，时间为 UTC 04:29:36 与 04:29:38，即运行 52679211191 创建后 44 与 46 秒。该 workflow 自身从不取消运行（`cancel-in-progress: false`，其中没有 `gh run cancel`），因此取消来自外部。API 不给出原因。
- **[EN]** The macOS queue of this repository was long. Run 52679211153 (same head `8b1084c6`, created 04:28:52) had its macOS jobs start at 18:03:03 (`SwiftPM`) and 18:11:56 (`Demo`), about 13 hours later. On 2027-01-01, cvcm's `Example screenshots` job in run 52955932933 started 4 seconds after it was created, so the wait is not in every run. Run 53136169977 (`fix/pr-screenshot-comment`, created 2027-01-01 12:07) was still queued when checked.
- **[CN]** 本仓库的 macOS 排队很长。运行 52679211153（同一 head `8b1084c6`，04:28:52 创建）的 macOS 任务分别于 18:03:03（`SwiftPM`）与 18:11:56（`Demo`）开始，相隔约 13 小时。2027-01-01 cvcm 运行 52955932933 的 `Example screenshots` 在创建后 4 秒开始，因此并非每次都等待。检查时运行 53136169977（`fix/pr-screenshot-comment`，2027-01-01 12:07 创建）仍在排队。
- **[EN]** Secret: the repository has no `SWIFT_MIRROR_TOKEN`. With an empty token, `scripts/ci-publish-screenshots.sh` stops at its first check ("the SWIFT_MIRROR_TOKEN secret is not set", exit 1) before any network call; checked locally. No run reached that step.
- **[CN]** 密钥：本仓库没有 `SWIFT_MIRROR_TOKEN`。令牌为空时，`scripts/ci-publish-screenshots.sh` 在第一项检查即退出（"the SWIFT_MIRROR_TOKEN secret is not set"，退出码 1），未发起网络请求；已在本地验证。没有任何运行到达该步骤。
- **[EN]** Concurrency: the workflow-level group `pr-screenshots-<N>` covers capture and publish together, so a new push waits behind an older run that still waits for a macOS runner. That delays runs; it did not cancel them, because the newest run 52679211191 was canceled too.
- **[CN]** 并发：workflow 级组 `pr-screenshots-<N>` 同时覆盖截图与发布，因此新推送要等待仍在等 macOS runner 的旧运行。它造成延迟，但不是取消的原因，因为最新的运行 52679211191 也被取消了。

Differences from CollectionViewClassifyMenu / 与 cvcm 的差异:

| Item / 项目 | cvcm | This repository / 本仓库 |
|:---|:---|:---|
| Place / 位置 | jobs in `ios.yml`, behind `changes` and `merge-conflict-check` | own workflow `pr-screenshots.yml`; not moved into `ios.yml`, so the required checks do not change |
| Trigger / 触发 | `pull_request` (opened, synchronize, reopened, ready_for_review), `push` to master, `workflow_dispatch` | `pull_request` with the same types and a `paths:` filter |
| Change check / 改动检查 | a `needed` step reads the pull request's file list | the `paths:` filter; a pull request without those paths has no run |
| Concurrency / 并发 | job-level groups, never cancel | job-level groups, never cancel (was one workflow-level group) |
| Secret / 密钥 | `SWIFT_MIRROR_TOKEN` only in the push step | the same name, only in the `push` step |
| Image place / 图片位置 | `master`, `CollectionViewClassifyMenu/docs/assets/ci-pr-<N>-<name>.png` | `master`, `CYLWebViewController/docs/assets/ci-pr-<N>-<name>.png` (was branch `ci-screenshots`, `CYLWebViewController/pr-<N>/ios/`) |
| Push / 推送 | sparse clone without blobs, credential helper, 3 tries | the same, with a pause before each retry; no token in a URL; a push that fails once is retried |
| Marker / 标记 | `<!-- cvcm-example-screenshots -->` | `<!-- cyl-example-screenshots -->` (this repository's name) |
| Table / 表格 | HTML table, four images per row | the same |
| Links / 链接 | `master` raw links, footer with the image repository commit | the same; footer also names the run and the `demo-screenshots` artifact |
| Shrink / 缩小 | `scripts/shrink-screenshots.py`, 603 px (Pillow) | not ported: full-size PNGs, and the comment does not say "shrunk" |
| Runner / 运行器 | `vars.MACOS_RUNNER`, else `macos-26` | the same, unchanged |

Owner decisions / owner 决定:

- **[EN]** The secret keeps the name `SWIFT_MIRROR_TOKEN`; the owner adds it to this repository. Its value is not touched.
- **[CN]** 密钥名保持 `SWIFT_MIRROR_TOKEN`，由 owner 添加到本仓库；其值不被触碰。
- **[EN]** The first comment comes from a draft pull request that carries this port. Its head, push and opening need the owner's approval.
- **[CN]** 首次评论来自携带本移植的草稿 PR。其 head、推送与创建需要 owner 批准。
- **[EN]** Not built: a no-token option (images on a branch of this repository through `github.token`). It breaks the attachment rule of `docs/instructions/documentation.md`.
- **[CN]** 未实现：无令牌方案（经 `github.token` 把图片放到本仓库的分支）。它违反 `docs/instructions/documentation.md` 的附件规则。

Local checks, 2027-01-02 (Mac, before the commit) / 本地检查（2027-01-02，Mac，提交前）:

- **[EN]** Run: `actionlint`, `shellcheck` (the CI set), a Ruby YAML parse of both workflows, `scripts/tests/ci-publish-screenshots-test.sh` (13 of 13), `scripts/tests/ci-docs-only-test.sh`, `node --test scripts/ci-config.test.js` (5 of 5), `scripts/lint.sh shell yaml markdown` (no finding on new lines). Not run: the `capture` job (no runner here), a run on GitHub.
- **[CN]** 已运行：`actionlint`、`shellcheck`（CI 范围）、两个 workflow 的 Ruby YAML 解析、`scripts/tests/ci-publish-screenshots-test.sh`（13/13）、`scripts/tests/ci-docs-only-test.sh`、`node --test scripts/ci-config.test.js`（5/5）、`scripts/lint.sh shell yaml markdown`（新行无发现）。未运行：`capture` 任务（本机无 runner）与 GitHub 上的运行。

TODO: the first comment from the draft pull request (owner approval of its head, push and opening; `SWIFT_MIRROR_TOKEN` added by the owner). The `capture` job has not run since this change.
/ 待办：草稿 PR 的首次评论（需 owner 批准其 head、推送与创建；owner 添加 `SWIFT_MIRROR_TOKEN`）。自本次改动以来 `capture` 任务尚未运行。

Follow-up, 2027-01-02: the fixes of PR 86 folded in / 后续（2027-01-02）：并入 PR 86 的修复

- **[EN]** Prompt (English): fold the fixes of the `fix/pr-screenshot-comment` branch into this port as new local commits on
  top of the approved head. Keep the CollectionViewClassifyMenu design. Take only `set -e` in the publish function, failing
  steps that return, a missing secret and a refused push reported as `::error::`, and every image checked in the commit
  before the comment. Do not push. Do not change that branch's pull request or this branch's pull request.
- **[CN]** 提示（译文）：把 `fix/pr-screenshot-comment` 分支的修复以新的本地提交并入本移植，基于已批准的 head。保留
  CollectionViewClassifyMenu 的设计。只采纳发布函数中的 `set -e`、失败步骤返回、缺少密钥与推送被拒时的 `::error::` 行，以及评论
  之前在提交中检查每张图片。不推送。不改动该分支与本分支的 PR。

| Item / 项目 | Points | Status / 状态 |
|:---|---:|:---|
| Fixes taken into the port: `set -e`, `::error::` lines, image check, 13 tests / 并入的修复 | 40 | 40: the fold-in commit, checked by the publish test and the lint gate |
| `set -e` proven: a clone failure with no guard stops the push with no output / `set -e` 已证明 | 20 | 20: a test case, which fails when `set -e` is removed from the script |
| Static checks and lint on the new head / 新 head 的静态检查与 lint | 15 | 15: shellcheck, actionlint, YAML parse, docs-only and node tests, lint gate |
| Task recorded, and what was not taken / 任务记录与未采纳内容 | 10 | 10: this entry |
| Owner approval of the new head, then push / owner 批准新 head，然后推送 | 15 | 0 |
| **Total** | **100** | **85** |

- **[EN]** Not taken from that branch: its paragraph on the earlier runs and its TODO lines (the cause is in the diagnosis
  above). Its `return 1` became `exit 1` through `fail_step`; this port keeps its own push and comment steps. Not run here:
  the `capture` job, a run on GitHub, and the credential helper (no test runs git through it).
- **[CN]** 未采纳：该分支关于早期运行的段落与 TODO 行（原因见上文诊断）。其 `return 1` 在此改为经 `fail_step` 的 `exit 1`；本移植保留自己的
  推送与评论步骤。本地未运行：`capture` 任务、GitHub 上的运行，以及 credential helper（没有测试经它运行 git）。

TODO: owner approval of the new head, then push. Nothing was pushed; the pull request of that branch and the draft pull request were not touched.
/ 待办：owner 批准新的 head 后推送。未推送；未改动该分支的 PR 与草稿 PR。

## Lint (2026-12-26) / 静态检查

- **[EN]** `lint.yml` (jobs `lint`, `android`) and `sonar.yml`: see [Lint.md](Lint.md).
- **[CN]** `lint.yml`（`lint`、`android` 任务）与 `sonar.yml`：见 [Lint.md](Lint.md)。

## Test jobs are manual (owner, 2026-12-23) / 测试任务改为手动
- **[EN]** CI keeps only the compile checks: `ios.yml` `shellcheck`, `js-bundle`, `spm`, `demo`; `cross-platform.yml` `android-demo`, `android-r8`, `react-native-types`, `flutter-example-apk`, `react-native-example-apk`. The test jobs `ios.yml` `unit-tests` and `cross-platform.yml` `bridge-script`, `android`, `flutter` run only on a manual trigger (`gh workflow run ios.yml`, `gh workflow run cross-platform.yml`); on a push or pull request they are skipped. The integrator tests on its own machine. Job names are unchanged, so a required check keeps its name. Nothing was deleted. A push that changes only documents skips the compile jobs (`changes` job, `scripts/ci-changes.sh`).
- **[CN]** CI 只保留编译检查：`ios.yml` 的 `shellcheck`、`js-bundle`、`spm`、`demo`；`cross-platform.yml` 的 `android-demo`、`android-r8`、`react-native-types`、`flutter-example-apk`、`react-native-example-apk`。测试任务 `ios.yml` 的 `unit-tests` 与 `cross-platform.yml` 的 `bridge-script`、`android`、`flutter` 只在手动触发时运行（`gh workflow run ios.yml`、`gh workflow run cross-platform.yml`）；推送或 PR 时被跳过。集成者在自己的机器上测试。任务名未变，必需检查的名称不变。没有删除任何内容。只改文档的推送会跳过编译任务（`changes` 任务，`scripts/ci-changes.sh`）。
- **[EN]** Since 2026-12-23 the manual `cross-platform.yml` run also starts the React Native example's three Test panel files (with `react`, `react-test-renderer` and `typescript` installed above the Yarn workspace, Node 22), the Flutter example's tests, the Flutter Android plugin's Kotlin tests (`:cyl_web_view_controller:testDebugUnitTest`) and `scripts/tests/sync-spm-mirror-test.sh`; its concurrency group includes the event name, so a later push does not cancel it.
- **[CN]** 自 2026-12-23 起，手动触发的 `cross-platform.yml` 还运行 React Native 示例的三个测试面板测试文件（`react`、`react-test-renderer`、`typescript` 装在 Yarn workspace 之上，Node 22）、Flutter 示例的测试、Flutter Android 插件的 Kotlin 测试（`:cyl_web_view_controller:testDebugUnitTest`）与 `scripts/tests/sync-spm-mirror-test.sh`；并发组包含事件名，之后的推送不会取消它。

## Draft pull requests run no CI (2026-12-28) / 草稿 PR 不运行 CI
- **[EN]** `ios.yml` and `cross-platform.yml` skip every job of a `pull_request` run while the pull request is a draft; marking it ready
  starts the run. `push` to `master` and `workflow_dispatch` are unchanged. Rule: [ci-cd.md](instructions/ci-cd.md).
  Checked before the push (Mac): `actionlint`, `shellcheck`, `node --test scripts/ci-config.test.js`, `scripts/tests/ci-docs-only-test.sh`,
  `scripts/tests/sync-spm-mirror-test.sh`, `claude plugin validate .`. Not run: the iOS, Android, Flutter and React Native builds
  (no build input changed), and marking a pull request ready.
- **[CN]** 草稿状态的 PR，`ios.yml` 与 `cross-platform.yml` 的 `pull_request` 运行跳过全部任务；标记为 ready 后开始运行。推送到 `master` 与
  `workflow_dispatch` 不变。规则见 [ci-cd.md](instructions/ci-cd.md)。推送前在 Mac 上检查了上述命令。未运行：iOS、Android、Flutter、
  React Native 构建（构建输入未改变），也未验证标记 ready。

## A failed job stops the run (2026-12-28) / 任务失败即停止本次运行
- **[EN]** The first failed job of an `ios.yml` or `cross-platform.yml` run cancels that run; the other jobs end as cancelled, and the run
  itself may show "cancelled", not "failure": read the failed step. Not covered: a pull request from a fork (read-only token), and a job
  that ends at `timeout-minutes`. Checked before the push (Mac): `actionlint`, `node --test scripts/ci-config.test.js`, a parse of both
  files. Not tested: a real cancel, which needs a failing run.
- **[CN]** `ios.yml` 或 `cross-platform.yml` 中第一个失败的任务会取消本次运行；其他任务以 cancelled 结束，整个运行可能显示 "cancelled" 而不是
  "failure"，以失败步骤为准。不覆盖：来自 fork 的 PR（令牌只读）与因 `timeout-minutes` 结束的任务。推送前在 Mac 上检查了 `actionlint`、
  `node --test scripts/ci-config.test.js` 与两个文件的解析。未测试：真实的取消（需要一次失败的运行）。

## Merge conflicts stop CI (2026-12-28) / 合并冲突时停止 CI
- **[EN]** Both workflows start with a `merge-conflicts` job that every other job needs. Checked before the push (Mac): `actionlint`,
  `shellcheck`, `node --test scripts/ci-config.test.js`, `scripts/tests/ci-docs-only-test.sh`, the step's script against a clean and a
  conflicting branch. Not tested: the job on GitHub.
- **[CN]** 两个 workflow 都以 `merge-conflicts` 任务开头，其他任务都依赖它。推送前在 Mac 上检查了上述命令，并用干净分支与冲突分支运行了
  该步骤的脚本。未测试：GitHub 上的实际运行。

## Merge conflict gate matches CYLTableViewPlaceHolder (2026-12-30) / 合并冲突门禁对齐 CYLTableViewPlaceHolder

TODO

- Prompt (verbatim, 2026-12-30): "align the merge-conflict gate in CYLWebViewController iOS CI with the one in CYLTableViewPlaceHolder. Owner order: learn how CYLTableViewPlaceHolder appends its \"Merge conflicts\" check to the CI flow and do the same here."
- **[CN]** 把 CYLWebViewController iOS CI 的合并冲突门禁与 CYLTableViewPlaceHolder 的对齐：学习它如何把 "Merge conflicts" 检查接入 CI 流程，并在本仓库照做。
- Rubric / 评分: differences listed 30; gate behaves like the reference 30; docs 10; local checks 10; green run on GitHub 20. 60 = gate and docs done.
- **[EN]** Result, 80 / 100. The gate now merges against `origin/<base>` instead of the event's `base.sha`, and checks out only on a pull request (both workflows). Checked on the Mac: the step script on a clean branch (exit 0), a conflict after the base moved (exit 1; the old script exit 0), a missing base (exit 2), a YAML parse, `actionlint`, `node --test scripts/ci-config.test.js` (5 of 5), `ci-docs-only-test.sh`. TODO (20): a green run on GitHub.
- **[CN]** 结果 80 / 100。门禁改为与 `origin/<base>` 合并检查（原为事件中的 `base.sha`），且只在 PR 时检出（两个 workflow）。在 Mac 上检查：步骤脚本在干净分支（退出码 0）、基线移动后冲突（1；旧脚本为 0）、基线缺失（2）三类情况，以及 YAML 解析、`actionlint`、`ci-config.test.js`（5/5）、`ci-docs-only-test.sh`。TODO（20）：GitHub 上的绿色运行。

## Dry run of the local CI / 本地 CI 干跑 (2026-12-18, rule: [ci-cd.md](instructions/ci-cd.md))

- **[EN]** Ran on the Mac, on `master` content plus the instruction files: the 11 `node` steps of `cross-platform.yml` and `ios.yml`, `shellcheck`
  and `scripts/tests/ci-docs-only-test.sh` (13 of 13 exit 0); the release script `sync-spm-mirror.sh` against a local bare repository (tag
  `1.101.3`: written, and a second run wrote nothing); the iOS `demo` job from an APFS copy on an own iPhone 17 Pro (iOS 26.5) simulator slimmed with
  `simslim on` (173 of 173 daemons disabled): `xcodebuild build` succeeded, the demo launched with `-CYLDemoOpenBrowser https://example.com` and the
  screenshot (`xcrun simctl io`) showed the page. **Not run:** `spm` and `unit-tests` of `ios.yml`, Android, Flutter, React Native typecheck,
  HarmonyOS builds (no JDK 17 to 24 and no Flutter SDK on this machine; the Windows machine runs the other platforms). `simslim` has no screenshot command.
- **[CN]** 在 Mac 上运行：`cross-platform.yml` 与 `ios.yml` 的 11 个 `node` 步骤、`shellcheck`、`ci-docs-only-test.sh`（13 项全部退出码 0）；发布脚本
  `sync-spm-mirror.sh` 对本地裸仓库干跑（标签 `1.101.3` 已写入，第二次运行不写入）；iOS `demo` 任务在 APFS 副本上，用 `simslim on` 精简后的自建模拟器
  （iPhone 17 Pro，iOS 26.5，173/173 个后台服务已禁用）构建成功，启动 Demo 并用 `xcrun simctl io` 截图，页面已加载。**未运行：** `ios.yml` 的 `spm` 与
  `unit-tests`、Android、Flutter、React Native 类型检查、HarmonyOS 构建（本机没有 JDK 17–24 与 Flutter SDK；其他平台在 Windows 机器上运行）。`simslim` 没有截图命令。

- **[EN]** 2026-12-21: the `bridge-script` job also runs the React Native example's Test panel logic (`cylPanelV2Logic.test.mjs`, working directory `CrossPlatform/react-native-cylwebview/example`, no install needed).
- **[CN]** 2026-12-21：`bridge-script` 任务同时运行 React Native 示例的测试面板逻辑（`cylPanelV2Logic.test.mjs`，工作目录 `CrossPlatform/react-native-cylwebview/example`，无需安装依赖）。
- **[EN]** 2026-12-22 (local run, same command as the `android` job): `:cylwebview:testDebugUnitTest` 108 tests and `:app:testDebugUnitTest` 29 tests, 0 failures. The earlier wording ":app runs 3 tests" was true before #61, #68 and #69; do not quote a count without running it.
- **[CN]** 2026-12-22（本机运行，命令与 `android` 任务相同）：`:cylwebview:testDebugUnitTest` 108 项、`:app:testDebugUnitTest` 29 项，0 失败。此前“:app 运行 3 项测试”的说法只在 #61、#68、#69 之前成立；不运行就不要引用数量。
- **[EN]** iOS 27.2 simulator (24B8117), tests without a host app: with the default settings of a web view, a synchronous call from a page (`prompt()`, used by `syncCall`, `document.cookie` with the hook and a synchronous `XMLHttpRequest`) often gets no answer in the test process. The same happens without this library: a plain `WKWebView` whose own `WKUIDelegate` answers `prompt()` got an answer in the first test process after a simulator start, and in none of the 4 later processes with the default settings; with `configuration.preferences.isFraudulentWebsiteWarningEnabled = false` it got an answer in 4 of 4 later processes (the order alternated, two simulator starts). In the WebKit source of this version a prompt waits while the Safe Browsing check of the page is open; in the two failed processes whose system log we have, that check had received no reply. The tests therefore use `cylTestConfiguration()` (`Tests/CYLWebViewControllerTests/CYLWebViewTestSupport.swift`), which switches the setting off on iOS 27 and later; the library and the apps keep the default. A second limit on the same simulator: after about ten web views shown in windows within a short time, the next page gives no answer, also with a plain `WKWebView` and in the demo app; the samples show ten threads waiting in the system's Screen Time client. We did not test what removes this limit. In the demo app a `document.cookie` read, a synchronous `XMLHttpRequest` and a synchronous bridge call were answered in both checks. Real devices were not checked. So a test uses one web view where it can. Whole classes with 31, 16, 15 and 14 tests passed in one `xcodebuild` call (at `1ca3555`).
- **[CN]** iOS 27.2 模拟器（24B8117），无宿主 App 的测试：WebView 使用默认设置时，页面发出的同步调用（`prompt()`，`syncCall`、hook 下的 `document.cookie` 与同步 `XMLHttpRequest` 都用它）在测试进程中经常收不到应答。不带本库也一样：由自己的 `WKUIDelegate` 应答 `prompt()` 的普通 `WKWebView`，在模拟器启动后的第一个测试进程中收到了应答，默认设置下之后的 4 个进程均未收到；设置 `configuration.preferences.isFraudulentWebsiteWarningEnabled = false` 后，之后的 4 个进程 4 次都收到应答（顺序交替，两次启动模拟器）。在该版本的 WebKit 源码中，页面的 Safe Browsing 检查未结束时 prompt 会等待；有系统日志的两个失败进程里，该检查没有收到回复。因此测试使用 `cylTestConfiguration()`（`Tests/CYLWebViewControllerTests/CYLWebViewTestSupport.swift`），它在 iOS 27 及以上关闭该设置；库与应用保持默认值。同一模拟器上的另一个限制：短时间内在窗口里显示约十个 WebView 之后，下一个页面收不到应答，普通 `WKWebView` 与 Demo App 也一样；采样显示十个线程在系统 Screen Time 客户端中等待。我们未测试什么能消除此限制。Demo App 中 `document.cookie` 读取、同步 `XMLHttpRequest` 与同步桥接调用在两次检查中都收到应答。未在真机上检查。所以测试尽量只用一个 WebView。含 31、16、15、14 个测试的整类在一次 `xcodebuild` 调用中通过（`1ca3555`）。
- **[EN]** On iOS 26.5 a web view in no window stops answering `evaluateJavaScript` about a second after its page loaded, also a plain `WKWebView`; the tests that use a loaded page show their web view in a window.
- **[CN]** iOS 26.5 上，不在任何窗口中的 WebView 在页面加载后约一秒停止应答 `evaluateJavaScript`，普通 `WKWebView` 也一样；使用已加载页面的测试把 WebView 显示在窗口中。
- **[EN]** To run: boot the simulator, then `xcrun simctl bootstatus <udid> -b`, then start `python3 -m http.server 8099 --bind 127.0.0.1` in a folder of your own; without the server 3 tests are skipped.
- **[CN]** 运行方法：启动模拟器，执行 `xcrun simctl bootstatus <udid> -b`，再在自己的目录中启动 `python3 -m http.server 8099 --bind 127.0.0.1`；没有该服务时跳过 3 个测试。

## TODO

- **Status: 67 / 100.** Remaining: a green run of every job on GitHub's runners (25 points), the Android demo build run once (3), a job for the HarmonyOS build (5). `spm`, `demo` and
  `android-demo` have since run on GitHub (`spm` passed at `1ca3555`, `demo` at `e199f3e`); no `unit-tests` run is
  recorded. Fix what fails there before calling this DONE.
- `unit-tests`: the review of pull request 1 asks for tests that are not written yet (sync call to an unknown module,
  `document.cookie = 'a=1'` read back). They belong to the Swift package and need a Mac to write and run; this CI runs
  them once they exist.
- Not covered by any job: the HarmonyOS ArkTS build (`hvigorw`, needs DevEco), the WeChat DevTools UI, emulator runs of
  the shared demo page. They stay manual (docs/CrossPlatform.md).
- `TS/package.json` names exact versions of its tools since 2026-12-24, and there is no lock file: `js-bundle` rebuilds
  with the same rollup / TypeScript / tslib every time (packages that these tools depend on can still move). To update a
  tool, change its version, rebuild and commit; `scripts/ci-config.test.js` fails on a version range. The comparison
  ignores CRLF (tslib 2.9 ships CRLF).
- **[CN]** `TS/package.json` 自 2026-12-24 起写明工具的精确版本，没有锁文件：`js-bundle` 每次用同样的 rollup / TypeScript /
  tslib 重新构建（这些工具依赖的包仍可能变动）。要升级工具时改版本号、重新构建并提交；版本写成范围时
  `scripts/ci-config.test.js` 失败。比较时忽略 CRLF（tslib 2.9 使用 CRLF）。
- Dry run of 2026-12-21 (Linux; ci-cd rule 6): `scripts/sync-spm-mirror.sh` against a local bare repository ran twice (second run wrote nothing); `node --test` of the shared scripts ran. Not run: the iOS jobs, `android-demo`, the HarmonyOS build (no Mac, no SDK here). CI gained `:app:testDebugUnitTest` in #71. / 2026-12-21 干跑：Linux 上运行了发布脚本（本地裸仓库，第二次不写入）与 `node --test`；iOS 任务、Android Demo、鸿蒙构建未运行。
- Dry run of 2026-12-24 (Mac; before the push of this change): `node --test scripts/*.test.js` (51 of 51), `scripts/sync-bridge-js.js --check`, `scripts/tests/ci-docs-only-test.sh`, `shellcheck`, `scripts/ts-bundle-check.sh` with the exact versions. Not run: every Gradle, APK, Flutter and Xcode build, the new device test compile step included (CI runs it). / 2026-12-24 干跑（Mac，推送前）：运行了脚本测试、同步检查、shellcheck 与 JavaScript 包检查；未运行任何 Gradle、APK、Flutter 与 Xcode 构建（含新增的设备测试编译步骤，由 CI 运行）。
