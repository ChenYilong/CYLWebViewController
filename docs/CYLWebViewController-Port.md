# CYLWebViewController port of KKJSBridge / KKJSBridge 移植任务

Branch: `feat/cylwebview-port`. Task log (AGENTS.md, tag `task-workflow`): every task is written here before it starts,
and turned into `DONE` with its evidence at the end.

## Context / 背景

- **[EN]** The repository used to hold the 2015 CYLWebViewController demo (Safari-like toolbar, PureLayout). The owner
  copied in KKJSBridge 1.3.9 (karosLi/KKJSBridge, MIT, upstream HEAD `477e62e`, byte-identical except `README.md`), the
  old demo now lives in `CYLWebViewControllerExample/`, and the instruction files (`AGENTS.md`, `CLAUDE.md`, `docs/`)
  were copied from CYLTabBarController. `issues/` holds 22 saved upstream issue pages and a Notion export of the
  owner's WKWebView talks (`issues/enhancement/`); it stays out of git (personal export, third-party slides).
- **[CN]** 仓库原为 2015 年的 CYLWebViewController 示例。负责人拷入了 KKJSBridge 1.3.9（MIT），旧示例移到
  `CYLWebViewControllerExample/`，说明文件从 CYLTabBarController 拷来。`issues/` 不入库。

## Owner prompt (verbatim) / 负责人原话

> 任务1 ， 将从CYLTabBarController copy  过来的docs 以及instructions相关文件（agents claude ）将其改造为CYLWebViewController 专属。 任务2 ， 根据 issues 文件夹， 修复里面所有的issues。 任务3， 根据命名规范， 完成文件名， 方法名的修改。任务4， 更具 enhancement/Volumes/obsidian/chenyilong/chenyilong/CYLWebViewController/issues/enhancement 文件夹完成里面的待修复部分。以及优化部分。

English: Task 1, turn the docs and instruction files (AGENTS, CLAUDE) copied from CYLTabBarController into
CYLWebViewController-specific ones. Task 2, fix all issues in the `issues` folder. Task 3, rename files and methods
by the naming rules. Task 4, implement the to-fix and optimization parts of `issues/enhancement`.

## Decisions (owner may overrule) / 决策

1. Work on `feat/cylwebview-port`, never on `master`; one pull request.
2. Baseline commit = upstream code unchanged + upstream `LICENSE` (MIT, Copyright (c) 2019 Karosli) kept verbatim.
3. Tab-bar documents copied into `docs/` (202 MB with images) are not committed; they stay in CYLTabBarController.
4. The core stays Objective-C (surgical port); no Swift rewrite was asked for.
5. Renaming `KK` to `CYL` keeps the old JS global `window.KKJSBridge` as an alias so existing H5 pages keep working.
6. The iOS deployment target is raised from 8.0 to 15.0: current Xcode cannot build below it.
7. Wire strings (`KKJSBridgeMessage` handler, `window.prompt` key `KKJSBridge`, `KKJSBridge-RequestId`, the
   `window.KKJSBridge` global) stay unchanged in the rename; `window.CYLJSBridge` is added as an alias.
8. Private-API Cookie Hook ideas from `issues/enhancement` ship opt-in, off by default.

## Rubric / 评分

| Task | 100 | 60 |
|:---|:---|:---|
| 1 docs + instructions | AGENTS/CLAUDE/instructions describe this library only; every path they name exists; no tab-bar terms left | AGENTS/CLAUDE rewritten; tab-bar docs removed |
| 2 issues | every one of 22 issues has a row: fixed with a test, or answered in FAQ, or not reproducible with reason | every real defect (#65 #75 #81 #87 #79 #67 #71) fixed or documented |
| 3 naming | no `KK` prefix in file, class, method names; builds; JS global aliased | core classes and files renamed; builds |
| 4 enhancement | each to-fix item implemented or recorded as out of scope with reason | form-submit body loss + cookie notes handled |

## TODO

- [x] Task 1 DONE (score 90): `AGENTS.md`, `docs/instructions.md`, `docs/README.md`, `CHANGELOG.md` and the tag files
  rewritten for this library; 9 tab-bar tag files and every tab-bar document / image removed (all were byte-identical
  copies of `CYLTabBarController/docs` and `CYLTabBarController/assets`, checked with `diff -rq` and `cmp`).
  Missing 10: `docs/Issues.md`, `docs/FAQ.md`, `docs/Enhancements.md` named by the rules are written in tasks 2 and 4;
  `README.md` is rewritten after the rename (task 3).
- [ ] Task 2 (code written, score 70 until the test batch passes): 9 code fixes (#64 #65 #66 #75 #78 #81 #87, plus
  #71 / #79 hardening), upstream PR #72 ported, 3 more defects; every issue has a row in `docs/Issues.md`; answers in
  `docs/FAQ.md`; tests in `Tests/CYLWebViewControllerIssueTests.m`. TypeScript toolchain pinned (TypeScript 4.9,
  rollup 2.79, plugin-typescript 8.5; the 2020 versions no longer build), `TS/dist` and `JS/` rebuilt from `TS/src`.
- [ ] Task 3
- [ ] Task 4
