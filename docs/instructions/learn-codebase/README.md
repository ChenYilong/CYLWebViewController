# Codebase memory: learn-codebase notes, skills and the Swift mirror

> **AI agents: read this whole file, and the two files its sections 3, 4, 7, 9 and 10 point to ([learn-codebase.md](../learn-codebase.md), [skills-mirror.md](../skills-mirror.md)), before running `learn-codebase`.** It is written in English only, at the owner's request; this is an exception to the bilingual documentation rule of `AGENTS.md`. Ported from the same guide of another project of the owner (2026-12-16) and adapted to this repository.
>
> The claude-mem behaviour below was checked by the project it was ported from (claude-mem 17.0.2, 2026-11-29), from its minified source, logs and one real setup. It is not official documentation, and it was **not** re-checked for this repository. Check it again after an upgrade.

Placeholders: `<repo>` is the repository root, `<project>` the claude-mem project name, `<version>` the installed claude-mem version, `~` your home folder.

## 0. Before every run: check the watch root (preflight)

Run this check **before the first file is read**. The notes only reach claude-mem if `~/.claude-mem/settings.json` has a watch root for this repository; a run without it writes notes that are never imported.

The field is `CLAUDE_MEM_MEMORY_WATCH_ROOTS`: a **string** that holds a JSON array, one entry per project on this computer. It must contain an entry for this repository, and an entry for another project does not count. Example with placeholders (paths and names are yours; this repository's entry is the second one):

```json
"CLAUDE_MEM_MEMORY_WATCH_ROOTS": "[{\"path\":\"<other-repo>/docs/instructions/learn-codebase\",\"project\":\"<other-project>\"},{\"path\":\"<repo>/docs/instructions/learn-codebase\",\"project\":\"CYLWebViewController\"}]"
```

An entry belongs to this repository when **both** hold:

- its `path` resolves to `<repo>/docs/instructions/learn-codebase` (after `~` expansion), or to a folder that contains `OUTPUT_DIR` when the request names another output folder (section 3);
- its `project` is the project name of this repository (section 2, "Project name"; `CYLWebViewController` by default).

Check it with this read-only script. Save it outside the repository, run it **from inside `<repo>`**, with the output folder as an optional first argument and the project name as an optional second one:

```python
import json, os, pathlib, subprocess, sys

repo = pathlib.Path(subprocess.check_output(["git", "rev-parse", "--show-toplevel"], text=True, encoding="utf-8").strip()).resolve()
out = (repo / (sys.argv[1] if len(sys.argv) > 1 else "docs/instructions/learn-codebase/notes")).resolve()
project = sys.argv[2] if len(sys.argv) > 2 else repo.name
data_dir = pathlib.Path(os.environ.get("CLAUDE_MEM_DATA_DIR") or pathlib.Path.home() / ".claude-mem")
settings = data_dir / "settings.json"
data = json.loads(settings.read_text(encoding="utf-8-sig"))
raw = data.get("CLAUDE_MEM_MEMORY_WATCH_ROOTS") or ""
roots = json.loads(raw) if raw.strip() else []
for r in roots:
    root = pathlib.Path(r["path"]).expanduser().resolve()
    if r.get("project") == project and (out == root or root in out.parents):
        print("OK:", r["project"], "->", root)
        sys.exit(0)
print("MISSING: no watch root for project", project, "that contains", out)
print("Other entries:", [r.get("project") for r in roots])
sys.exit(1)
```

What to do with the result:

1. **`OK`:** go on with the run.
2. **`MISSING`:** stop. Do not read the code yet. Add the entry with the script in section 4.1 (it appends, keeps the other projects' entries and backs the file up), restart the worker (section 4.2), verify (section 4.3), and run this check again. Tell the owner that the worker was restarted, because it affects every session that uses claude-mem.
3. **The file or the field is missing, or it is not valid JSON:** stop and tell the owner; do not create or repair `settings.json` yourself.
4. **The entry has the right path but another `project`:** do not add a second entry for the same path. Tell the owner, because records would be saved under a project name that this repository's sessions do not search.

The check reads a file outside the repository (`~/.claude-mem/settings.json`); the owner asked for it, so it is allowed for this one file. Do not print other projects' paths or names into notes, commits or pull requests: they are machine-specific (section 5).

## 1. Notes in this folder

**Decision (2026-12-16): keep one set of notes, not one folder per run.** The notes live in `docs/instructions/learn-codebase/notes/` with stable file names. Each run updates only the files whose area changed, and no date appears in a folder or file name. The reasons are in section 7. No run has happened yet in this repository, so `notes/` does not exist; the first run creates it. (2026-12-24: run 1 merged in #29 on 2026-12-16, and `notes/` exists.)

- `notes/report.md` is the entry point: the commit that was read, the date, the state of each area, and the open leads.
- `notes/notes-<area>-<n>.md` are the per-area reading notes (one area per agent).
- `notes/CHANGES.md` is an append-only log with one short entry per run: date, commit range, areas re-read, skills updated, mirror commit. It is the only place where dates accumulate.
- **The notes are unverified.** Nothing was built, run or tested by reading. Defect claims are leads (some are guesses). Check the current code before acting.
- Each note starts with a header: the commit read, the date, and "unverified". If that commit is far behind `HEAD`, re-read before you trust the note.
- **Migration:** if an older dated folder (`learn-codebase-YYYY-MM-DD/`) ever exists, move it with `git mv` into `notes/` and update the files in place; git history keeps the old snapshot.

## 2. A new computer, and the project name

If the notes are already committed, you do **not** need to run `learn-codebase` again to get them into claude-mem: install claude-mem and [Bun](https://bun.sh) (the worker needs it), clone the repository, add the watch root (section 4), restart the worker and verify.

**Project name.** By default claude-mem names a project after the git repository's root folder, so a session started inside `<repo>` uses `CYLWebViewController`. A session started in a non-git parent folder uses the parent folder's name. `CLAUDE_MEM_PROJECT_NAME_SOURCE=git-remote` uses `owner/repo` from the `origin` remote instead. Start sessions in `<repo>`, and give the watch root the same project name.

## 3. Running `learn-codebase`: where the output goes

Moved verbatim to [docs/instructions/learn-codebase.md](../learn-codebase.md).

## 4. Configure `CLAUDE_MEM_MEMORY_WATCH_ROOTS`

Moved verbatim to [docs/instructions/learn-codebase.md](../learn-codebase.md). Sections 4.1 to 4.4 are there too.

## 5. Remove private information, then commit

**This repository is public. Get the owner's approval before the notes are committed.** A push cannot be reliably taken back.

1. **Follow the repository rules first:** add the `TODO` entry in `docs/Learn-Codebase-Skills-Mirror.md` (the task log of this setup) and push it, read `docs/instructions/git.md` in full, and check the open pull request. Leave machine paths out of a quoted prompt and say that you did.
2. **Leave out machine-specific files.** Anything about your computer's setup (claude-mem settings, database or log contents, other projects, session names) stays local unless the owner asks for it; then remove those details first. 
3. **Clean the text:**

| Remove | Replace with |
| --- | --- |
| Home folder paths, user name, cloud-drive folder names | `<home>`, or a path relative to the repository |
| Temporary folders, scratchpads, temporary worktree paths | Paths relative to the repository |
| Email addresses, tokens, keys, passwords | Remove them; a real secret that was already pushed must be revoked |
| Session IDs, local pipe or socket addresses, process IDs | Remove them |
| Names and details of unrelated private projects | Remove them |

4. **Scan.** Save this outside the repository as `scan_notes.py` and run `python3 <path>/scan_notes.py docs/instructions/learn-codebase`. It reads every file type and exits with 1 when something matches.

```python
import pathlib, re, sys

home_name = re.escape(pathlib.Path.home().name)
patterns = {
    "user name": rf"(?i)(?<![\w.]){home_name}(?![\w])",
    "home path": r"(?i)(?:[A-Z]:[\\/]+Users[\\/]|/(?:Users|home)/\w)",
    "drive path": r"(?<![A-Za-z])[A-Za-z]:(?:\\+|/)(?=\w)",
    "temp path": r"(?i)(?:AppData[\\/]|[\\/]scratchpad[\\/]|/private/var/\w|/tmp/\w)",
    "email": r"[\w.+-]+@[\w-]+\.[A-Za-z]{2,}",
    "secret": r"(?:ghp_[A-Za-z0-9]{20,}|github_pat_\w{20,}|(?<![A-Za-z])sk-[A-Za-z0-9_-]{20,}|AKIA[0-9A-Z]{16}|BEGIN [A-Z ]*PRIVATE KEY)",
    "assignment": r"(?i)(?:password|passwd|secret|token)\s*[=:]\s*['\"]?[A-Za-z0-9+/_-]{8,}",
}
hits = 0
for path in sorted(pathlib.Path(sys.argv[1]).rglob("*")):
    if not path.is_file():
        continue
    for number, line in enumerate(path.read_text(encoding="utf-8", errors="replace").splitlines(), 1):
        for name, pattern in patterns.items():
            match = re.search(pattern, line)
            if match:
                hits += 1
                print(f"{name}: {path}:{number}: {line[max(0, match.start() - 60):match.end() + 40]}")
    if path.suffix == ".md" and path.stat().st_size > 64 * 1024:
        print(f"over 64 KB (not ingested): {path}")
print("hits:", hits)
sys.exit(1 if hits else 0)
```

Check every hit by reading it. If your home folder name is a common word or your public GitHub handle, expect extra hits. Expect false positives such as the `sk-` inside a word like `Task-Log`; read each hit.

**A clean scan is not a review.** Patterns miss things; also read the files.

5. **Mark the notes.** Put a notice at the top of every note: the commit that was read, that nothing was built or tested, and that the claims are unverified. List what was checked and how.
6. **Commit and push** by the `git` rules (English Commitizen message, the owner's author line). Check that `docs/README.md` has a row for every document you added. Never use `git add -A` here: add the reviewed files by name, so local-only files stay out. Then mark the `TODO` done.

### Avoid the pull trap

Write and commit the notes **in the same checkout** that the watch root points at. If the notes stay untracked in the main checkout while cleaned copies are committed from a temporary worktree, `git pull` refuses to overwrite the untracked files. To recover:

1. Copy `docs/instructions/learn-codebase` to a backup folder outside the repository, check the copy, then remove the folder from the checkout.
2. Save or commit any other local changes without discarding them.
3. Pull.
4. Copy back only files that exist nowhere on the remote and must stay local, and keep them out of every commit.

## 6. Checklist (every run; sections 9 and 10 are the mirror and plugin steps)

- [ ] Preflight (section 0) printed `OK` for this repository and project name; if it printed `MISSING`, the watch root was added and the worker restarted first.
- [ ] Session started in `<repo>`; project name known; other sessions listed (`ListAgents`, `AGENTS.md`, tag `task-workflow`).
- [ ] `OUTPUT_DIR` and `SKILLS_DIR` given to every agent (section 3, request format); notes in `docs/instructions/learn-codebase/notes/` (in place, no date in names); `CHANGES.md` entry added.
- [ ] Every `.md` file is at most 64 KB; the folder is not git-ignored or registered as `work_product`.
- [ ] Watch root appended (not replaced), worker restarted, import verified in the log.
- [ ] Owner approved publishing; machine-specific files left out; scan run and files read.
- [ ] Every note marked unverified; the task log (`docs/Learn-Codebase-Skills-Mirror.md`) updated; committed and pushed.
- [ ] Skills updated for every changed public API or integration step (section 8), or the `CHANGES.md` entry says why none changed.
- [ ] `scripts/spm-mirror-README.md` refreshed from the verified skills (section 9); `.claude-plugin/plugin.json` lists every integrator skill (section 10); `claude plugin validate .` passes.
- [ ] Skill pull request merged, then `scripts/sync-spm-mirror.sh` run (owner's token), the mirror verified, its front page opened; mirror commit recorded in `CHANGES.md`.

## 7. Why one set of notes, not one folder per run (evaluation, 2026-12-16)

Moved verbatim to [docs/instructions/learn-codebase.md](../learn-codebase.md). The weekly and pre-release routine is there too.

## 8. Update the skills while reading

The notes are for us; the skills are what integrators and agents use to integrate the latest version. **Update the skills during the run, one area at a time, not in a batch at the end.**

Per area, the agent does this in order:

1. Read the area and write or update its note in `OUTPUT_DIR`.
2. For each fact that changes an integrator's view (a public symbol, a setting, a command, a requirement), **verify it** in the code or by running the check, then edit the matching skill below right away.
3. Add a line to the run's `CHANGES.md` entry: the skill file, what changed, how it was verified. Unverified leads stay in the note and never go into a skill.

Ownership avoids edit conflicts: each skill has one owning area (the table), and only the agent that reads that area edits that skill. A fact that belongs to another area's skill goes to `CHANGES.md` as a hand-off line, and the owner of that skill applies it. Keep every change small and local; never rewrite a whole skill. If the sandbox or a hook blocks writes to `SKILLS_DIR`, do not work around it: write the intended edits as a patch file in `OUTPUT_DIR`, list it in `CHANGES.md`, and ask the owner to apply it.

**Integrator and maintainer skills (decision 2026-12-16, the owner can change it).** An integrator skill is about using or integrating the component. A maintainer skill is about this repository's own process; it still reaches the mirror, but the plugin does not list it (section 10).

| Changed area (from the run) | Skill to update | Kind |
| --- | --- | --- |
| Public declarations under `Sources/CYLWebViewController/`, `Package.swift` (platforms, tools version, dependencies), `README.md`, JSBridge modules, Ajax / Fetch hooks, Cookie sync, web view pool, allowed origins | `docs/skills/cyl-integrate-webview/SKILL.md` (`cyl-integrate-webview`) | **integrator** |
| Address field, self-check list, any input box or tag in an example (`Example-*`, `CrossPlatform/*/example`, `CYLWebViewControllerDemo`) | `.agents/skills/cyl-example-address-field` | maintainer |
| Page load lifecycle: HUD, error page, refresh, CYLDealloc, the dependencies on CYLSearch and cylplaceholder | `.agents/skills/cyl-webview-lifecycle` | maintainer |
| Tab bar, plus button | `.agents/skills/cyl-webview-tabbar` | maintainer |

Why this split: `cyl-integrate-webview` is written for third-party apps (its own text says the repository's rules in `AGENTS.md` are none of their business); the other three begin with "Use when a task touches ..." an example, the lifecycle libraries or the tab bar, which is how this repository is developed. The integrator skill lives in `docs/skills/` (the README and many documents link to that path), so `plugin.json` points there and the mirror sync copies `docs/skills` as well.

Rules:

- Update a skill only for a **verified** change: a lead from the notes is not enough. The run is not finished until every changed area has its skill updated or a `CHANGES.md` line says why none changed.
- A skill states the version or commit it was last checked against, so an integrator can see whether it matches the release they use.
- Prefer fixing a stale skill over adding a new one; keep each skill short and link to the code and docs rather than copying them.
- The skill edits of a run go in the same pull request as the refreshed `scripts/spm-mirror-README.md`; the notes are committed only after the owner approves (section 5).

## 9. Sync the skills to the mirror repository

Moved verbatim to [docs/instructions/skills-mirror.md](../skills-mirror.md).

## 10. Use the skills with `claude plugin` (for integrators)

Moved verbatim to [docs/instructions/skills-mirror.md](../skills-mirror.md).
