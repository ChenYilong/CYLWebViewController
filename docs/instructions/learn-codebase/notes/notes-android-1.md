# notes-android-1: Example-Android (library cylwebview, demo app, Gradle, tests)

Commit read: a8194f9
Date: 2026-12-16
Status: unverified (read only; nothing built or run)

Notice: this note was made by reading source. No build, test or device run happened. Every "lead" is a guess to check; every "checked in source" means I read the cited lines and the claim follows from them (still not run). Paths are relative to the repository root. Abbreviation: K/ = Example-Android/cylwebview/src/main/kotlin/com/cyl/webview/

## 1. What the area is, and the files

Example-Android is one Gradle build (root project name CYLWebViewControllerAndroid, settings.gradle.kts:37) with two modules (settings.gradle.kts:38): :cylwebview (Android library, namespace com.cyl.webview, the Kotlin port of the iOS JSBridge core on android.webkit.WebView) and :app (demo, applicationId com.cyl.webview.example). The library is NOT published to Maven in this build (no maven-publish in cylwebview/build.gradle.kts; checked in source): an integrator copies/includes the module (see section 4).

Lines read / total (wc -l) of the main files:

| File | Read / total | What it is |
|---|---|---|
| settings.gradle.kts | 42/42 | repos, JitPack exclusive content, CYLLocalProxy repo, include, apply cyl-search script |
| cyl-search.settings.gradle.kts | 99/99 | checks out pinned CYL libraries into .cyl-deps/, included build + substitution |
| gradle.properties | 55/55 | AGP flags + pinned commits |
| gradle/libs.versions.toml | 25/25 | versions |
| build.gradle.kts, cylwebview/build.gradle.kts, app/build.gradle.kts | 5+50+41 / same | plugin and dependency setup |
| cylwebview manifest, app manifests, debug network config, ids.xml | all (7, 20, 6, 7, 4) | |
| K/CYLWebView.kt | 127/127 | CYLWebView, CYLWebViewClient, CYLWebChromeClient, CYLRenderProcessGonePolicy |
| K/CYLJSBridgeEngine.kt | 286/286 | CYLJSBridgeConfig, CYLJSBridgeEngine |
| K/CYLJSBridgeModule.kt | 78/78 | module interfaces, register |
| K/CYLJSBridgeMessageDispatcher.kt | 173/173 | message routing, sync calls, error answers |
| K/CYLJSBridgeOriginRules.kt | 69/69 | origin rule matcher |
| K/CYLWebViewPool.kt | 218/218 | CYLReusePool, CYLWebViewPool |
| K/CYLWebViewPreloader.kt | 188/188 | cache preload, off-screen prerender |
| K/CYLWebViewContainer.kt | 594/594 | container (address field, HUD, error page, refresh, lifecycle) |
| K/CYLWebViewActivity.kt | 171/171 | full-screen host |
| K/CYLWebViewFragment.kt | 44/44 | fragment host |
| K/CYLWebViewPageLifecycle.kt | about 87/107 (lines 66-85 were cut from my view) | page lifecycle over CYLDeallocBlockExecutor |
| K/CYLWebBrowser.kt | 501/501 | Chrome-style browser page stack |
| K/CYLWebBrowserAddress.kt | 42/42 | text to URL or search |
| K/CYLWebViewHttpDns.kt | 74/74 | opt-in HTTPDNS proxy switch |
| K/CYLJSBridgeAjaxCookieStore.kt | 34/34 | |
| K/CYLJSBridgeModuleXMLHttpRequestDispatcher.kt | 123/123 | native "ajax" module |
| K/CYLJSBridgeXMLHttpRequest.kt | 480/548 (CORS helpers tail not read) | native XHR on HttpURLConnection |
| K/CYLJSBridgeAjaxBodyHelper.kt | 0/131 | not read |
| app/.../MainActivity.kt | 80/80 | demo entry |
| app/.../CYLExamplePages.kt | about 337/587 | demo pages (tail: Events, About, Self-check, Demo activities not read) |
| src/test (9 files, 1,153 lines total), src/androidTest (8 files, 1,485 lines) | names of test functions only (grep), bodies not read | |

Assets: cylwebview/src/main/assets/cylwebview/CYLJSBridge.js (72,566 bytes) and CYLJSBridgeAjaxHook.js (95,995 bytes): the page-side scripts, loaded by the engine (K/CYLJSBridgeEngine.kt:108-112). They are built output; per AGENTS.md the source is TS/src (not read here). Not read: the two JS files.

## 2. Public API / entry points an integrator uses

Package com.cyl.webview (all in the cylwebview module).

Web view and clients (K/CYLWebView.kt)
- open class CYLWebView(context, attrs = null, config: CYLJSBridgeConfig = CYLJSBridgeConfig()) : WebView, line 21. Property engine (26), var onRenderProcessGone (35), isRenderProcessGone (43). init sets domStorageEnabled = true and installs CYLWebViewClient and CYLWebChromeClient (56-60).
- open class CYLWebViewClient (77): forwards onPageStarted/onPageFinished to the engine; overrides onRenderProcessGone (94) so a gone render process does not kill the app.
- open class CYLWebChromeClient (120): onPermissionRequest denies (121); onJsPrompt routes sync calls to the engine (123).
- Rule (doc 15-19): with your own client classes you must forward onPageStarted, onPageFinished and onJsPrompt to the engine yourself.

Engine and config (K/CYLJSBridgeEngine.kt)
- class CYLJSBridgeConfig(allowedOriginRules = setOf("*"), requiresOriginScoping = !allowedOriginRules.contains("*"), enableAjaxHook = false, ajaxConnectionFactory = CYLJSBridgeAjaxConnectionFactory.Default), line 51-56.
- class CYLJSBridgeEngine (63): moduleRegister (64), isBridgeReady (70), bridgeReadyCallback (77), pageStartedCallback (80), isInstalled (87), isOriginScoped (96), var isAjaxHookEnabled (138, main thread only), dispatchEvent(eventName, data) (191), dispatchCall(module, method, data, callback) (194), onPageStarted() (203), onPageFinished() (218), releasePageResources() (229), handleJsPrompt(url, message, defaultValue, result) (249).
- Companion: CYLJSBridgeEngine.bridgeForWebView(webView, config) (279, call before the first page loads), engineOf(webView) (284). Page-side names: native object CYLJSBridgeNative (272); sync prompt message "CYLJSBridge" (273).

Modules (K/CYLJSBridgeModule.kt)
- fun interface CYLJSBridgeResponseCallback { invoke(JSONObject?) } (10); fun interface CYLJSBridgeMethod { invoke(params, responseCallback?) } (19).
- interface CYLJSBridgeModule (27): moduleName, methods: Map<String, CYLJSBridgeMethod>, optional methodInvokeMapper (36), methodInvokeExecutor (42, null = main thread), syncCallExecutor (51).
- class CYLJSBridgeModuleRegister (58): registerModule (62, same name replaces), getModule (67), moduleNames (71), unregisterModule (75).
- Error answers (K/CYLJSBridgeMessageDispatcher.kt:165-171): data {"error": "moduleNotFound" | "methodNotFound" | "failed", "message": text}; CYLJSBridgeMessageDispatcher.errorData(error, message).

Hosts
- CYLWebViewContainer(context) (K/CYLWebViewContainer.kt:54): createView(): LinearLayout (102), loadPage(url) (184), goBack(): Boolean (289), destroy() (300), pageLifecycle (76), pageLoadCoordinator (88), addressBar (67), contentView (63), webView (55). Protected hooks: onWebViewCreated(webView) (393), createBridgeConfig() (390), createWebView(config) (311), usesWebViewPool (348, default false), usesPrerenderedPages (359, default false), destroyWebView (375), onPermissionRequest (368), createAddressBar (423), addressForInput (482), onPageStarted/onPageFinished/onLoadProgressChanged/onPageLoadFailed/onRetryLoad/onPullToRefresh (526-581), onWebViewRenderProcessGone(didCrash) (148).
- open class CYLWebViewActivity : AppCompatActivity (K/CYLWebViewActivity.kt:25); CYLWebViewActivity.intent(context, url, title = null) (168), EXTRA_URL (163), EXTRA_TITLE (164); hooks onWebViewCreated (110), createBridgeConfig (104). Manifest-declared in the library (cylwebview/src/main/AndroidManifest.xml:5, exported=false).
- open class CYLWebViewFragment : Fragment (K/CYLWebViewFragment.kt:19): createContainer(context) (25), container (21), ARG_URL = "com.cyl.webview.URL" (42). Host must call container?.goBack() in its Back handling (doc 11-13).
- class CYLWebViewPageLifecycle (K/CYLWebViewPageLifecycle.kt:28): addPageCleanup(key = null, cleanup) (57), currentPage, destroy().
- open class CYLWebBrowser(context, navigationStyle = CYLWebNavigationStyle.TabBar) (K/CYLWebBrowser.kt:65; enum at 41 with TabBar, SearchBar): createView (154), openPage(url) (188), showPage(index) (201), goBack/goForward (212/217), destroy (227), customItems (115), customItemHandler (117), makePage (128), searchEngineURLTemplate (133), closeHandler (109), suggestionCache (83). Also CYLWebBrowserAddress.isAddress / urlFor (K/CYLWebBrowserAddress.kt:23, 36; default engine https://www.google.com/search?q={query}, line 17).

Pool, preloader, HTTPDNS
- object CYLWebViewPool (K/CYLWebViewPool.kt:86): config (92), maximumSize = 2 (95), refillsWhenIdle = true (110), idleCount (101), prepare(context, count = 1) (131), take(context) (137), give(webView): Boolean (154), clear() (160). Main thread only (checkMainThread, 215).
- object CYLWebViewPreloader (K/CYLWebViewPreloader.kt:35): preload(context, urls, timeoutMillis = 15000, onFinished) (52), prerender(context, url, configure) (133), hasFinishedPrerendering(url) (156), takePrerenderedWebView(context, url) (167), discardPrerenderedPages() (182), maximumPrerenderedPages = 1 (118).
- object CYLWebViewHttpDns (K/CYLWebViewHttpDns.kt:17): enable(hostMappings, resolver): Boolean (38), setHostMappings (61), disable (68), isEnabled (28).
- Native Ajax: CYLJSBridgeAjaxConnectionFactory (K/CYLJSBridgeXMLHttpRequest.kt:31, Default at 36), CYLJSBridgeAjaxCookieStore (K/CYLJSBridgeAjaxCookieStore.kt:12), CYLJSBridgeWebKitCookieStore (24), module "ajax" (K/CYLJSBridgeModuleXMLHttpRequestDispatcher.kt:35).
- Origin rules: CYLJSBridgeOriginRules.matches(rules, url) (K/CYLJSBridgeOriginRules.kt:21).

## 3. Requirements and settings

| Item | Value | Evidence |
|---|---|---|
| minSdk / compileSdk | 23 / 35 (app also targetSdk 35) | cylwebview/build.gradle.kts:10-11; app/build.gradle.kts:8-13 |
| Java / Kotlin target | 17 / jvmTarget "17"; Kotlin plugin 2.2.20 | cylwebview/build.gradle.kts:18-25; gradle/libs.versions.toml:4 |
| AGP | 9.2.1 | libs.versions.toml:3 |
| Gradle (CI) | 9.4.1 with JDK 17 (no wrapper committed) | .github/workflows/cross-platform.yml:58-66 |
| androidx.webkit | 1.12.1, exposed as api() | libs.versions.toml:6; cylwebview/build.gradle.kts:29 |
| appcompat | 1.7.0, implementation() only | libs.versions.toml:5; cylwebview/build.gradle.kts:41 |
| org.json | 20240303, testImplementation only (android.jar has stubs) | libs.versions.toml:7; cylwebview/build.gradle.kts:47 |
| CYLLocalProxy | com.chenyilong:cyllocalproxy:0.1.0, implementation() | libs.versions.toml:11,16; build.gradle.kts:44 |
| Permission | INTERNET in the library manifest | cylwebview/src/main/AndroidManifest.xml:3 |
| gradle.properties switches | android.useAndroidX=true, android.builtInKotlin=false, android.newDsl=false (AGP 9 needs these because the modules and pinned libraries apply the Kotlin plugin) | gradle.properties:2,6,7 |

CYL library dependencies (api, resolved by substitution, version "pinned" is not read):
- api("io.github.chenyilong:cyl-search-view-controller:pinned") (cylwebview/build.gradle.kts:37) and api("...:cyl-tab-bar-controller:pinned") (40). App adds cyl-collection-view-classify-menu (app/build.gradle.kts:38-40).
- Commits (gradle.properties:45-55): cyl.search.commit=b2d276c4..., cyl.tabbar.commit=033ad275..., cyl.classifymenu.commit=6883b4fe..., cyl.placeholder.commit=16bf80e6..., cyl.dealloc.commit=7f396e06.... CYLDeallocBlockExecutor is a JitPack artifact com.github.ChenYilong.CYLDeallocBlockExecutor:cyl-dealloc-block-executor-core:<commit>, forced to cyl.dealloc.commit for every project (cyl-search.settings.gradle.kts:66-72).
- Override with -Pcyl.search.dir=<checkout> or env CYL_SEARCH_DIR (cyl-search.settings.gradle.kts:6, 26). The script runs git (init, fetch --depth 1 --filter=blob:none, checkout) into .cyl-deps/ next to it (27-52), so the build machine needs git and network.
- Repositories: google(), a Maven Central mirror, mavenCentral(), JitPack (exclusive for com.github.ChenYilong*), and raw.githubusercontent.com CYLCURLNetworking Maven repo pinned by commit (exclusive for group com.chenyilong) (settings.gradle.kts:11-35). repositoriesMode is FAIL_ON_PROJECT_REPOS (12): module build files must not add repositories.

Defaults of the Kotlin API (checked in source): allowedOriginRules {"*"} (every frame, as iOS); requiresOriginScoping true only when "*" is not in the rules; enableAjaxHook false; CYLWebViewPool.maximumSize 2; refillsWhenIdle true; CYLWebViewContainer.usesWebViewPool and usesPrerenderedPages false; CYLWebViewPreloader.maximumPrerenderedPages 1; render-process rebuild quiet window 10,000 ms (K/CYLWebViewContainer.kt:592).

## 4. How an integrator wires it

Step 0. Get the module into your build. There is no published coordinate in this repository. Either (a) apply the same settings as Example-Android (copy cylwebview/ and cyl-search.settings.gradle.kts + gradle.properties pins, then apply(from = "cyl-search.settings.gradle.kts") as in settings.gradle.kts:42), or (b) mirror what the Flutter / React Native examples do (CrossPlatform/*/example/android apply the same script; cyl-search.settings.gradle.kts:7-10). Then in your app module:

```kotlin
dependencies {
    implementation(project(":cylwebview"))
    implementation(libs.androidx.appcompat)
    implementation("io.github.chenyilong:cyl-tab-bar-controller:pinned")        // app/build.gradle.kts:38
    implementation("io.github.chenyilong:cyl-search-view-controller:pinned")    // :39
}
```

(Those three lines are copied from app/build.gradle.kts:32-40 in shape; the demo also adds cyl-collection-view-classify-menu for tag lists.) Use the same AGP flags as gradle.properties:6-7.

Step 1. Minimal full-screen page: start the activity (declared in the library manifest):

```kotlin
startActivity(CYLWebViewActivity.intent(context, "https://example.com", title = null))
```

Step 2. Register modules and name origins. Subclass the activity (or container) and override the hooks; onWebViewCreated runs inside onCreate, before setContentView (K/CYLWebViewActivity.kt:107). Pattern from the demo (app/.../CYLExamplePages.kt:281-292):

```kotlin
override fun createBridgeConfig(): CYLJSBridgeConfig =
    CYLJSBridgeConfig(setOf("https://example.com"), enableAjaxHook = false)
override fun onWebViewCreated(webView: CYLWebView) {
    webView.engine.moduleRegister.registerModule(DemoModule(webView.engine))
    webView.engine.bridgeReadyCallback = { Log.i("CYLWebViewDemo", "bridge ready") }
}
```

A module (demo, app/.../CYLExamplePages.kt:97-120):

```kotlin
class DemoModule(private val engine: CYLJSBridgeEngine) : CYLJSBridgeModule {
    override val moduleName = "demo"
    override val methods = mapOf(
        "echo" to CYLJSBridgeMethod { params, callback -> callback?.invoke(params) },
    )
}
```

Page side: window.CYLJSBridge.call(moduleName, method, data, callback) (K/CYLJSBridgeModule.kt:24); sync: window.CYLJSBridge.syncCall (K/CYLJSBridgeModule.kt:45); events: window.CYLJSBridge.on(eventName, cb), sent with engine.dispatchEvent (K/CYLJSBridgeMessageDispatcher.kt:89). Release anything kept per page with pageLifecycle.addPageCleanup { ... } (container doc 71-75).

Step 3. A page inside a tab bar or other fragment host: use CYLWebViewFragment, override createContainer to return a CYLWebViewContainer subclass, pass ARG_URL in arguments, and call container?.goBack() from Back handling (the demo does this, app/.../MainActivity.kt:59-64). Register pages with the CYLTabBarController page registry before super.onCreate (MainActivity.kt:36-43) and build the controller from a config file (54).

Step 4. Custom WebView without the container: new CYLWebView(context, null, config); with your own clients forward the three calls (see section 2). Without CYLWebView: CYLJSBridgeEngine.bridgeForWebView(webView, config) before the first load, then forward onPageStarted / onPageFinished / handleJsPrompt (K/CYLJSBridgeEngine.kt:197-218, 236-249).

Step 5 (optional) pool: from Application.onCreate or idle time (K/CYLWebViewPool.kt:76-84):

```kotlin
CYLWebViewPool.prepare(applicationContext)
val webView = CYLWebViewPool.take(this)
container.addView(webView)
CYLWebViewPool.give(webView)   // Activity.onDestroy
```

Or let the container do it: override usesWebViewPool to true (K/CYLWebViewContainer.kt:348). Pooled web views keep their settings from the last use (K/CYLWebViewPool.kt:149-150), so enable the pool only for screens that do not change settings. Call CYLWebViewPool.clear() in onTrimMemory (K/CYLWebViewPool.kt:159).

Step 6 (optional) preload / prerender (K/CYLWebViewPreloader.kt:30-33):

```kotlin
CYLWebViewPreloader.preload(applicationContext, listOf("https://m.example.com/preload.html"))
CYLWebViewPreloader.prerender(applicationContext, url) { webView -> /* register modules here */ }
```

and a container with usesPrerenderedPages = true calls loadPage(url) (K/CYLWebViewContainer.kt:184-212). Call discardPrerenderedPages() in onTrimMemory (preloader doc 124).

Step 7 (optional) native Ajax: CYLJSBridgeConfig(enableAjaxHook = true) or engine.isAjaxHookEnabled = true on the main thread; for HTTPDNS pass ajaxConnectionFactory (K/CYLJSBridgeXMLHttpRequest.kt:31-39). Process-wide HTTPDNS proxy: CYLWebViewHttpDns.enable(mapOf("host" to "1.2.3.4")) returns false when the WebView has no proxy override (K/CYLWebViewHttpDns.kt:32-37).

Step 8 (optional) camera / microphone: default is deny; override CYLWebViewContainer.onPermissionRequest (K/CYLWebViewContainer.kt:84) or CYLWebChromeClient.onPermissionRequest (K/CYLWebView.kt:121), call request.grant(request.resources), and hold the Android permission yourself.

Step 9 render process loss: set CYLWebView.onRenderProcessGone (K/CYLWebView.kt:35) or use the container, which rebuilds the web view once and shows the error page if it dies again within 10 s (K/CYLWebViewContainer.kt:148-166).

Cleartext http: the library has no network security config; the demo only allows localhost and 127.0.0.1 in debug (app/src/debug/res/xml/cyl_debug_network_security.xml:3-6, referenced from app/src/debug/AndroidManifest.xml:5). A release app that loads http pages needs its own config (lead, derived from absence).

## 5. Limits, gotchas, defect leads

Behaviour limits (checked in source)
1. Default config exposes the bridge to every frame of every origin ("*"), as iOS (K/CYLJSBridgeEngine.kt:52, doc 21-22). Named origins make requiresOriginScoping true: on a WebView without DOCUMENT_START_SCRIPT and WEB_MESSAGE_LISTENER the bridge is not installed at all and Log.e is written (166-168). Check engine.isInstalled / isOriginScoped.
2. On old WebViews the script is evaluated in onPageStarted (main frame only, maybe late) and addJavascriptInterface exposes the object to all frames (K/CYLJSBridgeEngine.kt:174-186, 231-234).
3. Sync calls use window.prompt("CYLJSBridge", json); a frame whose URL does not match allowedOriginRules gets a cancelled prompt (null) (K/CYLJSBridgeEngine.kt:249-255). The "ajax" module runs sync calls on its own thread pool (K/CYLJSBridgeModuleXMLHttpRequestDispatcher.kt:40-42).
4. Calls to a module run on the main thread unless methodInvokeExecutor is set (K/CYLJSBridgeMessageDispatcher.kt:152, K/CYLJSBridgeModule.kt:42). A throwing method is answered as "failed" (144-151). A sync call that cannot run returns null, with no error answer (155-158).
5. Answers from a module given after the page left are dropped (pageToken, K/CYLJSBridgeMessageDispatcher.kt:34-56, 73). The engine itself does not call releasePageResources; the container does through pageLifecycle (K/CYLWebViewContainer.kt:585-588). A custom host must call it.
6. isAjaxHookEnabled throws IllegalStateException off the main thread (K/CYLJSBridgeEngine.kt:140); a change takes effect from the next loaded page (doc 129-137).
7. Pool and prerender: main thread only (checkMainThread). give() destroys any CYLWebView that did not come from take() because reset needs a MutableContextWrapper (K/CYLWebViewPool.kt:185-187, doc 146-148). Reset does not clear settings and modules that replaced built-in ones (149-150). The container uses the pool only when pool config has the same allowedOriginRules, requiresOriginScoping and ajaxConnectionFactory (K/CYLWebViewContainer.kt:311-322, 332-337); otherwise it silently creates a normal web view.
8. The pool is created once; CYLWebViewPool.maximumSize and config are read at that time (K/CYLWebViewPool.kt:166-172), so changing maximumSize after first use has no effect (checked in source; doc line 94 says "set before first use").
9. Preloader: one preload at a time, an empty list does nothing, second call returns false (K/CYLWebViewPreloader.kt:54). Prerendered pages run their scripts while hidden (doc 121-123); modules registered in configure exist when the page loads, but a container re-registers via onWebViewCreated after the page was loaded (K/CYLWebViewContainer.kt:174-183).
10. The Browser object keeps the pages; rotation recreates the host unless it handles configChanges (K/CYLWebBrowser.kt:50-52; demo manifest app/src/main/AndroidManifest.xml:17-18). Pages list is also destroyed by destroy() only.
11. Origin rule "file://" matches every file: URL, not only bundled pages (K/CYLJSBridgeOriginRules.kt:30-34); prefer WebViewAssetLoader origin.
12. The demo loads shared assets from ../../Example-Shared (app/build.gradle.kts:19); the page URL is file:///android_asset/web/index.html (app/.../CYLExamplePages.kt:58).

Defect leads (mark: lead / checked in source)
- L1 (checked in source): Activity retry after a rebuilt web view. CYLWebViewActivity.onRetryLoad is webView.reload() (K/CYLWebViewActivity.kt:150) and HostContainer forwards onRetryLoad to it (48), so the container's rule for a web view with no page yet (load lastCommittedAddress, K/CYLWebViewContainer.kt:574-578) is skipped for the Activity host. After a render process loss the error page's Retry would reload an empty page. Not run.
- L2 (checked in source): CYLWebViewActivity cannot switch on the pool or prerender: usesWebViewPool / usesPrerenderedPages are protected members of the container, HostContainer is private (K/CYLWebViewActivity.kt:27-60) and does not forward them. Use CYLWebViewContainer directly for that.
- L3 (checked in source): doc drift. CYLJSBridgeConfig says native Ajax "makes no same-origin / CORS check" (K/CYLJSBridgeEngine.kt:40-41), but the XHR code implements cookie rules by origin, OPTIONS preflight and a CORS check on the answer (K/CYLJSBridgeXMLHttpRequest.kt:240-249, 281-284, 331-333), and tests are named for them (anotherOriginGetsNoCookiesWithoutWithCredentials, anAnswerOfAnotherOriginNeedsCors).
- L4 (checked in source): the CORS preflight opens its connection with URL(url).openConnection(), not the configured connectionFactory (K/CYLJSBridgeXMLHttpRequest.kt:366), so an app's HTTPDNS factory is not used for preflights while it is used for the real hops (254).
- L5 (lead): docs say CYLWebViewHttpDns needs INTERNET and ACCESS_NETWORK_STATE (K/CYLWebViewHttpDns.kt:11) but the library manifest declares INTERNET only (cylwebview/src/main/AndroidManifest.xml:3). Maybe the cyllocalproxy AAR merges the second one; not checked.
- L6 (lead): public API types come from libraries declared implementation(): CYLWebViewActivity extends AppCompatActivity and CYLWebViewFragment extends androidx Fragment, but appcompat is implementation() in cylwebview/build.gradle.kts:41, so an integrator's module must add appcompat (and get fragment) itself to subclass them. The demo does add appcompat (app/build.gradle.kts:33).
- L7 (lead): no Gradle wrapper in Example-Android (directory listing: only gradle/libs.versions.toml); CI uses a system gradle 9.4.1 (.github/workflows/cross-platform.yml:64-66). An integrator needs Gradle 9.x and JDK 17 installed.
- L8 (checked in source): gradle.properties line 43 ("2026-12-14: PR 78, 82 ..." in Chinese) has no leading "#". In a .properties file this makes a key from the first token and a value from the rest, so it is read as a property, harmless for the pins but untidy (and the file is also loaded by java.util.Properties in cyl-search.settings.gradle.kts:21).
- L9 (lead): all CYL library pins in gradle.properties are commit hashes of other repositories fetched by git at configure time (cyl-search.settings.gradle.kts:41-52); the build breaks offline or when a pinned commit is unavailable. The 429 retry in CI is documented in the workflow (cross-platform.yml:88-99).
- L10 (lead): CYLWebViewFragment loads ARG_URL with webView.loadUrl (K/CYLWebViewFragment.kt:31), not loadPage, so a fragment host never uses a prerendered page unless the app calls loadPage itself.
- L11 (lead): CYLWebBrowser has no per-page close API in the part I read (openPage, showPage, destroy only); pages only grow until destroy().
- L12 (lead): CYLWebViewContainer.onWebViewRenderProcessGone rebuild compares only a 10 s window (K/CYLWebViewContainer.kt:151); a page that crashes every 11 s would loop. Guess; not run.
- L13 (lead): the demo's MainActivity debug extras (url, origins, ajaxHook, browser, tab) are gated on FLAG_DEBUGGABLE (app/.../MainActivity.kt:28-35, 46, 55); an integrator copying the demo must not copy these into a release app that exports the launcher activity.

Tests (names only; bodies not read; none run)
- JVM unit tests (cylwebview/src/test/kotlin/com/cyl/webview): CYLJSBridgeAjaxModuleTest (528 lines; XHR: POST, relative URL, binary, FormData, 404, timeout, abort, CORS, preflight, redirects, cookies, factory), CYLJSBridgeMessageDispatcherTest (181), CYLJSBridgeOriginRulesTest (57), CYLJSBridgeModuleRegisterTest (23), CYLReusePoolTest (113, also the render-process policy), CYLWebViewPageLifecycleTest (110), CYLWebViewHttpDnsTest (73), CYLWebBrowserAddressTest (39), CYLWebBrowserHistoryTest (29). CI runs gradle -p Example-Android :cylwebview:testDebugUnitTest (cross-platform.yml:66) and :app:assembleDebug (96).
- Instrumented tests (cylwebview/src/androidTest, need a device or emulator, runner androidx.test.runner.AndroidJUnitRunner, build.gradle.kts:15): Ajax page, cookies (page and native), cookie restart (two phases, process kill), preload, pool (clean give-back, gone render process), content height, browser (tab bar controls history).

## 6. Skill hand-off (facts an integrator skill should state)

1. The Android library is a Gradle module, not a published artifact: include :cylwebview and apply cyl-search.settings.gradle.kts with the pinned commits; no Maven coordinate exists in this build (cylwebview/build.gradle.kts has no publishing block; settings.gradle.kts:38, 42).
2. Toolchain: minSdk 23, compileSdk 35, JDK 17, Kotlin 2.2.20, AGP 9.2.1, Gradle 9.4.1 (CI), and android.builtInKotlin=false, android.newDsl=false (libs.versions.toml:3-4; gradle.properties:6-7; cross-platform.yml:64).
3. The build clones other repositories with git at configure time into .cyl-deps/ (cyl-search.settings.gradle.kts:27-52); needs git, network, JitPack and raw.githubusercontent.com access; repositories are set in settings only (settings.gradle.kts:12).
4. Start with CYLWebViewActivity.intent(context, url, title) or CYLWebViewFragment + CYLWebViewContainer; register modules in onWebViewCreated, choose origins in createBridgeConfig (K/CYLWebViewActivity.kt:110, 104; K/CYLWebViewContainer.kt:390-393).
5. Default allowedOriginRules is "*" (every frame); name origins for pages you do not own, and check isInstalled/isOriginScoped; old WebViews either expose to all frames or install nothing (K/CYLJSBridgeEngine.kt:52, 165-186).
6. Engine must exist before the first page loads; with custom clients forward onPageStarted, onPageFinished and handleJsPrompt (K/CYLJSBridgeEngine.kt:197-218, 249; K/CYLWebView.kt:15-19).
7. Module call contract: page calls window.CYLJSBridge.call(module, method, data, cb); errors are {error: moduleNotFound|methodNotFound|failed, message}; modules run on main thread unless methodInvokeExecutor is set (K/CYLJSBridgeMessageDispatcher.kt:152, 165-171).
8. Native Ajax hook is off by default, and it sends requests with the WebView cookies; turn on only for trusted pages (K/CYLJSBridgeEngine.kt:37-45). The HTTPDNS entry is ajaxConnectionFactory (native requests) and CYLWebViewHttpDns.enable (whole process, https CONNECT, doc at K/CYLWebViewHttpDns.kt:7-15).
9. Pool and prerender are opt-in, main thread only; pooled web views keep their settings; the container uses the pool only if origin rules match the pool's config (K/CYLWebViewPool.kt:149-150; K/CYLWebViewContainer.kt:311-322).
10. Camera and microphone requests are denied by default; override onPermissionRequest and request the Android permission (K/CYLWebView.kt:121; K/CYLWebViewContainer.kt:84).
11. Render process loss: CYLWebView.onRenderProcessGone or the container rebuild (10 s quiet window); without a CYLWebViewClient override the whole app can be ended on API 26+ (K/CYLWebView.kt:92-106; K/CYLWebViewContainer.kt:148-166, 592).
12. Cleartext http needs the app's own network security config (library has none; demo debug config allows only localhost and 127.0.0.1: app/src/debug/res/xml/cyl_debug_network_security.xml).
13. Do not point an integrator at CYLWebViewActivity for pool or prerender (L2) or rely on its Retry after a render-process rebuild (L1) until checked.
14. The page-side scripts are assets cylwebview/CYLJSBridge.js and CYLJSBridgeAjaxHook.js, built from TS/src (AGENTS.md rule; change TS/src and rebuild, not the shipped .js).
