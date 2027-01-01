# CI/CD and the dry run of local CI (tag: `ci-cd`)

Full text of the `ci-cd` rules; [AGENTS.md](../../AGENTS.md) keeps the summary. Added 2026-12-18 by the owner. **Read this file in full,
every line, before any CI/CD operation** ([instructions.md](instructions.md), rule 6): editing or running a workflow, a CI
script (`scripts/ci-*.sh`, `scripts/tests/`), the release or mirror script (`scripts/sync-spm-mirror.sh`), a dry run of
the local CI, or reading CI results to decide on a merge. Then do the CI/CD operation. The status of the jobs is in
[docs/CI.md](../CI.md); read it too.

- Prompt (verbatim, 2026-12-18): "执行ci cd 操作前，必须全文阅读ci cd 对应的tag文件。再进行ci cd操作。 进行dry run local ci的时候，优先使用mobai 进行模拟器操作，如果本地机器没有安装就安装并优先使用以此完成模拟器调试截图等行为：brew install mobai-app/tap/simslim"
- Prompt (English): "Before a CI/CD operation, read the tag file of CI/CD in full, then do the CI/CD operation. When doing a dry run of
  the local CI, prefer mobai for simulator work; if it is not installed on the local machine, install it and prefer it for the
  simulator debugging, screenshots and the like: brew install mobai-app/tap/simslim"
- Reading (this session's): "mobai" is the tool of that name's tap, `simslim` (formula `mobai-app/tap/simslim`). It slims a
  simulator by disabling background daemons so that more simulators run on one Mac. It has no screenshot command; the screenshot
  is taken with `xcrun simctl io <udid> screenshot <file>` on the simulator that simslim prepared.

## Rules

1. **Read first.** This file and [docs/CI.md](../CI.md) in full, then the workflow or script you are about to touch.
2. **A dry run of the local CI runs what the workflows run, on this machine, before anything is pushed.** In this order:
   1. The Linux-type steps of `.github/workflows/cross-platform.yml` and `ios.yml`, as written there (each `run:` line):
      `node scripts/sync-bridge-js.js --check`, `bash scripts/ts-bundle-check.sh`, the `node --test` lines, the HarmonyOS,
      Mini Program and React Native dispatcher tests, `shellcheck scripts/*.sh scripts/tests/*.sh`,
      `bash scripts/tests/ci-docs-only-test.sh`. Neither `act` nor Docker is used.
   2. The iOS jobs (`spm`, `unit-tests`, `demo`) on the Mac, from an APFS copy ([macos.md](macos.md)), on your own simulator.
      The other platforms (Android, Flutter, React Native, HarmonyOS, Mini Program) run on the Windows machine.
   3. Say which steps could not run (missing SDK, JDK, device) in the report; a step that did not run is never reported as passed.
   4. A dry run leaves the working tree as it found it: `scripts/ts-bundle-check.sh` rewrites the generated bundles (line endings only) and
      creates `TS/package-lock.json`. Run `git status` afterwards, restore the bundles with `git checkout --` and delete the lock file
      (never commit a `*.lock` or lock file of this kind).
3. **Simulator work in a dry run goes through simslim first.** If `simslim` is missing, install it with
   `brew install mobai-app/tap/simslim` and use it. On your own simulator (`xcrun simctl create`, by UDID, [macos.md](macos.md)):
   `simslim on <udid>` before the run, `simslim status <udid>` to confirm, `simslim off <udid>` when the simulator is kept.
   Take debugging screenshots with `xcrun simctl io <udid> screenshot <file>` and look at them before reporting. Delete only your own
   simulator. Never `simctl shutdown all`, never kill processes by name.
4. **A dry run of the release script never touches the real mirror**: `CYL_SPM_MIRROR_URL=<local bare repository>
   CYL_SPM_MIRROR_TAG=<x.y.z> CYL_SPM_SOURCE_SHA=<commit> bash scripts/sync-spm-mirror.sh master`, then run it again (the second run
   must write nothing). The real mirror, tags and releases are pushed only with the owner's word.
   **A JDK without `sudo`:** Android jobs need JDK 17 to 24 (Android Studio's own JDK is too new). `brew install --cask temurin@17` asks for a `sudo`
   password and `brew install openjdk@17` builds from source on Intel, so unpack the package instead:
   `pkgutil --expand-full <OpenJDK17U-jdk_x64_mac_hotspot_*.pkg> <dir>`, copy `temurin-17.jdk` into `~/Library/Java/JavaVirtualMachines/`; then
   `export JAVA_HOME=$(/usr/libexec/java_home -v 17)`. Android CI's SDK is at `/Volumes/MacData/Developer/AndroidSDK` on this Mac.
5. **Screenshots are evidence, not attachments**: they go to the image repository ([documentation.md](documentation.md)), never into this one.
6. **Record the dry run** in [docs/CI.md](../CI.md) (steps run, steps not run, date) when the CI changed.

## Draft pull requests run no CI (added 2026-12-28)

- **[EN]** Every workflow with a `pull_request` trigger skips its jobs while the pull request is a draft. Mark it ready to start CI.
- **[CN]** 带 `pull_request` 触发器的 workflow 在 PR 为草稿时跳过任务。标记为 ready 后开始运行 CI。
- **[EN]** The root jobs (`merge-conflicts`, and `changes`) have `if: github.event_name != 'pull_request' || github.event.pull_request.draft == false`; jobs
  that `need` it are skipped with it. A new `pull_request` workflow, or a new job without `needs`, takes the same condition.
  `push` and `workflow_dispatch` runs are not affected.
- **[CN]** 根任务（`merge-conflicts` 与 `changes`）带有上述条件，`needs` 它的任务随之跳过。新增的 `pull_request` workflow 或没有 `needs` 的新任务要带同样的条件。
  `push` 与 `workflow_dispatch` 不受影响。
- **[EN]** The trigger lists `ready_for_review` in `types`; without it, marking a pull request ready starts nothing until the next push.
- **[CN]** 触发器的 `types` 包含 `ready_for_review`；没有它，标记为 ready 后要等下一次推送才运行。

## A failed job stops the run (added 2026-12-28)

- **[EN]** In `ios.yml` and `cross-platform.yml`, a job's last step is `if: failure()` running `gh run cancel "$GITHUB_RUN_ID"`
  (`actions: write`). A new job takes the same step, after its `if: always()` steps. `ios.yml`'s `changes` needs none: every job needs it.
- **[CN]** `ios.yml` 与 `cross-platform.yml` 中，任务的最后一步是带 `if: failure()` 的 `gh run cancel "$GITHUB_RUN_ID"`（需要 `actions: write`）。
  新任务要带同样的步骤，放在 `if: always()` 步骤之后。`ios.yml` 的 `changes` 不需要：所有任务都依赖它。

## Merge conflicts stop CI (added 2026-12-28)

- **[EN]** In `ios.yml` and `cross-platform.yml` every job needs `merge-conflicts`, which fails when `git merge-tree --write-tree` of the
  base branch (`origin/<base>`, as it is when the job runs) and the head commit fails. A new job lists it in `needs`. `scripts/ci-changes.sh` does not count it as a tested job.
  GitHub already starts no `pull_request` run while a pull request has conflicts, so this job is a backstop.
- **[CN]** `ios.yml` 与 `cross-platform.yml` 中所有任务都依赖 `merge-conflicts`：对基线分支（任务运行时的 `origin/<base>`）与 head 提交执行
  `git merge-tree --write-tree`，失败时它失败。新任务要在 `needs` 中列出它。`scripts/ci-changes.sh` 不把它算作已测试的任务。PR 有冲突时 GitHub 本就不启动
  `pull_request` 运行，因此它只是兜底。
- **[EN]** Push and `workflow_dispatch`: the gate succeeds with its steps skipped. Do not move that condition to the job: a skipped job also
  skips every job that needs it.
- **[CN]** 推送与 `workflow_dispatch`：门禁任务跳过步骤并成功。不要把该条件移到任务上：任务被跳过时，`needs` 它的任务也会跳过。
- **[EN]** Before a push or any CI step by hand: check that the branch merges with its base (`git merge-tree --write-tree origin/<base> HEAD`
  exits 0, or `gh pr view <number> --json mergeable`). With a conflict, resolve it first.
- **[CN]** 推送或手动执行任何 CI 步骤之前：确认分支能与基线合并（`git merge-tree --write-tree origin/<base> HEAD` 退出码为 0，或
  `gh pr view <number> --json mergeable`）。有冲突时先解决。
