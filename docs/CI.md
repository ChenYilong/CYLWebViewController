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
| `ios.yml` | `spm` | `swift package dump-package`; `xcodebuild build -scheme CYLWebViewController` for the iOS simulator; since 2026-12-23 `xcodebuild build-for-testing -scheme CYLWebViewController-Package` (every product and test target, runs nothing) | green on CI for the library build before; the `build-for-testing` step: first run is this pull request |
| `ios.yml` | `unit-tests` | the package tests (`scripts/unit-tests.sh`, 20 tests at `74b97cf` per the port log) on the newest iPhone simulator | macOS only: not run |
| `ios.yml` | `demo` | `CYLWebViewControllerDemo` builds with the local package (`scripts/ci-build-example.sh`) | macOS only: not run |
| `cross-platform.yml` | `bridge-script` | bridge script copies, wire protocol, HarmonyOS, Mini Program and React Native dispatcher tests (pull request 2); since 2026-12-13 also the Ajax hook: the unit tests of `cyl-ajax-hook` on the merged engine (`TS/test/ajax-hook-engine.test.js`, 18 tests) and the bridge hook (`TS/test/ajax-hook-bridge.test.js`, 22 tests), and the generated Ajax hook script of Android (`CrossPlatform/bridge-js/test/ajax-hook-script.test.js`, 4 tests), see [AjaxHook.md](AjaxHook.md); the `android` job runs the 19 tests of the native `ajax` module (`CYLJSBridgeAjaxModuleTest`) | green on GitHub at `368cdc2` |
| `cross-platform.yml` | `android` | `:cylwebview:testDebugUnitTest` (pull request 2); since 2026-12-20 also `:app:testDebugUnitTest` (the example's JVM tests: Test panel model, example server, Showcase), which no job ran before. [CN] 自 2026-12-20 起还运行 `:app:testDebugUnitTest`（示例的 JVM 测试），此前没有任务运行它们 | `:cylwebview` part green on GitHub at `368cdc2`; the `:app` part ran locally on Windows (JDK 17, Gradle 9.4.1, see docs/Examples.md), its first CI run is this pull request |
| `cross-platform.yml` | `android-demo` | `:app:assembleDebug`, retried only on a Maven Central 429 (the JitPack-only groups `com.github.ChenYilong…` are never asked from Maven Central: `exclusiveContent` in `Example-Android/settings.gradle.kts`) | not run (no Android SDK here) |
| `cross-platform.yml` | `react-native-types` | `tsc -p tsconfig.build.json` (the library without `example/`); the dispatcher tests on a manual run only | ran: clean, 9/9 |
| `cross-platform.yml` | `flutter` | `flutter pub get`, `flutter analyze`, `flutter test` | ran (Flutter 3.50.3): no issues, 15/15 |
| `cross-platform.yml` | `flutter-example-apk` | `flutter build apk --release` (R8 on) of the Flutter example: the plugin compiles the Android core's sources, so a new core dependency shows up only here | debug build green in run 51271844596; release build: first run is this pull request |
| `cross-platform.yml` | `react-native-example-apk` | pinned sibling packages, `yarn install`, `./gradlew :app:assembleRelease` with R8 on (x86_64) of the React Native example: the plugin compiles the Android core's sources | passed on Windows at `ea773dc`; debug build green in run 51271844596; minified release: first run is this pull request |

**[CN]** `ios.yml` 参照 CYLTabBarController 的 iOS CI：`changes` 任务让只改文档的推送跳过其余任务；`shellcheck` 检查脚本并运行
`ci-docs-only.sh` 的测试用例；`js-bundle` 保证发布的 JavaScript 与 `TS/src` 的构建结果一致；`spm`、`unit-tests`、`demo` 在 macOS
runner 上编译库、运行包测试、编译 Demo。`cross-platform.yml`（PR 2 新增）追加了 Android Demo 构建、React Native 类型检查与 Flutter
的 analyze / test。表中“Verified here”一列说明哪些步骤已在 Linux 上实际运行过。

Not copied from CYLTabBarController: the Carthage, analyzer, release, publish and screenshot jobs (this package has no
Carthage framework, no release workflow and no screenshot tests yet).
未照搬：Carthage、静态分析、发布与截图任务（本包尚无 Carthage framework、发布流程与截图测试）。

## Test jobs are manual (owner, 2026-12-23) / 测试任务改为手动
- **[EN]** CI keeps only the compile checks: `ios.yml` `shellcheck`, `js-bundle`, `spm`, `demo`; `cross-platform.yml` `android-demo`, `android-r8`, `react-native-types`, `flutter-example-apk`, `react-native-example-apk`. The test jobs `ios.yml` `unit-tests` and `cross-platform.yml` `bridge-script`, `android`, `flutter` run only on a manual trigger (`gh workflow run ios.yml`, `gh workflow run cross-platform.yml`); on a push or pull request they are skipped. The integrator tests on its own machine. Job names are unchanged, so a required check keeps its name. Nothing was deleted. A push that changes only documents skips the compile jobs (`changes` job, `scripts/ci-changes.sh`).
- **[CN]** CI 只保留编译检查：`ios.yml` 的 `shellcheck`、`js-bundle`、`spm`、`demo`；`cross-platform.yml` 的 `android-demo`、`android-r8`、`react-native-types`、`flutter-example-apk`、`react-native-example-apk`。测试任务 `ios.yml` 的 `unit-tests` 与 `cross-platform.yml` 的 `bridge-script`、`android`、`flutter` 只在手动触发时运行（`gh workflow run ios.yml`、`gh workflow run cross-platform.yml`）；推送或 PR 时被跳过。集成者在自己的机器上测试。任务名未变，必需检查的名称不变。没有删除任何内容。只改文档的推送会跳过编译任务（`changes` 任务，`scripts/ci-changes.sh`）。
- **[EN]** Since 2026-12-23 the manual `cross-platform.yml` run also starts the React Native example's three Test panel files (with `react`, `react-test-renderer` and `typescript` installed above the Yarn workspace, Node 22), the Flutter example's tests, the Flutter Android plugin's Kotlin tests (`:cyl_web_view_controller:testDebugUnitTest`) and `scripts/tests/sync-spm-mirror-test.sh`; its concurrency group includes the event name, so a later push does not cancel it.
- **[CN]** 自 2026-12-23 起，手动触发的 `cross-platform.yml` 还运行 React Native 示例的三个测试面板测试文件（`react`、`react-test-renderer`、`typescript` 装在 Yarn workspace 之上，Node 22）、Flutter 示例的测试、Flutter Android 插件的 Kotlin 测试（`:cyl_web_view_controller:testDebugUnitTest`）与 `scripts/tests/sync-spm-mirror-test.sh`；并发组包含事件名，之后的推送不会取消它。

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
- **[EN]** iOS 27.2 simulator (24B8117): when a test shows its web view in a window, two things fail, both also with a plain `WKWebView` and without this library's code. A synchronous call from the page (`prompt()`, used by `syncCall`, `document.cookie` with the hook, and a synchronous `XMLHttpRequest`) usually gets no answer in the test process; 20 tests fail for this reason. The tests of `AjaxNoteCase`, whose web view is in no window, make synchronous requests and pass. In the demo app synchronous calls work. Every web view in a window leaves one thread blocked in the system's Screen Time client; on a 10-core Mac everything stalls after about ten live web views. The demo app has this limit too: with 15 pages kept open, page 10 got no answer to its request and pages 11 to 15 did not load. Not checked on a real device. Run a class in groups of at most 6 tests per `xcodebuild` call. iOS 26.5 has neither limit in the test runs.
- **[CN]** iOS 27.2 模拟器（24B8117）：测试把 WebView 显示在窗口中时，有两件事会失败；用普通 `WKWebView`、不带本库代码也一样。页面发出的同步调用（`prompt()`，`syncCall`、hook 下的 `document.cookie` 与同步 `XMLHttpRequest` 都用它）在测试进程中通常收不到应答，20 个测试因此失败。`AjaxNoteCase` 的测试（WebView 不在任何窗口中）会发同步请求并通过。Demo App 中同步调用正常。每个窗口中的 WebView 会让系统 Screen Time 客户端里的一个线程一直阻塞；10 核 Mac 上大约十个存活的 WebView 之后全部停滞。Demo App 也有这个限制：同时保留 15 个页面时，第 10 页的请求收不到应答，第 11 至 15 页无法加载。未在真机上检查。每次 `xcodebuild` 调用运行一个类中最多 6 个测试。测试运行中 iOS 26.5 没有这两个限制。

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
- Dry run of 2026-12-21 (Linux; ci-cd rule 6): `scripts/sync-spm-mirror.sh` against a local bare repository ran twice (second run wrote nothing); `node --test` of the shared scripts ran. Not run: the iOS jobs, `android-demo`, the HarmonyOS build (no Mac, no SDK here). CI gained `:app:testDebugUnitTest` in #71. / 2026-12-21 干跑：Linux 上运行了发布脚本（本地裸仓库，第二次不写入）与 `node --test`；iOS 任务、Android Demo、鸿蒙构建未运行。
