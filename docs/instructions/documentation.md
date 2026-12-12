# Documentation (tag: `documentation`)

Full text of the `documentation` rules; [AGENTS.md](../../AGENTS.md) keeps the summary.

- `docs/README.md` is the index: every document in `docs/` has a row there.
- Documents are bilingual: an `[EN]` part and a `[CN]` part (headings or table columns). Code comments too: a comment
  in Chinese is tagged `[CN]` and followed by its `[EN]` translation.
- Attachments (screenshots, recordings, other files) are not committed to this repository (owner, 2026-12-12). They
  go into the image repository `ChenYilong/ChenYilong`, branch `master`, folder `CYLWebViewController/docs/assets`
  (the owner's form: `https://github.com/ChenYilong/ChenYilong/CYLWebViewController/docs/assets`; the page that opens
  is `https://github.com/ChenYilong/ChenYilong/tree/master/CYLWebViewController/docs/assets`).
  - Add: put the file into the sibling clone `../ChenYilong/CYLWebViewController/docs/assets/`, `git pull --rebase`,
    commit, push, check that the embed URL returns the file, then link it in Markdown as
    `https://raw.githubusercontent.com/ChenYilong/ChenYilong/master/CYLWebViewController/docs/assets/<file name>`.
  - Load: look in the sibling clone first, then `git -C ../ChenYilong pull --rebase` and look again, then the network.
  - The image repository is public: no local paths, user names, e-mail addresses or credentials in an image.
  - App icons, launch pictures and other resources the code needs stay in this repository.
- Every new API, fix, limit or demo updates its document and `README.md` in the same change.
- `docs/Issues.md` has one row per upstream KKJSBridge issue: number and title, status (fixed, answered, not
  reproducible, out of scope), the fix (commit, file) and the test. Questions answered without code go into
  `docs/FAQ.md`, with a link from the row.
- `issues/enhancement/` is the owner's archived Notion export: never rewrite it; append a status line at most. Work
  derived from it is documented in `docs/Enhancements.md`.
- Before every commit search `docs/` and `README.md` for stale notes:
  `grep -rn -i -E "TODO|without Xcode|no simulator|no screenshots" docs README.md`. A finished `TODO` becomes `DONE`
  with its evidence.
