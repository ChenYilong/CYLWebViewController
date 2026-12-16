# Testing, CI and commands (tag: `testing`)

Full text of the `testing` rules; [AGENTS.md](../../AGENTS.md) keeps the summary.

- Before pushing code, in an APFS copy of the repository: the package tests on your own simulator
  (`xcodebuild test -scheme CYLWebViewController-Package -destination 'id=<your UDID>'`; the tests need WebKit, so
  `swift test` on macOS does not run them) and an `xcodebuild build` of the demo project, which uses the local
  package. CocoaPods is not used (owner, 2026-12-12: "iOS端上 移除 cocoapods 改为spm").
- When `TS/src` changed: `npm run build` in `TS/` (it copies the two built files into
  `Sources/CYLWebViewController/Resources/`), then run the package tests: the JavaScript is tested through them.
- Tests are Swift, with one exception: `Tests/CYLWebViewControllerObjCTests/` holds one Objective-C file that calls
  the package by its Objective-C names (added 2026-12-12; keep it compiling when a public name changes).
- CI: `.github/workflows/ios.yml` runs the package tests and builds the demo on `vars.MACOS_RUNNER` or `macos-26`.
  A push that changes a workflow file goes over SSH (the HTTPS token has no `workflow` scope).
- The demo opens a page at launch with `-CYLDemoOpenURL <url>`, the browser screen with `-CYLDemoOpenBrowser <url>`.
- Every fixed issue has a test or a written reproduction in [Issues.md](../Issues.md).
- Say what could not be verified (for example a live third-party site) in the final message and in the task document.
- CI (docs/CI.md): `.github/workflows/ios.yml` (package tests, demo build, JavaScript bundle, CI scripts) and
  `.github/workflows/cross-platform.yml` (the other platforms). Run a changed CI script's step locally before pushing;
  `bash scripts/tests/ci-docs-only-test.sh` tests the documents-only rule.
