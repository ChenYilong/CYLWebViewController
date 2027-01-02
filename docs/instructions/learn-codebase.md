# Running learn-codebase: output, claude-mem watch roots, routine (tag: `learn-codebase`)

Moved verbatim on 2026-12-27 from [docs/learn-codebase/README.md](learn-codebase/README.md) (200-line limit: see
[instructions.md](instructions.md)). Section numbers are those of that guide; a section not found here is in the guide. In the text below, "this folder" means
`docs/instructions/learn-codebase/`.

## 3. Running `learn-codebase`: where the output goes

The `learn-codebase` skill has no output path option, and no setting moves only the deliverables folder:

- claude-mem's deliverables bucket is `<data dir>/deliverables/<project>/`. The data folder is `CLAUDE_MEM_DATA_DIR` (default `~/.claude-mem`). Changing it moves **everything** (database, settings, logs), so do not change it for this.
- **So name the folder in your prompt.** The owner chooses it per request (see "Request format" below); with no path given, use `docs/instructions/learn-codebase/notes/`.

#### Request format

The owner's request carries two parameters. Both are read before the first file is read:

| Parameter | Meaning | Default |
| --- | --- | --- |
| `OUTPUT_DIR` | Folder, relative to the repository root (or absolute), where the notes, `report.md` and `CHANGES.md` are written | `docs/instructions/learn-codebase/notes/` |
| `SKILLS_DIR` | Folder(s) of the skills that are updated while reading | `.agents/skills/` (maintainer skills) and `docs/instructions/integrator-skills/` (the integrator skill, see section 8) |

Example request (replace the two values; a mode of `weekly` or `release <tag>` selects the routine in section 7):

```text
Read AGENTS.md and docs/instructions/learn-codebase/README.md, then run learn-codebase for this repository.
Mode: weekly            (or: release <tag>)
OUTPUT_DIR: docs/instructions/learn-codebase/notes/
SKILLS_DIR: .agents/skills/ docs/instructions/integrator-skills/
Update the notes in OUTPUT_DIR in place (stable file names, no dates in names); re-read only the areas changed since the commit in OUTPUT_DIR/report.md; append one entry to OUTPUT_DIR/CHANGES.md.
While reading, update the matching skill in SKILLS_DIR as soon as a change is verified (README section 8), not at the end.
Keep every file under 64 KB. Do not write into ~/.claude-mem/deliverables.
Do not commit the notes until I approve.
```

How an agent must handle the parameters:

- The `learn-codebase` skill has no output option of its own, so **every agent in the run gets `OUTPUT_DIR` and `SKILLS_DIR` in its own prompt**, verbatim. An agent never chooses another folder.
- Check `OUTPUT_DIR` before writing: it must stay inside the repository, must not be `~/.claude-mem/deliverables`, and must not be git-ignored (section 3 rules). If it is outside the repository, tell the owner that the memory watch root (section 4) points at `docs/instructions/learn-codebase` and will not import it.
- If `OUTPUT_DIR` is not `docs/instructions/learn-codebase/notes/`, say so in `report.md` and in `CHANGES.md`, and tell the owner to add a watch root for it (section 4.1) if the notes should reach claude-mem.
- Create `OUTPUT_DIR` when it is missing; never write dates into names.

Rules for the output:

| Rule | Reason |
| --- | --- |
| Update the same files in place; never create a dated folder | Git history is the record of old runs; a second copy only adds stale records to search (section 7) |
| Split files so each is at most 64 KB | The memory watcher skips larger files |
| Do not write into `~/.claude-mem/deliverables` yourself | Files written there are not recorded as deliverables: the Stop hook rejects paths outside the session folder and the temp folders, and nothing there is watched |
| Do not add this folder to `.gitignore` or `.git/info/exclude` | By the hook code, an ignored file inside the session folder counts as a deliverable and is copied into the bucket |
| Do not register the files as `work_product` (or as a work-state value that is just their path) | A registered file is copied into the bucket, which makes a second copy that does not stay in sync |
| Put the repository name in work-state list names | Sessions with the same project name share lists; a list named only `learn-codebase` was mistaken for another repository's |

How to run it:

- This repository is large (an iOS core in Swift, plus Android, Flutter, React Native, HarmonyOS, a Mini Program, the TypeScript sources and the examples). One context cannot hold it. Split it by platform among read-only agents.
- Check for saved progress first, and confirm it belongs to **this** repository.
- Leave out vendored copies and generated files, and list them with the reason. Check that the extension filter includes every source type (`.mjs` was missed once).
- Make each agent record, per file, the total lines and the lines read, and compare with the real line counts. This is a consistency check, not proof of reading.
- Read the newest code. If your checkout has unrelated uncommitted changes, leave them alone.
- Mark every defect claim as unverified, checked in the source, or reproduced.

## 4. Configure `CLAUDE_MEM_MEMORY_WATCH_ROOTS`

This setting makes claude-mem import the Markdown files of a folder as memory records. It is **per computer** and is never committed.

- File: `~/.claude-mem/settings.json` (or `settings.json` in your data folder).
- Value: a **string** that contains a JSON array, so it is JSON inside JSON:

```json
"CLAUDE_MEM_MEMORY_WATCH_ROOTS": "[{\"path\":\"~/code/CYLWebViewController/docs/instructions/learn-codebase\",\"project\":\"CYLWebViewController\"}]"
```

- Each entry needs `path` (absolute, or starting with `~/`) and `project`. At most **8** entries. Other projects may already have entries: **append, never replace**. Another session may edit the file at the same time, so read it right before you write.
- Point at `docs/instructions/learn-codebase`, not at all of `docs/`.
- Per root: only `.md` files, at most 64 KB each, up to 500 files, subfolders about 8 levels deep; symbolic links and names that start with a dot are skipped.

### 4.1 Add the entry

Save this as a temporary file outside the repository (for example `add_watch_root.py`) and run it **from inside `<repo>`**: `python3 <path>/add_watch_root.py`. It backs the file up, keeps other entries and does nothing if the entry exists.

```python
import json, os, pathlib, re, subprocess, sys, time

repo = pathlib.Path(subprocess.check_output(["git", "rev-parse", "--show-toplevel"], text=True, encoding="utf-8").strip())
folder = repo / "docs" / "instructions" / "learn-codebase"
project = sys.argv[1] if len(sys.argv) > 1 else repo.name
data_dir = pathlib.Path(os.environ.get("CLAUDE_MEM_DATA_DIR") or pathlib.Path.home() / ".claude-mem")
settings = pathlib.Path(sys.argv[2]) if len(sys.argv) > 2 else data_dir / "settings.json"
assert folder.is_dir(), f"missing folder: {folder}"

raw = settings.read_bytes()
text = raw.decode("utf-8-sig")
data = json.loads(text)
current = data.get("CLAUDE_MEM_MEMORY_WATCH_ROOTS") or ""
roots = json.loads(current) if current.strip() else []
if any(pathlib.Path(r["path"]).expanduser() == folder for r in roots):
    sys.exit("already configured")
assert len(roots) < 8, "claude-mem allows at most 8 watch roots"
roots.append({"path": str(folder), "project": project})
value = json.dumps(json.dumps(roots, separators=(",", ":")))

pattern = r'("CLAUDE_MEM_MEMORY_WATCH_ROOTS"\s*:\s*)"(?:[^"\\]|\\.)*"'
new_text, count = re.subn(pattern, lambda m: m.group(1) + value, text)
if count != 1:  # the key is missing: rewrite the whole file with it added
    data["CLAUDE_MEM_MEMORY_WATCH_ROOTS"] = json.loads(value)
    new_text = json.dumps(data, indent=2, ensure_ascii=False) + "\n"
json.loads(new_text)

backup = settings.with_name(f"{settings.name}.bak-watchroots-{time.strftime('%Y%m%d-%H%M%S')}")
backup.write_bytes(raw)
bom = b"\xef\xbb\xbf" if raw.startswith(b"\xef\xbb\xbf") else b""
settings.write_bytes(bom + new_text.encode("utf-8"))
for r in roots:
    print(r["project"], "->", r["path"])
print("backup:", backup.name)
```

The first argument sets another project name; the second sets another settings file (useful for a trial run on a copy).

### 4.2 Restart the worker

The worker reads watch roots only when it starts. The restart affects every session that uses claude-mem.

```sh
bun "$HOME/.claude/plugins/cache/thedotmack/claude-mem/<version>/scripts/worker-service.cjs" restart
```

This is the path of a Claude Code plugin install. If `CLAUDE_MEM_WORKER_URL` is set, restart the worker where it runs. Do not kill the process by hand.

### 4.3 Verify

1. `~/.claude-mem/worker.pid` shows a new process ID and a port.
2. `http://127.0.0.1:<port>/api/health` returns HTTP 200.
3. `~/.claude-mem/logs/claude-mem-<date>.log` (the date may be the UTC date) has one line per file: `Manual observation saved {... project=<project>, title=Memory file: ...}`.
4. A memory search with `project=<project>` finds the notes.

Every later edit of a watched file is saved as a **new revision**. We saw no step that replaces the older record, so expect older revisions in searches. This also happens when `git pull` changes the files. We did not test whether deleting a file removes its records, so do not assume it does. Moving or deleting the notes does not remove the observations claude-mem made while the agents were reading code.

### 4.4 What reads the notes

- The watcher imports them into claude-mem's database. We found no sign that claude-mem scans the deliverables folder.
- An AI agent does not read these files by itself: open them when the task needs them, or name the path in your prompt.

## 7. Why one set of notes, not one folder per run (evaluation, 2026-12-16)

The plan is a run every week and one more before every release, which is 50+ runs a year. Option A is a dated folder per run (`learn-codebase-YYYY-MM-DD/`); option B is one stable set of files updated in place. The sizes below are not measured for this repository yet: record the size of the first run in `CHANGES.md`.

| Criterion | A: dated folder per run | B: one set, updated in place |
| --- | --- | --- |
| Repository size | A full copy of the notes per run: grows by the size of the set every week, in a public repository | The size of one set, changing only where code changed |
| claude-mem search | Every run adds new records with the same file names; a search returns several runs of the same note, and old runs claim things the code no longer does | A file whose content did not change adds nothing; a changed file adds one revision |
| Staleness | The reader must pick the newest folder; an agent that opens an old one reads stale claims | One path, always the newest; the header names the commit |
| History | Kept in the folder names | Kept by git (`git log -p -- docs/instructions/learn-codebase/notes`) and by `CHANGES.md` |
| Review cost | The owner reviews the full set again every week | The diff shows only what changed |

**Recommendation: B, one set.** Two cautions apply to B too: claude-mem saves every edit of a watched file as a new revision (section 4.3), so do not rewrite a file that did not change; and keep the watch path and file names stable across computers.

### Weekly and pre-release routine

1. **Weekly (cheap, incremental):** read the commit in `notes/report.md`, run `git diff --stat <that commit>..HEAD`, map the changed paths to areas (section 8), and re-read only those areas with the prompt in section 3. Update the matching notes in place and bump their header commit. Skip the run when nothing under the source folders changed.
2. **Before every release (full pass on the release commit):** do the weekly steps on the release commit, then re-read every area whose public declarations, `Package.swift`, build scripts or example integration changed since the **previous release tag** (`git diff --stat <last tag>..HEAD`; the first tag is `1.101.2`; the version of a release must not be lower than the CYLTabBarController podspec version). Record the tag name in `report.md` and `CHANGES.md`. Do this before the tag is created, so the skills ship with the release.
3. Either run ends with sections 8 to 10 and the checklist in section 6.
