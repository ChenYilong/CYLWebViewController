# notes-docs-and-skills-1: documents and skills (integrator view)

Commit read: a8194f9
Date: 2026-12-16
Status: unverified (read only; nothing built or run)

Area: README.md, CHANGELOG.md, docs/*.md, docs/instructions/, the four skills (.agents/skills/*, docs/skills/*). Code was read only to check claims of README.md and docs/skills/cyl-integrate-webview/SKILL.md.

## 1. What the area is, and lines read

| File | Lines read / total | Note |
|---|---|---|
| README.md | 401 / 401 | bilingual; skill-first install, usage, Ajax hook, HTTPDNS, offline package, demo |
| docs/skills/cyl-integrate-webview/SKILL.md | 293 / 293 | the integrator skill (iOS only in practice) |
| .agents/skills/cyl-example-address-field/SKILL.md | 27 / 27 | maintainer skill (examples) |
| .agents/skills/cyl-webview-lifecycle/SKILL.md | 30 / 30 | maintainer skill |
| .agents/skills/cyl-webview-tabbar/SKILL.md | 16 / 16 | maintainer skill |
| .claude-plugin/plugin.json | all | plugin "cylwebviewcontroller-skills" 0.1.0, skills = ./docs/skills/cyl-integrate-webview |
| docs/README.md, docs/instructions.md | 22 / 22, 9 / 9 | doc index and folder rules |
| CHANGELOG.md | about 40 / 292 | only the Unreleased block read (first 40 lines) |
| docs/*.md other (Examples 879, Lifecycle 792, Port 676, FAQ 463, TabBar 418, AjaxHook 312, CrossPlatform 225, Enhancements 194, HTTPDNS-Network-Research 198, ...) | not read, only wc -l | out of scope for this pass; other readers may hold them |
| docs/instructions/*.md (14 files, 9 to 107 lines) | not read | AGENTS.md says do not read by default |

Maintainer skills (.agents/skills) are for people who develop this repository, not for integrators. Only docs/skills/cyl-integrate-webview is for integrators (published by raw URL and by the Claude plugin manifest).

Source files read for checks (lines read / total): Package.swift 75/75; CYLJSBridgeEngine.swift 250/250; Config/CYLJSBridgeConfig.swift about 95/362; Config/CYLWebHostMapping.swift 72/72; Config/CYLOfflinePackage.swift about 110/145; Register/CYLJSBridgeModuleRegister.swift 135/238; View/WebViewPool/CYLWebViewPool.swift about 140/391; View/WebViewPool/WKWebView+CYLWebViewReusable.swift 100-184 of 184; View/CYLWebView.swift 60-330 of 492; View/Extension/WKWebView+CYLJSBridgeEngine.swift 140/140; Browser/CYLWebBrowserViewController.swift 15-130 of 577; Util CYLJSBridgeOriginRules.swift about 85/ (whole file); Sources/CYLWebViewControllerCronet/CYLJSBridgeCronet.swift about 50.

## 2. Public API an integrator uses (checked in source)

All paths relative to Sources/CYLWebViewController/ unless noted.

- Pool (View/WebViewPool/CYLWebViewPool.swift): sharedInstance() :16 area; dequeueWebView(with:webViewHolder:) :69; makeWebViewConfiguration(_:) :90; enqueueWebView(with:) :97; enqueueWebView(_:) :133; webViewMaxReuseCount = 5; webViewReuseLoadUrlStr = ""; webViewMaxReuseTimes = .max.
- Web view: open class CYLWebView: WKWebView (View/CYLWebView.swift:92). It sets itself as navigationDelegate and forwards to the app's delegate through an override (CYLWebView.swift:468-473), so `webView.navigationDelegate = self` is safe. Also navigationFailureHandler, mediaCapturePermissionHandler (nil = system prompt).
- UA: WKWebView.cylConfigCustomUA(withType: .append/.replace, uaString:) and the variant with completion (View/Extension/WKWebView+CYLWebViewExtension.swift:26, :45).
- Engine (CYLJSBridgeEngine.swift): CYLJSBridgeEngine.bridge(for:) :113 (returns the existing engine on a second call); dispatchEvent(_:data:) :133; dispatchCall(_:method:data:callback:); bridgeReadyCallback :53; allowedOriginRules = ["*"] :62; moduleRegister; config; isFrameAllowed(_:). The web view holds the engine weakly (cylEngine, View/Extension/WKWebView+CYLJSBridgeEngine.swift:~33): keep your own strong reference.
- Own WKWebView instead of CYLWebView: forward the JS prompt to cylHandleSyncCall(withPrompt:defaultText:initiatedBy:completionHandler:) (WKWebView+CYLJSBridgeEngine.swift:~75-140; the doc comment is at CYLJSBridgeEngine.swift:~140-165).
- Modules (Register/CYLJSBridgeModuleRegister.swift): protocol CYLJSBridgeModule with static moduleName() (required), optional isSingleton(), methodInvokeMapper(), methodInvokeQueue(); registerModuleClass(_:), (_:withContext:), (_:withContext:initialize:) (:90, :104, :119). Init must be `@objc(initWithEngine:context:) init(engine:context:)`. Callable methods must be `@objc(<name>:params:responseCallback:)` (Dispatcher/CYLJSBridgeMessageDispatcher.swift:156).
- Config (Config/CYLJSBridgeConfig.swift): engine.config.enableAjaxHook (:74, default false); isAjaxHookActive; static ajaxHookIncludedPageRules ["*"] (:139), ajaxHookExcludedPageRules [] (:143), cookieHookExcludedPageRules [] (:150), ajaxHookEventHandler (:191), sessionConfigurationHandler (:225), ajaxTransport (used by Cronet).
- HTTPDNS: CYLWebHostMapping.setHostMappings(_:completion:) :37, apply(to:) , stop(), isActive (Config/CYLWebHostMapping.swift). Cronet: product CYLWebViewControllerCronet, CYLJSBridgeCronet.install(hostMappings:) (Sources/CYLWebViewControllerCronet/CYLJSBridgeCronet.swift:19), setHostMappings :37, uninstall.
- Offline package: CYLOfflinePackage(scheme: "cyl-offline", directory:), static registered (Config/CYLOfflinePackage.swift:52), install(in:) :60, resolver, fallsBackToNetwork = true.
- Preloader: CYLWebViewPreloader.preload(_:completion:) :59, prerender(_:webViewClass:configure:) :135, takePrerenderedWebView(for:holder:) :169 (View/WebViewPool/CYLWebViewPreloader.swift). `.shared` was not read.
- Browser: CYLWebBrowserViewController() = tab bar style; init(navigationStyle:) with CYLWebNavigationStyle .tabBar/.searchBar; allowsBackForwardNavigationGestures = true (Browser/CYLWebBrowserViewController.swift:54); customItems, customItemHandler, showsPageCountItem, makeWebView (:~80), pageLoadState (:95), retry() (:356), addressBar, tabBar, suggestionView.
- Private API switch: WKWebView.cylAllowsPrivateWebKitAPI = false (View/WebViewPool/WKWebView+CYLWebViewReusable.swift:137).

## 3. Requirements and settings

- iOS 17 minimum (Package.swift:12), swift-tools-version 6.1 (:1), so Xcode 16.3 or later; sources stay Swift 5 mode (:74). SwiftPM only. CocoaPods removed.
- Products: CYLWebViewController, and optional CYLWebViewControllerCronet (about 20 MB Cronet binary) (Package.swift:15-19).
- Dependencies (Package.swift:25-33): CYLTabBarController-Swift from 1.101.2 with traits: []; CYLSearchViewController (main repo, not the -Swift mirror) pinned by revision 0f06d696...; CYLCURLNetworking pinned by revision 2358b7bd... (product CYLLocalProxy; CYLCronet only for the Cronet product). Revision pins mean a library that publishes versions cannot depend on this package.
- No git tag exists in this checkout (git tag printed nothing); CHANGELOG.md has an Unreleased block. Use branch: "master" or revision:.
- JS: only Resources/CYLJSBridgeAJAXHook.js is loaded (resource copy, Package.swift:49-50); CYLJSBridgeAJAXProtocolHook.js is excluded from the target (for other platforms). Built from TS/src with `npm run build` in TS/.
- Defaults: enableAjaxHook false; allowedOriginRules ["*"]; cylAllowsPrivateWebKitAPI false; pool max 5; fallsBackToNetwork true; HTTPDNS does nothing until setHostMappings is called.

## 4. How an integrator wires it (from README.md:133-203 and the skill :27-122, checked against source)

```swift
// Package.swift
dependencies: [ .package(url: "https://github.com/ChenYilong/CYLWebViewController.git", branch: "master") ],
targets: [ .target(name: "YourApp", dependencies: [ .product(name: "CYLWebViewController", package: "CYLWebViewController") ]) ]
```

```swift
import CYLWebViewController
import WebKit

func prepareWebViews() {   // once at launch
    CYLWebView.cylConfigCustomUA(withType: .append, uaString: "YourApp/1.0")
    CYLWebViewPool.sharedInstance().makeWebViewConfiguration { $0.allowsInlineMediaPlayback = true } // before the web view exists
    CYLWebViewPool.sharedInstance().enqueueWebView(with: CYLWebView.self)
}
// in the controller
guard let webView = CYLWebViewPool.sharedInstance().dequeueWebView(with: CYLWebView.self, webViewHolder: self) as? CYLWebView else { return }
let engine = CYLJSBridgeEngine.bridge(for: webView)         // keep `engine` in a property
engine.allowedOriginRules = ["https://www.example.com", "https://*.example.com"]
engine.config.enableAjaxHook = true
engine.moduleRegister.registerModuleClass(CYLAppModule.self, withContext: self)
engine.bridgeReadyCallback = { engine in engine.dispatchEvent("appReady", data: ["version": "1.0"]) }
deinit { CYLWebViewPool.sharedInstance().enqueueWebView(webView) }
```

Module (skill :99-115): `@objc(CYLAppModule) final class CYLAppModule: NSObject, CYLJSBridgeModule` with `static func moduleName() -> String`, `@objc(initWithEngine:context:) init(engine:context:)`, and `@objc(title:params:responseCallback:) func title(_ engine: CYLJSBridgeEngine, params: [String: Any]?, responseCallback: (([String: Any]?) -> Void)?)`.

Page side: `window.CYLJSBridge.call('app','title',{},cb)` and `window.CYLJSBridge.syncCall('app','title',{})` (null when it cannot be done). Names: event CYLJSBridgeReady (TS/src/index.ts:68), handler CYLJSBridgeMessage (CYLJSBridgeEngine.swift:11), prompt key CYLJSBridge (WKWebView+CYLJSBridgeEngine.swift:84).

HTTPDNS and offline (README:249-264): `CYLWebHostMapping.setHostMappings(["api.example.com": "203.0.113.10"]) { active in }`; `CYLOfflinePackage.registered = [CYLOfflinePackage(scheme: "cyl-offline", directory: packageFolder)]`. Page rules (README:275-287): the static CYLJSBridgeConfig lists above.

Drop-in browser: `CYLWebBrowserViewController()` pushed in a navigation controller (README:99-101); replace `makeWebView` to use your own configuration or pool.

## 5. Where documents and code disagree (claims checked)

Marks: checked in source / lead.

1. checked in source: skill :149 says "Package.swift still has no dependency [on CYLSearch]". Package.swift:28,41 depends on CYLSearchViewController (revision pin) and uses it in the browser. The skill's 4.2 and 4.4 are therefore partly stale (the core now wires the address field, HUD and error page itself, CHANGELOG Unreleased says so).
2. checked in source: skill :44 says two JS files are loaded from the resource bundle. Package.swift:49-50 excludes CYLJSBridgeAJAXProtocolHook.js; the engine loads only CYLJSBridgeAJAXHook.js (CYLJSBridgeEngine.swift, bridgeJSName).
3. checked in source: skill :19 says the private API is only `_removeAllItems` on take-back. Source also uses `_clear` (WKWebView+CYLWebViewReusable.swift:177) and `_userAgent` (WKWebView+CYLWebViewExtension.swift:67), all behind cylAllowsPrivateWebKitAPI (default false).
4. checked in source: with that default false, a web view that has shown a page is NOT reused: cylCanBeReused is true only while backForwardList.currentItem == nil (Reusable.swift:143-146) and enqueueWebView(_:) then removes it (CYLWebViewPool.swift:145). So README "reusable web view pool" and skill checklist 6 ("leaving the page returns the web view to the pool") hold only for never-used web views, unless the app sets `WKWebView.cylAllowsPrivateWebKitAPI = true`. README:286 shows the switch only as a comment.
5. checked in source: README:137-144 calls cylConfigCustomUA(.append) and enqueueWebView in the same launch function. With the default switch the UA is read asynchronously with JavaScript and applies to web views made after the completion ran (WKWebView+CYLWebViewExtension.swift:35-70), so the first pooled web view can lack the custom UA. Lead for the effect on the first web view; the doc comment says so.
6. lead: skill :134-141 lists mirrors (CYLSearchViewController-Swift) while Package.swift:28 depends on the main CYLSearchViewController repo. The skill itself says never reference a main repository and its mirror; an app that follows the skill may end with two packages that vend the same module. Not built.
7. lead: skill :139 asks TabBar mirror from "1.100.6"; Package.swift:25 needs from 1.101.2 with traits: []. SwiftPM should resolve the higher one; an app that enables a trait on the same package may conflict. Not built.
8. checked in source: skill :148 says "the iOS example itself is still TODO" and :280 says Android and cross-platform code are on an unmerged PR branch. This checkout has CYLWebViewControllerDemo/ (AppDelegate.swift:21,26 handle -CYLDemoOpenURL and -CYLDemoOpenBrowser), Example-Android/, CrossPlatform/. README:106 shows demo screenshots. The skill is stale here.
9. checked in source: skill says its SwiftPM facts were read on 2026-12-12 (56f41c8), several commits before a8194f9, so it is stale in places (items 1, 2, 8); git tag is empty, so "no version yet" still holds.
10. checked in source: README:179-203 uses `ModuleContext`, which is not declared anywhere in Sources (grep found no definition); the snippet does not compile on its own. The skill's version uses `withContext: self` and compiles by reading.
11. checked in source: README says every web view the library makes registers the offline package (README:263). Pool (CYLWebViewPool.swift:385), preloader (CYLWebViewPreloader.swift:65) and browser makeWebView (CYLWebBrowserViewController.swift:80) do; a CYLWebView the app creates with its own configuration does not (call CYLOfflinePackage.installRegistered(in:) or install(in:)).
12. checked in source: allowedOriginRules. Skill :126 syntax matches OriginRules (https://host, :port, *.host, scheme://, "*"). A rule "https://host" matches only port 443 (default port rule, OriginRules matchesRule). A bracketed IPv6 rule: parse keeps the brackets in the host while WKSecurityOrigin likely reports no brackets; lead (not run), the skill already says it does not match.
13. checked in source: README:53-57 names (CYLJSBridge, CYLJSBridgeReady, CYLJSBridgeMessage, CYLJSBridge, CYLJSBridge-RequestId) all exist in TS/src and Swift. The claim that window.KK... is gone was checked in TS/src and Sources/*.swift only; the built .js was not grepped (that command failed): lead.
14. checked in source: ajaxHookMode is gone from code (only history in CHANGELOG, Port.md:598, TabBar-Navigation.md:377, AjaxHook.md:31). docs/Port.md:598 still states ".protocolHook by default" as a history item; a reader may take it as current: lead.
15. checked in source: HTTPDNS proxy is set on WKWebsiteDataStore.default() (CYLWebHostMapping.swift:~12 doc, apply(to:)), so the app's own web views on the default store are proxied too; the CHANGELOG says it, README and skill do not.
16. checked in source: README:272-280 page rules, excluded/included defaults, sessionConfigurationHandler "before the first request" match Config (:139,:143,:150,:225).
17. checked in source: README:99 browser defaults (tab bar style, gestures on, retry(), pageLoadState) match Browser/CYLWebBrowserViewController.swift:54,95,356 and the convenience init.
18. lead: README:309-329 "Ajax Hook" section still describes the old KKJSBridge text ("NSMutableRequest", "no binary ajax"), and README:331-372 history lists only 2019-2020 releases. docs/AjaxHook.md is the current text. Not compared line by line.
19. lead: docs/README.md index has no row for docs/Merge-Followups.md (20 lines), although docs/instructions.md:3 says every document has a row. Checked by grep of the name in docs/README.md (not found).
20. lead: README:109 and CHANGELOG say 23 JSON cases; the count in Example-Shared/catalog/cyl_webview_checks.json was not verified (the counting command failed). cyl-check.invalid exists in the demo (DemoChecks.swift:57).
21. checked in source: AGENTS.md is 151 lines and docs/instructions.md 9 lines, under the 200-line limit the rules state.

## 6. What the integrator skill is missing

- The drop-in CYLWebBrowserViewController (README:99, init, makeWebView, customItems) is not in the skill at all; an integrator who only wants "a browser" would hand-wire 4.1-4.4.
- No HTTPDNS: CYLWebHostMapping appears in one table row, with no code, no note that it proxies the default data store, no stop().
- No offline package code (CYLOfflinePackage, cyl-offline:// origin consequences: cookies, CORS and storage separate).
- No page rules and no ajaxHookEventHandler / sessionConfigurationHandler, no mention that enableAjaxHook defaults to false and that pages can call enableAjaxHook(0).
- No Cronet product (CYLWebViewControllerCronet, install(hostMappings:), about 20 MB, redirects followed by Cronet).
- No preloader / prerender.
- No instructions for a non-CYLWebView WKWebView (cylHandleSyncCall in the prompt delegate).
- No effect of cylAllowsPrivateWebKitAPI on reuse and on the UA (items 4 and 5 above); no pool defaults (max 5).
- Module features: methodInvokeMapper, methodInvokeQueue, singleton, context are not explained; nothing on frame URL key cylFrameURL (CYLJSBridgeEngine.swift:~20).
- Source of truth for versions is stale (dated 2026-12-12); items 1, 2, 3, 8 above need a rewrite.
- No Android, Flutter, React Native, HarmonyOS, Mini Program integration steps; only a link to docs/CrossPlatform.md.
- No WebContent process termination handling note (CYLWebView.webViewWebContentProcessDidTerminate reloads; marks the web view invalid so the pool will not hand it out).

## 7. Skill hand-off (facts the integrator skill should state, with evidence)

1. Minimum iOS 17, tools 6.1 (Xcode 16.3+): Package.swift:1,12. Dependencies include CYLSearchViewController by revision and CYLCURLNetworking by revision: Package.swift:28,33.
2. Two products: CYLWebViewController and optional CYLWebViewControllerCronet: Package.swift:15-19.
3. Only CYLJSBridgeAJAXHook.js is loaded on iOS: Package.swift:49-50.
4. enableAjaxHook is off by default: Config/CYLJSBridgeConfig.swift:74 (storedEnableAjaxHook = false at :44 area). allowedOriginRules defaults to ["*"]: CYLJSBridgeEngine.swift:62.
5. Keep a strong reference to the engine: CYLJSBridgeEngine.swift:~38 and WKWebView+CYLJSBridgeEngine.swift (weak proxy).
6. bridge(for:) is idempotent: CYLJSBridgeEngine.swift:113-120.
7. Module selector rule and init selector: Dispatcher/CYLJSBridgeMessageDispatcher.swift:156; Register/CYLJSBridgeModuleRegister.swift:~45-52 (comment).
8. Pool reuse needs cylAllowsPrivateWebKitAPI = true for used web views: WKWebView+CYLWebViewReusable.swift:129-146; CYLWebViewPool.swift:145.
9. CYLWebView forwards to the app's navigationDelegate: CYLWebView.swift:468-473; failures also via navigationFailureHandler.
10. Origin rules syntax and the port default: Util/CYLJSBridgeOriginRules.swift (parse, defaultPort).
11. Offline package scheme rules and registration points: CYLOfflinePackage.swift:52,60; CYLWebViewPool.swift:385; CYLWebViewPreloader.swift:65; CYLWebBrowserViewController.swift:80.
12. CYLWebHostMapping proxies WKWebsiteDataStore.default() and does nothing until called: CYLWebHostMapping.swift:~12-37.
13. Demo launch arguments: CYLWebViewControllerDemo/CYLWebViewControllerDemo/AppDelegate.swift:21,26.
14. Skill plugin manifest: .claude-plugin/plugin.json lists ./docs/skills/cyl-integrate-webview; install by raw URL from master (README:21-25).
15. No git tag yet: use branch/revision.
