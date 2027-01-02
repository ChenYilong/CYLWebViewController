# Learn-codebase guide, skills mirror and Claude plugin / learn-codebase 指南、skills 镜像与 Claude 插件

[EN] Task log of porting the "learn-codebase guide + skills mirror + claude plugin" setup of CYLTableViewPlaceHolder PR #91 to this repository. [CN] 把 CYLTableViewPlaceHolder PR #91 的“learn-codebase 指南 + skills 镜像 + claude 插件”方案移植到本仓库的任务记录。

## TODO: port the setup (2026-12-16, branch `docs/learn-codebase-skills-mirror`, source branch `master`)

- **User prompt (verbatim, condensed only where marked; it is English):**

  > Port the "learn-codebase guide + skills mirror + claude plugin" setup from ChenYilong/CYLTableViewPlaceHolder PR #91 to this project. Read that PR (gh pr view 91 --repo ChenYilong/CYLTableViewPlaceHolder, its diff and its comments) first, then adapt it. Follow this project's own AGENTS.md, CLAUDE.md and instructions.md (branch, pull request, commit rules, bilingual docs, file-size limits) before anything else.
  > 
  > VALUES (fill in; derive what you can from the repository, and ask only if you cannot): PROJECT, OWNER, MIRROR = <PROJECT>-Swift, SOURCE_BRANCH, INTEGRATOR_SKILLS (decide in step 5). [The values were left as placeholders; derived below.]
  > 
  > GOAL: After every learn-codebase run, the notes live in one stable place, the skills in .agents/skills/ are updated while reading, the skills reach the mirror repository, the mirror's README shows how to integrate the component with them, and integrators install them with "claude plugin".
  > 
  > STEPS (one branch from SOURCE_BRANCH and one pull request for all of it): 1. Guide docs/learn-codebase/README.md (English only; section 0 preflight of the claude-mem watch root, one stable notes set, OUTPUT_DIR / SKILLS_DIR request format, weekly and pre-release routine, evaluation table, skills updated while reading, changed-area-to-skill table, privacy rules, checklist). 2. Mirror sync script: extend its archive list with .agents/skills and .claude-plugin, only when the commit has them; shellcheck; document in section 9; if no sync script exists, build the smallest one (never force-push, only sync a pushed branch, record the source commit in the mirror commit message). 3. Mirror README template with an "Integrate with the agent skills" section. 4. Claude plugin: .claude-plugin/plugin.json and marketplace.json; claude plugin validate .; guide section 10. 5. Decide INTEGRATOR_SKILLS (maintainer skills sync to the mirror but are not listed in plugin.json). 6. Task log and docs; mark what is UNVERIFIED as TODO.
  > 
  > VERIFY (do not push to the real mirror in this pull request): shellcheck; dry run against a LOCAL bare repository with the mirror URL variable set inline; claude plugin validate . in the clone; the project's docs checks; commit message check for forbidden characters (perl); PR title and body describe ALL of it, including that it changes what a sync pushes to the mirror, and say the source branch.
  > 
  > HARD RULES: work in a git worktree from origin/<SOURCE_BRANCH>; no backticks in double-quoted shell strings (commit with -F, PR text with --body-file); never delete a remote branch of an open pull request; do not merge, publish, push to the mirror or change repository settings without the owner's explicit say-so (list those as owner items); public repository: no home paths, user names, machine names, tokens or other projects' paths; English commit messages in the project's commit format with the author line; report faithfully.
  > 
  > (Condensed by the agent for length; the full prompt is the reusable-prompt comment on PR #91 of the source project.)

- **Values derived:** PROJECT `CYLWebViewController`, OWNER `ChenYilong`, SOURCE_BRANCH `master`, MIRROR `CYLWebViewController-Swift`.
- **Differences from the source project (found by reading this repository):**
  - [EN] The mirror `ChenYilong/CYLWebViewController-Swift` does **not exist** (`gh repo view` cannot resolve it), there was no sync script, and there is no mirror secret. The prompt assumed all three. The script was built (smallest form, same rules); the repository and the token are owner items.
  - [EN] The only integrator skill, `cyl-integrate-webview`, lives in `docs/skills/` (linked from `README.md` and several documents), not in `.agents/skills/`. It stays there; `plugin.json` points at `./docs/skills/cyl-integrate-webview` and the sync also copies `docs/skills`. The three skills in `.agents/skills/` (`cyl-example-address-field`, `cyl-webview-lifecycle`, `cyl-webview-tabbar`) are maintainer skills.
  - [EN] The mirror keeps `Sources/` and `Tests/`, because `Package.swift` declares test targets with those paths. There is no release workflow; the sync is run by hand.
  - [EN] The guide is English only at the owner's request (an exception to the bilingual rule; the guide says so).
  - [EN] Found while reading: `docs/skills/cyl-integrate-webview/SKILL.md` said `swift-tools-version` 5.9; `Package.swift` says 6.1. Code wins: the skill now says 6.1.
- **Done:** `docs/learn-codebase/README.md` (sections 0 to 10), `scripts/sync-spm-mirror.sh`, `scripts/spm-mirror-README.md`, `.claude-plugin/plugin.json` and `marketplace.json`, the skill fix, `docs/README.md` row.
- **Rubric:** 100 = the first real sync puts the skills into the mirror and `claude plugin install` from it works; 60 = this pull request merged with the dry run and `claude plugin validate .` evidence below. Status: see the verification note at the end of this entry.
- **UNVERIFIED / TODO (owner items first):**
  1. Owner: create the public repository `ChenYilong/CYLWebViewController-Swift` (default branch `master`, description) and a fine-grained token with contents: write on it only; decide the secret name if a workflow will run the sync. **Repository DONE** (checked 2026-12-24: public, `master`; the token was not checked).
  2. First real sync (`scripts/sync-spm-mirror.sh master` after this pull request is merged), then open the mirror front page. **DONE** (tag `1.101.2` is on the mirror).
  3. `claude plugin marketplace add ...#<tag>` and `claude plugin install` from the real mirror; the `#<tag>` pin form is documented, not run. **DONE** 2026-12-16 according to Merge-Followups.md item 11 (install and the `#1.101.2` pin, in scratch projects; not tried in a live session). / **已完成** 2026-12-16，依据 Merge-Followups.md 第 11 项（在临时项目中安装并使用 `#1.101.2` 固定形式；未在真实会话中尝试）。
  4. First `learn-codebase` run with the new request format (no run has used it). **DONE** 2026-12-16 (PR 29, `docs/learn-codebase/notes/`). / **已完成** 2026-12-16（PR 29，`docs/learn-codebase/notes/`）。
  5. Tag `1.101.2` now exists on the source (`7f1a35f`) and the mirror (`a14b6e5`), 2026-12-16.

## TODO: split the guide over 200 lines (2026-12-27, branch `docs/split-learn-codebase-guide`)

- **User prompt (condensed by the agent; local path prefixes and agent IDs left out):**

  > Docs-only change. Goal: locate the instruction files of this project, confirm how each is categorised, and move the ones that are too long for the agent file rules into docs/instructions, together with the skill files and the learn-codebase files. Read the Git and ci/cd tag guides in full first. Any agent Claude file over 200 lines: relocate the content to docs/instructions/; keep each file at or under 200 lines; leave a short pointer in the root file; do not change the meaning of any rule. If docs/learn-codebase/README.md does not exist, create it, in English. Where the details match a platform, name it; do not guess. Commit on a new branch from master; no push, no pull request. Scan the staged diff for local paths, host names and private security findings. Also in the prompt: report a category table (path, category, line count); if a workflow file changes, its CI job must not run for draft pull requests; the request said to execute a command only once but gave no command, so none was run.

- [EN] Requirements and prompt are in English above. [CN] 中文摘要：查清说明类文件并分类；超过 200 行的移入 `docs/instructions/`；不改规则含义；只提交，不推送、不开 PR。
- **Rubric / 评分:** 100 = every file that could move without breaking tooling is at most 200 lines, moved text is verbatim, links resolve; 60 = guide split and verified. Score / 得分: 80 (owner decision below is open / 下面的决定待定).
- [EN] Result: `AGENTS.md` and `CLAUDE.md` were already under 200 lines. Guide sections 3, 4, 7 moved to [instructions/learn-codebase.md](instructions/learn-codebase.md), sections 9, 10 to [instructions/skills-mirror.md](instructions/skills-mirror.md). [CN] 结果：根说明文件本就少于 200 行；指南第 3、4、7、9、10 节已原文移出。
- **TODO** [EN] Not moved, owner decision (20 points): `docs/skills/cyl-integrate-webview/SKILL.md` (`plugin.json` points at it and the mirror sync does not copy `docs/instructions/`) and the four notes over 200 lines in `learn-codebase/notes/` (claude-mem watch root, stable file names). [CN] 未移动，由仓库主人决定：集成 skill（插件与镜像依赖其路径）和四个超过 200 行的笔记（监视目录与固定文件名）。

## DONE: skill path after the move to docs/instructions (2026-12-29, branch `chore/plugin-skills-path`)

- **User prompt (condensed by the agent; it is English):**

  > Update the skills plugin.json and docs after the move of skill files to docs/instructions. Change the skills entry ./docs/skills/cyl-integrate-webview to ./docs/instructions/integrator-skills/cyl-integrate-webview; do not change the version. Update other references to docs/skills in docs, README files, AGENTS.md, CLAUDE.md, skill files and scripts. Do not touch docs/learn-codebase or its watch path. Do not delete the docs/skills symlink. Validate the JSON and run the repository checks the touched files need. Open a pull request; do not merge.

- [CN] 技能文件移到 docs/instructions 后，更新 plugin.json 和文档中的路径；不改版本号，不动 docs/learn-codebase，不删除 docs/skills 符号链接；只开 PR，不合并。
- **Rubric / 评分:** 100 = source references name the real path, the mirror's plugin.json still resolves, the sync test passes; 60 = path changed and JSON valid. Score / 得分: 100.
- [EN] Result: the mirror has no `docs/instructions/`, so `scripts/sync-spm-mirror.sh` now rewrites the skill path in the mirror's `plugin.json` to `./docs/skills/`; the sync test checks it. Paths that describe the mirror stay `docs/skills/`. This entry supersedes the `plugin.json` path in the two entries above. [CN] 结果：镜像仓库没有 `docs/instructions/`，同步脚本把镜像中 `plugin.json` 的路径改写为 `./docs/skills/`，并有测试；描述镜像的路径保持不变。

## DONE: move the guide and notes to docs/instructions (2026-12-30, branch `chore/learn-codebase-path`)

- **User prompt (condensed by the agent; it is English):**

  > The other projects watch docs/instructions/learn-codebase, so move docs/learn-codebase there and open a pull request. Use git mv for all files and keep the tag file docs/instructions/learn-codebase.md. Update every reference to the old path; change paths only, not the notes content; history entries about past moves stay. Run the sync test and the checks the touched files need. Do not merge. Do not touch the claude-mem settings.

- [CN] 其他项目监视 docs/instructions/learn-codebase，因此把 docs/learn-codebase 移到该处并开 PR；只改路径，不改笔记内容；历史记录保持原样；不合并，不改 claude-mem 设置。
- **Rubric / 评分:** 100 = files moved with history, live references and relative links resolve, the sync test passes; 60 = files moved and live references updated. Score / 得分: 100.
- [EN] Result: moved; older entries in this file, in Merge-Followups.md and in `notes/` keep the old path as history. [CN] 结果：已移动；本文件旧条目、Merge-Followups.md 与 `notes/` 中的旧路径作为历史保留。
- **TODO** [EN] Owner item: a claude-mem watch root that still points at the old folder must be changed on each computer (guide section 4). [CN] 负责人事项：每台电脑上仍指向旧目录的 claude-mem 监视根需要修改（指南第 4 节）。
