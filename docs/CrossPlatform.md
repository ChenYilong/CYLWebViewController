# Cross-platform support / 全平台支持

Branch: `feat/cross-platform` (from `feat/cylwebview-port`; that branch was merged in again at `74b97cf`, the Swift
port, on 2026-12-12). Task log (AGENTS.md, tag `task-workflow`).

## Owner prompt (verbatim) / 负责人原话

> 模仿CYLTabBarController项目，创建所有平台支持。

> 请支持鸿蒙os， Android， iOS ， 微信小程序， flutter rn

English: Following the CYLTabBarController project, create support for every platform. Support HarmonyOS, Android, iOS,
WeChat Mini Program, Flutter and React Native.

## Decisions (owner may overrule) / 决策

1. **[EN]** The layout is CYLTabBarController's: the Android library and demo in `Example-Android/`, the other packages
   in `CrossPlatform/`, shared demo files in `Example-Shared/`. **[CN]** 目录结构与 CYLTabBarController 相同。
2. **[EN]** One bridge script. Every platform injects the script the iOS core builds from `TS/src`, with a transport
   shim before it (`CrossPlatform/bridge-js`), so the wire protocol cannot drift: `window.CYLJSBridge`, the handler `CYLJSBridgeMessage`, the sync-call prompt key `CYLJSBridge`, the event
   `CYLJSBridgeReady` (decision 7 of the port). `scripts/sync-bridge-js.js` writes the copies from
   `Sources/CYLWebViewController/Resources/CYLJSBridgeAJAXProtocolHook.js`, the file the iOS core ships; `--check`
   fails on a stale one, and the `js-bundle` job of `.github/workflows/ios.yml` runs it on pull requests and `master` pushes that change code. **[CN]** 只有一份桥接脚本：各平台注入 iOS 核心由 `TS/src` 构建的脚本，前接传输垫片，通信协议不会分叉。
3. **[EN]** New code uses the `CYL` names the iOS rename (task 3 of the port) will give: `CYLJSBridgeEngine`,
   `CYLJSBridgeModuleRegister`, `CYLWebView`. **[CN]** 新代码使用 iOS 重命名后的 `CYL` 名称。
4. **[EN]** Flutter and React Native wrap the native cores, as CYLTabBarController's packages do. Their iOS side waits for
   the iOS rename and is the Mac session's. Since 2027-01-01 both iOS sides are written (last section). **[CN]** Flutter 与 React Native 封装原生核心；其 iOS 部分等 iOS 重命名完成，由 Mac 会话负责。2027-01-01 起两者的 iOS 部分均已编写（见末节）。
5. **[EN]** iOS itself is the port on `feat/cylwebview-port` (pull request 1), not this branch.
   **[CN]** iOS 本身即 `feat/cylwebview-port` 上的移植（PR 1），不在本分支。
6. **[EN]** Where the five packages are new code, they agree with each other, also where iOS does otherwise (review of
   pull request 2): the bridge is ready once per page, and a call that cannot be done is answered (both below).
   **[CN]** 五个包作为新代码彼此保持一致，即使与 iOS 不同（PR 2 的评审）：桥就绪每个页面一次；无法完成的调用会得到应答（均见下文）。

## Behaviour all five packages share / 五个包的共同行为

**Bridge ready.** `bridgeReadyCallback` (Flutter and React Native: `onBridgeReady`; Mini Program: `bridgeready`) runs
once per page, with the page's first message, and `isBridgeReady` is false again while the next page loads. The engine
learns of a new page from `onPageStarted` (Android, and through it Flutter and React Native), `onPageBegin`
(HarmonyOS) or `bindload` reporting another address (Mini Program); a host with its own client forwards that call.
**[CN]** 桥就绪：`bridgeReadyCallback`（Flutter 与 React Native 为 `onBridgeReady`，小程序为 `bridgeready`）每个页面执行一次，
即收到该页面第一条消息时；下一个页面加载期间 `isBridgeReady` 重新为 false。

**Failures.** A page call with a callback that cannot be done is answered, so the page never waits for ever. The data
of the answer is `{"error": code, "message": text}`:

| `error` | When / 何时 |
|:---|:---|
| `moduleNotFound` | no module of that name (also the target of a `methodInvokeMapper` entry; iOS: also an empty module or method name) / 没有该名称的模块（包括方法映射的目标；iOS：也包括空的模块名或方法名） |
| `methodNotFound` | the module has no such method / 模块没有该方法 |
| `failed` | the method threw (iOS: the module instance could not be made); React Native: also no answer from JavaScript within 30 s / 方法抛出异常（iOS：无法创建模块实例）；React Native 还包括 JavaScript 30 秒内未应答 |

A method's own answers should therefore not use the key `error` for anything else. A call without a callback gets no
answer. A sync call that cannot be done returns `null` here (the prompt is cancelled). iOS does the same since `746a4b3`:
every exit of its dispatcher answers the prompt with `nil`, once, on the main thread (not yet run on a device). Since `d65a7ae` iOS
also answers a call with a callback that cannot be done. An exception inside an iOS module method is not caught.
Module names, method names and `callbackId` are strings. **[CN]** 带回调的页面调用无法完成时也会得到应答，页面不会一直等待；应答数据为
`{"error": 代码, "message": 文本}`。模块方法自己的应答因此不应把 `error` 键另作他用。不带回调的调用不应答。无法完成的同步调用在这里返回 `null`（prompt 被取消）；iOS 自 `746a4b3` 起相同：其 dispatcher 的每个出口都在主线程上
以 `nil` 应答 prompt 一次（尚未在设备上运行）。自 `d65a7ae` 起，iOS 也会应答无法完成的带回调调用。iOS 模块方法内部的异常不会被捕获。模块名、方法名与 `callbackId` 是字符串。

**Which pages may call native.** The default on every platform is the default of iOS: every frame of every page the
web view shows can call every registered module. **An app that shows pages it does not own (links from users, ads in
iframes, third-party sites) must name its origins**, and what that takes differs per platform:

| | Setting / 设置 | What it limits / 限制范围 |
|:---|:---|:---|
| Android, Flutter, React Native | `CYLJSBridgeConfig.allowedOriginRules`, with `requiresOriginScoping = true` | script injection, messages and sync calls. On a WebView without `DOCUMENT_START_SCRIPT` and `WEB_MESSAGE_LISTENER` (`isOriginScoped` false) messages cannot be limited: by default a warning is logged and every frame can post; with `requiresOriginScoping` the bridge is not installed there. Sync calls are checked against the rules on every WebView. |
| HarmonyOS | `CYLJSBridgeConfig.scriptRules` **and** `proxyPermission` | `scriptRules`: script injection and sync calls. `proxyPermission`: `window.CYLJSBridgeNative` (a frame outside it still sees the object; its `postMessage` throws `Jsb Permission Denied`). With only `scriptRules` set, a frame outside the rules still reaches the modules by calling `CYLJSBridgeNative.postMessage` itself (with the permission empty and `scriptRules = ["*"]`, a cross-origin iframe's raw `postMessage` arrived; narrowed `scriptRules` with an empty permission is not run). |
| iOS | `CYLJSBridgeEngine.allowedOriginRules` | messages and sync calls of a frame outside the rules are dropped. |
| Mini Program | the business domains of the Mini Program | which pages the `web-view` may show. The data that reaches the page is untrusted (the package's README, "Trust"). |

**[EN]** With the Ajax hook on, native code applies the browser's origin rules on Android (and so Flutter and React
Native), HarmonyOS and iOS: cookies go to another origin only with `withCredentials`, a non-simple request there needs a
preflight, and an answer of another origin reaches the page only when its CORS headers allow it. The app sends the
request, so turn the hook on only for pages the app trusts. Redirects differ from a browser in places, and with
`CYLJSBridgeConfig.ajaxDelegateManager` (iOS) or an own transport only part of the rules may apply ([AjaxHook.md](AjaxHook.md), "Limits").
**[CN]** 开启 Ajax hook 后，Android（因而 Flutter 与 React Native）、鸿蒙与 iOS 的原生代码执行浏览器的源规则：仅在 `withCredentials`
时向其他源发送 Cookie，发往其他源的非简单请求需要预检，其他源的应答只有在 CORS 头允许时才交给页面。请求由 App 发出，因此只对 App
信任的页面开启。重定向处理与浏览器有不同之处；使用 `CYLJSBridgeConfig.ajaxDelegateManager`（iOS）或自有传输层时可能只有部分规则生效
（[AjaxHook.md](AjaxHook.md) 的“限制”）。

**[CN]** 哪些页面可以调用原生：各平台的默认值与 iOS 相同，即 WebView 展示的所有页面的所有 frame 都能调用全部已注册模块。
**展示非自有页面（用户提供的链接、iframe 中的广告、第三方站点）的 App 必须指定来源**，各平台的做法见上表。

## Features per platform / 各平台功能

The iOS core has five parts. "n/a" means the problem the part solves does not exist on that platform.

| Part | iOS | Android | HarmonyOS | Flutter | React Native | Mini Program |
|:---|:---|:---|:---|:---|:---|:---|
| JSBridge: modules, callbacks, events | yes | yes | yes | yes (Android side) | yes (Android side) | written, not run; events to the page and one-way messages from it, see below |
| Sync call (`syncCall`, through `window.prompt`) | yes | yes | yes (`onPrompt`) | modules registered in Kotlin only: a Dart method answers after `onJsPrompt` must return | modules registered in Kotlin only, same reason | no: `web-view` has no prompt hook; `syncCall` returns null |
| Script injected before the page's scripts | yes | yes with the two WebView features (`isOriginScoped`), else at page start | yes, `javaScriptOnDocumentStart` | as Android | as Android | no: the page loads the script itself |
| Bridge limited to chosen origins (default: every frame, see above) | `CYLJSBridgeEngine.allowedOriginRules`: messages and sync calls of other frames are dropped | `allowedOriginRules`, sync calls included; not tried with a second origin | `scriptRules` and `proxyPermission`, both needed; run with two origins | as Android, set per widget | as Android, one process-wide setting | the business domains of the Mini Program |
| Ajax / Fetch / form body hook | yes | opt-in since 2026-12-13: `CYLJSBridgeConfig(enableAjaxHook = true)` injects the Ajax hook script and the native module `ajax` sends the page's `XMLHttpRequest` and `fetch` ([AjaxHook.md](AjaxHook.md)). Off by default: `enableAjaxHook` of the page does nothing (`CYLJSBridgeTail.js`), requests go out as the web view sends them. `CYLJSBridgeEngine.isAjaxHookEnabled` changes it while the app runs (from the next page) | opt-in: `CYLJSBridgeConfig.enableAjaxHook` injects the hook script and the module `ajax` sends the page's `XMLHttpRequest` and `fetch` (no synchronous `XMLHttpRequest`). Run on the emulator with the `net.http` transport; the default since `e36cbe6` is Remote Communication Kit, run on the emulator at `78552ca` ([HarmonyOS-Parity.md](HarmonyOS-Parity.md)) | Android: `CYLWebView(enableAjaxHook: true)` passes the flag to the Android core | Android: `CYLWebViewHost.config = CYLJSBridgeConfig(enableAjaxHook = true)`, or `setAjaxHook` of `CYLWebViewHostControl` | n/a |
| Cookie sync | yes | n/a: `CookieManager` is shared with the app (`CYLWebViewCookieInstrumentedTest`: 7 tests on a real WebView) | n/a | n/a | n/a | n/a |
| Web view pool | yes | `CYLWebViewPool` since 2026-12-13 (`prepare`, `take`, `give`, `clear`; unit tests of the pool logic; the demo's Events page takes its web view from the pool: on an emulator the same view came back with its history and added modules cleared) | preloading only (`CYLWebViewPreloader`: warm-up, preconnect, prefetch), no pool of web view instances; compiled, not run ([HarmonyOS-Pool-HostMapping.md](HarmonyOS-Pool-HostMapping.md)) | `CYLWebView(useWebViewPool: true)` takes the web view from the core pool; off-screen prerender with `CYLWebViewPreloader.prerender` and `usePrerenderedPage` (both run on an emulator, 2026-12-13: one page request, the prerendered web view shown). Android only | `CYLWebViewHost.usesWebViewPool = true` takes the web view from the core pool; off-screen prerender with `CYLWebViewHost.usesPrerenderedPages` (both run on an emulator, 2026-12-13). Android only | n/a |
| Render process ended (white screen) | WebKit reloads by itself (tested through `CYLWebView`) | `CYLWebViewClient.onRenderProcessGone` keeps the app alive; `CYLWebViewContainer` makes a new web view and loads the page again; `CYLWebViewPool` drops dead web views; listener `CYLWebView.onRenderProcessGone` for your own web view (tested on an emulator) | `CYLWebView` handles `onRenderExited`: it loads the address of the page again (`loadUrl`, so a form POST is not sent again; Retry on the error page does the same); a second loss within 10 seconds goes to `onPageLoadFailed` (the error page of `CYLWebViewContainer`); callback `onRenderProcessGone`; not run on an emulator or a device | as Android: the container makes a new web view, and the widget's modules and callbacks are put on it again (fixed 2026-12-13; run on an emulator with a killed render process) | as Android: the same, for the view manager (fixed 2026-12-13; run on an emulator) | n/a |
| Container (title, progress, back) | `CYLWebBrowserViewController` | `CYLWebViewActivity` | `CYLWebViewContainer` | `CYLWebView` widget | `CYLWebView` component | `cyl-web-view` |

**[EN]** iOS has its own address, header, SameSite and answer size rules, listed in [AjaxHook.md](AjaxHook.md) ("Addresses, headers, cookies and size").  
**[CN]** iOS 有自己的地址、请求头、SameSite 与应答大小规则，见 [AjaxHook.md](AjaxHook.md) 中“地址、请求头、Cookie 与大小”。

"Yes" means the shared demo page reported it on an emulator (log below). "Not run" means the code is written and has
not been exercised. iOS for both is written (last section); this table still records the Android runs only.

Mini Program: the `web-view` component delivers the page's `postMessage` only when the user goes back, shares, or the
component is destroyed, and the Mini Program cannot run script in the page. The package therefore queues the page's
calls until one of those moments and answers through the hash of `src`, the only channel towards the page (after the
page's own fragment, which the page file puts back). What that gives in practice is events from the Mini Program to the
page and one-way messages from the page; a call with a callback completes only on a share and is not something to
build on. None of this has been run in WeChat; the facts about `web-view` are from memory of the
WeChat documentation, which could not be fetched.

### Downloads / 下载

- **[EN]** Downloads are not supported: none of the libraries handles a download that a page starts.
  - iOS: a download that a page starts is not handled.
  - Android: a download that a page starts is not handled.
  - HarmonyOS: a download that a page starts is not handled.
  - Flutter: a download that a page starts is not handled.
  - React Native: a download that a page starts is not handled.
  - WeChat Mini Program: a download that a page starts is not handled.
- **[CN]** 不支持下载：各库都不处理页面发起的下载。
  - iOS：不处理页面发起的下载。
  - Android：不处理页面发起的下载。
  - HarmonyOS：不处理页面发起的下载。
  - Flutter：不处理页面发起的下载。
  - React Native：不处理页面发起的下载。
  - 微信小程序：不处理页面发起的下载。

## iOS side of the Flutter and React Native plugins (2027-01-01) / Flutter 与 React Native 插件的 iOS 部分

Status: TODO. Prompt (owner, approving the plan): "Yes, as planned". Task text (verbatim): "build the iOS side of the
Flutter and React Native plugins for CYLWebViewController". Done means: both plugins show a page and answer page calls
on an iOS simulator, and their iOS build runs in CI. Owner decisions: Swift Package Manager only (no Podfile, no
.xcworkspace, no CocoaPods); Swift only; the Flutter folder is renamed to `cyl_web_view_controller`; a page gets camera
and microphone only after the app allows it, as on Android.

[CN] 状态：TODO。任务：完成 Flutter 与 React Native 插件的 iOS 部分。完成标准：两个插件在 iOS 模拟器上显示页面并应答页面
调用，且其 iOS 构建在 CI 中运行。负责人决定：仅使用 Swift Package Manager（不用 Podfile、.xcworkspace、CocoaPods）；仅用
Swift；Flutter 目录改名为 `cyl_web_view_controller`；页面只有在 App 允许后才能使用摄像头与麦克风，与 Android 一致。

| Rubric / 评分 | 100 | 60 |
|:---|:---|:---|
| Both plugins | page shown and page calls answered on a simulator, every call of the plan's API table | one plugin does |
| CI | both iOS builds green in CI | jobs written, their steps run locally |
| Tests and docs | library tests and demo build pass, documents updated | library tests pass |

Progress: iOS core additions and the Flutter plugin done and run on an iOS 26.5 simulator
(`scripts/flutter-ios-host.sh`: host app builds, both integration tests pass: page calls, a sync call answered by a
native module registered through `onWebViewCreated`, the microphone refused by default and through the app's handler,
no web view left alive after 20 widgets). Added to the core: `CYLWebBrowserViewController`
switches for one embedded page (`showsTabBar`, `showsAddressBar`, `showsSuggestions`, `allowsPullToRefresh`,
`searchesTypedText`, `addressBarTapHandler`, `submitAddress`, `loadPage`, `goBackInPage`, `reloadPage`,
`stopLoadingPage`), ordered events (`pageEventHandler`, `CYLWebPageEvent`), modules from closures
(`CYLJSBridgeModuleRegister.registerModule(name:methods:mapper:handler:)`), and `isPageBridgeReady` /
`pageBridgeReadyCallback` per page (`bridgeReady` and `bridgeReadyCallback` stay once per engine).

[CN] 进度：iOS 核心新增与 Flutter 插件已完成，并在 iOS 26.5 模拟器上运行（宿主 App 构建通过，集成测试通过）。核心新增：
单页嵌入开关、有序页面事件、闭包模块、每个页面一次的桥就绪标志（`bridgeReady` 仍是每个 engine 一次）。

Later on 2027-01-01, added and run through `scripts/flutter-ios-host.sh` (6 integration tests passed): HTTPDNS, local
server (`CYLLocalServer.allowedHosts`, `addExampleRoutes()`), Ajax values per web view, pool, prerender
(`showLoadedPage`, `discardPrerenderedPages`) and Ajax hook events.

Verified 2027-01-01 (Xcode 27.3, iOS 26.5 simulator): demo build and package tests (count in the task report); the CI job
`flutter-ios` has not run on a runner yet.

TODO for Flutter: the example app on iOS (it needs Swift packages of the search and tag list sibling plugins, which are
other repositories).

React Native iOS (2027-01-01; owner decision: a podspec for discovery only and one Objective-C++ file with an
Objective-C protocol header): `CrossPlatform/react-native-cylwebview/ios/`, checked by `scripts/react-native-ios-host.sh`
(a throwaway app, React Native 0.88.0, `npx react-native spm add`). The CI job `react-native-ios` compiles it; it has not
run on a runner yet.

[CN] React Native iOS（2027-01-01；负责人决定：仅用于发现的 podspec，加一个 Objective-C++ 文件与一个 Objective-C 协议头）：
`CrossPlatform/react-native-cylwebview/ios/`，由 `scripts/react-native-ios-host.sh` 验证（临时 App，React Native 0.88.0，
`npx react-native spm add`）。CI 任务 `react-native-ios` 只做编译，尚未在 runner 上运行。

**[EN]** Verified 2027-01-02 after merging master (Xcode 27.3, iOS 26.5 simulator, fresh clone): the React Native host
passes 12 of 12 checks and the Flutter host 7 of 7 integration tests; the demo builds; the package tests ran 406 in the
main bundle (6 skipped), 3 of which timed out and pass when run alone (cause not confirmed; the machine load was about 500). Fixed then: the
React Native view dropped `started` and the address of its first load (props are now applied in `finalizeUpdates`).
Neither CI job has run on a runner yet.

**[CN]** 2027-01-02 合并 master 后验证（Xcode 27.3、iOS 26.5 模拟器、全新克隆）：React Native 宿主 12/12 项通过，Flutter 宿主
7/7 个集成测试通过；示例工程构建通过；主测试包运行 406 个（跳过 6 个），其中 3 个超时、单独重跑通过（原因未确认；当时机器负载约 500）。同时修复：
React Native 视图丢失首次加载的 `started` 与地址事件（属性改在 `finalizeUpdates` 中应用）。两个 CI 任务均尚未在 runner 上运行。

## Rubric / 评分

| | 100 | 60 |
|:---|:---|:---|
| Each of the five non-iOS platforms (15 points each, 75) | library + demo; unit tests pass; the shared demo page (`Example-Shared/web/index.html`) reports all its checks on a device, emulator or DevTools; README | library + demo written, builds, unit tests pass |
| One protocol (10) | every platform injects the synced iOS script; the conformance test and `--check` pass | the script is shared |
| Docs (10) | this table has no TODO left; README, `docs/README.md`, AGENTS.md say "every platform"; a CI workflow runs the tests | this document |
| iOS side of Flutter and React Native (5) | written and run by the Mac session | handed over with what is needed |

## TODO

- [x] Android: demo page on the emulator, all its checks then (the run is older than the change of the cookie check, see the next TODO)
- [x] HarmonyOS: demo page on the emulator, 4 of 4 (no cookie check on a resource: page)
- [x] Flutter (Android side): demo page on the emulator, all its checks then (older than the cookie check change)
- [x] React Native (Android side): demo page on the emulator, all its checks then (older than the cookie check change)
- [x] Android: the `cookie` check over http (`http://localhost:8765/index.html` from `scripts/origin-test-server.js`): true
- [x] HarmonyOS: the `cookie` check over http (`http://localhost:8765/index.html`, the test parameter `url`): true
- [x] Flutter and React Native (Android side): the `cookie` check over http: true in both (`http://localhost:8791/index.html`, typed into
      the native address field of the core's container, which both plugins now host; log of 2026-12-13)
- [x] Android: a sync call from a cross-origin iframe on an allowed page arrives in `onJsPrompt` with the URL of the iframe and is
      refused (log below)
- [x] HarmonyOS: a sync call from a cross-origin iframe on an allowed page arrives in `onPrompt` with the URL of the iframe and
      is refused (log below)
- [ ] Default `allowedOriginRules = setOf("*")` (Android) and `scriptRules = ["*"]` (HarmonyOS) are the iOS default: whether they
      should be narrower is the owner's decision. Android defaults `requiresOriginScoping` to true once origins are named.
- [x] Android: the origin limit on the emulator, with two origins (log below)
- [x] HarmonyOS: the origin limit on the emulator, with two origins, `scriptRules` and `proxyPermission` together (log below).
      Not run: `scriptRules` narrowed with `proxyPermission` empty; a phone
- [x] HarmonyOS: a `prompt()` that is not a sync call returns null on the emulator (`promptCancelled`)
- [x] Flutter: text input in the page with `AndroidView` works on the emulator (`textInput`); not tried on a phone
- [ ] React Native example: the status bar icons are white on the light page (the report line is below the status bar, not
      under it, as an earlier line of this list said). Since 2026-12-13 the example sets dark icons on light pages (`barStyle` in `src/App.tsx`); not looked at again
- [ ] WeChat Mini Program: run in DevTools with a real AppID and a business domain (below 60)
- [ ] Publishing: the Android library is not on Maven, so the Flutter and React Native packages build only inside this repository
- [ ] README, `docs/README.md`, AGENTS.md (after the Mac session agrees)
- [x] CI workflow: `.github/workflows/cross-platform.yml` (the copies, the conformance test, the JavaScript unit
      tests, the Android unit tests; test jobs run on a manual trigger). The Flutter and React Native example APKs are
      built on code changes; no job builds HarmonyOS yet
- [ ] iOS side of Flutter and React Native (Mac session)

## Log / 记录

- 2026-12-12: branch created. `CrossPlatform/bridge-js` (shim, tail, conformance test: 8 of 8 pass against the iOS
  script of `9dc18f5`). Android: `Example-Android/cylwebview` and `app`; `:cylwebview:testDebugUnitTest` 10 tests, 0
  failed; `:app:assembleDebug` builds (Gradle 8.14.3, JDK 17, Windows).
- 2026-12-12: the four other packages written (one sub-agent each, then tests re-run here). HarmonyOS: `node --test`
  21 pass. Flutter: `flutter test` 15 pass, `flutter analyze` clean. React Native: `npm test` 7 pass, `tsc` clean.
  Mini Program: `npm test` 44 pass. Bridge conformance 8 pass, `sync-bridge-js.js --check` passes. Not done: any
  native build of these four, any device, emulator or DevTools run (the shared build lock of this PC was held).
- 2026-12-12, emulator batch. The shared demo page checks globals, cookie, sync call, call with callback, event from
  native, and reports through the `demo` module.
  - Android (`CYL_Second_API_37`): `report {"globals":true,"cookie":true,"syncCall":true,"call":true,"event":true}`.
    Found and fixed: the action bar covered the top of the page (window insets in `CYLWebViewActivity`).
  - Flutter example, same emulator (`flutter build apk --debug`): the same five true.
  - React Native example, same emulator (`:app:assembleDebug`, Metro): the same five true.
  - HarmonyOS (Mate 70 Pro emulator, `hvigorw assembleHap`): `globals`, `syncCall`, `call`, `event` true. The cookie
    check failed there because a `resource:` page has no cookies; in the three runs above it passed only through the
    page's exemption for `file:`. The page now skips the check on pages that are not http or https, and HarmonyOS
    reports 4 of 4. The Android, Flutter and React Native runs were not repeated with the changed page.
  - Not run: WeChat DevTools; anything on iOS.
- 2026-12-12, review of pull request 2 (31 threads). `feat/cylwebview-port` (`74b97cf`, the Swift port) merged in; the
  four copies of the bridge script regenerated from `Sources/CYLWebViewController/Resources`. Changes: origin rules on
  sync calls (Android, HarmonyOS), `requiresOriginScoping`, failure answers, bridge ready once per page, the Ajax hook
  switched off outside iOS, the Mini Program hash channel (no replay after a reload, the page fragment kept, read only
  inside a Mini Program), the workflow `cross-platform.yml`.
  - Unit tests: conformance 9, Android 18 (12 dispatcher, 6 origin rules), HarmonyOS `node --test` 29, Mini Program 52,
    React Native 9 and `tsc` clean, Flutter 15 and `flutter analyze` clean. All pass.
  - Builds: `:app:assembleDebug` (Android), `flutter build apk --debug`, the React Native example, `hvigorw assembleHap`.
  - Emulators, the shared demo page with its new checks (`failure`: the answer for an unknown method; `ajaxHookOff`;
    `textInput`: a tap on the page's input, then `adb shell input text`; HarmonyOS `promptCancelled`).
    Android, Flutter and React Native on `CYL_Second_API_37` (WebView 145.0.7632.218), each:
    `globals`, `syncCall`, `ajaxHookOff`, `call`, `failure`, `event`, `textInput` true (`cookie` is skipped on `file:`).
    HarmonyOS (Mate 70 Pro emulator): `globals`, `syncCall`, `ajaxHookOff`, `promptCancelled`, `call`, `failure`,
    `event` true: a `prompt()` that is not a sync call returned null there.
  - Not run: the origin limit with a page of a second origin; the injection fallback of an old WebView (the emulator's
    WebView has both features); a change of `src` on HarmonyOS; text input on a phone; WeChat DevTools; anything on iOS.
- 2026-12-12, origin and cookie runs on Android (`emulator-5558`, API 37, WebView 145; debug build of `Example-Android/app`,
  which takes the test extras `url` and `origins`; `scripts/origin-test-server.js` serves `localhost:8765` and
  `127.0.0.1:8765`, two origins, through `adb reverse`). Each page sends what it sees to the server, so a page without
  the bridge reports too.
  - Every origin, `http://localhost:8765/index.html`:
    `report {"globals":true,"cookie":true,"syncCall":true,"ajaxHookOff":true,"call":true,"failure":true,"event":true}`.
  - `origins = http://localhost:8765`, page `localhost` with an iframe from `127.0.0.1`: the page has the bridge, its sync
    call and its call are answered; the iframe has no `CYLJSBridge` and no `CYLJSBridgeNative`, its raw
    `prompt('CYLJSBridge', …)` returns null, and logcat has `sync call refused`. So the WebView delivers the prompt of a
    cross-origin iframe, with the iframe's URL.
  - `origins = http://localhost:8765`, page from `127.0.0.1`: no bridge, the raw sync call returns null, refused in logcat.
  - `origins = *`, the same page and iframe: both have the bridge and both get answers (the iOS behaviour).
  - Also: `CYLWebViewActivity.createBridgeConfig()` added (the activity had no way to pass a config). Android unit
    tests pass. React Native example rebuilt and run: 6 checks true; its status line was never under the status bar.
  - Not run: the same on HarmonyOS; the Flutter and React Native examples over http.
- 2026-12-12, origin and cookie runs on HarmonyOS (Mate 70 Pro emulator `127.0.0.1:5555`, API 21; `hvigorw assembleHap`,
  `entry-default-unsigned.hap`). The example's ability takes the test parameters `url` and `origins` when
  `applicationInfo.debug` is true (hilog: `debug build, test parameters: …`), started with
  `aa start -a EntryAbility -b com.cyl.webview.harmony --ps url … --ps origins …`. `origins` sets `scriptRules` and, unless it
  is `*`, the `proxyPermission` JSON for the same origins. The server is reached through `hdc rport tcp:8765 tcp:8765`
  (its RESULT lines arrived); cleartext http to `localhost` and `127.0.0.1` needed no setting. The probe page now also
  posts a raw message to `demo.report` where `CYLJSBridgeNative` exists.
  - The bundled page, no parameter:
    `report {"globals":true,"syncCall":true,"ajaxHookOff":true,"promptCancelled":true,"call":true,"failure":true,"event":true}`.
  - Every origin, `http://localhost:8765/index.html`:
    `report {"globals":true,"cookie":true,"syncCall":true,"ajaxHookOff":true,"promptCancelled":true,"call":true,"failure":true,"event":true}`.
  - `origins = http://localhost:8765`, page `localhost` with an iframe from `127.0.0.1`: the page has the bridge, its sync
    call and its call are answered and its raw message arrives (`report {"rawPost":"top"}`). The iframe:
    `RESULT {"bridge":false,"nativeObject":true,"syncCall":null,"name":"iframe","origin":"http://127.0.0.1:8765"}`,
    `RESULT {"rawPost":"threw: Jsb Permission Denied",…}`, and hilog (tag `CYLJSBridge`)
    `sync call refused: the frame URL is not in scriptRules: http://127.0.0.1:8765/probe.html`; no `report` from it.
    So ArkWeb delivers the prompt of a cross-origin iframe to `onPrompt`, with the iframe's URL, as Android does.
  - `origins = http://localhost:8765`, page `http://127.0.0.1:8765/probe.html?name=denied`: the same three lines for
    `denied` (no bridge, sync call null and refused in hilog, `postMessage` throws); no `bridge ready`.
  - `origins = *`, the same page and iframe: both have the bridge, both sync calls and calls are answered, both raw
    messages arrive (`report {"rawPost":"top"}`, `report {"rawPost":"iframe"}`): the iOS behaviour.
  - Different from Android: a frame outside the limit still sees `window.CYLJSBridgeNative` (`nativeObject` true); the
    call is what fails. The refused line now names the URL without query and fragment. No defect found in the library.
  - Unit tests: HarmonyOS `node --test` 29 pass; `sync-bridge-js.js --check` passes.
  - Not run: `scriptRules` narrowed with `proxyPermission` empty (the example sets both); a release build ignoring the
    parameters; a phone; the Android runs again with the changed probe page; the Flutter and React Native examples over http.
- 2026-12-13, Flutter and React Native (Android side): both plugins host the core's container (`CYLWebViewContainer`) instead of the bare
  `CYLWebView`; details in [Lifecycle.md](Lifecycle.md) (log of 2026-12-13) and [Examples.md](Examples.md).
  - Builds: `flutter build apk --debug`; `./gradlew :app:assembleDebug -PreactNativeArchitectures=x86_64` (React Native example, Metro on port 8089).
    Unit tests: Flutter 17, React Native 11 and `tsc` clean.
  - Emulator (`emulator-5558`, API 37; `scripts/origin-test-server.js 8791`). The bundled page, Flutter:
    `report {globals: true, syncCall: true, ajaxHookOff: true, call: true, failure: true, event: true}`, and `textInput: true` after typing into the page's input;
    React Native: `report {"globals":true,"syncCall":true,"ajaxHookOff":true,"failure":true,"call":true,"event":true}`, and `"textInput":true` the same way.
    `http://localhost:8791/index.html`: `cookie` true and the six other checks true in both.
  - The debug APK of the Flutter example (144 MB) needed `pm trim-caches` on the emulator before it installed (`INSTALL_FAILED_INSUFFICIENT_STORAGE` with 559 MB free);
    both examples were uninstalled after the run.
  - Not run: the origin limit in these two examples; a release build; a phone; anything on iOS.
