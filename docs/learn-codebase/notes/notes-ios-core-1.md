# notes-ios-core-1: iOS core (Sources/CYLWebViewController, Sources/CYLWebViewControllerCronet, Package.swift)

Commit read: a8194f9
Date: 2026-12-16
Status: unverified (read only; nothing built or run)

All paths are relative to the repository root. Line numbers are of commit a8194f9. A tool hook refused several shell calls during this read, so some files were read only in part (see section 1); parts not read are named.

## 1. What the area is, and what was read

CYLWebViewController (iOS) is a WKWebView library: a JSBridge (one WKScriptMessageHandler named `CYLJSBridgeMessage`, modules, sync calls through `prompt`), Ajax / Fetch / form body hooks that route page requests to native (so NSURLProtocol-style interception keeps bodies and Cookies sync with NSHTTPCookieStorage), a web view pool, a preloader, offline packages (custom scheme), HTTPDNS for pages (local proxy), and a demo browser view controller. It is a port of KKJSBridge (file headers: "karos li"). The optional product `CYLWebViewControllerCronet` plugs Cronet in as the network stack of the hooked requests.

SwiftPM products (Package.swift:17-21): `CYLWebViewController` and `CYLWebViewControllerCronet`.

| File | Lines read / total | Role |
|:--|:--|:--|
| Package.swift | 76 / 76 | products, deps, targets |
| Sources/CYLWebViewController/CYLJSBridgeEngine.swift | 250 / 250 | engine: one per web view |
| Config/CYLJSBridgeConfig.swift | 362 / 362 | hook switches, page rules, global handlers |
| Config/CYLWebHostMapping.swift | 72 / 72 | HTTPDNS via CYLLocalProxy (comment lines in CJK skipped in my view) |
| Config/CYLOfflinePackage.swift | 145 / 145 | offline custom scheme |
| Register/CYLJSBridgeModuleRegister.swift | 238 / 238 | module protocol and register |
| Register/CYLJSBridgeModuleMetaClass.swift | decls only (grep) / 37 | meta class |
| Dispatcher/CYLJSBridgeMessageDispatcher.swift | 248 / 248 | message dispatch, callbacks |
| Dispatcher/CYLJSBridgeMessage.swift | decls only / 39 | message model |
| View/CYLWebView.swift | 492 / 492 | WKWebView subclass, cookie sync, delegate forwarder |
| View/Extension/WKWebView+CYLJSBridgeEngine.swift | 130 / 130 | `cylEngine`, sync call handler |
| View/Extension/WKWebView+CYLWebViewExtension.swift | about 110 / 113 | UA registration, cache clear |
| View/CookieManager/CYLWebViewCookieManager.swift | decls only / 268 | cookie sync helpers (bodies not read) |
| View/WebViewPool/CYLWebViewPool.swift | 391 / 391 | pool |
| View/WebViewPool/WKWebView+CYLWebViewReusable.swift | 165 / 184 | holder, reuse counters, enter/leave pool |
| View/WebViewPool/CYLWebViewPreloader.swift | about 140 / 197 | preload and prerender |
| Browser/CYLWebBrowserViewController.swift | about 270 / 577 (decls of the rest by grep) | demo browser container |
| Browser/CYLWebPlusButton.swift | 0 / 63 | not read |
| Modules/Cookie/CYLJSBridgeModuleCookie.swift | 137 / 230 | module "cookie" |
| Modules/Ajax/CYLJSBridgeAjaxDelegate.swift | 80 / 80 | delegate, manager, task, transport protocols |
| Modules/Ajax/AjaxHook/CYLJSBridgeAjaxSessionRouter.swift | 104 / 104 | shared URLSession |
| Modules/Ajax/AjaxHook/CYLJSBridgeXMLHttpRequest.swift | about 180 / 1004 (+ grep of the rest) | native XHR |
| Modules/Ajax/AjaxHook/CYLJSBridgeModuleXMLHttpRequestDispatcher.swift | decls only / 233 | module for the page's XHR |
| Modules/Ajax/Util/CYLJSBridgeAjaxBodyHelper.swift, FormData/* (4 files, 874 lines) | decls only | body and multipart building |
| Util/* (7 files, 400 lines) | decls only; OriginRules 91 / 91 read | helpers |
| Resources/CYLJSBridgeAJAXHook.js (2232), CYLJSBridgeAJAXProtocolHook.js (1658) | 0 / 3890 | built JS, not read (source is TS/src; other reader's area) |
| Sources/CYLWebViewControllerCronet/CYLJSBridgeCronet.swift | 136 / 136 | Cronet install and transport |

Directory totals: Sources/CYLWebViewController 11069 lines in 36 files (including the two JS files), Cronet 136 lines.

## 2. Public API an integrator uses (name, file:line)

Engine (one per web view), Sources/CYLWebViewController/CYLJSBridgeEngine.swift:
- `CYLJSBridgeEngine.bridge(for: WKWebView) -> CYLJSBridgeEngine` (:113, ObjC `bridgeForWebView:`). Returns the existing engine when the web view already has one (:117). Installs the user script and the message handler.
- `engine.config` (:39), `engine.moduleRegister` (:33), `engine.bridgeReady` (:42), `engine.bridgeReadyCallback` (:53).
- `engine.allowedOriginRules: [String]` (:62), default `["*"]`. `isFrameAllowed(_:)` (:68).
- `engine.dispatchEvent(_:data:)` (:133) native to H5 event; `engine.dispatchCall(_:method:data:callback:)` (:163) native-initiated call.
- `CYLJSBridgeEngine.frameURLKey = "cylFrameURL"` (:26): key a module finds in `params` for a call made by an iframe (absent for the main frame).

Config (`engine.config`), Config/CYLJSBridgeConfig.swift:
- `enableAjaxHook: Bool` (:74): default false (:43). `isAjaxHookActive` (:89) is read-only. `pageRequestedAjaxHook(_:)` (:115) is called by the engine when the page asks.
- `enableCookieSetHook` (:263) and `enableCookieGetHook` (:293): default true (:52-53).
- Static: `ajaxHookIncludedPageRules` default `["*"]` (:139), `ajaxHookExcludedPageRules` default empty (:143), `cookieHookExcludedPageRules` default empty (:150), `maximumConnectionsPerHost` default 6 (:209, read once at the first intercepted request), `sessionConfigurationHandler` (:225), `ajaxHookEventHandler` (:191; events `requestFailed`, `pageSwitchedHook`, enum :25), `ajaxDelegateManager` (:317; ObjC only protocol, see :48 of CYLJSBridgeAjaxDelegate.swift), `ajaxTransport` (:233; Swift only, not `@objc`).
- `applyPageRules(forPageURL:)` (:156): called by `CYLWebView` on each main-frame navigation; other web views must call it themselves from `decidePolicyFor navigationAction` (doc comment :133-134).

Modules, Register/CYLJSBridgeModuleRegister.swift:
- `@objc protocol CYLJSBridgeModule` (:12): `static moduleName() -> String`, optional `isSingleton()`, `methodInvokeMapper()`, `methodInvokeQueue()`. Initializer is optional by selector `initWithEngine:context:` (:48-57).
- `registerModuleClass(_:)` (:88), `registerModuleClass(_:withContext:)` (:102), `registerModuleClass(_:withContext:initialize:)` (:117).
- A module method is found by selector `<method>:params:responseCallback:` (Dispatcher :156), called with `(engine, params, callback)`, on `OperationQueue.main` unless the module returns its own queue (:145-150).
- Built in: modules named "cookie" (Modules/Cookie/CYLJSBridgeModuleCookie.swift:26-27, singleton) and the XMLHttpRequest dispatcher (registered in Engine :226-227). The page script calls them; the integrator does not call them.

Web view and sync calls:
- `CYLWebView` (View/CYLWebView.swift:92, `open class CYLWebView: WKWebView`), `init(frame:configuration:)` (:103). It is its own navigationDelegate and forwards to the app's delegate (:468-491). Properties: `navigationFailureHandler` (:229), `mediaCapturePermissionHandler` (:296).
- Own WKWebView subclass instead of CYLWebView: forward prompt panels to `webView.cylHandleSyncCall(withPrompt:defaultText:initiatedBy:completionHandler:)` (View/Extension/WKWebView+CYLJSBridgeEngine.swift:83; a sync call is the prompt text "CYLJSBridge", :84). Example in the doc comment of Engine :144-150.
- `WKWebView.cylEngine` (:50).

Pool and preload:
- `CYLWebViewPool.sharedInstance()` (View/WebViewPool/CYLWebViewPool.swift:21); `webViewMaxReuseCount = 5` (:27); `webViewReuseLoadUrlStr = ""` (:32); `webViewMaxReuseTimes = .max` (:36); `dequeueWebView(with:webViewHolder:)` (:69); `makeWebViewConfiguration(_:)` (:89); `enqueueWebView(with:)` (:97); `enqueueWebView(_:)` (:133); `clearAllReusableWebViews()` (:170); `removeReusableWebView(_:)` (:184).
- `WKWebView.cylAllowsPrivateWebKitAPI` static, default false (WKWebView+CYLWebViewReusable.swift:137); `cylHolderObject` (:39), `cylReusedTimes` (:56), `cylInvalid` (:66), `cylCanBeReused` (:143).
- `CYLWebViewPreloader.shared` (:16): `preload(_:completion:)` (:59), `prerender(_:webViewClass:configure:)` (:135), `takePrerenderedWebView(for:holder:)` (:169), `hasFinishedPrerendering(_:)` (:158), `preloadTimeout = 30` (:20), `prerenderLifetime = 60` (:24).

Cookies and UA:
- `CYLWebViewCookieManager` class methods: `syncRequestCookie` (:18), `storeCookies(of:)` (:37), `fixRequest` (:125), `copyNSHTTPCookieStorageToWKHTTPCookieStore(forWebViewOniOS11:withCompletion:)` (:151), `copyWKHTTPCookieStoreToNSHTTPCookieStorage(...)` (:207), `cookieCopyTimeout = 5` (:177), `removesCookiesMissingInWebView = false` (:204).
- `WKWebView.cylConfigCustomUA(withType: .replace / .append, uaString:)` (View/Extension/WKWebView+CYLWebViewExtension.swift:26, 45): registers `UserAgent` in `UserDefaults.standard` (:58, :63).
- `WKWebView.cylSafeClearAllCache(includeiOS8:)` (:94).

HTTPDNS and offline:
- `CYLWebHostMapping.setHostMappings(_:completion:)` (Config/CYLWebHostMapping.swift:37), `apply(to: WKWebsiteDataStore)` (:61), `stop()` (:66), `isActive` (:19).
- `CYLOfflinePackage(scheme: "cyl-offline", directory:)` (Config/CYLOfflinePackage.swift:54), `install(in: WKWebViewConfiguration)` (:60), static `registered` (:52) + `installRegistered(in:)` (:67), `resolver` (:43), `fallsBackToNetwork = true` (:45), `CYLOfflineResource` (:20).

Browser container: `CYLWebBrowserViewController` (Browser/CYLWebBrowserViewController.swift:30): `init()` (:110), `init(navigationStyle:)` (:114; `.tabBar` default, `.searchBar`), `openPage(_:)` (:275), `showPage(at:)` (:306), `makeWebView` closure (:78, default builds a `CYLWebView` and installs registered offline packages), `customItems` (:65), `allowsBackForwardNavigationGestures = true` (:54), `showsPageCountItem = true` (:72). I did not find in the part read any call to `CYLJSBridgeEngine.bridge(for:)` or `enableAjaxHook` in this file (grep of the file for those names returned no hit): a web view from `makeWebView` has no bridge unless the app adds one (lead / checked by grep).

Cronet product, Sources/CYLWebViewControllerCronet/CYLJSBridgeCronet.swift:
- `CYLJSBridgeCronet.install(hostMappings: [String: String] = [:])` (:19), `setHostMappings(_:)` (:37), `uninstall()` (:42). It sets `CYLJSBridgeConfig.ajaxTransport` (:31) and `CYLWebHostMapping.mappingsHandler` (:33).

Protocols for a custom network stack: `CYLJSBridgeAjaxDelegateManager` (Modules/Ajax/CYLJSBridgeAjaxDelegate.swift:48), `CYLJSBridgeAjaxTransport` (:78), `CYLJSBridgeAjaxTask` (:61).

## 3. Requirements and settings

- Package.swift: `// swift-tools-version:6.1` (:1), `platforms: [.iOS(.v17)]` (:14), `swiftLanguageModes: [.v5]` (:72, the comment says tools 6.1 is needed for `traits`).
- Dependencies (Package.swift:25-35): CYLTabBarController-Swift `from: "1.101.2", traits: []` (the `traits: []` means no Lottie); CYLSearchViewController pinned by `revision: "0f06d696..."` (TODO to move to 0.1.6 by version); CYLCURLNetworking pinned by `revision: "2358b7bd..."`. The core target uses products CYLLocalProxy, CYLTabBarController, CYLSearchViewController (:39-43). The Cronet target uses CYLCronet (:55). Two of the three dependencies are by commit, not by version, so an integrator's resolution depends on those commits.
- Resource: `.copy("Resources/CYLJSBridgeAJAXHook.js")` (:50), loaded through `Bundle.module` (Engine :207). `CYLJSBridgeAJAXProtocolHook.js` is excluded from the iOS target (:49). Missing resource gives an NSLog and an `assertionFailure` (Engine :214-215): no bridge.
- The Cronet product adds the Cronet binary (about 20 MB, Package.swift:19-20 comment).
- Defaults at a glance: ajax hook off; cookie set and get hooks on; `allowedOriginRules` `["*"]`; `maximumConnectionsPerHost` 6; pool max 5; private WebKit API off.
- Source comments say "iOS 15 (the minimum system)" (CYLWebView.swift:106-108, :197) but Package.swift says `.iOS(.v17)`: lead, the manifest wins; checked in source (both lines read).
- Test targets: `CYLWebViewControllerTests`, `CYLWebViewControllerObjCTests` (Package.swift:58-69). Test files exist under Tests/ (16 Swift files, one .m); not read except grep hits.

## 4. How an integrator wires it (from the code and its tests)

Step 1: add the package, link the product. Add `CYLWebViewController` (and `CYLWebViewControllerCronet` only if Cronet is wanted) as a dependency; iOS 17+, tools 6.1.

Step 2: create the web view and the bridge (Tests/CYLWebViewControllerTests/CYLWebViewControllerIssueTests.swift:44-45, ...AjaxHookSwitchTests.swift:55-56):
```swift
let engine = CYLJSBridgeEngine.bridge(for: webView)
engine.moduleRegister.registerModuleClass(CYLTestCounterModule.self)
engine.config.enableAjaxHook = true   // default false
```
Use `CYLWebView` (not plain WKWebView) to get the cookie sync, the page rules and the sync-call handling for free. ObjC variant (Tests/CYLWebViewControllerObjCTests/CYLWebViewControllerObjCCallerTests.m:64-66): `engine.config.enableAjaxHook = NO;` and `[engine.moduleRegister registerModuleClass:CYLObjCEchoModule.class]`.

Step 3: write a module (rules from Register :12-62 and Dispatcher :156):
```swift
@objc(MyModule) class MyModule: NSObject, CYLJSBridgeModule {
    @objc static func moduleName() -> String { "my" }
    @objc(doIt:params:responseCallback:)   // selector must be <method>:params:responseCallback:
    func doIt(_ engine: CYLJSBridgeEngine, params: [String: Any]?, responseCallback: (([String: Any]?) -> Void)?) { responseCallback?(["ok": true]) }
}
```
(Shape taken from `CYLJSBridgeModuleCookie`, Modules/Cookie/CYLJSBridgeModuleCookie.swift:46-47, 79-80. The method must be exposed to the Objective-C runtime with that selector; I did not read a test module to confirm the exact attributes: lead.)

Step 4: use your own WKWebView subclass instead of CYLWebView: in `webView(_:runJavaScriptTextInputPanelWithPrompt:defaultText:initiatedByFrame:completionHandler:)` first call `webView.cylHandleSyncCall(withPrompt:defaultText:initiatedBy:completionHandler:)` and return when it gives true (Engine :144-150; CYLWebView.swift:381-383). Also call `engine.config.applyPageRules(forPageURL:)` on every main-frame navigation (CYLWebView.swift:183-185).

Step 5: narrow the bridge to your own pages when the app shows third-party pages: `engine.allowedOriginRules = ["https://example.com", "https://*.example.com"]` (rules syntax: Engine :55-61; matcher Util/CYLJSBridgeOriginRules.swift:17).

Step 6 (optional): page rules (white / black list) as static arrays, for example from the server: `CYLJSBridgeConfig.ajaxHookExcludedPageRules = [...]`, `CYLJSBridgeConfig.cookieHookExcludedPageRules = [...]`.

Step 7 (optional): pool. `CYLWebViewPool.sharedInstance().makeWebViewConfiguration { cfg in ... }`, then `dequeueWebView(with: CYLWebView.self, webViewHolder: self)`; when a `CYLWebView` finishes a page it preloads the next one itself (CYLWebView.swift:246-254, 448-458). Re-create the bridge after each dequeue (see gotcha G1).

Step 8 (optional): HTTPDNS. `CYLWebHostMapping.setHostMappings(["host": "1.2.3.4"]) { active in ... }` (the library does not query HTTPDNS: you pass the answers, CYLWebHostMapping.swift:6-11 comment). Call before the page loads; it sets the proxy on `WKWebsiteDataStore.default()` (:44-48).

Step 9 (optional): Cronet. `CYLJSBridgeCronet.install(hostMappings: [...])` once, early (Cronet file :5-9 comment). Checked after `ajaxDelegateManager` (XHR :330-336).

Step 10 (optional): offline package. `let p = CYLOfflinePackage(directory: dirURL); CYLOfflinePackage.registered = [p]` before creating web views; pages must use the scheme (default `cyl-offline://host/path`), because https cannot be served by a scheme handler (CYLOfflinePackage.swift:5-10 comment). A `WKWebViewConfiguration` you build yourself needs `p.install(in: configuration)`; the pool, the preloader and `CYLWebBrowserViewController.makeWebView` call `installRegistered` for you (Pool :385, Preloader :65, Browser :80).

## 5. Limits, gotchas and defect leads

G1 (checked in source) A pooled web view loses its bridge. `componentViewWillEnterPool` sets `cylEngine = nil` and calls `removeAllUserScripts()` (WKWebView+CYLWebViewReusable.swift:106-114). The message handler stays under the same name; the next `bridge(for:)` returns a new engine (since `cylEngine` is nil) and re-adds the script and handler (Engine :113-122, :218-222). So bridge again after every `dequeueWebView`.

G2 (checked in source) Without `cylAllowsPrivateWebKitAPI = true` the pool does not hand out a web view that has shown a page (`cylCanBeReused`, Reusable :143-147; enqueue then removes it, Pool :145-146). Only web views made ahead by the pool are reused. Setting the switch calls private selectors `_removeAllItems` (Reusable :159) and, for `.append` UA, `_userAgent` (Extension :67-68). Private API is opt-in and off by default, as the repository rule requires.

G3 (checked in source) The Ajax hook is off by default (Config :43). With `ajaxDelegateManager` or `ajaxTransport` set, redirects are followed by the external library and the page sees only the final response (issue #66 fix covers the built-in path only: CYLJSBridgeAjaxDelegate.swift:43-44, 72-73). Cronet also returns the whole body at once, no streaming (Cronet file :10-11).

G4 (checked in source) `ajaxTransport` is `public static` without `@objc` (Config :233): not reachable from Objective-C; `ajaxDelegateManager` is the ObjC route.

G5 (checked in source) `maximumConnectionsPerHost` and `sessionConfigurationHandler` are read once, when the first request is intercepted (Config :205-225; Router :29-31). The router renews the session only when the local proxy port changes and no task is in flight (Router :35-40, 59-66). Cronet cannot be installed in the session configuration any more (Config :214-215).

G6 (checked in source) Page-set switch. A page can turn the hook off with `window.CYLJSBridgeConfig.enableAjaxHook(0)`; it cannot turn on a hook the app has off; setting `engine.config.enableAjaxHook` clears the page's switch-off (Config :80-82, :104-114).

G7 (checked in source) `CYLWebView` always sets itself as `navigationDelegate`; the app's delegate is forwarded (:468-491). The delegate is stored weakly (`realNavigationDelegate`, :95), so the app must keep its own strong reference to the delegate it sets.

G8 (checked in source) `CYLWebView.load(_:)` syncs cookies for every request with a scheme (:122-127). `createWebViewWith` (target=_blank) returns nil and loads the request in the same web view (:312-320): no new window is created.

G9 (checked in source) JavaScript alert/confirm/prompt panels use hard-coded Chinese button titles ("确认", "取消", "确定", :332, 356, 359, 398, 409): no localization. Panels are suppressed while the holder view controller is transitioning (`canShowPanel`, :420-427).

G10 (checked in source) Sync call: a nil answer results from any failure (frame not allowed, bad JSON, engine gone); empty response dictionary is also answered nil (WKWebView+CYLJSBridgeEngine.swift:104-125).

G11 (checked in source) `bridgeReady` becomes true only on a message from the page, not on a native `dispatchCall` (Dispatcher :70-82). Config scripts are evaluated in the page only after `bridgeReady`; before that they are user scripts for later pages (Config :340-361).

G12 (checked in source) The UA registration writes `UserAgent` into `UserDefaults.standard` (Extension :58, 63): it applies to web views made after the call, and the `.append` type reads the system UA from a throwaway web view (asynchronous) unless private API is allowed.

G13 (checked in source) `CYLWebHostMapping` sets the proxy on `WKWebsiteDataStore.default()` only (:44-48); a web view with another data store needs `apply(to:)` before it loads a page (:57-60 comment). Once active, the bridge's own URLSession also goes through the proxy at 127.0.0.1 (Router :52-54).

G14 (checked in source) The module register finds methods by selector at runtime and a module with no `moduleName` is silently not registered (returns nil, Register :135-137); a call to an unregistered module or method is answered with nil, with a log in DEBUG only (Dispatcher :96-101, :206-211).

G15 (checked in source) Module methods run on the main queue by default (Dispatcher :150); a slow module blocks the UI. DEBUG builds log a warning when a call takes more than 16 ms (:201-203).

G16 (lead) `CYLWebViewCookieManager.removesCookiesMissingInWebView = false` and `cookieCopyTimeout = 5` are declared (:177, :204) but I did not read how they are used.

G17 (lead) `CYLWebBrowserViewController` registers shared plus buttons on the tab bar (`registerPlusButtons`, :98-101) and its `viewWillAppear` says "Another browser may have taken the shared plus button" (:199): two browsers alive at once may fight over it; not read further.

G18 (lead) `CYLOfflinePackage.registered` is a plain static array without a lock (:52): set it once at start-up, before any web view is made, on the main thread.

G19 (lead) Dependencies pinned by git revision (Package.swift:28-35) can not be resolved when the commit disappears; the file already carries TODOs to move to versions.

G20 (lead, not read) JavaScript sides (the two Resources/*.js files, 3890 lines) and the multipart / body helper code were not read: no claim about Fetch, FormData or Blob handling is made here.

G21 (lead) `CYLJSBridgeEngine.deinit` removes the script message handler by name only when no other engine took over (:92-97). A pooled web view that was bridged twice is handled by the check; an app that adds its own handler named `CYLJSBridgeMessage` would clash (name is fixed, :12).

## 6. Skill hand-off: facts an integrator skill should state (each with evidence)

1. Platform floor and tools: iOS 17+, Swift tools 6.1, Swift 5 language mode (Package.swift:1, :14, :72). The code comments that say iOS 15 are stale (CYLWebView.swift:106, :197).
2. Two products: `CYLWebViewController` and optional `CYLWebViewControllerCronet` (about 20 MB Cronet binary) (Package.swift:17-21).
3. Dependencies: CYLTabBarController-Swift from 1.101.2 (traits: []), CYLSearchViewController and CYLCURLNetworking both pinned by git revision (Package.swift:25-35).
4. Entry point is `CYLJSBridgeEngine.bridge(for: webView)`; calling it twice returns the same engine (CYLJSBridgeEngine.swift:113-119).
5. Ajax hook is off by default; cookie set/get hooks are on by default (CYLJSBridgeConfig.swift:43, :52-53).
6. Use `CYLWebView` for cookie sync, page rules and sync calls; with another WKWebView call `cylHandleSyncCall` from the prompt delegate and `applyPageRules(forPageURL:)` from the navigation delegate (CYLJSBridgeEngine.swift:144-150; CYLWebView.swift:183-185, 381-383).
7. Module contract: static `moduleName()`, selector `<method>:params:responseCallback:`, main queue by default, optional `methodInvokeQueue`, optional `initWithEngine:context:` (CYLJSBridgeModuleRegister.swift:12-62; Dispatcher :156, :145-150).
8. Security: `allowedOriginRules` default `["*"]` lets every frame of every page call modules; set origins when the app shows pages it does not own (CYLJSBridgeEngine.swift:55-62). Rule syntax: "*", "https://host", "https://*.host", "https://".
9. Pool: bridge again after `dequeueWebView` (G1); without `cylAllowsPrivateWebKitAPI` only never-used web views are reused (G2); `webViewMaxReuseCount` 5 (Pool :27).
10. Network paths of the hooked requests, in the order the code checks: `ajaxDelegateManager`, then `ajaxTransport` (Cronet), then the built-in shared URLSession (CYLJSBridgeXMLHttpRequest.swift:330-341). Redirect behavior differs (G3).
11. HTTPDNS for pages is opt-in through `CYLWebHostMapping.setHostMappings`; the library does not query HTTPDNS itself; one call also feeds Cronet when installed (CYLWebHostMapping.swift:6-11, :37-39; Cronet file :33).
12. Offline packages use their own scheme (default "cyl-offline"), pages must use that scheme or relative URLs; fallback to https when `fallsBackToNetwork` (CYLOfflinePackage.swift:30-32, :45).
13. Private WebKit API stays behind `WKWebView.cylAllowsPrivateWebKitAPI`, default false (WKWebView+CYLWebViewReusable.swift:129-137).
14. Objective-C callers: class names and selectors are kept (`@objc(CYL...)`); `ajaxTransport` and the Cronet product are Swift-only (Config :233; Cronet file :17 `public enum` without `@objc`).
15. Resource: only `CYLJSBridgeAJAXHook.js` ships in the iOS target; edit `TS/src` and rebuild, never the built file (Package.swift:46-50; AGENTS.md code rule).
