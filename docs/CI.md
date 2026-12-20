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
| `ios.yml` | `js-bundle` | both bundles (`CYLJSBridgeAJAXProtocolHook.js` from `src/index.ts`, `CYLJSBridgeAJAXHook.js` from `src/indexold.ts`) in `TS/dist` and `Sources/CYLWebViewController/Resources/` are what `TS/src` builds (`scripts/ts-bundle-check.sh`) | ran: passes on `368cdc2`; fails after a code change in `src/index.ts`, and after one in `src/indexold.ts` |
| `ios.yml` | `spm` | `swift package dump-package`; `xcodebuild build -scheme CYLWebViewController` for the iOS simulator | macOS only: not run |
| `ios.yml` | `unit-tests` | the package tests (`scripts/unit-tests.sh`, 20 tests at `74b97cf` per the port log) on the newest iPhone simulator | macOS only: not run |
| `ios.yml` | `demo` | `CYLWebViewControllerDemo` builds with the local package (`scripts/ci-build-example.sh`) | macOS only: not run |
| `cross-platform.yml` | `bridge-script` | bridge script copies, wire protocol, HarmonyOS, Mini Program and React Native dispatcher tests (pull request 2); since 2026-12-13 also the Ajax hook: the unit tests of `cyl-ajax-hook` on the merged engine (`TS/test/ajax-hook-engine.test.js`, 18 tests) and the bridge hook (`TS/test/ajax-hook-bridge.test.js`, 22 tests), and the generated Ajax hook script of Android (`CrossPlatform/bridge-js/test/ajax-hook-script.test.js`, 4 tests), see [AjaxHook.md](AjaxHook.md); the `android` job runs the 19 tests of the native `ajax` module (`CYLJSBridgeAjaxModuleTest`) | green on GitHub at `368cdc2` |
| `cross-platform.yml` | `android` | `:cylwebview:testDebugUnitTest` (pull request 2); since 2026-12-20 also `:app:testDebugUnitTest` (the example's JVM tests: Test panel model, example server, Showcase), which no job ran before. [CN] 自 2026-12-20 起还运行 `:app:testDebugUnitTest`（示例的 JVM 测试），此前没有任务运行它们 | `:cylwebview` part green on GitHub at `368cdc2`; the `:app` part ran locally on Windows (JDK 17, Gradle 9.4.1, see docs/Examples.md), its first CI run is this pull request |
| `cross-platform.yml` | `android-demo` | `:app:assembleDebug`, retried only on a Maven Central 429 (the JitPack-only groups `com.github.ChenYilong…` are never asked from Maven Central: `exclusiveContent` in `Example-Android/settings.gradle.kts`) | not run (no Android SDK here) |
| `cross-platform.yml` | `react-native-types` | `tsc -p tsconfig.build.json` (the library without `example/`) and the dispatcher tests | ran: clean, 9/9 |
| `cross-platform.yml` | `flutter` | `flutter pub get`, `flutter analyze`, `flutter test` | ran (Flutter 3.50.3): no issues, 15/15 |

**[CN]** `ios.yml` 参照 CYLTabBarController 的 iOS CI：`changes` 任务让只改文档的推送跳过其余任务；`shellcheck` 检查脚本并运行
`ci-docs-only.sh` 的测试用例；`js-bundle` 保证发布的 JavaScript 与 `TS/src` 的构建结果一致；`spm`、`unit-tests`、`demo` 在 macOS
runner 上编译库、运行包测试、编译 Demo。`cross-platform.yml`（PR 2 新增）追加了 Android Demo 构建、React Native 类型检查与 Flutter
的 analyze / test。表中“Verified here”一列说明哪些步骤已在 Linux 上实际运行过。

Not copied from CYLTabBarController: the Carthage, analyzer, release, publish and screenshot jobs (this package has no
Carthage framework, no release workflow and no screenshot tests yet).
未照搬：Carthage、静态分析、发布与截图任务（本包尚无 Carthage framework、发布流程与截图测试）。

## TODO

- **Status: 67 / 100.** Remaining: a green run of every job on GitHub's runners (25 points), the Android demo build run once (3), a job for the HarmonyOS build (5). The macOS jobs (`spm`,
  `unit-tests`, `demo`) and `android-demo` have never run; the first pull request or `master` push that carries these
  files runs them. Fix what fails there before calling this DONE.
- `unit-tests`: the review of pull request 1 asks for tests that are not written yet (sync call to an unknown module,
  `document.cookie = 'a=1'` read back). They belong to the Swift package and need a Mac to write and run; this CI runs
  them once they exist.
- Not covered by any job: the HarmonyOS ArkTS build (`hvigorw`, needs DevEco), the WeChat DevTools UI, emulator runs of
  the shared demo page. They stay manual (docs/CrossPlatform.md).
- `TS/` has no lock file, so `js-bundle` rebuilds with the newest matching rollup / TypeScript / tslib; it ignores CRLF
  (tslib 2.9 ships CRLF). A new tool version that changes the output fails the job: then rebuild and commit.
