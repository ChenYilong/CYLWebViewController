# Documentation (tag: `documentation`)

Full text of the `documentation` rules; [AGENTS.md](../../AGENTS.md) keeps the summary.

- `docs/README.md` is the index: every document in `docs/` has a row there.
- Documents are bilingual: an `[EN]` part and a `[CN]` part (headings or table columns). Code comments too: a comment
  in Chinese is tagged `[CN]` and followed by its `[EN]` translation.
- Attachments go into the `assets/` folder next to the document and are linked with the shortest relative path.
- Every new API, fix, limit or demo updates its document and `README.md` in the same change.
- `docs/Issues.md` has one row per upstream KKJSBridge issue: number and title, status (fixed, answered, not
  reproducible, out of scope), the fix (commit, file) and the test. Questions answered without code go into
  `docs/FAQ.md`, with a link from the row.
- `issues/enhancement/` is the owner's archived Notion export: never rewrite it; append a status line at most. Work
  derived from it is documented in `docs/Enhancements.md`.
- Before every commit search `docs/` and `README.md` for stale notes:
  `grep -rn -i -E "TODO|without Xcode|no simulator|no screenshots" docs README.md`. A finished `TODO` becomes `DONE`
  with its evidence.
