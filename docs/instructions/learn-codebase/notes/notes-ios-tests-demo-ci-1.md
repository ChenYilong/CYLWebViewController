# notes-ios-tests-demo-ci-1: Tests/, CYLWebViewControllerDemo/, Example-Shared/, scripts/, .github/workflows/

Commit read: a8194f9
Date: 2026-12-16
Status: unverified (read only; nothing built or run)

Scope: what each test, the demo app and each CI job proves, and how an integrator can copy the demo. Defect claims are marked "lead" (seen while reading, not reproduced) or "checked in source" (the text of the file itself shows it). Paths are relative to the repository root.

## 1. The area and its files (lines read / total)

### 1.1 Tests (SwiftPM test targets declared in Package.swift:60-71)

Two test targets: `CYLWebViewControllerTests` (Swift, depends on CYLWebViewController and CYLWebViewControllerCronet) and `CYLWebViewControllerObjCTests` (one Objective-C file, depends on CYLWebViewController only). All Swift tests use `@testable import`, so they reach internals; an integrator can only copy the patterns, not the access.

| File | Total lines | Read | What it proves |
| --- | ---: | --- | --- |
| Tests/CYLWebViewControllerObjCTests/CYLWebViewControllerObjCCallerTests.m | 81 | 1-81 | An Objective-C caller uses the package through `@import CYLWebViewController;` with the old class names and selectors (`CYLWebBrowserViewController new` = tab-bar style, `cyl_configCustomUAWithType:UAString:`, `CYLWebViewPool`, `bridgeForWebView:`, `registerModuleClass:`, `dispatchCall:method:data:callback:`). |
| Tests/CYLWebViewControllerTests/CYLWebViewTestSupport.swift | 514 | 1-120, 130-170 (rest skimmed by grep) | Helpers: `CYLNavigationWaiter`, `CYLWebKitWarmUp.runOnce()`, `loadPage`, `makeWebView`, `loadHTML`, `evaluate`, `CYLSpyURLProtocol`, `CYLLocalHTTPServer` (BSD-socket HTTP server on 127.0.0.1 with routes /page /echo /r302 /r307 /setc /cookies ...). |
| .../CYLWebViewControllerEndToEndTests.swift | 626 | 1-245 (rest: test names only) | Default URLProtocol hook (XHR POST body, FormData multipart, issue 82 typed array, issue 66 302, 307 keeps body) and the `.ajaxHook` mode (native sends XHR; load/loadend, error, timeout, abort, FormData, Blob, cookies and CORS by origin, preflight, Authorization dropped on cross-origin redirect, binary answer, sync request). |
| .../CYLWebViewControllerSecondPassTests.swift | 950 | names only (grep) | Cross-origin POST with preflight, sandboxed iframe, file in FormData, sync request over 512 KB, Secure cookie and two cookies of one name, iframe cookie, white list and black list, hook events, network-library delegate, session-configuration handler, 40 simultaneous requests, caching, prefetch/preload, pool behaviour (prerender, process end, memory warning, lock), SafeDictionary, permission handler, custom UA with and without private API, console not hooked. |
| .../CYLWebViewControllerAjaxHookSwitchTests.swift | 322 | names + header | Second Ajax-hook note, default mode: unhooked page keeps its body while a hooked web view lives; the switch across navigations; a page cannot turn on a hook the app turned off; sendBeacon; submit-button form; fetch POST; request id never reaches the server; many requests; sync GET while parsing; cookie deleted by Set-Cookie. |
| .../CYLWebViewControllerAjaxNoteCaseTests.swift | 288 | names + header | "Open problems of the Ajax hook" cases: submit forms (also multipart, via 307), XHR in a script-appended iframe, sync request order and events, Set-Cookie deleting or emptying. |
| .../CYLWebViewControllerLoginRedirectTests.swift | 219 | names + header | A login across 127.0.0.1 and localhost through 301/302/303/307/308 carries each hop's `Cookie` header; cookies reach the web view store once the hook is off; XHR login. |
| .../CYLWebViewControllerNoteReviewTests.swift | 264 | names | Cookie sync both ways through the hook, sub-directory cookie path, bridge survives repeated loads, a web view taken again from the pool is clean, process-end delegate called once, web view and engine are released. |
| .../CYLWebViewControllerIssueTests.swift | 215 | 1-58 + names | Regression tests for fixed upstream issues (docs/Issues.md): Swift module called from JS (`CYLTestCounterModule`), weak proxy, issues 81, 75, 64, 78, cookie removal switch, cookie script not duplicated. |
| .../CYLWebViewControllerEnhancementTests.swift | 141 | names | Items of docs/Enhancements.md of 2026-12-13: killed WebContent process reloads, session cookie reaches app store, trailing-slash cookie path, form in script iframe, observed content height. |
| .../CYLWebViewControllerContentHeightTests.swift | 194 | names | Page height read once goes stale, observed height follows; iframe; content size after going back; height reported through the bridge. |
| .../CYLWebBrowserViewControllerTests.swift | 490 | names | The browser: tab-bar and search-bar navigation styles, back/forward items, plus button, load state/HUD/progress, error page and retry, address field in the navigation bar, suggestions, dealloc teardown, refresh handler. |
| .../CYLOfflinePackageTests.swift | 72 | 1-60 | A real WKWebView loads a page and its XHR/fetch from a `CYLOfflinePackage` under a custom scheme; 404 for a missing file; a path outside the package folder is not served. |
| .../CYLJSBridgeOriginRulesTests.swift | 75 | names | Origin rules: wildcard, exact origin with default port, subdomain wildcard does not match the bare domain, scheme-only rule, empty rules allow nothing; CORS and preflight rules. |
| .../CYLWebHostMappingTests.swift | 110 | 1-66 | HTTPDNS-style `CYLWebHostMapping`: a non-existing host loads from the mapped IP, a wrong IP fails. Skipped unless a server listens on 127.0.0.1:8099. |
| .../CYLJSBridgeCronetTransportTests.swift | 58 | 1-30 | Cronet transport install/uninstall and a request through the mapping. Skipped unless 127.0.0.1:8099 serves. |
| .../CYLJSBridgeCronetPageTests.swift | 84 | header + name | A real page on origin `cyl-mapped.invalid`: XHR, fetch and cookies sent by Cronet through the mapping. |

Skip logic: `XCTSkipUnless` appears in CYLWebHostMappingTests (2 cases) and CYLJSBridgeCronetTransportTests (1 case), all for the port-8099 server (checked in source). CI does not start that server (see 5), so these cases skip in CI (lead: the Cronet page test header does not say it needs 8099; not read in full).

### 1.2 Demo app (CYLWebViewControllerDemo/)

| File | Total | Read | Role |
| --- | ---: | --- | --- |
| CYLWebViewControllerDemo/AppDelegate.swift | 53 | 1-53 | Launch: `WebViewController.prepareWebView()`, root `UINavigationController(HomeViewController)`, launch-argument openers. |
| .../WebViewController.swift | 169 | 1-169 | THE integration example: pooled `CYLWebView`, `CYLJSBridgeEngine`, modules, Ajax delegate manager, WebViewJavascriptBridge compat script. |
| .../DemoModules.swift | 86 | 1-86 | Four example JSBridge modules (a, b singleton with context, c, default with method mapper). |
| .../HomeViewController.swift | 121 | 1-121 | The row list (8 rows) and `browser(_:url:)` builder for `CYLWebBrowserViewController`. |
| .../DemoChecks.swift | 95 | 1-95 | Starts the in-app server, registers `CYLOfflinePackage`, `CYLWebHostMapping` for the proxy row, reads the shared checks JSON/page. |
| .../CYLBrowserViewController.swift | 184 | 1-147 | The 2015 toolbar browser rewritten with `CYLWebView`. |
| .../DemoCheckServer.swift | 168 | 1-40 + route grep | In-app HTTP server (127.0.0.1, BSD sockets): routes /, /echo, /beacon(s), /form(s), /events, /landing, /r302, /r307, /setc, /delc, /cookies. |
| .../DemoChecksViewController.swift | 196 | 1-60 | The "iOS 17 checks" list as a CollectionViewClassifyMenu tag list driven by the page's `window.cylChecks`. |
| .../DemoHistory.swift | 190 | 1-50, 100-145 | SQLite search history for the address field (example only). |
| Info.plist | 44 | 1-44 | ATS `NSAllowsArbitraryLoads` true; no scene manifest. |
| CYLWebViewControllerDemo.xcodeproj/project.pbxproj | 257 | grep only | Local package reference `..`, deployment target 17.0, Swift 5.0, bundle id, folder reference to `../Example-Shared`. |
| Software/Server/server.js (+ html files) | 245 | grep only | Node server on port 50000 for the first row (/index etc.). |

### 1.3 Example-Shared/ (shared by all platform demos)

| File | Lines | Used by the iOS demo? |
| --- | ---: | --- |
| catalog/cyl_webview_checks.json | 226 | Yes: DemoChecks.checksJSON() |
| web/checks.html | 207 | Yes: DemoChecks.pageHTML() (JSON inlined into `<script id="cyl-checks">`) |
| web/index.html, web/height.html | 122, 38 | Not referenced by the iOS demo code I read (lead) |
| catalog/cyl_webview_catalog.json, catalog/cyl_webview_addresses.json, Configurations/cyl_tabbar_configuration.json, images/* (SVG, PNG) | 42, 9, 13 | No match in CYLWebViewControllerDemo, Sources or Tests by grep (checked in source) |

### 1.4 scripts/ and .github/workflows/

| File | Lines | Read |
| --- | ---: | --- |
| .github/workflows/ios.yml | 173 | all |
| .github/workflows/cross-platform.yml | 146 | all |
| scripts/unit-tests.sh | 54 | all |
| scripts/ci-build-example.sh | 55 | all |
| scripts/ci-changes.sh | 89 | all |
| scripts/ci-docs-only.sh | 32 | all |
| scripts/ts-bundle-check.sh | 23 | all |
| scripts/sync-spm-mirror.sh | 109 | 1-45 |
| scripts/spm-mirror-README.md | 46 | 1-46 |
| scripts/sync-bridge-js.js | 96 | 1-30 |
| scripts/origin-test-server.js | 229 | 1-30 |
| scripts/shared-checks.test.js | 99 | 1-40 |
| scripts/generate-shared-tab-images.js / .test.js | 223 / 73 | 1-25 / none |
| scripts/android-cookie-restart-test.sh | 45 | 1-20 (Android, out of iOS scope) |
| scripts/tests/ci-docs-only-test.sh | 54 | not read |

## 2. Public API an integrator uses (as shown by the demo and tests)

I did not read Sources/ here (another reader owns it); these names are the ones the demo and tests call, so they are public (the demo imports the module without `@testable`).

- Pool and web view: `CYLWebView.cylConfigCustomUA(withType: .append, uaString:)` (CYLWebViewControllerDemo/CYLWebViewControllerDemo/WebViewController.swift:44); `CYLWebViewPool.sharedInstance().makeWebViewConfiguration { }` (:46); `.enqueueWebView(with: CYLWebView.self)` (:51); `.dequeueWebView(with:webViewHolder:)` (:74); `.enqueueWebView(webView)` in deinit (:69). Objective-C: `dequeueWebViewWithClass:webViewHolder:`, `cyl_holderObject` (Tests/CYLWebViewControllerObjCTests/CYLWebViewControllerObjCCallerTests.m:59-61).
- Engine: `CYLJSBridgeEngine.bridge(for: webView)` (WebViewController.swift:76); `engine.config.enableAjaxHook = true` (:77); `engine.bridgeReadyCallback` (:78); `engine.dispatchEvent(_:data:)` (:79); `engine.moduleRegister.registerModuleClass(_:)` and `registerModuleClass(_:withContext:)` (:104-107).
- Module protocol `CYLJSBridgeModule`: `static func moduleName() -> String`, optional `static func isSingleton() -> Bool`, `static func methodInvokeMapper() -> [String: String]`, `init(engine:context:)` as `@objc(initWithEngine:context:)`, methods `@objc(<name>:params:responseCallback:)` (CYLWebViewControllerDemo/CYLWebViewControllerDemo/DemoModules.swift:7-86).
- Ajax hook native sending: `CYLJSBridgeConfig.ajaxDelegateManager` of type `CYLJSBridgeAjaxDelegateManager` with `dataTask(with:callbackDelegate:)` and `CYLJSBridgeAjaxDelegate` callbacks `jsBridgeAjax(_:didReceive:)` (response), `(_:didReceive: Data)`, `(_:didCompleteWithError:)` (WebViewController.swift:19-52); `CYLJSBridgeConfig.ajaxHookEventHandler` with `.requestFailed`, `.pageSwitchedHook` (DemoChecks.swift:20); `CYLJSBridgeConfig.ajaxTransport` (Cronet test, Tests/CYLWebViewControllerTests/CYLJSBridgeCronetTransportTests.swift:~30).
- Offline package: `CYLOfflinePackage(scheme:directory:)`, `.fallsBackToNetwork`, `CYLOfflinePackage.registered = [package]` (DemoChecks.swift:91-93); a test also calls `CYLOfflinePackage.installRegistered(in:)` (Tests/CYLWebViewControllerTests/CYLOfflinePackageTests.swift:~42, uses @testable, so lead: check whether it is public).
- Host mapping: `CYLWebHostMapping.setHostMappings([host: ip]) { Bool }` (DemoChecks.swift:64), `.stop()`, `.isActive` (Tests/CYLWebViewControllerTests/CYLWebHostMappingTests.swift:46-52, @testable).
- Browser: `CYLWebBrowserViewController()` / `init(navigationStyle:)` with `CYLWebNavigationStyle` `.tabBar` (default) and `.searchBar`; `openPage(_:)`; `suggestionView.suggestionsFoldedRowCount`, `suggestionView.suggestionCache` (CYLWebViewControllerDemo/CYLWebViewControllerDemo/HomeViewController.swift:58-80).
- Cookies: `CYLWebViewCookieManager.removesCookiesMissingInWebView` (ObjC test .m:54).
- Optional Cronet product: `CYLJSBridgeCronet.install()` and `CYLJSBridgeCronetTransport.shared` (CYLJSBridgeCronetTransportTests.swift:~28, @testable).

## 3. Requirements and settings

- Platform and tools: iOS 17 (Package.swift:12 `.iOS(.v17)`); swift-tools-version 6.1 (Package.swift:1; Xcode 16.3 or later per scripts/spm-mirror-README.md:21); `swiftLanguageModes: [.v5]` (Package.swift:74). The demo target is iOS 17.0, Swift 5.0 (pbxproj lines 154, 172, 194).
- Dependencies (Package.swift:21-33): CYLTabBarController-Swift `from: "1.101.2", traits: []`; CYLSearchViewController by `revision: "0f06d696..."`; CYLCURLNetworking by `revision: "2358b7bd..."` (only product `CYLLocalProxy`). Because two dependencies are by revision, the package itself must be added by `revision:` (a tag name works), not `from:` (scripts/spm-mirror-README.md:21).
- Products: `CYLWebViewController` and optional `CYLWebViewControllerCronet` (about 20 MB Cronet binary; Package.swift:15-19).
- Resource: only `Resources/CYLJSBridgeAJAXHook.js` is copied; `CYLJSBridgeAJAXProtocolHook.js` is excluded for iOS (Package.swift:49-50).
- Defaults seen in the demo: hook modes are chosen per engine (`enableAjaxHook = true` selects the native-sent `.ajaxHook` mode, WebViewController.swift:77); the pool configuration must be set before the first web view exists (WebViewController.swift:47 comment).
- ATS: the demo allows arbitrary loads (Info.plist:23-27) because it loads http://127.0.0.1 and http://cyl-check.invalid; an integrator loading only https does not need that.
- Runner for CI: `macos-26`, overridable with the repository variable `MACOS_RUNNER` (.github/workflows/ios.yml:10, 99, 137, 160). Node 22 for JS jobs (:89).
- Tests need WebKit, so they run on a simulator via xcodebuild, not `swift test` (scripts/unit-tests.sh:5-6).

## 4. How an integrator wires it (copy of the demo)

Step 1. Add the package with a revision (scripts/spm-mirror-README.md:10-19), set the app deployment target to iOS 17:

```swift
dependencies: [
    .package(url: "https://github.com/ChenYilong/CYLWebViewController-Swift.git", revision: "<a tag or commit of this mirror>"),
],
targets: [
    .target(name: "YourApp", dependencies: [
        .product(name: "CYLWebViewController", package: "CYLWebViewController-Swift"),
    ]),
]
```

(Inside this repository the demo uses a local package reference `relativePath = ..`, CYLWebViewControllerDemo/CYLWebViewControllerDemo.xcodeproj/project.pbxproj:242-246, with one product dependency `CYLWebViewController`, :250-253.)

Step 2. At launch, warm one web view and set pool options before any web view exists (CYLWebViewControllerDemo/CYLWebViewControllerDemo/WebViewController.swift:43-53):

```swift
static func prepareWebView() {
    CYLWebView.cylConfigCustomUA(withType: .append, uaString: "CYLJSBridge/1.0.0")
    CYLWebViewPool.sharedInstance().makeWebViewConfiguration { configuration in
        configuration.allowsInlineMediaPlayback = true
        configuration.preferences.minimumFontSize = 12
    }
    CYLWebViewPool.sharedInstance().enqueueWebView(with: CYLWebView.self)
    CYLJSBridgeConfig.ajaxDelegateManager = DemoAjaxDelegateManager.shared
}
```

Step 3. In each page controller, take a web view from the pool with the controller as holder, make an engine, turn the Ajax hook on, register modules, load, and give the web view back in `deinit` (WebViewController.swift:67-87):

```swift
guard let webView = CYLWebViewPool.sharedInstance().dequeueWebView(with: CYLWebView.self, webViewHolder: self) as? CYLWebView else { return }
let engine = CYLJSBridgeEngine.bridge(for: webView)
engine.config.enableAjaxHook = true
engine.bridgeReadyCallback = { engine in
    engine.dispatchEvent("customEvent", data: ["action": "testAction", "data": true])
}
engine.moduleRegister.registerModuleClass(ModuleA.self)
engine.moduleRegister.registerModuleClass(ModuleB.self, withContext: context)
// deinit { CYLWebViewPool.sharedInstance().enqueueWebView(webView) }
```

Step 4. Write a module (DemoModules.swift:19-27). The method needs the exact `@objc` selector `<method>:params:responseCallback:`; JS calls `window.CYLJSBridge.call('<module>', '<method>', data, callback)` (DemoModules.swift:7-10):

```swift
@objc(ModuleA)
final class ModuleA: NSObject, CYLJSBridgeModule {
    static func moduleName() -> String { "a" }
    @objc(callToAddOneForA:params:responseCallback:)
    func callToAddOneForA(_ engine: CYLJSBridgeEngine, params: [String: Any]?, responseCallback: (([String: Any]?) -> Void)?) {
        let value = (params?["a"] as? NSNumber)?.intValue ?? 0
        responseCallback?(["a": value + 1])
    }
}
```

Step 5 (only if the app wants hooked Ajax requests sent by its own networking). Implement `CYLJSBridgeAjaxDelegateManager` (WebViewController.swift:19-32); the delegate must receive response, then data, then completion:

```swift
func dataTask(with request: URLRequest, callbackDelegate: NSObject & CYLJSBridgeAjaxDelegate) -> URLSessionDataTask {
    session.dataTask(with: request) { data, response, error in
        if let response { callbackDelegate.jsBridgeAjax(callbackDelegate, didReceive: response) }
        callbackDelegate.jsBridgeAjax(callbackDelegate, didReceive: data ?? Data())
        callbackDelegate.jsBridgeAjax(callbackDelegate, didCompleteWithError: data == nil ? error : nil)
    }
}
```

Step 6 (white-screen recovery, copy as is; WebViewController.swift:126-134, 165-168): in `viewWillAppear` reload when `webView?.title == nil`; in `webViewWebContentProcessDidTerminate` call `webView.reload()`. In the sample navigation delegate, cancel URLs containing `https://__bridge_loaded__` (:154) only if you also add the WebViewJavascriptBridge compatibility script (:91-96).

Step 7 (optional pieces, each copied from DemoChecks.swift):
- Offline package: write files under `<root>/<host>/` and register before the first web view is made (DemoChecks.swift:69-94):
  `let package = CYLOfflinePackage(scheme: "cyl-offline", directory: root); package.fallsBackToNetwork = false; CYLOfflinePackage.registered = [package]`; open `cyl-offline://<host>/`.
- Host mapping (HTTPDNS proxy, iOS 17): `CYLWebHostMapping.setHostMappings(["cyl-check.invalid": "127.0.0.1"]) { _ in ... }` and load `http://cyl-check.invalid:<port>/` after the completion (DemoChecks.swift:62-67).
- Browser screen: `let browser = CYLWebBrowserViewController(navigationStyle: .searchBar); browser.openPage(url)` (HomeViewController.swift:58-63).

How to run the demo itself: open CYLWebViewControllerDemo/CYLWebViewControllerDemo.xcodeproj; row 1 needs `cd CYLWebViewControllerDemo/Software/Server && node server.js` (port 50000; HomeViewController.swift:19-24, server.js:242) and a simulator on the same Mac; the other rows need no server (checks are served by the app itself, DemoCheckServer.swift:2-4).

Launch arguments for scripted runs (AppDelegate.swift:19-48, HomeViewController.swift:92): `-CYLDemoOpenURL <url>`, `-CYLDemoOpenBrowser <url>`, `-CYLDemoOpenTabBar <url>`, `-CYLDemoOpenSearchBar <url>`, `-CYLDemoBrowserAsRoot YES`, `-CYLDemoOpenRow N`, `-CYLDemoAutoRun YES` (DemoChecks.swift:55).

Test patterns worth copying (not importable, only patterns): host the web view in a `UIWindow` (an off-window web view's WebContent process is suspended after about a second; EndToEndTests.swift:176-181); start WebKit once before the first test (`CYLWebKitWarmUp`, CYLWebViewTestSupport.swift:35-); retry the first page load (`loadPage`, :80-); register a spy `URLProtocol` to prove no request carries `CYLJSBridge-RequestId` (EndToEndTests.swift:243); call a module from JS with `window.CYLJSBridge.call` and poll a window variable (IssueTests.swift:42-56).

## 5. CI jobs: what each proves

Workflow ios.yml (173 lines): triggers pull_request, push to master, workflow_dispatch; `permissions: contents: read`.

| Job | Runner | Command | Proves |
| --- | --- | --- | --- |
| changes | ubuntu-latest | `bash scripts/ci-changes.sh ios.yml` | Decides `code=true/false`; skips the rest when only documents changed since a commit whose run of this workflow succeeded (workflow_dispatch always runs) (ios.yml:36-55; ci-changes.sh:25-29, 64-89). |
| shellcheck | ubuntu | `shellcheck scripts/*.sh scripts/tests/*.sh` then `bash scripts/tests/ci-docs-only-test.sh` | CI scripts lint clean; docs-only classifier cases pass (ios.yml:72-74). |
| js-bundle | ubuntu, Node 22 | `bash scripts/ts-bundle-check.sh` | The shipped `Sources/CYLWebViewController/Resources/` JS equals what `TS/src` builds (`npm run buildold` then `npm run build`; `git diff --ignore-cr-at-eol`) (ts-bundle-check.sh:16-17). |
| spm | macos-26, 30 min | `swift package dump-package`; `xcodebuild build -scheme CYLWebViewController -destination 'generic/platform=iOS Simulator' CODE_SIGNING_ALLOWED=NO` | The manifest parses; the library builds for the simulator; warnings in `Sources/CYLWebViewController` go to the step summary (ios.yml:108-128). |
| unit-tests | macos-26, 45 min | `scripts/unit-tests.sh` | Boots an iPhone simulator, `xcodebuild test -scheme CYLWebViewController-Package` into a fresh derived data folder; log uploaded as artifact `unit-tests-log` (upload is `continue-on-error`) (unit-tests.sh:18-45; ios.yml:130-151). |
| demo | macos-26, 45 min | `scripts/ci-build-example.sh CYLWebViewControllerDemo` | The demo project (local package `..`) builds for the simulator without signing; writes a row to `build/summary.md` (ci-build-example.sh:41-54). Builds only; nothing is launched. |

Per-job concurrency groups keep one run per ref per job, `cancel-in-progress: false` (ios.yml:57-60, 65-67).

Workflow cross-platform.yml (146 lines; push to master and pull_request; `cancel-in-progress: true`, :14-16): `bridge-script` (Node 22: `node scripts/sync-bridge-js.js --check`, `ts-bundle-check.sh`, TS engine and bridge tests, conformance and ajax-hook-script tests, tab-image test, shared-checks test, HarmonyOS, Mini Program, React Native dispatcher); `android` (Gradle 9.4.1, JDK 17, `:cylwebview:testDebugUnitTest`); `android-demo` (`:app:assembleDebug`, retried only on Maven Central 429); `react-native-types` (`tsc --noEmit`, `npm test`); `flutter` (`flutter analyze`, `flutter test`). This workflow has no docs-only skip. It does not run any iOS Swift test.

What CI does not prove: the Cronet product is compiled and its tests are compiled with the package scheme but port-8099 tests skip; the demo is built, never run; no job runs on a real device (the iOS 17 device checks are manual: docs/iOS17-Device-Checks.md, scored by ids A1-D3 checked by scripts/shared-checks.test.js:36-40).

## 6. Limits, gotchas, defect leads

1. (checked in source) Two different scheme names are in use: scripts/unit-tests.sh:42 and docs/instructions/testing.md:6 use `CYLWebViewController-Package`; ios.yml:115 builds `CYLWebViewController`; the AGENTS.md "testing" summary says `-scheme CYLWebViewController` for the tests. Only `-Package` is the one with the test action (unit-tests.sh:4-5 comment). The comment text in unit-tests.sh:4 and :9 also says "CYLWebViewController scheme" in the CN line while the code uses `-Package` (lead: harmless wording drift).
2. (lead) CYLWebViewControllerDemo does not declare CollectionViewClassifyMenu, CYLTabBarController or CYLSearchViewController as product dependencies (pbxproj:250-253 lists only CYLWebViewController) but imports all three (DemoChecksViewController.swift:16, DemoHistory.swift:10-12). It builds only through transitive resolution of the local package; an integrator copying files out of the demo must add those packages (or drop DemoHistory/DemoChecksViewController) themselves.
3. (checked in source) The demo's root is a plain `UINavigationController(HomeViewController)` (AppDelegate.swift:17), not the CYLTabBarController root, Browser/Demos/self-check tabs and `Example-Shared/Configurations/cyl_tabbar_configuration.json` that AGENTS.md (tag examples) prescribes; no demo code reads `cyl_webview_catalog.json`, `cyl_webview_addresses.json` or the tab bar JSON (grep found no match). The demo also builds its checks list from CollectionViewClassifyMenu only for the checks screen. Lead: either the rule or the demo is behind.
4. (checked in source) Tests that need a local server on 127.0.0.1:8099 skip silently (`XCTSkipUnless`) in CI because no job starts one (ios.yml has no such step): HostMapping and Cronet-transport tests are never exercised by CI.
5. (lead) `CYLWebKitWarmUp.runOnce()` can block up to 900 s (`deadline = Date(timeIntervalSinceNow: 900)`, CYLWebViewTestSupport.swift:~58) before the first test of a run; the unit-tests job timeout is 45 min. A slow runner burns most of that budget before any assertion (comment cites hosted-runner stalls).
6. (lead) `scripts/ts-bundle-check.sh` ends with `git diff ... -- TS/dist Sources/CYLWebViewController/Resources` (working tree against index): run locally with uncommitted edits to those paths it fails or passes depending on staging, not on HEAD; in CI it is a clean checkout so it is correct. Also TS/ has no lock file (script comment), so a new tslib can change the output (CRs are ignored).
7. (checked in source) `scripts/ci-docs-only.sh:27` counts any `.md`, anything under `docs/` and `LICENSE` as documents; everything else, including `.github/workflows/*`, `scripts/*`, resources and `Package.swift`, is code. A push that edits only `.agents/skills/*/SKILL.md` is therefore a docs push (the SKILL.md files are .md).
8. (lead) `ci-changes.sh` treats a green run as one where at least one job besides `changes` succeeded (lines 40-46). A prior run that was green only because of `shellcheck` (cheap job) while macOS jobs were cancelled or queued cannot happen with `needs` semantics alone if macOS jobs failed (the run would not be `success`); I did not check cancelled or skipped macOS jobs beyond reading the script.
9. (checked in source) The demo sets `CYLJSBridgeConfig.ajaxDelegateManager` to its own URLSession manager at launch (WebViewController.swift:52) and DemoChecks resets it to `nil` for the checks row (DemoChecks.swift:25), so opening the checks row silently turns off the demo's native networking for the rest of the process. Lead: global state shared between rows.
10. (checked in source) `WebViewController.init` does all the setup (dequeue, engine, load) in `commonInit()` before the view exists (WebViewController.swift:55-87), and `DemoChecksViewController` creates a `WebViewController` inside its init (:~44). Copying this pattern means the pooled web view is held from init, not viewDidLoad.
11. (checked in source) `Info.plist` has no `UIApplicationSceneManifest`: the demo uses `AppDelegate` and a manual `UIWindow` (AppDelegate.swift:16). An app on scenes must set up the window in a scene delegate instead.
12. (lead) `DemoAjaxDelegateManager.dataTask` returns a task from `URLSession.dataTask(with:completionHandler:)` and sends completion with `error` only when `data == nil` (WebViewController.swift:29): an HTTP response with an error and partial data would be reported as success. Probably intended for the demo; do not copy it as production error handling.
13. (checked in source) The Android/Flutter/RN/HarmonyOS/Mini Program jobs in cross-platform.yml are outside the iOS integrator path; `scripts/sync-bridge-js.js --check` means `Sources/CYLWebViewController/Resources/CYLJSBridgeAJAXProtocolHook.js` is the source for those platforms (sync-bridge-js.js:15-16, 23-24) while iOS ships `CYLJSBridgeAJAXHook.js` (Package.swift:49-50).

## 7. Skill hand-off (facts an integrator skill should state)

1. Add the package by `revision:` (tag name allowed), never `from:`, because the package depends on two packages by revision. Evidence: scripts/spm-mirror-README.md:21; Package.swift:28, 33.
2. Minimum: iOS 17, swift-tools 6.1 (Xcode 16.3 or later). Evidence: Package.swift:1, 12; scripts/spm-mirror-README.md:21.
3. Product names: `CYLWebViewController` (core) and optional `CYLWebViewControllerCronet` (about 20 MB). Evidence: Package.swift:15-19.
4. Set the pool configuration (`makeWebViewConfiguration`) before the first web view is made; warm one web view at launch with `enqueueWebView(with:)`; take views with `dequeueWebView(with:webViewHolder:)` and return them in `deinit`. Evidence: WebViewController.swift:43-53, 67-75.
5. A JSBridge module is a class with `CYLJSBridgeModule`, `static moduleName()`, and methods with the exact selector `<method>:params:responseCallback:` via `@objc(...)`; a singleton module needs `isSingleton()` and `@objc(initWithEngine:context:)`; register with `engine.moduleRegister.registerModuleClass(_:)` or `(_:withContext:)`; JS calls `window.CYLJSBridge.call(module, method, data, cb)`. Evidence: DemoModules.swift:7-86; IssueTests.swift:42-56.
6. `engine.config.enableAjaxHook = true` selects the native-sent Ajax hook; `CYLJSBridgeConfig.ajaxDelegateManager` supplies the app's networking and must call response, data, completion callbacks in that order. Evidence: WebViewController.swift:19-32, 77.
7. Recover from a white page: reload in `viewWillAppear` when `title == nil`, and in `webViewWebContentProcessDidTerminate`. Evidence: WebViewController.swift:126-134, 165-168.
8. Offline package: register `CYLOfflinePackage.registered` before the first web view is created; files live in `<root>/<host>/`; `fallsBackToNetwork = false` gives 404 for missing files; a path outside the folder is not served. Evidence: DemoChecks.swift:69-94; CYLOfflinePackageTests.swift:35-60.
9. Host mapping (`CYLWebHostMapping.setHostMappings`) is an iOS 17 proxy; load the mapped URL only after the completion block. Evidence: DemoChecks.swift:59-67; CYLWebHostMappingTests.swift:44-60.
10. Tests: run on a simulator with `scripts/unit-tests.sh` (scheme `CYLWebViewController-Package`), not `swift test`; the port-8099 tests (HostMapping, Cronet transport) skip unless `python3 -m http.server 8099 --bind 127.0.0.1` is running. Evidence: scripts/unit-tests.sh:4-6, 42; CYLWebHostMappingTests.swift:6-8, 45; CYLJSBridgeCronetTransportTests.swift:5-6.
11. The demo builds with `scripts/ci-build-example.sh CYLWebViewControllerDemo` (generic iOS Simulator destination, `CODE_SIGNING_ALLOWED=NO`); the demo needs `../Example-Shared` as a folder reference in its resources (pbxproj:17, 126). Evidence: ci-build-example.sh:41-49.
12. Demo launch arguments for scripted checks: `-CYLDemoOpenURL`, `-CYLDemoOpenBrowser`, `-CYLDemoOpenTabBar`, `-CYLDemoOpenSearchBar`, `-CYLDemoBrowserAsRoot YES`, `-CYLDemoOpenRow N`, `-CYLDemoAutoRun YES`. Evidence: AppDelegate.swift:19-48; HomeViewController.swift:92; DemoChecks.swift:55.
13. For an Objective-C app: `@import CYLWebViewController;` works with the old names (`CYLWebView`, `CYLWebViewPool`, `CYLJSBridgeEngine`, `CYLJSBridgeModule`, `CYLWebBrowserViewController`). Evidence: CYLWebViewControllerObjCCallerTests.m:12-79.
14. Copying the demo files out: `DemoHistory.swift` and `DemoChecksViewController.swift` import CollectionViewClassifyMenu, CYLSearchViewController and CYLTabBarController; the minimal copy is `WebViewController.swift` + `DemoModules.swift` (imports only CYLWebViewController, UIKit, WebKit). Evidence: WebViewController.swift:11-13; DemoModules.swift:12-13; DemoHistory.swift:10-14.
15. CI facts to state to integrators who fork: the iOS workflow needs a macOS runner with Xcode that has the iOS 26-era SDK (default `macos-26`, override with repository variable `MACOS_RUNNER`); `changes` job needs `actions: read` and uses `gh api` with `GH_TOKEN`. Evidence: ios.yml:10, 40-55.
