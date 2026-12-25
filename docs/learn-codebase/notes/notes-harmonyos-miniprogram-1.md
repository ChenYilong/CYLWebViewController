# Notes: HarmonyOS and WeChat Mini Program packages (reading note 1)

Commit read: a8194f9
Date: 2026-12-16
Status: unverified (read only; nothing built or run)

Scope: `CrossPlatform/harmonyos-cylwebview/` and `CrossPlatform/wechat-miniprogram-cylwebview/`. All paths below are relative to the repository root. Line numbers are those of the file at the commit read. A few facts come from the root scripts that the two packages name (`scripts/sync-bridge-js.js`, `Example-Shared/`, `Example-Android/`); they were checked only by `ls`, `cmp`, `grep`.

## 1. What the area is, and the files

### 1.1 HarmonyOS (ArkTS / ArkWeb), `CrossPlatform/harmonyos-cylwebview/`

A HAR library `cylwebview` (package name `cyl-web-view-controller`, version 1.0.0, `CrossPlatform/harmonyos-cylwebview/cylwebview/oh-package.json5:2-3`) and an example HAP `entry`. The page side is the iOS core's script `window.CYLJSBridge` (event `CYLJSBridgeReady`), so a page written for iOS runs unchanged (README.md:5). Ajax/Fetch/form-body hook and the web view pool are not ported; cookie sync is not needed (README.md:151).

| File | Role | Lines read / total |
|---|---|---|
| `cylwebview/Index.ets` | public exports | 14 / 14 |
| `cylwebview/src/main/ets/CYLJSBridgeEngine.ets` | engine, `CYLJSBridgeConfig` | 210 / 210 |
| `.../CYLJSBridgeMessageDispatcher.ts` | routing, sync call, errors (plain TS) | 179 / 179 |
| `.../CYLJSBridgeModule.ts` | module types, register | 67 / 67 |
| `.../CYLJSBridgeOriginRules.ts` | `cylOriginMatches` | 95 / 95 |
| `.../CYLWebView.ets` | `Web` component with engine | 141 / 141 |
| `.../CYLWebViewContainer.ets` | address field, HUD, error page, pull to refresh, lifecycle | about 434 / 461 (lines 302-328 not shown to me) |
| `.../CYLWebViewAddress.ts` | address helpers | 63 / 63 |
| `.../CYLWebViewPageLifecycle.ts` | page cleanup registry | about 20 / 124 (signatures only) |
| `cylwebview/src/main/resources/rawfile/cylwebview/CYLJSBridge.js` | injected bridge script, generated | 0 / 1716 (not read; `cmp` says identical to `Example-Android/cylwebview/src/main/assets/cylwebview/CYLJSBridge.js`) |
| `README.md` | docs | 192 / 192 |
| `oh-package.json5`, `build-profile.json5`, `hvigor/hvigor-config.json5`, `entry/oh-package.json5`, `entry/build-profile.json5`, `entry/src/main/module.json5`, `cylwebview/src/main/module.json5` | build / pins | all (15, 92, 8, 14, 25, 40, 10) |
| `scripts/sync-sub-repositories.sh` | checks the pinned libraries out into `vendor/` | 89 / 89 |
| `entry/src/main/ets/demo/DemoModule.ets`, `entryability/EntryAbility.ets` | example module, debug test parameters | 45 / 45, 50 / 50 |
| `entry/.../example/CYLExamplePages.ets` (517), `CYLExampleShared.ets` (192), `pages/Index.ets` (176), `rawfile/web/index.html` (123), `cylwebview/test/*.mjs` (5 files, 562 lines) | example UI and tests | 0 (not read) |

Not in the repository (found by `ls`): `vendor/` (git-ignored, made by the sync script), `oh_modules/`, lock files (`.gitignore`).

### 1.2 WeChat Mini Program, `CrossPlatform/wechat-miniprogram-cylwebview/`

An npm-style mini program package `cyl-web-view-controller-miniprogram` 0.1.0 (`package.json:2-3`, `"miniprogram": "src"`, `"main": "src/index.js"`, `files`: src, h5, README.md, LICENSE). It holds a `web-view` wrapper `cyl-web-view` with a queued JSBridge, an address field `cyl-web-address-bar` and the page-side transport file `h5/CYLJSBridgeMiniProgram.js`.

| File | Role | Lines read / total |
|---|---|---|
| `README.md` | docs | 316 / 316 |
| `package.json` | package, pins | 43 / 43 |
| `src/index.js` | JS exports | 24 / 24 |
| `src/cyl-web-view/index.js`, `index.wxml`, `index.json` | the component | 102, 2, 4 (all) |
| `src/cyl-web-view/cyl_jsbridge_engine.js` | engine | 129 / 129 |
| `src/cyl-web-view/cyl_jsbridge_hash.js` | hash encoding | 89 / 89 |
| `src/cyl-web-view/cyl_jsbridge_module.js` | module register | 41 / 41 |
| `src/cyl-web-view/cyl_jsbridge_message_dispatcher.js` | dispatcher | 0 / 152 (only a grep; README says same behaviour as the Android dispatcher) |
| `src/core/cyl_web_address.js` | address rules | 38 / 38 |
| `src/core/cyl_web_address_history.js` | history | 0 / 66 |
| `src/cyl-web-address-bar/index.js`, `index.wxml`, `index.json` | address field | 59, 4, 6 (all) |
| `h5/CYLJSBridgeMiniProgram.js` | page-side transport | 170 / 170 |
| `example/package.json`, `example/project.config.json`, `example/scripts/cyl_install_components.js`, `example/miniprogram/pages/index/index.js`, `.../demo_module.js` | example | 13, 32, 74 of 181, 66, 30 |
| other example pages and utils, `example/miniprogram/app.json`, `test/*.test.js` (7 files, 1,670 lines) | example UI and tests | 0 (not read) |

## 2. Public API an integrator uses

### 2.1 HarmonyOS

Import from `'cyl-web-view-controller'`. The export list is `cylwebview/Index.ets:5-14`:
`CYLJSBridgeData, CYLJSBridgeResponseCallback, CYLJSBridgeMethod, CYLJSBridgeExecutor, CYLJSBridgeModule, CYLJSBridgeModuleRegister, CYLJSBridgeMessageDispatcher, cylJSBridgeError, cylOriginMatches, CYLJSBridgeConfig, CYLJSBridgeEngine, CYLWebView, cylAddressForInput, cylIsTopPageAddress, cylSourceKey, CYLWebViewPage, CYLWebViewPageCleanups, CYLWebViewPageLifecycle, CYLWebViewContainer, cylWebViewAddressBar, cylWebViewPageLifecycle`.
Note: `cylHistoryStepAllowed` is exported by `CYLWebViewAddress.ts:44` but is not in `Index.ets` (the container imports it directly; an app cannot).

- `CYLWebView` struct (`CYLWebView.ets:21`). Members: `@Prop @Watch src: string | Resource` (:22), `controller: webview.WebviewController` (:23), `config: CYLJSBridgeConfig` (:24), `onEngineCreated(engine)` (:25), `onTitleChange`, `onProgressChange`, `onPageBegin(url)`, `onPageEnd(url)`, `onAddressChange(url, isReload)`, `onPageLoadFailed(url, description)`, `onPageScroll(x, y)` (:26-48). `onEngineCreated` runs in `aboutToAppear` (:83-88), before the page loads.
- `CYLJSBridgeEngine` (`CYLJSBridgeEngine.ets:64`): `static bridgeForController(controller, context, config)` (:109), `moduleRegister` (:67), `isBridgeReady` (:73), `bridgeReadyCallback` (:79), `documentStartScripts()` (:117), `onControllerAttached()` (:127), `onPageBegin()` (:145), `handlePrompt(event)` (:160), `dispatchEvent(name, data)` (:182), `dispatchCall(module, method, data, callback)` (:187), `destroy()` (:195).
- `CYLJSBridgeConfig` (:16): `scriptRules: Array<string> = ['*']` (:26), `proxyPermission: string = ''` (:37).
- Module contract (`CYLJSBridgeModule.ts:34-51`): `moduleName`, `methods: Map<string, CYLJSBridgeMethod>`, optional `methodInvokeMapper` (one level, "otherModule.otherMethod"), optional `methodInvokeExecutor`. A method is `(params, responseCallback | null) => void` (:22). `CYLJSBridgeModuleRegister.registerModule` replaces a module of the same name (:60).
- Failure answer data: `{error: "moduleNotFound" | "methodNotFound" | "failed", message}` (`CYLJSBridgeMessageDispatcher.ts:28-30`, :126-165); a sync call that fails returns null (:167-172).
- `CYLWebViewContainer` (`CYLWebViewContainer.ets:117`): `src`, `controller`, `config`, `onEngineCreated`, `onTitleChange`, `onProgressChange`, `addressBar: CYLSearchBarView | null = cylWebViewAddressBar()` (:130), `addressForInput` (default `CYLSearchURLCompletion.completedURL`, :140), `onPageBegin/onPageEnd/onAddressChange(url)/onPageLoadFailed` (:143-149), `pageLifecycle = cylWebViewPageLifecycle()` (:161), `retryLoad()` (:239).
- `cylWebViewAddressBar()` (:73), `cylWebViewPageLifecycle()` (:55; methods `addPageCleanup(cleanup, key?)`, `cancelPageCleanup(id)`, `currentPage`, `pageCleanupCount`: `CYLWebViewPageLifecycle.ts:87,96`, README.md:106).
- Sync call from the page: `CYLJSBridge.syncCall(module, method, data)`, answered through `Web.onPrompt` with the message `"CYLJSBridge"` (`CYLJSBridgeEngine.ets:9,160-179`). The method must call its callback before it returns (README.md:70).

### 2.2 Mini Program

Component path in `usingComponents`: `"cyl-web-view": "cyl-web-view-controller-miniprogram/cyl-web-view/index"` and `"cyl-web-address-bar": "cyl-web-view-controller-miniprogram/cyl-web-address-bar/index"` (README.md:130, 191). JS exports (`src/index.js:13-24`): `CYLJSBridgeModuleRegister, CYLJSBridgeMessageDispatcher, CYLJSBridgeEngine, cylEncodeHash, cylDecodeHash, cylStripHash, cylAddressForInput, cylAddressOfPage, CYLWebAddressHistory, CYLWebAddressMemoryCache`.

- `cyl-web-view` (`src/cyl-web-view/index.js:22-102`): properties `src` (String), `modules` (Array of plain module objects); events `bridgeready`, `message` (`detail.data` = the page's non-bridge messages), `load`, `error`; method `dispatchEvent(eventName, data)` (:68); `this.selectComponent('#web').engine` is a `CYLJSBridgeEngine` (:55-66).
- Module = plain object `{moduleName, methods: {name(params, responseCallback)}, methodInvokeMapper?, methodInvokeExecutor?}` (`cyl_jsbridge_module.js:1-20`).
- `CYLJSBridgeEngine` (`cyl_jsbridge_engine.js:32`): `moduleRegister`, `isBridgeReady`, `bridgeReadyCallback`, `dispatchEvent`, `dispatchCall`, `handleWebViewMessages(items)` (:83), `reset()` (:108); the hash carries at most 16 messages (`CYL_MAX_PENDING`, :30).
- `cyl-web-address-bar` (`src/cyl-web-address-bar/index.js:31-59`): properties `address`, `placeholder`, `editable` (default true); events `go` (`detail.url`, empty text sends nothing, :39-47) and `fieldtap` (:50).
- `cylAddressForInput(text)` (`src/core/cyl_web_address.js:20`): http for `localhost`, `127.0.0.1`, `10.0.2.2`, https otherwise; `cylAddressOfPage(src)` (:33).
- Page-side file `h5/CYLJSBridgeMiniProgram.js`: installs `window.CYLJSBridgeNative.postMessage` (:56-65) that calls `wx.miniProgram.postMessage({data: {cyljsbridge: text}})` (:60).

## 3. Requirements and settings

### HarmonyOS
- OS: HarmonyOS 6.0.1 (API 21) target, minimum 5.0.0 (API 12); DevEco Studio 6.0 (README.md:177; `build-profile.json5:8-9`, `modelVersion` 6.0.1 in `oh-package.json5:2`). Device types phone and tablet (`cylwebview/src/main/module.json5`).
- Node 22.23 for `node --test` (README.md:157), Node must strip TypeScript types itself.
- Dependency of the library: only `cyl-search-view-controller` as `file:../vendor/CYLSearchViewController/cylsearch` (`cylwebview/oh-package.json5:9`). Only `CYLWebViewContainer.ets` imports it; `CYLWebView` alone needs none (README.md:108).
- Dependencies are taken by commit, written as keys in `oh-package.json5:5-8`: `cylSearchViewControllerCommit` e3019a4d3, `cylTabBarControllerCommit` b10d47028, `cylTableViewPlaceHolderCommit` 16bf80e62, `collectionViewClassifyMenuCommit` 6883b4fed. `overrides`: `@ohos/lottie` 2.0.38, `@ohos/rive` 1.0.4 (:9-12). The README "Status" text names older commit hashes (cd867e1d, 4b8e0123, ee2a1d38 ...); `oh-package.json5` is the source of truth.
- The app module must declare `ohos.permission.INTERNET` for network pages (README.md:125; the example does at `entry/src/main/module.json5:14-16`; the library `module.json5` does not).
- Switches: `CYLJSBridgeConfig.scriptRules` default `['*']`; `proxyPermission` default `''` (every frame of every page may call native). Private API: none seen in this area.
- Build targets of the example: `default` and `emulator` (`build-profile.json5:35-44`). The x86_64 emulator needs `-p module=entry@emulator`, which excludes `**/arm64-v8a/*.so` (`entry/build-profile.json5:6-15`).
- hvigor refuses paths with spaces or non-ASCII characters (README.md:181). Signing configs are empty (`build-profile.json5:3`).

### Mini Program
- Needs a non-tourist AppID and a configured business domain for `web-view` (README.md:45-49); the example has `"appid": "touristappid"` (`example/project.config.json:2`). The README says the personal-account exclusion and other WeChat rules are from memory, not re-read (README.md:48, 51-55).
- Page needs the WeChat JSSDK `jweixin` 1.3.2 or later (README.md:160; the snippet uses `jweixin-1.6.0.js`).
- Node 18+ for `npm test` (README.md:306). No runtime dependencies. Optional peer dependency `cyl-search-view-controller-miniprogram` (needed only for `cyl-web-address-bar`, `package.json:30-36`).
- Pins in `package.json:38-42`: `cylSearchViewControllerCommit` e3019a4d3, `cylTableViewPlaceHolderCommit` 16bf80e62, `collectionViewClassifyMenuCommit` 6883b4fed, `cylDeallocBlockExecutorCommit` 7f396e06f, `cylTabBarControllerCommit` 4ef01dc2d (differs from the HarmonyOS pin b10d47028 for the same repository; each platform uses its own folder, so may be intended).
- `example/project.config.json:9-19`: `urlCheck: true`, `packNpmManually: true`, npm dist dir `./miniprogram/`.

## 4. Wiring step by step

### 4.1 HarmonyOS, with the example's layout

1. `sh CrossPlatform/harmonyos-cylwebview/scripts/sync-sub-repositories.sh`: makes `vendor/CYLSearchViewController/...` (cylsearch, cylplaceholder, classifymenu, cylbadge, cylutils, cylanimateditem, cyldeallocblockexecutor, cyltabbar, cylanimateditem_lottie, cylanimateditemrive) from the pinned commits with `git archive`; it fetches from GitHub unless `CYL_SEARCH_DIR`, `CYL_PLACEHOLDER_DIR`, `CYL_CLASSIFYMENU_DIR` or `CYL_TABBAR_DIR` names a local clone that has the commit (script lines 21-23, 73-89).
2. `ohpm install --all` (again after every sync), then open the folder in DevEco Studio or run `hvigorw assembleHap` (README.md:179-181).
3. In your app, depend on the HAR: `"cyl-web-view-controller": "file:../cylwebview"` (`entry/oh-package.json5:9`), and declare INTERNET permission. A new app must also add the `cylwebview` and `cylsearch` modules (and cylsearch's vendor modules) to the root `build-profile.json5` `modules` list (:47-90), because `cylwebview` depends on `cylsearch` by `file:` path.
4. Use the component (from README.md:36-61, copied):

```ts
import { webview } from '@kit.ArkWeb';
import { CYLWebView, CYLJSBridgeEngine, CYLJSBridgeModule, CYLJSBridgeMethod, CYLJSBridgeData, CYLJSBridgeResponseCallback } from 'cyl-web-view-controller';

class DemoModule implements CYLJSBridgeModule {
  moduleName: string = 'demo';
  methods: Map<string, CYLJSBridgeMethod> = new Map<string, CYLJSBridgeMethod>();
  constructor() {
    this.methods.set('echo', (params: CYLJSBridgeData, callback: CYLJSBridgeResponseCallback | null): void => {
      if (callback !== null) { callback(params); }
    });
  }
}

// in build():
CYLWebView({
  src: $rawfile('web/index.html'),            // or 'https://example.com'
  controller: this.controller,                // webview.WebviewController
  onEngineCreated: (engine: CYLJSBridgeEngine): void => {
    engine.moduleRegister.registerModule(new DemoModule());   // before the page loads
  }
})
```

5. For the container with address field, progress bar, error page, pull to refresh and page lifecycle (README.md:76-97):

```ts
import { CYLWebViewContainer, cylWebViewAddressBar, cylWebViewPageLifecycle } from 'cyl-web-view-controller';
private pageLifecycle = cylWebViewPageLifecycle();
CYLWebViewContainer({
  src: 'https://example.com',
  controller: this.controller,
  addressBar: cylWebViewAddressBar(),         // null hides the field
  pageLifecycle: this.pageLifecycle,
  onPageBegin: (url: string): void => {
    const identifier = this.pageLifecycle.addPageCleanup((): void => { /* release what this page holds */ });
  },
  onEngineCreated: (engine: CYLJSBridgeEngine): void => { engine.moduleRegister.registerModule(new DemoModule()); },
  onPageLoadFailed: (url: string, description: string): void => {}
})
```

6. With your own `Web` component, wire the engine in five places (`CYLJSBridgeEngine.ets:56-60`): `.javaScriptAccess(true)`, `.javaScriptOnDocumentStart(engine.documentStartScripts())`, `.onControllerAttached(() => { engine.onControllerAttached(); controller.loadUrl(url); })`, `.onPageBegin(() => engine.onPageBegin())`, `.onPrompt((event) => engine.handlePrompt(event))`, and `engine.destroy()` in `aboutToDisappear`. Create the engine with `CYLJSBridgeEngine.bridgeForController(controller, this.getUIContext().getHostContext() as Context, config)` (`CYLWebView.ets:84`).
7. Back key: call `controller.accessBackward()` / `backward()` in your `onBackPress` (container does not do it; README.md:110, container doc line 98).
8. Page side, for a page you do not own: set both, e.g. `config.scriptRules = ['https://example.com']` and `config.proxyPermission = '{"javascriptProxyPermission":{"urlPermissionList":[{"scheme":"https","host":"example.com","port":"","path":""}]}}'` (the format is in README.md:145; whole hosts only, no wildcard). Format taken from the README, not tested by me.
9. Events to the page: `engine.dispatchEvent('demoEvent', {from: 'native'})`; the page listens with `CYLJSBridge.on('demoEvent', cb)`. Calls into a module from native: `engine.dispatchCall(module, method, data, callback)`.
10. Tests (no device): `cd CrossPlatform/harmonyos-cylwebview/cylwebview && node --test` (README.md:155-158). The lifecycle test cases that use the real registry are skipped when `vendor/` is absent (README.md:163).

### 4.2 Mini Program

1. Add the package (`package.json`: `"cyl-web-view-controller-miniprogram": "file:../path/to/wechat-miniprogram-cylwebview"`), then DevTools "Build npm", or use `example/scripts/cyl_install_components.js` (README.md:126-127).
2. Page `.json`: `{ "usingComponents": { "cyl-web-view": "cyl-web-view-controller-miniprogram/cyl-web-view/index" } }`.
3. Page `.wxml` and `.js` (README.md:134-146):

```html
<cyl-web-view id="web" src="{{url}}" modules="{{modules}}" bind:bridgeready="onBridgeReady" bind:message="onPageMessage" />
```
```js
const engine = this.selectComponent('#web').engine            // CYLJSBridgeEngine
engine.moduleRegister.registerModule({
  moduleName: 'demo',
  // One-way: runs when WeChat hands over the page's queue (back, share, destroy).
  methods: { track(params) { console.log('page said', params) } },
})
engine.dispatchEvent('demoEvent', { from: 'native' })          // window.CYLJSBridge.on('demoEvent', ...)
```

The example registers modules in `onLoad` and calls `engine.reset()` in a dealloc callback when its page goes away (`example/miniprogram/pages/index/index.js:18-30`). It handles `binderror` by `wx.redirectTo` to an error page (:53-59) and defines `onShareAppMessage` because sharing makes WeChat hand over the queue while the page is still shown (:61-65).
4. The web page (which you host on a business domain) loads three scripts in this order (README.md:159-163):

```html
<script src="https://res.wx.qq.com/open/js/jweixin-1.6.0.js"></script>
<script src="CYLJSBridgeMiniProgram.js"></script>   <!-- h5/CYLJSBridgeMiniProgram.js of this package -->
<script src="CYLJSBridge.js"></script>              <!-- Example-Android/cylwebview/src/main/assets/cylwebview/CYLJSBridge.js (generated by scripts/sync-bridge-js.js) -->
```

5. Address field on a page BEFORE the web-view page (a `web-view` covers its whole page): `<cyl-web-address-bar address="{{address}}" placeholder="Enter an address" bind:go="onGo" />`; in `onGo`, `event.detail.url` is the completed address, open the web-view page with it. `editable="{{false}}"` with `bind:fieldtap` makes the field a button (README.md:194-203).
6. Run the example: `cd CrossPlatform/wechat-miniprogram-cylwebview/example && npm run install-components`, put your AppID in `example/project.config.json` and the page address in `CYL_DEMO_URL` (`example/miniprogram/utils/cyl_demo_url.js`), import `example/` in WeChat DevTools (README.md:276-287). Tests: `npm test` in the package folder (`package.json:27-29`).

## 5. Limits, gotchas and defect leads

Mark: C = checked in source (by me, reading the code); L = lead (not checked, or only README says it).

HarmonyOS
1. (C, `CYLJSBridgeEngine.ets:127-137`, :28-37) `scriptRules` limits only the injected script and sync calls. With the default `proxyPermission=''`, any frame can post to `window.CYLJSBridgeNative.postMessage` and reach every registered module. The engine logs a warning only when `scriptRules` is narrowed and `proxyPermission` empty. An app that shows foreign pages must set both.
2. (C, :160-169) A sync call from a frame outside `scriptRules` is cancelled; the page gets null. A `window.prompt` that is not the bridge's returns false (cancel); a page cannot show a native prompt dialog through `CYLWebView`.
3. (C, `CYLJSBridgeEngine.ets:134`; README.md:144) The proxy object is registered in `onControllerAttached` and shows in the page at the next load; `registerJavaScriptProxy` throws 17100001 before the controller is attached. Wiring your own `Web` component must call `engine.onControllerAttached()` before `loadUrl`.
4. (C, `CYLWebView.ets:61-70`) `src` reloads only when `cylSourceKey(src)` changes; the same string or the same `$rawfile` does not reload. To reload the same page call `controller.refresh()`.
5. (C, `CYLWebView.ets:90-92`) `aboutToDisappear` calls `engine.destroy()`; the engine is created in `aboutToAppear`, so one engine per component instance.
6. (C, dispatcher :153-158) A throwing module method gets `{error: 'failed', ...}`; `methodInvokeExecutor` is ignored for sync calls (:160-163). ArkWeb calls the native object on the UI thread, so methods run at once (`CYLJSBridgeEngine.ets:90-91`).
7. (C, `CYLWebViewContainer.ets:73-79`, :130) Default address bar and delegate come from `cyl-search-view-controller`; the container sets itself as the bar's delegate (:222-224). Passing your own bar replaces the delegate wiring too, so back/forward/stop/cancel are the container's.
8. (L, README.md:16-22) The README states what was run on a Mate 70 Pro and an x86_64 emulator on 2026-12-12 and 2026-12-13; not run: a phone, `scriptRules` narrowed with empty `proxyPermission`, a change of `src` after first load. I did not run anything.
9. (L, README.md:147, 150) Whether `CYLJSBridgeNative` already exists when the document-start script runs is not verified; whether `document.cookie` works on `resource:` pages is not verified.
10. (C) Stale comment: `CYLWebViewAddress.ts:9-10` CN text says "CYLSearchBarView 暂无对应 API", while the EN text and the container use `CYLSearchURLCompletion.completedURL` (README mentions the same change). Doc-only lead.
11. (C) README.md:166 says to copy the shared demo page to `entry/.../web/index.html` by hand; the file is generated by `scripts/sync-bridge-js.js` with a header line `<!-- Generated by ... Do not edit. -->` (`diff` shows exactly that one line, `CYLJSBridgePage.test.mjs:103-105` strips it). README text is out of date; the same for README.md:134 which names the sync script correctly.
12. (C) `cylHistoryStepAllowed` is not exported from `Index.ets` (see 2.1). Not a bug unless an app wants it.
13. (C) Pins: the README "Status" prose lists old commit hashes (e.g. CYLSearchViewController `ee2a1d38`) while `oh-package.json5:5-8` has e3019a4d3 etc. Read the JSON, not the prose.
14. (L) Sub-frame `onPageBegin`: `CYLWebView.ets:104-107` calls `engine.onPageBegin()` for every `onPageBegin` event; I did not check whether ArkWeb fires it for iframes. If it does, `isBridgeReady` and `bridgeReadyCallback` would re-arm during a page. Lead only.
15. (L) Container `@Prop src` has no `@Watch`; the child `CYLWebView` watches it (:22), so it works as far as I read.

Mini Program
16. (C, README.md:12-13, 57-70; `cyl_jsbridge_engine.js:6-19`) It is a queued bridge: page to mini program messages arrive only on back, share, copy link (newer base libraries) or destroy; `syncCall` returns null (`h5/...js:67-71`); a call with a callback is not to be built on; a web page you do not own cannot get the bridge (no injection); no Ajax hook, cookie sync, pool.
17. (C, `cyl_jsbridge_hash.js:1-24`, `cyl-web-view/index.js:42-47`) Mini program to page travels in the hash of `src` (`#cyljsbridge=<encoded array of {seq,sid,message}>`), last 16 messages. Each message adds a history entry. A URL has a length limit: keep data small.
18. (L, README.md:77-81) The whole channel to the page rests on "a hash-only change of `src` does not reload the web-view and fires `hashchange`". Not seen in WeChat. If a client reloads, events still arrive but callbacks of the page are lost.
19. (C, README.md:24-36; `h5/CYLJSBridgeMiniProgram.js:114-142`) Data from `CYLJSBridge.on` and callbacks is untrusted: anyone can craft a link with the hash. The page file reads the hash only inside a mini program (`window.__wxjs_environment === 'miniprogram'` or `miniProgram` in the user agent, :51-54) and cancels clicks on anchors that carry the key (:159-167). Do not use it for login or payment decisions, and do not put secrets in events.
20. (C) `cyl-web-address-bar` has a required peer for real use; a mini program that does not install `cyl-search-view-controller-miniprogram` has an unresolved `usingComponents` path in this package (`cyl-web-address-bar/index.json:4`). README.md:117-120 says whether DevTools accepts it is unverified.
21. (C, README.md:69, 172-188) A `web-view` fills its page: address field, progress HUD, error page, pull to refresh and check list cannot be on that page. The error page is a different page reached by `bind:error` plus `wx.redirectTo`. No progress or loading state is available.
22. (L, README.md:103-106) Which `binderror` detail field holds the address is unknown; the example tries `url`, `fullUrl`, `src`.
23. (C, `cyl_web_address.js:20-26`) The Mini Program completion treats `10.0.2.2` as local (http), while the HarmonyOS container uses CYLSearch's `completedURL` (all IP literals and `*.localhost` get http, per the file's own comment) and the older `cylAddressForInput` of HarmonyOS only knows `localhost` and `127.0.0.1` (`CYLWebViewAddress.ts:17`). The three rules differ. The file notes this as a TODO. (2026-12-25: since `334ceb2` `cylAddressForInput` follows CYLSearch's rule.)
24. (L, README.md:107-116) The libraries' components (`cyl-search-bar`, `cyl-tag-list`, `cyl-placeholder`, `cyl-refresh`) were not rendered; DevTools acceptance of object spread and `WeakRef` in pinned libraries unknown.
25. (C, README.md:91-97) Numbering in the README "Unverified" list is out of order (items 6, 5, 7); cosmetic.
26. (C, `package.json:6`) The package author field holds a personal email address; not repeated here. Not a defect, a privacy note for anyone copying the package metadata.

Nothing here was built or run; every behaviour claim that depends on ArkWeb, DevEco or WeChat comes from the code's comments and the README, not from me.

## 6. Skill hand-off (facts an integrator skill should state)

HarmonyOS
- Package name for imports is `cyl-web-view-controller` (`cylwebview/oh-package.json5:2`); the HAR depends on `cyl-search-view-controller` through `file:../vendor/CYLSearchViewController/cylsearch` (:9); the vendor folder is made by `scripts/sync-sub-repositories.sh` from commits pinned in the root `oh-package.json5:5-8`, never by version.
- Minimum HarmonyOS 5.0.0 (API 12), target 6.0.1 (API 21) (`build-profile.json5:8-9`); DevEco Studio 6.0 (README.md:177).
- Add `ohos.permission.INTERNET` for network pages (README.md:125; example `entry/src/main/module.json5:14-16`).
- Register modules in `onEngineCreated` (runs before the page loads, `CYLWebView.ets:83-88`). Module shape: `moduleName`, `methods: Map` (`CYLJSBridgeModule.ts:34-51`).
- Failure answers are `{error: moduleNotFound | methodNotFound | failed, message}`; sync call failure returns null (`CYLJSBridgeMessageDispatcher.ts:28-30, 167-172`).
- Foreign pages: set both `scriptRules` and `proxyPermission` (`CYLJSBridgeEngine.ets:26, 37`, warning at :128-132); `proxyPermission` format in README.md:145.
- `syncCall`: the method must call its callback before it returns (README.md:70; dispatcher :106-124); sync calls from frames outside `scriptRules` return null (`CYLJSBridgeEngine.ets:160-169`).
- `src` only reloads on a changed `cylSourceKey`; call `controller.refresh()` to reload the same page (`CYLWebView.ets:5-9, 61-65`).
- Own `Web` component needs the five wiring lines (`CYLJSBridgeEngine.ets:56-60`) and `destroy()` in `aboutToDisappear`.
- Container: Back key is the app's (call `accessBackward()/backward()` in `onBackPress`); `addressBar` null hides the field; page cleanups run once on leave through `pageLifecycle` (`CYLWebViewContainer.ets:98, 130, 161`).
- Emulator (x86_64): build with `-p module=entry@emulator` (`entry/build-profile.json5:6-15`).
- Not ported: Ajax/Fetch/form-body hook and view pool (README.md:151).
- Test command: `cd CrossPlatform/harmonyos-cylwebview/cylwebview && node --test` (Node 22.23).
- Verified status is per README only: run on a Mate 70 Pro emulator, not on a phone (README.md:13-22).

Mini Program
- Install as `cyl-web-view-controller-miniprogram`; component path `cyl-web-view-controller-miniprogram/cyl-web-view/index` (README.md:130); address field needs the optional peer `cyl-search-view-controller-miniprogram` (`package.json:30-36`).
- It is a queued bridge: page to mini program on back/share/destroy only; `syncCall` is null; callbacks unreliable; events to the page work while shown (README.md:17-22, 57-70).
- The page must load JSSDK, `CYLJSBridgeMiniProgram.js`, then `CYLJSBridge.js` in that order (README.md:159-163); `CYLJSBridge.js` comes from `Example-Android/cylwebview/src/main/assets/cylwebview/CYLJSBridge.js` (generated by `scripts/sync-bridge-js.js`).
- A non-tourist AppID and a business domain are needed; nothing in WeChat has been run (README.md:45-49).
- Treat data coming to the page as untrusted (README.md:24-36).
- A web-view covers its page: the address field must be on a previous page; error page by `bind:error` plus `wx.redirectTo` (README.md:69, 185; example `pages/index/index.js:53-59`).
- Share (`onShareAppMessage`) is what makes WeChat hand over the queue while the page is still shown (example `pages/index/index.js:61-65`).
- Hash carries the last 16 messages (`cyl_jsbridge_engine.js:30`); keep payloads small.
- Test: `npm test` in the package folder (Node 18+); 12 example-page tests need `npm run install-components` first (README.md:306-309).
