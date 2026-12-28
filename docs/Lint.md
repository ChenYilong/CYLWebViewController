# Lint / 静态检查

## Run / 运行

```sh
bash scripts/lint.sh              # [EN] every step this machine can run / [CN] 本机能运行的全部步骤
bash scripts/lint.sh swift shell  # [EN] chosen steps; each must run / [CN] 指定步骤，且必须运行
```

- **[EN]** Exit 0: no finding on new lines; 1: findings on new lines; 2: a tool could not run. "New" means changed since `LINT_BASE` (default: the merge base with `origin/master`); untracked files are new as a whole. Reports are in `build/lint/`. Tools are pinned and downloaded on first use.
- **[CN]** 退出码 0：新行上无发现；1：新行上有发现；2：工具未能运行。“新”指自 `LINT_BASE`（默认与 `origin/master` 的合并基点）以来修改的行；未跟踪文件整体视为新代码。报告在 `build/lint/`。工具版本固定，首次使用时下载。

## Tools and rules / 工具与规则

| Language / 语言 | Tool / 工具 | Profile / 规则集 | Findings in the tree / 全仓库发现数（2026-12-26） |
|:---|:---|:---|---:|
| JavaScript, TypeScript, TSX (Mini Program, React Native, scripts) | ESLint 10, typescript-eslint, eslint-plugin-sonarjs, react-hooks | `lint/eslint.config.mjs`: recommended sets; sonarjs is SonarSource's own JS/TS rules | 888 (`.ts` 666, `.js` 111, `.mjs` 106, `.tsx` 5) |
| Swift | SwiftLint 0.65.1 | `lint/swiftlint.yml`: defaults and bug-finding opt-in rules | 165 |
| Kotlin, `.gradle.kts` | detekt 1.23.8 | `lint/detekt.yml` on the default sets | 112 |
| Android XML, manifests, resources (`Example-Android`) | Android Lint | defaults; `lint/android-lint.init.gradle` | 35 |
| Dart | `dart analyze` | `flutter_lints` and bug rules in the two `analysis_options.yaml` | 0 |
| ArkTS | DevEco Code Linter | `lint/code-linter.json5`: typescript-eslint, performance, security, correctness | 9 |
| Python | Ruff | `lint/ruff.toml`: E, F, W, B, S (Bandit), SIM, C90, UP | 119 |
| Shell | ShellCheck 0.12.0 | every `.sh` file | 3 |
| GitHub workflows | actionlint 1.7.12 | defaults, with ShellCheck on `run:` | 0 |
| YAML | yamllint | `lint/yamllint.yml` | 0 |
| XML, plist, storyboard | xmllint | well-formed | 0 |
| JSON, JSON5 | `lint/check-json.mjs` | parses | 0 |
| Markdown | markdownlint-cli2 | `lint/markdownlint-cli2.jsonc`: broken links, images and tables only | 35 |

**[EN]** The findings in the tree are existing code; this change fixes none of them and the gate ignores them. There is no baseline file.

**[CN]** 全仓库发现来自既有代码；本次改动不修复任何一项，门禁忽略它们。没有基线文件。

### Turned off / 关闭的规则

| Rule / 规则 | Why / 原因 |
|:---|:---|
| All typed ESLint rules / 全部类型感知规则 | **[EN]** need every package installed; the React Native workspace cannot be installed with npm **[CN]** 需安装全部包，React Native 工作区无法用 npm 安装 |
| ESLint `no-require-imports` | **[EN]** CommonJS is used on purpose **[CN]** 有意使用 CommonJS |
| ESLint `sonarjs/todo-tag`, SwiftLint `todo`, detekt `ForbiddenComment` | **[EN]** the repository records open work in TODO notes **[CN]** 仓库用 TODO 记录未完成工作 |
| ESLint `no-var`, `prefer-rest-params`, `prefer-spread`, `no-this-alias` in injected page scripts / 注入脚本 | **[EN]** they stay ES5 **[CN]** 保持 ES5 |
| SwiftLint `line_length`, `trailing_comma`, `trailing_whitespace`, `vertical_whitespace`, `opening_brace`; Ruff `E501`; detekt `MaxLineLength`; yamllint and markdownlint layout rules | **[EN]** layout, not defects **[CN]** 排版而非缺陷 |
| SwiftLint `identifier_name`, `type_name`; detekt `PackageNaming` | **[EN]** public names keep their published form **[CN]** 公开名称保持已发布形式 |
| detekt `MagicNumber`, `ReturnCount` | **[EN]** very frequent, not pointing at defects **[CN]** 命中过多且不指向缺陷 |
| Android Lint version age checks / 版本新旧检查 | **[EN]** their result changes without a code change **[CN]** 代码不变时结果也会变 |
| Dart `avoid_dynamic_calls`, `unawaited_futures` | **[EN]** existing tests would fail the manual `flutter analyze` job **[CN]** 既有测试会使手动 `flutter analyze` 任务失败 |

### Not linted / 未检查

- **[EN]** Objective-C (four `.m` / `.h` test and plugin files): clang-tidy needs compile flags; only the existing compile jobs cover them.
- **[CN]** Objective-C（4 个测试与插件 `.m` / `.h` 文件）：clang-tidy 需要编译参数；仅由现有编译任务覆盖。
- **[EN]** Java: the repository has no Java file. Groovy `.gradle` files (React Native): no rule set. `.wxml` / `.wxss`: no tool here.
- **[CN]** Java：仓库无 Java 文件。Groovy `.gradle`（React Native）：未配置规则。`.wxml` / `.wxss`：无可用工具。
- **[EN]** Android resources of the Flutter and React Native packages get the XML check only; Android Lint runs on `Example-Android`.
- **[CN]** Flutter 与 React Native 包的 Android 资源只做 XML 检查；Android Lint 只运行在 `Example-Android`。
- **[EN]** The only Python file is Python 2; Ruff cannot parse it, so Python is effectively not linted.
- **[CN]** 唯一的 Python 文件是 Python 2，Ruff 无法解析，等于未检查。
- **[EN]** SwiftLint and detekt have few vulnerability or security-hotspot rules: for Swift and Kotlin those two categories are covered only once SonarQube Cloud runs.
- **[CN]** SwiftLint 与 detekt 几乎没有漏洞、安全热点规则：Swift 与 Kotlin 的这两类要等 SonarQube Cloud 运行后才覆盖。
- **[EN]** Gate limit: a finding that an edit causes on an unchanged line (a variable that became unused) passes.
- **[CN]** 门禁局限：改动在未修改行上引发的发现（例如变量变为未使用）不会失败。
- **[EN]** ArkTS runs only where DevEco Studio is installed (not in CI). Built files and third-party code are excluded from ESLint.
- **[CN]** ArkTS 只在装有 DevEco Studio 的机器运行（CI 不运行）。构建产物与第三方代码不做 ESLint 检查。

## CI

- **[EN]** `.github/workflows/lint.yml`: job `lint` (all steps but Android and ArkTS) and job `android`. No test suite runs.
- **[CN]** `.github/workflows/lint.yml`：`lint` 任务（除 Android、ArkTS 外全部步骤）与 `android` 任务。不运行测试。

- **[EN]** As in the other workflows, `lint.yml` and `sonar.yml` run no job on a draft pull request, and a failed job cancels its run.
- **[CN]** 与其他 workflow 一样，`lint.yml` 与 `sonar.yml` 在草稿 PR 上不运行任务，任务失败时取消本次运行。

## SonarQube Cloud quality gate / 质量门禁

**[EN]** `.github/workflows/sonar.yml` runs the analysis of `sonar-project.properties` and waits for the gate. Without the secret `SONAR_TOKEN` it skips and succeeds. The gate is the built-in "Sonar way" (server side), on new code:

**[CN]** `.github/workflows/sonar.yml` 按 `sonar-project.properties` 分析并等待门禁结果。没有密钥 `SONAR_TOKEN` 时跳过并成功。门禁为服务端内置的 "Sonar way"，只针对新代码：

| Condition on new code / 新代码条件 | Value / 值 |
|:---|:---|
| Reliability, security, maintainability rating / 可靠性、安全性、可维护性评级 | A |
| Security hotspots reviewed / 安全热点已审查 | 100% |
| Duplicated lines / 重复行 | ≤ 3% |
| Coverage / 覆盖率 | ≥ 80%，**[EN]** not evaluated here (`sonar.coverage.exclusions`; not verified) **[CN]** 本仓库不评估（未验证） |

**[EN]** Owner steps (not done; no token was created or requested):
1. Import the repository in SonarQube Cloud (organization `chenyilong`; no project with key `ChenYilong_CYLWebViewController` answered on 2026-12-26).
2. Turn Automatic Analysis **off** for it (it conflicts with a CI analysis).
3. Check the project's New Code definition (the gate needs one for `master`; not verified).
4. Add the secret `SONAR_TOKEN`. The dashboard of a public project is public, including the imported findings.

Android Lint reports are not imported into SonarQube Cloud. No scan has run yet: only the skip path is tested.

**[CN]** 需 owner 完成（未做；未创建、未索要任何 token）：
1. 在 SonarQube Cloud 导入本仓库（组织 `chenyilong`；2026-12-26 时键 `ChenYilong_CYLWebViewController` 查不到项目）。
2. 关闭该项目的 Automatic Analysis（与 CI 分析冲突）。
3. 检查项目的 New Code 定义（`master` 的门禁需要；未验证）。
4. 添加密钥 `SONAR_TOKEN`。公开项目的面板是公开的，含导入的发现。

Android Lint 报告未导入 SonarQube Cloud。尚未运行过任何扫描：只测试了跳过路径。

## Task / 任务 (2026-12-26)

- **[EN]** Prompt (owner): "add lint for every platform and language in this repository, configured the way SonarCloud quality profiles and quality gates work." Reference: [Lint-Rules-Research.md](https://github.com/ChenYilong/CYLDeallocBlockExecutor/blob/master/docs/Lint-Rules-Research.md). Requirements: new-code gate; a sonar workflow that skips without a token; one local command; CI runs lint and compile checks only; no product behaviour change; report bugs instead of fixing them.
- **[CN]** 要求（owner）：“为本仓库每个平台与语言加 lint，按 SonarCloud 质量配置与质量门禁的方式配置。”新代码门禁；无 token 时跳过的 sonar 工作流；本地一条命令；CI 只做 lint 与编译检查；不改产品行为；发现缺陷只报告不修复。
- Rubric / 评分 (100 = DONE, never below 60): tools and profiles 40 (now 38: Objective-C and Groovy missing), one command 20, CI 20 (green run on GitHub), Sonar gate 20 (now 10: needs the owner steps).
- **TODO:** Objective-C lint (2 points); a Sonar run with a token (10 points, owner).
