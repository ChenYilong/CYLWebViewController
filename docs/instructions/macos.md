# macOS only: Xcode, simulator, local builds (tag: `macos`)

Full text of the `macos` rules; [AGENTS.md](../../AGENTS.md) keeps the summary.

- The vault is exFAT: Xcode writes `._*` files there. Build from an APFS copy under `/tmp/xpr`
  (`rsync -a --exclude '._*' --exclude .git ./ /tmp/xpr/cylwebview/`), then copy changed sources back.
- Clean before every build: a new `-derivedDataPath` folder each time.
- Use your own simulator by UDID (`xcrun simctl create`), never `simctl shutdown all`, never kill processes by name.
- The demo project (`CYLWebViewControllerDemo/`) uses the local Swift package; there is no `pod install` step.
