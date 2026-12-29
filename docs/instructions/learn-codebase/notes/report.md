# learn-codebase report

Commit read: a8194f9 (origin/master at 2026-12-16)
Date: 2026-12-16
Status: unverified (read only; nothing built or run)

Run: release-style full first pass (no earlier notes). OUTPUT_DIR `docs/learn-codebase/notes/`, SKILLS_DIR `.agents/skills/` and `docs/skills/`.

## Areas and notes

| Area | Note | Reading depth |
| --- | --- | --- |
| iOS core (`Sources/`, `Package.swift`) | `notes-ios-core-1.md` | Partial: the built JS files, `CYLWebPlusButton`, the bodies of the cookie manager, multipart and body helpers and the XHR dispatcher were not read; `CYLJSBridgeXMLHttpRequest.swift` about 180 of 1004 lines; `CYLWebBrowserViewController` about 270 of 577. A tool hook refused several shell reads. |
| Tests, demo, examples, scripts, CI | `notes-ios-tests-demo-ci-1.md` | Demo, workflows, CI scripts, test support and ObjC tests in full; other test files headers and names only. `Sources/` not read by this agent. |
| JavaScript engine (`TS/`, `cyl-ajax-hook/`, `CrossPlatform/bridge-js/`) | `notes-javascript-engine-1.md` | About 440 lines of the pasted engine and the cyl-ajax-hook src, tests and README body not read. |
| Android (`Example-Android/`) | `notes-android-1.md` | Most library and demo source in full; `CYLJSBridgeAjaxBodyHelper.kt` and the two JS assets not read; test names only. |
| Flutter and React Native | `notes-flutter-react-native-1.md` | Flutter example `main.dart` and data files, test files, the React Native example pages, helpers and scripts not read (a read hook failed). |
| HarmonyOS and Mini Program | `notes-harmonyos-miniprogram-1.md` | Main source and README in full; the Mini Program dispatcher and history helper, HarmonyOS example pages, the generated bridge script and tests not read. |
| Documents and skills | `notes-docs-and-skills-1.md` | 21 claims checked against code; about 8 remain leads (a hook refused some reads). |

## Verified by the run's owner and written into skills

See `CHANGES.md`. Everything else in the notes is a lead.

## Open leads (unverified; each is in its note)

- JS engine: iframe message relay posts to `'*'` with no origin check; the cookie getter throws if `syncCall` returns null.
- Protocol bundle: `cacheAJAXBody` and `/CYLJSBridgeBodyCache` wire strings match nothing in native code; a file named in `CYLJSBridgeAjaxProtocolHook.ts` does not exist.
- Android: Activity Retry uses `webView.reload()`; the activity cannot enable the pool; the config doc says no CORS check but the code does CORS and preflight; the preflight ignores `connectionFactory`; `gradle.properties` line 43 has no leading `#`.
- Flutter / React Native: `onBridgeReady` is once per view in one doc and once per page in another; a Dart module is documented as replacing a native one but the code merges, native winning.
- HarmonyOS: default `proxyPermission = ''` lets every frame post to the native object whatever `scriptRules` says; the README pin commits are older than `oh-package.json5`.
- iOS core: comments in `CYLWebView.swift` still say iOS 15.
- Demo: imports three libraries that are not declared as package dependencies.
