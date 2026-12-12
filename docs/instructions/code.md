# Code rules (tag: `code`)

Full text of the `code` rules; [AGENTS.md](../../AGENTS.md) keeps the summary.

## Language

- **The iOS core, the tests and the examples are Swift (owner, 2026-12-12: "将本项目现有的所有objc全部修改为Swift",
  following CYLTabBarController's choice).** The sources are under `Sources/CYLWebViewController/`, one SwiftPM target.
  Write every new class, extension, test and example in Swift. Keep the public API usable from Objective-C: every
  public type carries `@objc(CYLName)`, every public method an explicit `@objc(selector:)`.
  Exception (2026-12-12, owner's TODO "Objective-C callers: none compiled"): one Objective-C test file,
  `Tests/CYLWebViewControllerObjCTests/`, calls the package by its Objective-C names.
- **Android code is Kotlin (owner, 2026-12-12: "Android用kotlin").** No Java in new Android code.
- **Swift names.** Types keep `CYL`; a member of our own type has no prefix; a member added to a system type in an
  extension is `cylFoo` with `@objc(cyl_foo)`; a global function or constant is `cylFoo`. Never write `func cyl_foo`.
- **Dynamic dispatch that must survive.** JavaScript calls native modules by selector
  (`<method>:params:responseCallback:`, `initWithEngine:context:`): a module method without the exact `@objc(...)`
  selector is silently not found. `NSProxy` / `forwardInvocation:` are written as `responds(to:)` +
  `forwardingTarget(for:)`.
- The two Ajax variants (the former `AjaxProtocolHook` / `AjaxHook` subspecs and the `CYLAjaxProtocolHook` macro) are
  one runtime switch: `CYLJSBridgeEngine.ajaxHookMode` (`.protocolHook` by default), set before the first engine.
- The JavaScript side is TypeScript under `TS/src`, built by rollup (`npm install && npm run build` in `TS/`) into
  `TS/dist/`, then copied into `Sources/CYLWebViewController/Resources/` (loaded through `Bundle.module`). Change the TypeScript, rebuild, copy; never patch only the
  built file.

## Bugs

- Fix bugs in the core (`Sources/CYLWebViewController/`, the package's sources), not only in the demo. Order: record the bug in `docs/Issues.md`, write a
  failing test or a reproduction, fix it, mark the change `FIX: issue #N` (the KKJSBridge issue number).
- No warnings: fix every build and analyzer warning you meet in code you touch.

## Naming

- Every class, protocol, type, function and constant starts with `CYL`; every category method and property starts with
  `cyl_` in Objective-C selectors (Swift: see "Swift names" above); the file is named after its main type
  (`CYLWebView.swift`, `WKWebView+CYLWebViewReusable.swift`).
- Code copied from elsewhere loses its prefix (`KK`, `XX`, `My` …) and gets `CYL`; credit the source in a comment.
- JavaScript names: global objects `CYLJSBridge`, `CYLJSBridgeConfig`; private helpers `_CYLJSBridge…`. There is one name
  only: the legacy alias `window.KKJSBridge` and the event `KKJSBridgeReady` were removed by the owner on 2026-12-12
  ("关于你的问题删除删掉别名 保留一份 更规范命名方式"); do not add aliases back.
- Strings that cross the JS / native boundary (message handler name, `window.prompt` key, request id key, module names,
  resource file names, preprocessor macros) change on both sides in the same commit.
- The rename map is in [CYLWebViewController-Port.md](../CYLWebViewController-Port.md).

## Private API

- Private API (`browsingContextController`, `registerSchemeForCustomProtocol:`, `_saveCookies`) is reached through
  obfuscated strings, is checked with `responds(to:)` before use, has a public-API fallback, and new uses stay
  behind a configuration switch that is off by default.

## Comments on public API

- Swift public API uses `/** … */` blocks of three lines or more above the declaration; no trailing comments.
- Comments are bilingual (`[EN]` / `[CN]`).

## License

- Every published package ships the root `LICENSE` (KKJSBridge's MIT notice).
