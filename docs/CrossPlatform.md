# Cross-platform support / 全平台支持

Branch: `feat/cross-platform` (from `feat/cylwebview-port`). Task log (AGENTS.md, tag `task-workflow`).

## Owner prompt (verbatim) / 负责人原话

> 模仿CYLTabBarController项目，创建所有平台支持。

> 请支持鸿蒙os， Android， iOS ， 微信小程序， flutter rn

English: Following the CYLTabBarController project, create support for every platform. Support HarmonyOS, Android, iOS,
WeChat Mini Program, Flutter and React Native.

## Decisions (owner may overrule) / 决策

1. **[EN]** The layout is CYLTabBarController's: the Android library and demo in `Example-Android/`, the other packages
   in `CrossPlatform/`, shared demo files in `Example-Shared/`. **[CN]** 目录结构与 CYLTabBarController 相同。
2. **[EN]** One bridge script. Every platform injects the script the iOS core builds from `TS/src`, with a transport
   shim before it (`CrossPlatform/bridge-js`), so the wire protocol cannot drift: `window.KKJSBridge` (alias
   `window.CYLJSBridge`), the handler `KKJSBridgeMessage`, the sync-call prompt key `KKJSBridge`, the event
   `KKJSBridgeReady` (decision 7 of the port). `scripts/sync-bridge-js.js` writes the copies; `--check` fails on a
   stale one. **[CN]** 只有一份桥接脚本：各平台注入 iOS 核心由 `TS/src` 构建的脚本，前接传输垫片，通信协议不会分叉。
3. **[EN]** New code uses the `CYL` names the iOS rename (task 3 of the port) will give: `CYLJSBridgeEngine`,
   `CYLJSBridgeModuleRegister`, `CYLWebView`. **[CN]** 新代码使用 iOS 重命名后的 `CYL` 名称。
4. **[EN]** Flutter and React Native wrap the native cores, as CYLTabBarController's packages do. Their iOS side waits for
   the iOS rename and is the Mac session's. **[CN]** Flutter 与 React Native 封装原生核心；其 iOS 部分等 iOS 重命名完成，由 Mac 会话负责。
5. **[EN]** iOS itself is the port on `feat/cylwebview-port` (pull request 1), not this branch.
   **[CN]** iOS 本身即 `feat/cylwebview-port` 上的移植（PR 1），不在本分支。

## Features per platform / 各平台功能

The iOS core has five parts. "n/a" means the problem the part solves does not exist on that platform.

| Part | iOS | Android | HarmonyOS | Flutter | React Native | Mini Program |
|:---|:---|:---|:---|:---|:---|:---|
| JSBridge: modules, callbacks, events | yes | yes | TODO | TODO | TODO | TODO (limited, see below) |
| Sync call (`syncCall`, through `window.prompt`) | yes | yes | TODO | TODO (native modules only) | TODO (native modules only) | no: `web-view` has no prompt hook |
| Script injected before the page's scripts | yes | yes, with WebView 5.0 features (`isOriginScoped`), else at page start | TODO | as its native side | as its native side | no: the page loads the script itself |
| Bridge limited to chosen origins | no (every frame) | yes, `allowedOriginRules` | TODO | TODO | TODO | the business domains of the Mini Program |
| Ajax / Fetch / form body hook | yes | TODO: `shouldInterceptRequest` has no body either; only needed for offline packages | TODO | TODO | TODO | n/a |
| Cookie sync | yes | n/a: `CookieManager` is shared with the app | n/a | n/a | n/a | n/a |
| Web view pool | yes | TODO | TODO | TODO | TODO | n/a |
| Container (title, progress, back) | example only | `CYLWebViewActivity` | TODO | TODO | TODO | `cyl-web-view` |

Mini Program: the `web-view` component delivers the page's `postMessage` only when the user goes back, shares, or the
component is destroyed, and the Mini Program cannot run script in the page. The package therefore gives a queued,
one-way bridge and documents what it cannot do.

## Rubric / 评分

| | 100 | 60 |
|:---|:---|:---|
| Each of the five non-iOS platforms (15 points each, 75) | library + demo; unit tests pass; the shared demo page (`Example-Shared/web/index.html`) reports all its checks on a device, emulator or DevTools; README | library + demo written, builds, unit tests pass |
| One protocol (10) | every platform injects the synced iOS script; the conformance test and `--check` pass | the script is shared |
| Docs (10) | this table has no TODO left; README, `docs/README.md`, AGENTS.md say "every platform"; a CI workflow runs the tests | this document |
| iOS side of Flutter and React Native (5) | written and run by the Mac session | handed over with what is needed |

## TODO

- [ ] Android (score in the log below)
- [ ] HarmonyOS
- [ ] Flutter
- [ ] React Native
- [ ] WeChat Mini Program
- [ ] Docs, CI workflow
- [ ] iOS side of Flutter and React Native (Mac session)

## Log / 记录

- 2026-12-12: branch created. `CrossPlatform/bridge-js` (shim, tail, conformance test: 8 of 8 pass against the iOS
  script of `9dc18f5`). Android: `Example-Android/cylwebview` and `app`; `:cylwebview:testDebugUnitTest` 10 tests, 0
  failed; `:app:assembleDebug` builds (Gradle 8.14.3, JDK 17, Windows).
