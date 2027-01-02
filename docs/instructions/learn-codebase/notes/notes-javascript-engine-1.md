# Notes: JavaScript engine (TS/, cyl-ajax-hook/, CrossPlatform/bridge-js/)

Commit read: a8194f9
Date: 2026-12-16
Status: unverified (read only; nothing built or run)

Scope: TypeScript sources of the bridge, the Ajax hook engine folder, the transport shim and tails for non-iOS platforms, the rollup build and how the built files reach each platform. Every claim below is from reading source at the commit above. Claims marked "lead" are not checked; "checked in source" means I read the lines cited (not that I ran them).

## 1. What the area is, and its files

The page-side JavaScript of CYLWebViewController has two bundles, both built by rollup from `TS/src` into `TS/dist/` and copied into `Sources/CYLWebViewController/Resources/` (TS/package.json:11):

| Bundle | Entry | Hook style | Loaded by |
|:---|:---|:---|:---|
| `CYLJSBridgeAJAXHook.js` | `TS/src/indexold.ts` (rollup.old.config.js) | Native code sends the page's XHR / fetch (proxy engine, module "ajax") | iOS (only bundle iOS loads, CYLJSBridgeEngine.swift:204); Android when `enableAjaxHook = true` |
| `CYLJSBridgeAJAXProtocolHook.js` | `TS/src/index.ts` (rollup.config.js) | Web view's own XHR; only `open`/`send`/form submit/sendBeacon patched to cache the body natively | Android (default), HarmonyOS, Flutter, React Native, Mini Program, through `scripts/sync-bridge-js.js` |

Evidence for who loads what: Package.swift:46-50 (exclude ProtocolHook, resource-copy AJAXHook), docs/AjaxHook.md:27-45 (table).

Files and lines read (read / total, wc -l):

| File | Read / total | Role |
|:---|:---|:---|
| TS/package.json | 36 / 36 | scripts, devDependencies |
| TS/rollup.config.js, TS/rollup.old.config.js | 17 / 17, 16 / 16 | the two UMD builds |
| TS/tsconfig.json | 37 / 37 | target es5 |
| TS/src/index.ts | 100 / 100 | entry of the Protocol bundle, `CYLJSBridgeConfig` |
| TS/src/indexold.ts | 107 / 107 | entry of the AJAXHook bundle |
| TS/src/bridge/CYLJSBridge.ts | 147 / 147 | `window.CYLJSBridge` class |
| TS/src/hook/CYLJSBridgeAjaxProtocolHook.ts | 416 / 416 | body-cache hook (XHR open/send, form submit) |
| TS/src/hook/CYLJSBridgeAjaxHook.ts | about 660 / 1103 (lines 1-200, 640-1103) | engine (part 1, lines 18-648, only 1-200 read) + bridge hook (part 2, lines 650-1103, read) |
| TS/src/hook/CYLJSBridgeCookieHook.ts | 53 / 53 | document.cookie hook |
| TS/src/hook/CYLJSBridgeSendBeaconHook.ts | 81 / 81 | navigator.sendBeacon hook |
| TS/src/hook/CYLJSBridgeFormDataHook.ts | 46 / 46 | old-iOS FormData entries shim |
| TS/src/util/CYLJSBridgeUtil.ts | 232 / 232 | base64, FormData to JSON, iframe relay |
| TS/src/lib/fetch.js | about 175 / 574 (1-40, 440-574) | fetch polyfill on top of XHR, `enableFetchHook` at :558 |
| TS/types/index.d.ts, global.d.ts | 170 / 170, 22 / 22 | wire types (`CYL.*`) |
| TS/test/*.js | engine test 23/23, source 21/21, bridge test about 40 + test names / 460 | tests (section 3) |
| TS/util/qtoken.js, TS/src/moduledemo.ts | read / 17, 30 lines of ~7 | Qiniu upload token helper (needs env keys); a demo that logs `FetchHook.Headers` |
| cyl-ajax-hook/package.json, index.js, build.js, src/cdn.js, src/cdn-core.js, index.d.ts, change-list.md | all (38, 9, 107, 15, 10, 130, 53) | the stand-alone ajax-hook 3.1.0 fork |
| cyl-ajax-hook/src/xhr-hook.js (231), xhr-proxy.js (382), README.md (387, headings only), test/unit.js (645), dist/*, examples/* | not read directly | the engine code is the same text as part 1 of CYLJSBridgeAjaxHook.ts by docs/AjaxHook.md:6-25 (lead: not diffed) |
| CrossPlatform/bridge-js/CYLJSBridgeShim.js, CYLJSBridgeTail.js, CYLJSBridgeAjaxHookTail.js, package.json | 26, 28, 16, 9 / same | shim and tails |
| CrossPlatform/bridge-js/test/conformance.test.js | 145 / 145 | wire protocol test |
| CrossPlatform/bridge-js/test/ajax-hook-script.test.js | about 80 + assertion list / 153 | Android Ajax-hook variant test |
| scripts/sync-bridge-js.js, scripts/ts-bundle-check.sh | 96 / 96, 23 / 23 | copies / rebuild check (outside the area, needed to follow the flow) |

Generated, not read in full: TS/dist/CYLJSBridgeAJAXHook.js (2232 lines), TS/dist/CYLJSBridgeAJAXProtocolHook.js (1658), the same two in Sources/CYLWebViewController/Resources/ (91.0K and 66.8K), cyl-ajax-hook/dist/*.

## 2. Public API an integrator uses (page side)

The integrator mostly does not call this JavaScript from the app; the app injects it (iOS: CYLJSBridgeEngine.swift:195-229) and the page or the native modules use these names.

Globals installed by the script (index.ts:73-78; indexold.ts:80-85):
- `window.CYLJSBridge` (class in TS/src/bridge/CYLJSBridge.ts)
  - `call(module, method, data, callback?)` :90. Sends `{module (default "default"), method, data, callbackId}` through `window.webkit.messageHandlers.CYLJSBridgeMessage.postMessage` (:50). callbackId = `cb_<module>_<method>_<frame prefix>_<counter>_<time>` (:42).
  - `syncCall(module, method, data)` :100. Uses `window.prompt("CYLJSBridge", JSON)` (:109), returns parsed answer or null (also null when prompt throws, :113-119).
  - `on(eventName, cb)` :127 (many listeners per name), `off(eventName)` :142 (removes all listeners of that name).
  - `_handleMessageFromNative(jsonString)` :57, called by native code. JSON `{messageType: "callback"|"event", callbackId | eventName, data}` (types/index.d.ts:102-155). A callback runs once (:61-65).
- `window.CYLJSBridgeConfig` (index.ts:18-71)
  - `ajaxHook` (default false, :19), `cookieSetHook`, `cookieGetHook` (default true, :20-21)
  - `enableAjaxHook(enable, fromNative?)` :26. A call with one argument (made by the page) is sent to native first as module "ajax", method `setAjaxHookEnabled`, `{enable: 0|1}` (index.ts:34-37); the app answers by calling back with a second argument (the value then takes effect). indexold.ts:26-52 has the same relay but only when native has called once with the second argument (`relaysPageSwitch`, :37-42); Android calls with one argument and switches directly.
  - `enableCookieSetHook(bool)` :50, `enableCookieGetHook(bool)` :57, `bridgeReady()` :64 (sends module "cookie" method `bridgeReady` via CookieHook.ts:51-53, then fires DOM event `CYLJSBridgeReady` on `document`, index.ts:67-69).
- `window._CYLJSBridgeXHR` (module "ajax", the hook class of each bundle).
- AJAXHook bundle only: `window._CYLJSBridgeAjaxProxy = {hook, proxy, version}` (CYLJSBridgeAjaxHook.ts:841-847), the ajax-hook engine, version "3.1.0" (AjaxHook.ts:20).

Native "ajax" module wire (AJAXHook bundle, CYLJSBridgeAjaxHook.ts:870-960): the page sends, in order, `open` (`id, method, url, scheme, host, port, href, referer, useragent, async, withCredentials`), `setRequestHeader` (`id, headerName, headerValue`) per header, `overrideMimeType` (`id, mimetype`), then `send` (`CYL.AJAXBodySendRequest`: `id, bodyType, formEnctype?, value, timeout, responseType`); `abort` (`id`). A sync request uses `syncCall(..., 'send', ...)` and applies the returned state at once (:957-963). Native answers by calling `_CYLJSBridgeXHR.setProperties(stringOrObject)` with `{id, readyState, status, statusText, headers, responseText, responseBase64?, responseURL?, errorType? ("timeout"|"abort"|"error")}` (applyNativeState, :733-806). `bodyType` is "String" | "Blob" | "FormData" | "ArrayBuffer" (types/index.d.ts:5). The page lower-cases response header names (`lowerCaseHeaders`, AjaxHook.ts:~670).

Native "ajax" module wire (Protocol bundle): `cacheAJAXBody` with `CYL.AJAXBodyCacheRequest` `{requestId, requestHref, requestUrl, bodyType, formEnctype?, value}` (ProtocolHook.ts:151); request URL gets `CYLJSBridge-RequestId=<id>` appended (:45-72); sync XHR uses a second sync GET to `/CYLJSBridgeBodyCache` with header `CYLJSBridge-Body` (and `CYLJSBridge-Body-Part`) expecting body text `CYLJSBridgeBodyCached` (:184-233). Module "cookie": `setCookie {cookie}`, `cookie {url}` (sync), `bridgeReady` (CookieHook.ts:26, :37, :52).

Non-iOS injection pieces (CrossPlatform/bridge-js):
- `CYLJSBridgeShim.js` (before the bridge): creates `window.webkit.messageHandlers.CYLJSBridgeMessage.postMessage` if absent (:12-14) and forwards `JSON.stringify(message)` to `window.CYLJSBridgeNative.postMessage` (Android, HarmonyOS, Flutter) or `window.ReactNativeWebView.postMessage` (:17-20).
- `CYLJSBridgeTail.js` (after the Protocol bundle): cookie set/get hooks off, Ajax hook off for good (`enableAjaxHook(false, true)`, then `enableAjaxHook` replaced by a no-op that logs, :18-27).
- `CYLJSBridgeAjaxHookTail.js` (after the AJAXHook bundle, Android with `CYLJSBridgeConfig(enableAjaxHook = true)`): cookie hooks off, `enableAjaxHook(true)` (:10-16).

## 3. Requirements and settings

- Toolchain for rebuilding (TS/package.json:20-29, :31-34): rollup ^2.79.2, typescript ^4.9.5, tslib ^2.6.2, @rollup/plugin-typescript ^8.5.0, @rollup/plugin-commonjs ^11.0.1, @rollup/plugin-buble ^0.21.0, buble ^0.19.8, qiniu ^7.3.1. No lock file (`*.lock` is not committed; scripts/ts-bundle-check.sh:7-8). `TS/.npmrc`: `legacy-peer-deps=true`. No Node version is pinned (lead: the bridge-js tests use `node:test`, so Node 18 or newer is needed; not stated in a file).
- Build commands: in `TS/`, `npm install` then `npm run build` (package.json:11: rollup index.ts, rollup indexold.ts, then `cp dist/CYLJSBridgeAJAXHook.js dist/CYLJSBridgeAJAXProtocolHook.js ../Sources/CYLWebViewController/Resources/`). `npm run buildold` builds only the AJAXHook bundle. Output format: UMD, global name `CYLJSBridge`, AMD id `lib/fetch.js`, name `CYLFetch` (rollup configs).
- Language level: tsconfig target "es5", `downlevelIteration`, browserslist "iOS >= 6.0", "Android >= 4.0" (package.json:31-34). Source of truth: edit `TS/src`, rebuild; never edit the built `.js` (AGENTS.md rule; checked by `scripts/ts-bundle-check.sh`, which rebuilds both bundles and fails on a diff, ignoring CR at line ends, :16-22).
- Defaults in the page: `ajaxHook` false; cookie hooks true (index.ts:19-21). iOS app side: `CYLJSBridgeConfig.enableAjaxHook` default false (Config/CYLJSBridgeConfig.swift:25, doc at :52); setting it runs `window.CYLJSBridgeConfig.enableAjaxHook(<0|1>, 1)` in the page (:81). With the hook active the cookie script is not injected (CYLWebView.swift:136-138).
- Tests (none run by me):
  - `node TS/test/ajax-hook-engine.test.js`: runs `cyl-ajax-hook/test/unit.js` against the engine in the merged file (needs `TS/node_modules/typescript`, ajax-hook-source.js:10).
  - `node --test TS/test/ajax-hook-bridge.test.js`: bridge hook in a fake page (docs/AjaxHook.md says 22 tests).
  - `cd CrossPlatform/bridge-js && npm test` = `node --test test/conformance.test.js test/ajax-hook-script.test.js` (bridge-js/package.json:7). The first conformance test runs `scripts/sync-bridge-js.js --check` and fails when a platform copy is stale (conformance.test.js:52-54).
  - `cd cyl-ajax-hook && npm test` = `node test/unit.js`.
- Non-JS settings that affect the JS: `CYLJSBridgeEngine.allowedOriginRules` (default ["*"], CYLJSBridgeEngine.swift:62) drops messages from other frames.

## 4. How an integrator wires it

iOS (Swift core; the JS is loaded for you):
1. Package.swift ships `Resources/CYLJSBridgeAJAXHook.js` as a package resource and excludes the Protocol bundle (Package.swift:46-50).
2. `CYLJSBridgeEngine.bridge(for: webView)` (CYLJSBridgeEngine.swift:113) installs a `WKUserScript` from `Bundle.module` at `.atDocumentStart`, `forMainFrameOnly: false` (:204-225), and adds the `CYLJSBridgeMessage` handler (:228). A second call on the same web view returns the same engine (:117-119).
3. Optional: `engine.config.enableAjaxHook = true` to let native code send XHR/fetch. If you use your own WKWebView and want sync calls, forward `runJavaScriptTextInputPanelWithPrompt` to `webView.cylHandleSyncCall(withPrompt:defaultText:initiatedBy:completionHandler:)` (CYLJSBridgeEngine.swift:144-148).
4. Page side, after the script ran:

```js
document.addEventListener('CYLJSBridgeReady', function () {
  window.CYLJSBridge.call('demo', 'echo', { text: 'hi' }, function (data) { /* ... */ });
  window.CYLJSBridge.on('tick', function (d) { /* native event */ });
  var info = window.CYLJSBridge.syncCall('demo', 'deviceInfo', {});
});
```

(the calls and the event name are those of conformance.test.js:68-110 and index.ts:67-69; module names "demo" are the test's own.)

Other platforms (Android, HarmonyOS, Flutter, React Native; the copies are generated):
1. The platform package holds one generated file (shim + Protocol bundle + tail): `Example-Android/cylwebview/src/main/assets/cylwebview/CYLJSBridge.js`, `CrossPlatform/harmonyos-cylwebview/cylwebview/src/main/resources/rawfile/cylwebview/CYLJSBridge.js`, `CrossPlatform/react-native-cylwebview/src/CYLJSBridgeScript.ts` (string constant), `CrossPlatform/cyl_web_view_controller/lib/src/cyl_jsbridge_script.dart` (string constant) (sync-bridge-js.js:17-22).
2. Android with the hook on: `Example-Android/cylwebview/src/main/assets/cylwebview/CYLJSBridgeAjaxHook.js` (shim + AJAXHook bundle + AjaxHookTail, sync-bridge-js.js:29-32, :53-58).
3. The native side must provide `window.CYLJSBridgeNative.postMessage(String)` (or `ReactNativeWebView.postMessage`) and call `window.CYLJSBridge._handleMessageFromNative(json)`, and answer `window.prompt` with key "CYLJSBridge" for sync calls (conformance.test.js:43, :101-110).
4. After changing `TS/src`: `cd TS && npm run build`, then `node scripts/sync-bridge-js.js` (writes copies, prints `written: ...`), then `node scripts/sync-bridge-js.js --check` (exit 1 when stale, sync-bridge-js.js:77-91). A platform package that does not exist is skipped silently (:81).
5. Do not change a wire string on one side only: ProtocolHook.ts:182 says the three body-cache strings must match the native side (see lead L3).

Using the engine on its own: `cyl-ajax-hook` is the stand-alone ajax-hook fork. Its API is `proxy(proxyObj, win?)` returning `{originXhr, unProxy}`, `hook(hooks, win?)` returning `{originXhr, unHook}`, `version` (index.d.ts:121-130, index.js:6-8); `onFilter(config)` returning false leaves a request to the page (index.d.ts:115). Inside the repo the page gets the same through `window._CYLJSBridgeAjaxProxy`.

## 5. Limits, gotchas, defect leads

Gotchas (checked in source unless said otherwise):
- G1. Two bundles, two modes. On iOS only the AJAXHook bundle loads; the NSURLProtocol body-cache road was removed in the iOS 17 change (docs/AjaxHook.md:35-38, Package.swift:46-50). The Protocol bundle is for other platforms and, with its hook always off there, mostly provides the bridge and cookie bridge (CYLJSBridgeTail.js:18-27).
- G2. In the Protocol bundle `enableAjaxHook(x)` called by a page with one argument only posts `setAjaxHookEnabled` to native and returns; it does nothing without a native module that calls back with the second argument (index.ts:34-37). The non-iOS tail replaces the function, so this never happens there (Tail.js:23-26).
- G3. `index.ts` installs the sendBeacon hook (:92); `indexold.ts` does not (no import), and it also lacks the FormData/form-submit patches of the Protocol hook. In the AJAXHook bundle a form submit or beacon is not intercepted by the JS (lead: native handling not checked).
- G4. `CYLJSBridge.off(name)` removes every listener of that name (CYLJSBridge.ts:142-147); there is no per-callback removal.
- G5. A synchronous XHR carries only text; Blob/FormData bodies are not supported in sync mode (comment at ProtocolHook.ts:121-126; AjaxHook.ts:944-949). Bodies are sent as text across the bridge; docs/AjaxHook.md:228-231 advises keeping bodies near 1 MB. Upload events and `responseType` "document": docs/AjaxHook.md, "Limits" (updated 2026-12-25).
- G6. The Protocol hook's form-submit take-over listens on `window` in bubble phase: a submit listener the page adds to `window` later cannot prevent the submission (ProtocolHook.ts:391-396). Only POST forms with an action; buttons with `formaction/formmethod/formenctype/formtarget` are left to the browser (:407-411).
- G7. `blob:`, `data:` and non-http(s) URLs are left to the page's own XHR in the AJAXHook bundle (AjaxHook.ts, `isLeftToThePage`, about :852-866); `ProtocolHook` leaves non-http GET to the origin (:102-106).
- G8. `enableAjaxHook(false)` in the AJAXHook bundle is delayed while requests are in flight (`unProxyWhenIdle`, AjaxHook.ts:1061-1075 region (enableAjaxHook at :1061)).
- G9. `cyl-ajax-hook/build.js` has `watch: true` (:87), so the webpack build never exits; `npm run build` there joins four builds with `&` (package.json:28), which runs them in parallel and hides failures (lead: not run). Its tool chain (webpack 2, babel 6) is old. The repo's real build for the page is the rollup one in `TS/`; `cyl-ajax-hook` is not an input of that build, the engine is a pasted copy (docs/AjaxHook.md:6-25).
- G10. Hook ids: XHR id start is random in 0..1e9 per frame (AjaxHook.ts:697), callbackId has a random per-frame prefix (CYLJSBridge.ts:17-20), so a main page and its iframes do not collide.

Defect and weakness leads (none reproduced):
- L1 (checked in source, security). `CYLJSBridgeIframe.addMessageListener` accepts any `message` event whose data is a string containing "messageType" and passes it to `_handleMessageFromNative`, with no `e.origin` / `e.source` check (Util.ts:156-166); `addAjaxMessageListener` does the same for "ajaxType" (:172-183). A cross-origin iframe or window can post a forged native callback/event or fake an ajax result. `dispatchMessage` posts every native message to every iframe with target origin '*' (:141-151; called from CYLJSBridge.ts:80 and AjaxHook.ts:716), so a cross-origin iframe also receives native answers meant for the page. Whether that matters depends on `allowedOriginRules`, which filters only page-to-native direction (CYLJSBridgeEngine.swift:62, :38-55).
- L2 (checked in source). Cookie getter: `return cookieJson.cookie` (CookieHook.ts:26-29) throws a TypeError when `syncCall` returns null (prompt error, `beforeunload`, empty answer; CYLJSBridge.ts:110, :113-119). Condition: `ajaxHook` and `cookieGetHook` both on (iOS with the hook on).
- L3 (lead, partly checked). Protocol bundle body-cache has no native counterpart in the files I searched: `CYLJSBridgeAjaxURLProtocol.swift` named in ProtocolHook.ts:182 does not exist (find over the repo), and `cacheAJAXBody` / `CYLJSBridgeBodyCache` appear in no .swift, .kt, .ets or .md file (grep; other types such as .ts, .dart, .java were not searched). The bundle is harmless where its hook is off, but the comment is stale and `docs/AjaxHook.md:35-38` should be the reference.
- L4 (checked in source). sendBeacon size check uses `data.length` for strings (SendBeaconHook.ts:26), i.e. UTF-16 units, not bytes; a multi-byte string under 65536 units can exceed the 64 KiB quota, where the browser would return false. Minor.
- L5 (lead). `ArrayBuffer.isView` branch order in ProtocolHook.ts:295 comes before `ArrayBuffer`; `new FormData(form)` for forms with file inputs reads files into base64 in memory (Util.ts:74-100): large files are heavy (lead: not measured).
- L6 (lead). The engine copy in `TS/src/hook/CYLJSBridgeAjaxHook.ts` and the folder `cyl-ajax-hook/src` can drift: no check compares them byte for byte; only `TS/test/ajax-hook-engine.test.js` runs the folder's tests on the merged file (docs/AjaxHook.md:21-25).
- L7 (lead). `TS/package.json` has no `test` script and no lock file; `typescript` for the tests is found only after `npm install` in TS/. `ts-bundle-check.sh` tolerates CR but not a different tslib (comment :7-9).
- L8 (lead). Unguarded ES2015 calls in code that claims iOS 6 / Android 4 (browserslist): `Object.assign` in the engine (AjaxHook.ts:~146), `Promise`, `Symbol.hasInstance` guarded only by `typeof Symbol`. Real minimum OS for the page script is not stated anywhere I read (docs say iOS 17 for the iOS core mode).
- L9 (lead). `index.ts` calls `enableFetchHook(true)` only in the `fromNative` branch (:38-41); in the Protocol bundle fetch stays the native one unless native turns the hook on (consistent with the non-iOS tail).

## 6. Skill hand-off (facts an integrator skill should state)

1. iOS loads only `CYLJSBridgeAJAXHook.js`; the Protocol bundle is for Android, HarmonyOS, Flutter, React Native, Mini Program (Package.swift:46-50; docs/AjaxHook.md:35-38; sync-bridge-js.js:15-22).
2. Never edit built `.js`, `CYLJSBridge.js`, `CYLJSBridgeScript.ts` or `cyl_jsbridge_script.dart`: change `TS/src`, run `npm run build` in `TS/`, then `node scripts/sync-bridge-js.js`; verify with `--check` and `scripts/ts-bundle-check.sh` (TS/package.json:11; sync-bridge-js.js:77-91; ts-bundle-check.sh:14-22).
3. Page API: `window.CYLJSBridge.call/syncCall/on/off`, DOM event `CYLJSBridgeReady`, `window.CYLJSBridgeConfig.{enableAjaxHook, enableCookieSetHook, enableCookieGetHook}` (CYLJSBridge.ts:90,100,127,142; index.ts:26,50,57,67-69).
4. Wire format: message `{module, method, data, callbackId}` through handler name `CYLJSBridgeMessage`; native to page by `window.CYLJSBridge._handleMessageFromNative(jsonString)` with `messageType` "callback" or "event"; sync calls through `window.prompt("CYLJSBridge", json)` (CYLJSBridge.ts:33-51, :57-81, :109; types/index.d.ts:102-155). Only `window.CYLJSBridge` is assigned in index.ts:74 (conformance.test.js:58-59 speaks of an alias but compares the object with itself; lead).
5. Non-iOS native side needs `window.CYLJSBridgeNative.postMessage(string)` or `ReactNativeWebView.postMessage(string)` (Shim.js:17-20); the Ajax hook is off and cannot be turned on there, cookie hooks off (Tail.js:18-27). Android alone can switch to the AJAXHook variant with `CYLJSBridgeConfig(enableAjaxHook = true)` (AjaxHookTail.js:1-16).
6. The Ajax hook default is off on iOS (`CYLJSBridgeConfig.swift:25`); the page may switch it off or on (relay through module "ajax" method `setAjaxHookEnabled`, index.ts:34-37, CYLJSBridgeConfig.swift:96-108), but a page cannot turn on a hook the app turned off (Config.swift:89-94).
7. The Ajax hook (native sends) is for trusted pages only; native code, not the web view, sends the request (docs/AjaxHook.md:228-229 region; limit text :212-221). Bodies near 1 MB at most.
8. Tell integrators to set `allowedOriginRules` for pages they do not own (CYLJSBridgeEngine.swift:55-62), and mention that the page-side iframe relay has no origin check (lead L1).
9. Rebuild requirements: rollup 2, TypeScript 4.9, tslib 2.6, no lock file, `.npmrc` `legacy-peer-deps=true`; `npm install --no-audit --no-fund --ignore-scripts` is what the check script uses (TS/package.json:20-29; ts-bundle-check.sh:16).
10. Tests to name: `node TS/test/ajax-hook-engine.test.js`, `node --test TS/test/ajax-hook-bridge.test.js`, `npm test` in `CrossPlatform/bridge-js` (bridge-js/package.json:7).
