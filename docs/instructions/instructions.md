# Instruction files: tags and the 200-line limit (tag: `instructions`)

Added 2026-11-22 by the owner. Applies to every instruction file of this repository: `AGENTS.md` (loaded through
`CLAUDE.md`), `docs/instructions.md`, and any agent file added later (for example a `CLAUDE.md`
with content of its own).

1. **Classify by tag.** Every rule belongs to one tag, a keyword such as `testing`, `macos` (macOS-only scenarios), `documentation`, `git`, `code`. Each tag is a visible heading in the
   instruction file, written `## <Title> (tag: `<tag>`)`; no tag heading is hidden or folded away.
2. **200 lines at most.** An instruction file stays under 200 lines. When a tag's content does not fit, the heading keeps
   a short summary and the rest moves to `docs/instructions/<tag>.md` (one file per tag), linked from the heading with a
   relative path (`docs/instructions/<tag>.md` from the repository root).
3. **Read on demand.** The summary under each heading is always read; the tag's file is opened when a task touches the
   tag (its keyword, platform or scenario), so the detail is read only when it is needed.
4. **Moving text.** Rules are moved verbatim, never dropped; a new rule goes under its tag's heading (summary) and into
   the tag's file (full text). A new tag gets a heading, a row in the tag table of `AGENTS.md` and its own file.
5. **Read-in-full files (added 2026-11-22, owner).** A file the owner marks as "read in full" (today
   [behavioral.md](behavioral.md),
   tag `behavioral`) is linked at the very top of the root instruction files (`AGENTS.md`; `CLAUDE.md`
   loads `AGENTS.md`) under its own tag heading, with the words "read in full"; it is read completely before any task,
   not only when its tag is triggered. When a root instruction file would pass 200 lines, the overflow goes to the
   matching file in `docs/instructions/` first.
6. **Read a tag file in full before its operations (added 2026-11-22, owner).** Before any git operation (commit,
   push, pull, rebase, merge, branch, tag, reset, pull request), read [git.md](git.md) (tag `git`) in full, every line,
   then run the git command. The `git` heading of `AGENTS.md` repeats this. The same holds for examples (added
   2026-12-12, owner: "执行example 操作前，必须全文阅读example 对应的tag文件。再进行example操作。"): before any work on an example
   or a demo of any platform (code, configuration, build, run, screenshot), read [examples.md](examples.md) (tag
   `examples`) in full, every line, then do the work. The `examples` heading of `AGENTS.md` repeats this. The same holds for CI/CD (added
   2026-12-18, owner: "执行ci cd 操作前，必须全文阅读ci cd 对应的tag文件。再进行ci cd操作。"): before any CI/CD operation (a workflow, a CI
   script, the release or mirror script, a dry run of the local CI), read [ci-cd.md](ci-cd.md) (tag `ci-cd`) in full, every line,
   then do the operation. The `ci-cd` heading of `AGENTS.md` repeats this.
7. **Check.** `wc -l AGENTS.md docs/instructions.md` prints no file above 200 lines.

Current tags and files: the table at the top of [AGENTS.md](../../AGENTS.md).
