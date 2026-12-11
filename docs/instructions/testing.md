# Testing, CI and commands (tag: `testing`)

Full text of the `testing` rules; [AGENTS.md](../../AGENTS.md) keeps the summary.

- Before pushing code: `pod lib lint CYLWebViewController.podspec --quick --allow-warnings`, an `xcodebuild build` of
  the demo workspace, and the unit tests (`xcodebuild test`) on your own simulator.
- When `TS/src` changed: `npm run build` in `TS/` and copy `dist/*.js` into the core's `JS/` folder; the JS unit checks
  under `TS/test/` run with `node`.
- Every fixed issue has a test or a written reproduction in [Issues.md](../Issues.md).
- Say what could not be verified (for example a live third-party site) in the final message and in the task document.
