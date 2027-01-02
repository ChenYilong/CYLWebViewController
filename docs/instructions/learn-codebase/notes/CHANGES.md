# learn-codebase CHANGES (append-only)

## 2026-12-16, commit a8194f9, full first pass (seven readers)

- Notes: seven files written (report.md lists depth and gaps). Sizes: all under 64 KB.
- Skill `docs/skills/cyl-integrate-webview/SKILL.md` updated, each fact checked in the code by the run's owner:
  - Only `CYLJSBridgeAJAXHook.js` is loaded on iOS; the other file is `exclude`d (`Package.swift`).
  - The core already depends on CYLSearchViewController (`Package.swift`) and ships `CYLWebBrowserViewController`; the "not implemented yet" row was wrong.
  - The iOS demo `CYLWebViewControllerDemo/` exists; Android and cross-platform code are on `master`.
  - New section 6: defaults (`enableAjaxHook` off, `allowedOriginRules` `["*"]`), re-bridge after pool dequeue, `cylAllowsPrivateWebKitAPI` effect on reuse, request transport order, plain `WKWebView` sync-call forwarding, Flutter / React Native iOS placeholders (read in `CYLFlutterWebViewPlugin.m` and `CYLWebView.tsx`), no release tag.
  - Checklist item 6 now carries the pool caveat.
- Not put into any skill (leads): everything listed under "Open leads" in report.md.
- Maintainer skills in `.agents/skills/` unchanged: no reader reported a verified change to their areas.
- README.md: step-by-step integration section; `scripts/spm-mirror-README.md`: agent steps and known limits.
- Mirror: synced after merging this run (PR 29, source `555d3f3`). Mirror commit: `16bf09a` on `master` of the mirror repository (created the same day). Verified: the three maintainer skills are listed by the GitHub API, a fresh clone validates with `claude plugin validate .`.
- `claude plugin validate .`: passed before commit and on the mirror clone. Not run: `claude plugin marketplace add` / `install` from the mirror.
