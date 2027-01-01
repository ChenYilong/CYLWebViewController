# Agent rules for this repository (any tool)

## Behavioral guidelines: read in full first (tag: `behavioral`)

- **You must read the `behavioral` reference doc in full, every line, before any task in this repository.** It holds the
  behavioral guidelines that reduce common LLM coding mistakes (think before coding, simplicity first, surgical changes,
  goal-driven execution). It applies to every task and every tag below.

CYLWebViewController is an iOS WKWebView library: a JSBridge (MessageHandler transport, modules, sync calls), Ajax /
Fetch / form body hooks so `NSURLProtocol` interception keeps request bodies, offline resources, Cookie sync between
the WebContent process and the app, and a reusable web view pool. It includes MIT licensed code (see `LICENSE`).
Read these before touching code:

- `docs/README.md`: the document index. `docs/CYLWebViewController-Port.md`: the port's task log and naming map.
- The `public` declarations under `Sources/CYLWebViewController/` are the public API.
- The JavaScript side is built from `TS/src` with rollup; the shipped files are in
  `Sources/CYLWebViewController/Resources/`.

When code and `docs/` disagree, code wins, then `docs/`. Fix the wrong one in the same change.

## Instruction format

Every rule has a tag. Each tag has a visible heading with its summary; the full text is in `docs/instructions/<tag>.md`,
linked in the final table as `reference` (not required; do not read by default): open it only when a task touches the
tag. Instruction files (this file, `docs/instructions.md`, `CLAUDE.md`) stay under 200 lines. Except for the final
table, no other part of this file may contain links.

## Task workflow and sessions (tag: `task-workflow`)

- Before any task: list the other sessions (`ListAgents`), avoid duplicate work, tell them the files you change.
- Record the task in the most relevant `docs/` file first (prompt verbatim plus English, a 100 / 60 rubric), score after
  each step, never stop below 60, print missing points as `TODO` at the end; `DONE` only at 100.
- Full rule: at reference of this tag (not required; do not read by default).

## Documentation (tag: `documentation`)

- Every new API, fix, limit, or demo updates its `docs/` file and `README.md` in the same change.
- Docs and comments are bilingual: `[EN]` and `[CN]`; read the `[EN]` part, write both.
- Attachments are not committed here: they go to the image repository `ChenYilong/ChenYilong`, folder
  `CYLWebViewController/docs/assets` (sibling clone `../ChenYilong`), and are linked by raw URL.
- Fixed upstream issues are listed in `docs/Issues.md` (one row each: status, fix, test); answers go to `docs/FAQ.md`.
- Full rule: at reference of this tag (not required; do not read by default).

## Code rules (tag: `code`)

- The iOS core, tests and examples are Swift (one SwiftPM target, `Sources/CYLWebViewController/`); public API keeps
  its Objective-C names (`@objc(CYL…)`, explicit selectors). Android code is Kotlin.
  One Objective-C test file calls the package by those names (`Tests/CYLWebViewControllerObjCTests/`).
- Fix bugs in the core, never only in the example; mark fixes with `FIX: issue #N` (upstream issue numbers).
- Prefixes: classes, protocols, functions and constants `CYL`; category methods and properties `cyl_`; no `KK` names in
  new code. Strings that cross the JS / native boundary change on both sides in one commit.
- Never change a JS fix only in the built `.js` file: change `TS/src` and rebuild (`npm run build` in `TS/`; it
  copies the result into `Sources/CYLWebViewController/Resources/`).
- Private API (for example `_saveCookies`, `browsingContextController`) stays behind an opt-in switch, off by default,
  with a public-API fallback.
- Full rule: at reference of this tag (not required; do not read by default).

## Upstream port (tag: `upstream`)

- Keep `LICENSE` (Copyright (c) 2019 Karosli) in every published package.
- Upstream open pull requests are reviewed and brought in when they do not break existing behavior; upstream open
  issues get a row in `docs/Issues.md` with a score.
- Full rule: at reference of this tag (not required; do not read by default).

## macOS only: Xcode, simulator, local builds (tag: `macos`)

- Clean before every build (new derived data folder). Build from an APFS copy under `/tmp/xpr` (the vault is exFAT and
  writes `._*` files). Use your own simulator by UDID; never shut down all simulators.
- Full rule: at reference of this tag (not required; do not read by default).

## Testing, CI and commands (tag: `testing`)

- Verify before pushing: the package tests (`xcodebuild test -scheme CYLWebViewController`), an `xcodebuild` of the
  demo, and `npm run build` when `TS/src` changed. Say what could not be verified.
- Full rule: at reference of this tag (not required; do not read by default).

## Git, commits and pull requests (tag: `git`)

- **Before any git operation, read the `git` reference doc in full, then run the git command.**
- `touch .git/NO_AUTO_SYNC` before every commit; Commitizen style (`feat: ✨`, `fix: 🐛`, `docs: 📝` …), English only,
  no personal email address in author, committer, message or trailers (a `By` line, if kept, has no address).
- On a branch other than `master` / `main`: commit and push at the end of every turn without asking; every branch with
  commits has an open pull request (ask when more than two are open).
- Never commit `._*` files, `*.lock` files, or `issues/` (a private export).
- Full rule: at reference of this tag (not required; do not read by default).

## CI/CD and the dry run of local CI (tag: `ci-cd`)

- **Before any CI/CD operation, read the `ci-cd` reference doc in full, then do the operation** (workflows, `scripts/ci-*.sh`,
  the release or mirror script, a dry run of the local CI, reading CI results to decide a merge).
- A dry run of the local CI runs the workflows' own steps on this machine (iOS on the Mac, the other platforms on the Windows machine).
- Simulator work in a dry run goes through `simslim` (mobai) first: `brew install mobai-app/tap/simslim` when missing, your own simulator by
  UDID, screenshots with `xcrun simctl io`. The release script is dry-run against a local bare repository, never the real mirror.
- Full rule: at reference of this tag (not required; do not read by default). Skill: `cyl-ci-dry-run`.

## Examples and demos (tag: `examples`)

- **Before any work on an example or a demo, read the `examples` reference doc in full, then do the work.**
- Every platform's example follows one design: a CYLTabBarController root from a configuration file, a Browser tab with a
  CYLSearchBarView, a Demos tab that is a CollectionViewClassifyMenu tag list, a self-check page behind the plus button.
- The three libraries are taken by commit, never by version; a missing capability goes into the core that owns it. iOS is the Mac session's.
- The URL address field is CYLSearch's `CYLSearchBarView` (a missing URL style is added in CYLSearch; the core depends on
  CYLSearch for the default field); the self-check list is a CollectionViewClassifyMenu tag list. Skill: `cyl-example-address-field`.
- **Every input box reuses CYLSearch, and every tag reuses the CVCM component** (owner, 2026-12-13): no platform text
  field, no system search bar, no chip or pill of your own; a missing style goes into the library that owns it.
- A tag list uses CVCM's default style with its default Liquid Glass and sets nothing else of the look; a wrong look is
  fixed in the library's core, never in the example (owner, 2026-12-13).
- Full rule: at reference of this tag (not required; do not read by default).

## Page load lifecycle and its libraries (tag: `lifecycle`)

- What the web view shows while a page loads, fails or refreshes comes from CYLTableViewPlaceHolder (HUD, error page,
  CYLRefresh), coordinated by CYLSearch together with the address field; a missing style is added there, cylplaceholder first.
- Page and HTML / JavaScript lifecycles go through CYLDeallocBlockExecutor. The core depends directly on CYLSearch and on
  CYLTabBarController (flat style, no Lottie; owner, 2026-12-13); CYLSearch never depends on CYLTabBarController.
- One 0→1 load progress value drives the top HUD bar and the animated search icon of `CYLSearchBarView` (built in for
  Lottie, GIF, Rive, PAG, SVGA; static image with frame animation without an engine; owner, 2026-12-14).
- Full rule: at reference of this tag (not required; do not read by default). Skill: `cyl-webview-lifecycle`.

## Tab bar and plus button (tag: `tabbar`)

- CYLTabBar is shown in the flat style with a plus button that runs a custom tap action (not a PlusChildViewController)
  and is larger than the other items.
- The plus button's context and the tab bar's context contain `CYLWeb`, which tells them apart from other projects'.
- Full rule: at reference of this tag (not required; do not read by default). Skill: `cyl-webview-tabbar`.

## Finding the document a prompt refers to (tag: `docs-lookup`)

- When a prompt mentions a related document without naming it, find it in memory and the conversation context first.
- If it is still unclear which document is meant, create a new document instead of searching for one.
- Full rule: at reference of this tag (not required; do not read by default).

## Learn-codebase runs (tag: `learn-codebase`)

- Before a `learn-codebase` run, read `docs/instructions/learn-codebase/README.md` in full, and this tag's file (output folder, claude-mem watch roots, routine).
- Full rule: at reference of this tag (not required; do not read by default).

## Skills mirror and Claude plugin, iOS (tag: `skills-mirror`)

- The integrator skills reach the Swift mirror through `scripts/sync-spm-mirror.sh`, run only when the owner asks, and are installed with `claude plugin`.
- Full rule: at reference of this tag (not required; do not read by default).

## Reply greeting (tag: `reply-greeting`)

- Start every reply with `Hi, <OS>/<project>:`; `<project>` is the Git project folder (`CYLWebViewController`).
- Full rule: at reference of this tag (not required; do not read by default).

## How this file is organized (tag: `instructions`)

- This file is the compact index. Each tag heading gives the summary; the final table gives the `reference` link.
- Full rule: at reference of this tag (not required; do not read by default).

## Tag reference

| Tag | Heading | Reference (not required; do not read by default) |
|:---|:---|:---|
| `behavioral` | Behavioral guidelines: read in full first | [reference](docs/instructions/behavioral.md) (not required; do not read by default) |
| `task-workflow` | Task workflow and sessions | [reference](docs/instructions/task-workflow.md) (not required; do not read by default) |
| `documentation` | Documentation | [reference](docs/instructions/documentation.md) (not required; do not read by default) |
| `code` | Code rules | [reference](docs/instructions/code.md) (not required; do not read by default) |
| `upstream` | Upstream port | [reference](docs/instructions/upstream.md) (not required; do not read by default) |
| `macos` | macOS only: Xcode, simulator, local builds | [reference](docs/instructions/macos.md) (not required; do not read by default) |
| `testing` | Testing, CI and commands | [reference](docs/instructions/testing.md) (not required; do not read by default) |
| `git` | Git, commits and pull requests | [reference](docs/instructions/git.md) (not required; do not read by default) |
| `ci-cd` | CI/CD and the dry run of local CI | [reference](docs/instructions/ci-cd.md) (not required; do not read by default) |
| `examples` | Examples and demos | [reference](docs/instructions/examples.md) (not required; do not read by default) |
| `lifecycle` | Page load lifecycle and its libraries | [reference](docs/instructions/lifecycle.md) (not required; do not read by default) |
| `tabbar` | Tab bar and plus button | [reference](docs/instructions/tabbar.md) (not required; do not read by default) |
| `docs-lookup` | Finding the document a prompt refers to | [reference](docs/instructions/docs-lookup.md) (not required; do not read by default) |
| `learn-codebase` | Learn-codebase runs | [reference](docs/instructions/learn-codebase.md) (not required; do not read by default) |
| `skills-mirror` | Skills mirror and Claude plugin, iOS | [reference](docs/instructions/skills-mirror.md) (not required; do not read by default) |
| `reply-greeting` | Reply greeting | [reference](docs/instructions/reply-greeting.md) (not required; do not read by default) |
| `instructions` | How this file is organized | [reference](docs/instructions/instructions.md) (not required; do not read by default) |
