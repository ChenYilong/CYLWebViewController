# macOS only: Xcode, simulator, local builds (tag: `macos`)

Full text of the `macos` rules; [AGENTS.md](../../AGENTS.md) keeps the summary.

- The vault is exFAT: Xcode and CocoaPods write `._*` files there. Build from an APFS copy under `/tmp/xpr`
  (`rsync -a --exclude '._*' --exclude .git ./ /tmp/xpr/cylwebview/`), then copy changed sources back.
- Clean before every build: a new `-derivedDataPath` folder each time.
- Use your own simulator by UDID (`xcrun simctl create`), never `simctl shutdown all`, never kill processes by name.
- `pod install` in `KKJSBridgeDemo/` (renamed `CYLWebViewControllerDemo/` after the rename) before building the demo
  workspace.
