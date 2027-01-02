# Device as a web server: Flutter, React Native and HarmonyOS plan / 手机当 Web 服务器：Flutter 与 React Native 方案

**[EN]** Status 2026-12-19: **the wrappers (Flutter, React Native) are a plan only; nothing of them exists.** The native components they forward to now exist as pull requests, with different evidence: Android `CYLLocalServer` on Ktor CIO is PR #60 (owner decision; JVM tests and an emulator run of the Local server panel group, see its body), the first Android one without Ktor is PR #51; iOS `CYLLocalServer` on `NWListener` is PR #57 (**written statically, not compiled, not run**: the owner's Mac run is the gate); HarmonyOS `CYLLocalServer` on `TCPSocketServer` is PR #62 (steps H0, H1, H2 done: 15 node tests, `hvigorw assembleHap`, emulator run of the panel group; H3, the CONNECT proxy, is not built, spike (c) was not tried; no real phone). Order of work: (1) the native components (merge #51, then #60; #57 after the Mac run); (2) then the two wrappers below, which only forward to those components. Steps 2 to 5 below are therefore still open; step 1 is open for iOS until the Mac run.
**[CN]** 状态 2026-12-19：**封装（Flutter、React Native）仍只是方案，尚不存在。** 它们要转发的原生组件现在已有 PR，证据各不相同：Android 的 `CYLLocalServer` 基于 Ktor CIO 是 PR #60（负责人决定；JVM 测试与本地服务面板组的模拟器运行见其说明），不用 Ktor 的第一版是 PR #51；iOS 基于 `NWListener` 的 `CYLLocalServer` 是 PR #57（**静态编写，未编译、未运行**：需负责人在 Mac 上运行）；鸿蒙基于 `TCPSocketServer` 的 `CYLLocalServer` 是 PR #62（H0、H1、H2 已完成：15 个 node 测试、`hvigorw assembleHap`、模拟器上运行面板组；H3 即 CONNECT 代理未构建，探针（c）未试；没有真机）。顺序：（1）原生组件（先合并 #51，再 #60；#57 在 Mac 运行之后）；（2）再做下面两个封装，只转发给原生组件。因此下面第 2 到 5 步仍未开始；第 1 步对 iOS 而言要等 Mac 运行。
**[EN]** Update 2026-12-24: the native components are merged (PR #51, #60, #57, #62); iOS is compiled and was run on a simulator, not on a device ([Local-Server.md](Local-Server.md)). The paragraph above is the state of 2026-12-19. The two wrappers are still not written.
**[CN]** 2026-12-24 更新：原生组件已合并（PR #51、#60、#57、#62）；iOS 已编译并在模拟器上运行，未在真机上运行（见 [Local-Server.md](Local-Server.md)）。上一段是 2026-12-19 的状态。两个封装仍未编写。

**[EN]** Update 2026-12-25: the Flutter and React Native wrappers are written (Android only); see the package READMEs.
**[CN]** 2026-12-25 更新：Flutter 与 React Native 封装已编写（仅 Android），见各包 README。

## What the repository has today / 现状

| | Flutter (`CrossPlatform/cyl_web_view_controller`) | React Native (`CrossPlatform/react-native-cylwebview`) |
|:---|:---|:---|
| Android | plugin `CYLFlutterWebViewPlugin.kt`; the Android core sources are compiled into the plugin, so a new core dependency (Ktor CIO, the dependency of PR #60) must be added to the plugin's `build.gradle.kts` too (same as `cyllocalproxy`, PR #36) | native modules in `android/src/main/java/com/cylwebview/` (`CYLWebViewHttpDnsModule.kt` is the pattern to copy); same dependency rule in `android/build.gradle` and the example's `android/build.gradle` |
| iOS | the plugin class registers nothing yet (`docs/CrossPlatform.md`, decision 4) | `ios/README.md` only |
| JS / Dart API | `lib/cyl_web_view_controller.dart` | `src/index.tsx` |

**[EN]** So on iOS both wrappers have no native side at all: the iOS part of this plan cannot be finished by adding one module, it needs the iOS plugin / native module to exist first. Android can be done as soon as the Android component is merged.
**[CN]** 所以两个封装在 iOS 上都还没有原生侧：iOS 部分不是加一个模块就能完成，要先有 iOS 插件 / 原生模块。Android 在 Android 组件合并后即可完成。

## Public shape (same on both) / 公共接口（两边一致）

```dart
// Flutter (Dart)
final server = await CYLLocalServer.start(token: null, exampleRoutes: true);
server.port;               // int, the real port (the server asks the system for port 0)
server.origin();           // "http://127.0.0.1:<port>"
server.origin(host: 'localhost');
await server.stop();
CYLLocalServer.isRunning;  // bool
```

```ts
// React Native (TypeScript)
const server = await CYLLocalServer.start({ token: undefined, exampleRoutes: true });
server.port; server.origin(); await CYLLocalServer.stop();
```

| Part | Version 1 (this plan) | Later |
|:---|:---|:---|
| Lifecycle | `start`, `stop`, `isRunning`, `port`, `origin(host)` | restart events when the app returns from background (iOS) |
| Routes | **built in only** (a proposal of this plan; no owner decision is recorded for it): `exampleRoutes: true` registers the same routes as the native example (`/web/` assets, `/echo`, `/sso/*`, `/status/<n>`, `/slow`, `/cookie`, `/dns`) so `localServerScenarios` run unchanged | `addStaticRoute(path, status, headers, body)`; then a Dart / JS handler called per request (needs an async round trip while the HTTP connection waits: a timeout and a 504 on expiry) |
| Assets | the example web folder is bundled by the host app (Flutter: `flutter_assets/`; RN: Android `assets/`, iOS bundle folder reference): path differs per platform, so the native side takes a folder name and the wrapper docs say where to put it | arbitrary folders |
| Security | loopback only, token optional, random port: all inherited from the native component, **not** re-implemented in Dart / JS | none |
| Test panel | the Flutter and RN panels (PRs #53 and #54) show the local scenarios as "Not available here"; switching them on is one change in each panel once `start` exists | none |

## Work items, in order / 工作项（按顺序）

**[EN]** HarmonyOS joins as a third native component, after the spike (step 0) because the design depends on what the emulator does. Steps 1 to 5 are unchanged; the HarmonyOS steps are marked H.
**[CN]** 鸿蒙作为第三个原生组件加入，排在探针（第 0 步）之后，因为设计取决于模拟器的实际表现。第 1 到 5 步不变，鸿蒙步骤以 H 标出。

0. **H0 Spike** (half a day, DevEco emulator, nothing committed except notes): the four checks in the HarmonyOS section, plus the API levels of `TCPSocketServer`, `WebSchemeHandler`, `onInterceptRequest`. Output: a short result table in `docs/Local-Server.md`. **Go / no-go for H1 to H4.** If (c) fails, H3 is dropped and HarmonyOS keeps "no HTTPDNS" with the reason.
1. Native components merged: Android (Ktor) and iOS (`NWListener`), with their own tests. **Blocking for the wrappers, not for H.**
2. Android wrappers (can start when 1 is merged for Android): Flutter `MethodChannel` `cyl_local_server` with `start`/`stop`/`isRunning`; RN `CYLLocalServerModule` (promise based, like `CYLWebViewHttpDnsModule`); add the Ktor dependency and the repository to both wrapper builds; Dart / JS unit tests with a fake channel / mock module.
3. Wire the two Test panels: `localServerScenarios` cards become runnable on Android.
4. iOS wrappers: first the iOS plugin / native module skeleton (decision 4 of `docs/CrossPlatform.md` has to change), then the same two calls forwarding to the iOS component. Compile and run on a Mac.
5. Docs and evidence per platform in `docs/Local-Server.md`; a run on a device for each wrapper.
6. **H1 HarmonyOS request parser and router** (pure `.ts`, no ArkTS APIs, node tests): request line, headers, `Content-Length` body, longest-prefix routes, repeated `Set-Cookie`, token, `..` rejected, size limits, same routes as the Android example. This part can start before H0 because it does not touch the platform. Written and tested on this machine.
7. **H2 HarmonyOS `CYLLocalServer`** (ArkTS on `TCPSocketServer`, loopback only, port 0, `start` / `stop` / `port` / `origin`, re-`listen` after a shutdown), using the H1 parser; `CYLExampleLocalServer` with the example routes; Test panel group "Local server" for the cards that today read "Not available here". Compile check with `hvigorw assembleHap` (set `JAVA_HOME` to the JDK 17, see PR 55); run on the emulator.
8. **H3 HarmonyOS CONNECT proxy and HTTPDNS** (only if H0 (c) passes): `CYLLocalProxy`-like relay from `TCPSocketServer` and `TCPSocket`, failover over an ordered IP list, `ProxyController.applyProxyOverride` plus waiting for its callback; unit tests of the relay logic with a fake socket; emulator run of the DNS cases. Makes `hostMapping` live in the panel, so Compare ON vs OFF can run there for the first time.
9. **H4 Docs and evidence:** the HarmonyOS row of `docs/Local-Server.md` and `docs/HTTPDNS-Android.md` from "TODO" to what really ran, with the emulator results; the HarmonyOS wrapper question does not exist (the example is the library).

**[EN]** What closes each step (a test, not "works on a device"; the device run is listed apart in step 5): step 1 the Kotlin tests of #60 and `CYLLocalServerKitTests` of #57 (17 tests on the simulator); step 2 a Dart test with a fake channel and a JS test with a mock module; step 3 `scripts/shared-scenarios.test.js` plus the panel logic tests (the card count is read from the data file); step 4 `xcodebuild test` on a simulator; H1 `node --test` of the parser; H2 `hvigorw assembleHap`; H3 the relay tests with a fake socket.
**[CN]** 每一步由什么关闭（是测试，而不是“在设备上能用”；设备运行在第 5 步单列）：第 1 步为 #60 的 Kotlin 测试与 #57 的 `CYLLocalServerKitTests`（模拟器上 17 个）；第 2 步为假通道的 Dart 测试与模拟模块的 JS 测试；第 3 步为 `scripts/shared-scenarios.test.js` 加面板逻辑测试（卡片数量从数据文件读取）；第 4 步为模拟器上的 `xcodebuild test`；H1 为解析器的 `node --test`；H2 为 `hvigorw assembleHap`；H3 为假 socket 的中继测试。

**[EN]** Order of dependencies: H0 first; H1 any time; H2 after H0 and H1; H3 after H2 and a passing H0 (c); H4 last. HarmonyOS does not wait for the Flutter or React Native wrappers.
**[CN]** 依赖顺序：先 H0；H1 随时可做；H2 在 H0、H1 之后；H3 在 H2 且 H0（c）通过之后；H4 最后。鸿蒙不需要等 Flutter 或 React Native 的封装。

## Status of H0 to H4 (task 36, 2026-12-18) / H0 至 H4 状态

**[EN]** H0 spike: (a) and (b) run on the emulator and work, (c) not tried, (d) API levels recorded ([Local-Server.md](Local-Server.md)). H1 done (pure parser, router, routes, 15 node tests, in CI). H2 done (`CYLLocalServer` on `TCPSocketServer`, `CYLExampleLocalServer`, panel group; compiled; A to F and H run on the Mate 70 Pro emulator). **H3 not built**: (c) was not shown to work, so `hostMapping` stays "not ported" and card G stays "Not available here". H4: the HarmonyOS row of Local-Server.md and the evidence are written; `docs/HTTPDNS-Android.md` is unchanged because no HTTPDNS exists on HarmonyOS. The "nothing was compiled or run" statement below is from before this work.
**[CN]** H0 探针：（a）（b）已在模拟器上运行且可行，（c）未试，（d）已记录 API 级别（[Local-Server.md](Local-Server.md)）。H1 完成（纯解析器、路由器、路由，15 项 node 测试，已进 CI）。H2 完成（基于 `TCPSocketServer` 的 `CYLLocalServer`、`CYLExampleLocalServer`、面板分组；已编译；A 到 F 与 H 已在 Mate 70 Pro 模拟器上运行）。**H3 未做**：（c）未证明可行，因此 `hostMapping` 仍为“未移植”，卡片 G 仍为“Not available here”。H4：Local-Server.md 的鸿蒙行与证据已写；`docs/HTTPDNS-Android.md` 未改，因为鸿蒙上没有 HTTPDNS。下文“没有编译或运行过任何东西”的说法写于本次工作之前。

**[EN]** Update 2026-12-24: the CONNECT proxy of H3 is written (`CYLWebHostMapping`, https only) and `githubLogin` ran through it on the emulator on 2026-12-19; card G loads an http address, so it cannot pass.
**[EN]** Update 2026-12-25: the proxy also forwards plain http (read in the code, not run on a device).
**[CN]** 2026-12-24 更新：H3 的 CONNECT 代理已编写（`CYLWebHostMapping`，仅 https），2026-12-19 在模拟器上经它运行了 `githubLogin`；卡片 G 加载 http 地址，因此无法通过。
**[CN]** 2026-12-25 更新：代理也转发明文 http（依据代码，未在设备上运行）。

## HarmonyOS (added 2026-12-18) / 鸿蒙（2026-12-18 新增）

**[EN]** Same three layers as the other platforms. Everything here comes from reading the documentation; **nothing was compiled or run on HarmonyOS**, and the API levels of the first two rows were not found.

| Layer | Official piece | Counterpart |
|:---|:---|:---|
| Accept TCP connections (the server, and a CONNECT proxy) | NetworkKit `TCPSocketServer` (`constructTCPSocketServerInstance()`, `listen`) and `TCPSocket` for the outgoing leg ([guide](https://developer.huawei.com/consumer/cn/doc/harmonyos-guides/socket-connection)) | `NWListener`, `ServerSocket` |
| App files to a page without a port | ArkWeb `WebSchemeHandler` and `onInterceptRequest` ([guide, not opened from the network of the author's machine](https://gitcode.com/openharmony/docs/blob/master/en/application-dev/web/web-scheme-handler.md)); `onInterceptRequest` cannot read POST data, `WebSchemeHandler` can | `WebViewAssetLoader`, `WKURLSchemeHandler` |
| Send a page through a proxy | ArkWeb `ProxyController.applyProxyOverride`, API 15+, `insertBypassRule` ([reference, not opened from the network of the author's machine](https://gitcode.com/openharmony/docs/blob/master/en/application-dev/reference/apis-arkweb/arkts-apis-webview-ProxyController.md)); the docs say to wait for its callback before loading a page | `ProxyController`, `CYLLocalProxy` |

There is no official HTTP server here either: the HTTP parser and routes are our code (ArkTS), as on the other platforms.
Consequences for the plan:
1. **Local server for the example:** an ArkTS `CYLLocalServer` on `TCPSocketServer`, loopback only, same routes as `localServerScenarios`. Known quirk from a community report: the `connect` listener only works after `listen` succeeded, and after a shutdown `listen` has to be called again before re-subscribing ([report](https://dev.to/harmonyos/sockettcpsocketserver-subscribes-to-the-connect-event-after-shutting-down-re-subscribing-does-7d6); on 2026-12-19 this address answered 404 and the dev.to API listed no such article, so the quirk is **unconfirmed**; the H0 spike checks it). ArkTS is strictly typed (no `any`, no untyped object literals): keep the parser in a plain `.ts` file with a node test, as the HarmonyOS panel logic does.
2. **HTTPDNS:** the earlier statement "HarmonyOS has no WebView proxy" was wrong for the platform (only CYLCURLNetworking lacks one; see PR 58). The same design as Android is possible on paper: a local CONNECT proxy built from `TCPSocketServer` plus `TCPSocket` (relay bytes to the mapped IP, so SNI and the certificate check stay on the host name), then `ProxyController.applyProxyOverride` pointing at it. This is new code in our repository, not CYLCURLNetworking.
3. **Spike before any design work (half a day, on the DevEco emulator):** (a) listen on 127.0.0.1, port 0, read the real port, fetch it from a `Web` component; (b) does an `http://127.0.0.1` page load (cleartext rules)? (c) `applyProxyOverride` to a local CONNECT proxy: does a page of a made-up host load through the mapping; (d) what happens in the background. Record the API levels. Only then write the component.
4. **Wrapper:** the HarmonyOS panel already says no switch is live; with (2) the `hostMapping` and local-server scenarios could become live. That is a later change to PR 55's panel, not part of this plan.
**[CN]** 与其他平台同样三层。以下全部来自阅读文档；**没有在鸿蒙上编译或运行过任何东西**，前两行的 API 级别也没有查到。
- 接受 TCP 连接（服务器与 CONNECT 代理）：NetworkKit 的 `TCPSocketServer`（`constructTCPSocketServerInstance()`、`listen`）和用于出站的 `TCPSocket`，对应 `NWListener`、`ServerSocket`。
- 不占端口地给页面提供应用文件：ArkWeb 的 `WebSchemeHandler` 与 `onInterceptRequest`（后者拿不到 POST 数据，前者可以），对应 `WebViewAssetLoader`、`WKURLSchemeHandler`。
- 让页面走代理：ArkWeb 的 `ProxyController.applyProxyOverride`（API 15+，`insertBypassRule`），文档要求等回调后再加载页面，对应 `ProxyController`、`CYLLocalProxy`。
这里同样没有官方 HTTP 服务端，HTTP 解析与路由由我们用 ArkTS 编写。对方案的影响：
1. 示例用的本地服务：基于 `TCPSocketServer` 的 ArkTS `CYLLocalServer`，只绑回环，路由与 `localServerScenarios` 一致。社区反馈的注意点：`connect` 监听要在 `listen` 成功之后才生效，关闭后要重新 `listen` 才能重新订阅（2026-12-19 该来源链接返回 404，说法未经证实，由 H0 探针验证）。ArkTS 类型严格（无 `any`、无无类型对象字面量）：解析器放进纯 `.ts` 文件并用 node 测试，与鸿蒙面板的逻辑文件做法相同。
2. HTTPDNS：之前“鸿蒙没有 WebView 代理”的说法对平台而言是错的（只有 CYLCURLNetworking 没有，见 PR 58）。理论上可以沿用 Android 的设计：用 `TCPSocketServer` 加 `TCPSocket` 做本地 CONNECT 代理（把字节转发到映射的 IP，SNI 与证书校验仍以域名进行），再用 `ProxyController.applyProxyOverride` 指向它。这是我们仓库里的新代码，不是 CYLCURLNetworking。
3. 先做探针（在 DevEco 模拟器上约半天），再谈设计：（a）监听 127.0.0.1、端口 0、读取真实端口、用 `Web` 组件访问；（b）`http://127.0.0.1` 页面能否加载（明文规则）；（c）`applyProxyOverride` 指向本地 CONNECT 代理时，虚构域名的页面能否经映射加载；（d）后台行为。记录 API 级别。之后才写组件。
4. 封装：鸿蒙面板目前所有开关都不可用；有了（2），`hostMapping` 与本地服务场景才可能变为可用，这是对 PR 55 面板的后续改动，不在本方案内。

## Risks / 风险

- **[EN]** Ktor in a Flutter or RN app adds its size to every app that uses the plugin, even if it never starts a server. Option: keep it behind a separate Gradle artifact or build flavour; decide after the size numbers of the Android PR.
- **[EN]** The Android core is compiled into the wrappers as sources, so a dependency conflict (Kotlin or coroutines version of the host app, which RN and Flutter pin) can break the host build. Check the versions the Android PR chose against the example hosts first.
- **[EN]** iOS Flutter plugin registration is empty today; adding a native class changes how the plugin is built for every Flutter iOS user.
- **[CN]** 风险：Ktor 会让每个使用插件的应用都增加体积，即使从不启动服务（可考虑单独制品或构建变体，看 Android PR 的体积数据再定）；Android 核心以源码方式编入封装，宿主（RN、Flutter 固定了 Kotlin 与协程版本）可能版本冲突，需先对照；Flutter iOS 插件目前为空，加原生类会改变所有 iOS 用户的构建方式。
