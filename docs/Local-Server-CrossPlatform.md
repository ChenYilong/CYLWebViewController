# Device as a web server: Flutter and React Native plan / 手机当 Web 服务器：Flutter 与 React Native 方案

**[EN]** Status 2026-12-18: **plan only, nothing implemented.** Order of work: (1) the native components first, Android `CYLLocalServer` on Ktor CIO (branch `feat/android-ktor-server`) and iOS `CYLLocalServer` on `NWListener` (branch `feat/ios-local-server`, written statically, not compiled); (2) then the two wrappers below, which only forward to those components. Nothing here is verified: the wrappers do not exist yet.
**[CN]** 状态 2026-12-18：**仅为方案，尚未实现。** 顺序：（1）先做原生组件：Android 的 `CYLLocalServer`（Ktor CIO，分支 `feat/android-ktor-server`）与 iOS 的 `CYLLocalServer`（`NWListener`，分支 `feat/ios-local-server`，静态编写、未编译）；（2）再做下面两个封装，它们只转发给原生组件。以上均未验证：封装尚不存在。

## What the repository has today / 现状

| | Flutter (`CrossPlatform/flutter_cylwebview`) | React Native (`CrossPlatform/react-native-cylwebview`) |
|:---|:---|:---|
| Android | plugin `CYLFlutterWebViewPlugin.kt`; the Android core sources are compiled into the plugin, so a new core dependency (Ktor) must be added to the plugin's `build.gradle.kts` too (same as `cyllocalproxy`, PR #36) | native modules in `android/src/main/java/com/cylwebview/` (`CYLWebViewHttpDnsModule.kt` is the pattern to copy); same dependency rule in `android/build.gradle` and the example's `android/build.gradle` |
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
| Routes | **built in only**: `exampleRoutes: true` registers the same routes as the native example (`/web/` assets, `/echo`, `/sso/*`, `/status/<n>`, `/slow`, `/cookie`, `/dns`) so `localServerScenarios` run unchanged | `addStaticRoute(path, status, headers, body)`; then a Dart / JS handler called per request (needs an async round trip while the HTTP connection waits: a timeout and a 504 on expiry) |
| Assets | the example web folder is bundled by the host app (Flutter: `flutter_assets/`; RN: Android `assets/`, iOS bundle folder reference): path differs per platform, so the native side takes a folder name and the wrapper docs say where to put it | arbitrary folders |
| Security | loopback only, token optional, random port: all inherited from the native component, **not** re-implemented in Dart / JS | none |
| Test panel | the Flutter and RN panels (PRs #53 and #54) show the local scenarios as "Not available here"; switching them on is one change in each panel once `start` exists | none |

## Work items, in order / 工作项（按顺序）

1. Native components merged: Android (Ktor) and iOS (`NWListener`), with their own tests. **Blocking.**
2. Android wrappers (can start when 1 is merged for Android): Flutter `MethodChannel` `cyl_local_server` with `start`/`stop`/`isRunning`; RN `CYLLocalServerModule` (promise based, like `CYLWebViewHttpDnsModule`); add the Ktor dependency and the repository to both wrapper builds; Dart / JS unit tests with a fake channel / mock module.
3. Wire the two Test panels: `localServerScenarios` cards become runnable on Android.
4. iOS wrappers: first the iOS plugin / native module skeleton (decision 4 of `docs/CrossPlatform.md` has to change), then the same two calls forwarding to the iOS component. Compile and run on a Mac.
5. Docs and evidence per platform in `docs/Local-Server.md`; a run on a device for each wrapper.

## Risks / 风险

- **[EN]** Ktor in a Flutter or RN app adds its size to every app that uses the plugin, even if it never starts a server. Option: keep it behind a separate Gradle artifact or build flavour; decide after the size numbers of the Android PR.
- **[EN]** The Android core is compiled into the wrappers as sources, so a dependency conflict (Kotlin or coroutines version of the host app, which RN and Flutter pin) can break the host build. Check the versions the Android PR chose against the example hosts first.
- **[EN]** iOS Flutter plugin registration is empty today; adding a native class changes how the plugin is built for every Flutter iOS user.
- **[CN]** 风险：Ktor 会让每个使用插件的应用都增加体积，即使从不启动服务（可考虑单独制品或构建变体，看 Android PR 的体积数据再定）；Android 核心以源码方式编入封装，宿主（RN、Flutter 固定了 Kotlin 与协程版本）可能版本冲突，需先对照；Flutter iOS 插件目前为空，加原生类会改变所有 iOS 用户的构建方式。
