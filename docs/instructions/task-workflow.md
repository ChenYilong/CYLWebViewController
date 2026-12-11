# Task workflow and sessions (tag: `task-workflow`)

Full text of the `task-workflow` rules; [AGENTS.md](../../AGENTS.md) keeps the summary.

- **Record every task in `docs/` before starting it.** Find the most relevant document in `docs/` (create one only when
  none fits) and add a `TODO` entry with the context, the owner's requirements and the prompt quoted verbatim, plus its
  English translation. When the task is finished, change it to `DONE` with the result and its evidence (commits, tests,
  screenshots). If the work is interrupted, the next session finds the context there.
- **Check other sessions first.** List the other agent sessions (`ListAgents`). If one edits this repository, agree who
  does what and tell it which files you change.
- **TODO and branch at the top.** The first message of a task starts with its `TODO` list and the current branch.
- **Score until it passes.** The task entry has a rubric (what scores 100, what scores 60). Score after each step; below
  60 keep working. At the end print every missing point as a `TODO` (item, points, reason); `DONE` only at 100.
- **Tasks run in the owner's order.** Finish an older unfinished task before a newer one.
