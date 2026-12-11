# Code rules (tag: `code`)

Full text of the `code` rules; [AGENTS.md](../../AGENTS.md) keeps the summary.

## Language

- The core is Objective-C, ported from KKJSBridge. Keep it Objective-C; a new file may be Swift only when it keeps an
  Objective-C callable API (`@objc`), and the reason is written in the task's document.
- The JavaScript side is TypeScript under `TS/src`, built by rollup (`npm install && npm run build` in `TS/`) into
  `TS/dist/`, then copied into the core's `JS/` folder. Change the TypeScript, rebuild, copy; never patch only the
  built file.

## Bugs

- Fix bugs in the core (the podspec's sources), not only in the demo. Order: record the bug in `docs/Issues.md`, write a
  failing test or a reproduction, fix it, mark the change `FIX: issue #N` (the KKJSBridge issue number).
- No warnings: fix every build and analyzer warning you meet in code you touch.

## Naming

- Every class, protocol, type, function and constant starts with `CYL`; every category method and property starts with
  `cyl_`; the file is named after its main type (`CYLWebView.m`, `WKWebView+CYLWebViewReusable.m`).
- Code copied from elsewhere loses its prefix (`KK`, `XX`, `My` …) and gets `CYL`; credit the source in a comment.
- JavaScript names: global objects `CYLJSBridge`, `CYLJSBridgeConfig`; private helpers `_CYLJSBridge…`. The old global
  `window.KKJSBridge` stays as an alias so pages written for KKJSBridge keep working.
- Strings that cross the JS / native boundary (message handler name, `window.prompt` key, request id key, module names,
  resource file names, preprocessor macros) change on both sides in the same commit.
- The rename map is in [CYLWebViewController-Port.md](../CYLWebViewController-Port.md).

## Private API

- Private API (`browsingContextController`, `registerSchemeForCustomProtocol:`, `_saveCookies`) is reached through
  obfuscated strings, is checked with `respondsToSelector:` before use, has a public-API fallback, and new uses stay
  behind a configuration switch that is off by default.

## Comments on public API

- Objective-C public headers use `/*! … */` blocks of three lines or more above the declaration; no trailing comments.
- Comments are bilingual (`[EN]` / `[CN]`).

## License

- Every published package ships the root `LICENSE` (KKJSBridge's MIT notice).
