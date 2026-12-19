# Example Showcase: demo sites that make each feature visible / 示例展示：让每个功能看得见的演示网站

Task 38, 2026-12-18. Branch `feat/example-showcase` (PR into `feat/android-example-token`, PR #68). Android done; the other platforms are TODO (table at the end).
任务 38，2026-12-18。分支 `feat/example-showcase`（PR 合入 `feat/android-example-token`，即 PR #68）。Android 已完成；其他平台待办（见文末表格）。

**Prompt (owner, Chinese, summarised) / 提示（负责人，中文摘要）：** keep designing the example UI so it is more intuitive; pick suitable websites, and where none exists write our own HTML sites and use the on-device web server to show how the component works.
继续设计示例界面，让它更直观；挑选合适的网站，没有合适的就自己写 HTML 网站，并用手机端 Web 服务来展示组件的工作方式。

**[EN]** The Test panel (docs/Example-Test-Panel.md) answers "does it still work?" with pass or fail. The **Showcase** answers "what does the component do?": a page a person who never read the docs can look at and tap for ten seconds, with the component on and off. It is the first group of the Test panel on the Android example: one card per demo, an **Open demo** button, and a dismissable **What to look at** banner above the page while it runs.
**[CN]** 测试面板（docs/Example-Test-Panel.md）回答“还能不能用”，给出通过或失败。**展示（Showcase）** 回答“组件做了什么”：没读过文档的人看十秒、点几下就能明白的页面，并能看到组件开启与关闭的差别。它是 Android 示例测试面板的第一组：每个示例一张卡片、一个 **Open demo** 按钮，页面运行时上方有可关闭的 **What to look at** 横幅。

## 1. Research: what the component shows a user / 调研：用户能看到组件的哪些功能

Read: README.md, docs/Examples.md, docs/Example-Test-Panel.md, docs/instructions/examples.md, the JSBridge and Local-Server docs, Enhancements.md, HTTPDNS-Android.md, and the Android core (`CYLJSBridgeEngine`, `CYLJSBridgeXMLHttpRequest`, `CYLWebViewHttpDns`, `CYLWebViewContainer`, `CYLWebViewPool`, `CYLLocalServer`).
阅读了上述文档与 Android 核心源码。

| Feature / 功能 | Without it / 没有它 | With it / 有它 | Showcase |
|:---|:---|:---|:---|
| JSBridge `call` + callback | A page cannot ask the app anything. | `CYLJSBridge.call('demo','echo',…,cb)` answers in about 70 ms. | `bridge` |
| JSBridge `syncCall` | Every answer arrives later. | The page gets the device info in the same line (5 ms). | `bridge` |
| JSBridge events (`on`) | The app cannot tell the page that something happened. | `on('demoEvent')` fires when the app sends it. | `bridge` |
| Unknown method | A call to nothing hangs or crashes. | The page gets `{error:'methodNotFound'}`. | `bridge` |
| Ajax hook (XHR / fetch / form sent by the app; redirects per hop, CORS and preflight, bodies) | On iOS a URL protocol loses request bodies. | Bodies arrive intact; the hook is per web view. On Android the web view keeps bodies anyway. | `ajax` (side by side), `githubLogin` |
| Cookies across hops and hosts | A login that hops between hosts loses its cookie. | One cookie jar per host, each hop carries the right cookie. Android has one store (no switch). | `cookies`, `sso`, `redirectCookie` |
| Single sign-on chain | The failing scenario of the notes needs the original login system. | Reproduced offline: `/sso/start` -> `/sso/hop` -> `/sso/final`. | `sso` |
| Cookie sync hooks, excluded pages, offline package | iOS only (`notReady` on Android in the shared file). | Not shown on Android: nothing to switch. | none (TODO iOS) |
| Web view pool | The first page opens slower. | The next screen takes a ready web view. | none: the gain is milliseconds, not visible (no honest demo) |
| HTTPDNS host mapping | A name no DNS knows cannot be opened; a polluted answer sends a page to 127.0.0.1. | `api.cyl.test=127.0.0.1` opens it, the server still sees the name. | `dns` (one after the other) |
| Load lifecycle (progress bar, error page, Retry) | A white page. | Loading bar and stop button; "This page couldn't be loaded" with the reason. | `network`, `cleartext` |
| The local server itself | Pages need the internet. | Every showcase page comes from `CYLLocalServer` on the phone. | all local demos |

## 2. Sites: real or ours / 网站：真实的还是自己写的

Verified with `curl` from the development machine on 2026-12-18 and, for the ones used, from the emulator:

| Candidate | curl | Emulator | Decision |
|:---|:---|:---|:---|
| `https://github.com/login` | 200, no redirect | loaded, sign-in form visible with hook ON and OFF | used: `githubLogin` |
| `https://httpbin.org/cookies/set?showcase=1` | 200 after 1 redirect, ends on `/cookies` | loaded, JSON lists `showcase: "1"` | used: `redirectCookie` (third party: can be slow or down) |
| `https://httpbin.org/redirect/3`, `/delay/2`, `/status/503` | 200 / 200 / 503 | not run | not used: the local `/sso/*`, `/slow`, `/status/<n>` show the same offline and per hop |
| `http://neverssl.com/` | 200 | blocked: `net::ERR_CLEARTEXT_NOT_PERMITTED` (the example allows plain http only for its own server) | used: `cleartext`, to show the component's error page |
| `http://example.com/`, `https://example.com/` | 200 / 200 | `https://example.com/` used by the `network` page to say whether the internet is reachable | helper only |
| `https://expired.badssl.com/`, `self-signed`, `wrong.host` | curl refuses the certificate | **the component shows nothing**: the previous page stays and the address bar keeps its loading state (see Findings) | not a demo: platform behaviour, no component feature |
| `https://jsonplaceholder.typicode.com/todos/1` | 200 JSON | not run | not used: no component feature to show |

Everything else is our own page in `Example-Shared/web/showcase/` (static HTML, CSS and JS inline, dark mode with CSS variables, bilingual visible text, no external script or style, one identical `withToken` snippet): a request for a sub-file without the token is refused by the server, so nothing is loaded by URL. They use only the routes of the Android server (`/web/`, `/echo`, `/sso/start|hop|final`, `/status/<n>`, `/slow?ms=`, `/cookie`, `/dns`), which the iOS server of PR #57 and the HarmonyOS server of PR #62 also have; until those merge, iOS has only `DemoCheckServer` (`/echo`, `/cookies`) and HarmonyOS no server, so the pages run on Android only. The node test checks a fixed route list, not a running server. **[CN]** 页面只用 Android 服务的路由（同上），PR #57 的 iOS 服务与 PR #62 的 HarmonyOS 服务也有这些路由；在它们合并之前，iOS 只有 `DemoCheckServer`（`/echo`、`/cookies`），HarmonyOS 没有服务，所以这些页面目前只能在 Android 上运行。node 测试检查的是固定的路由列表，不是运行中的服务。

## 3. The demos / 示例列表

Data: `showcase` of `Example-Shared/catalog/cyl_webview_scenarios.json` (id, title and promise and caption in en and cn, `site` real or local, `url` with `{port}` and `{token}`, `switches`, `mapping`, `compare`, `compareSwitch`, `platforms`). Validated by `node --test scripts/shared-scenarios.test.js` (bilingual, known switches, a compare mode needs a compareSwitch the demo turns on, a switch must have an API on every listed platform, https for real sites, local pages exist and use only server routes, one identical token snippet, no external script, dark mode).

| Demo | Site | What you see | ON / OFF |
|:---|:---|:---|:---|
| `dns` Where did my request go? | local | Three names; `api.cyl.test` says "reached" and the server echoes the name when the mapping is on, "no answer" when it is off. | **One after the other**: the host mapping is process wide (`CYLWebViewHttpDns` is an `object`), so the banner has a "Turn OFF and reload" button. |
| `ajax` Ajax inspector | local | Five requests (JSON, text, form fields, Chinese text, an HTML form): sent next to received, a tick per row, and the state of the hook on this web view (`CYLJSBridgeConfig.ajaxHook`). | **Side by side**: `CYLExampleCompareActivity` shows two web views at once, hook ON above, OFF below (the hook is the engine's, so per web view). On Android both halves agree: the hook exists to keep bodies on iOS. |
| `bridge` JSBridge playground | local | Four buttons: call + callback, sync call, event from the app, unknown method; each shows the code and the answer. | none (nothing to switch; in a normal browser the page says "No bridge"). |
| `cookies` Cookie jar | local | `document.cookie` next to the Cookie header the server got; the same page on the other host has an empty jar. | none (Android has one store). |
| `sso` Single sign-on chain | local | The route of three hops with the cookie each sets; "Run it for real" ends on a page with the Cookie header of each hop and three ticks. | none. |
| `network` Slow network and errors | local | A bar that fills during `/slow?ms=4000`, a status fetch, whether the internet is reachable, `/slow` and `/status/503` as pages (loading bar, the component's error page). | none. |
| `githubLogin` Real login page | real | The GitHub sign-in form with the Ajax hook ON, then OFF. Nothing is typed. | **One after the other** with the banner button (the same page: the hook is invisible when it works). The hook is the Browser tab's web view setting (`engine.isAjaxHookEnabled`), not process wide. |
| `redirectCookie` Real redirect with a cookie | real | httpbin sets a cookie on a redirect; the JSON of the next hop lists it. | none. |
| `cleartext` A page that cannot load | real | The component's own error page: reason, address, Retry. | none; Android only (policy of the app). |

## 4. UI (Android) / 界面（Android）

`CYLExampleShowcase.kt` + `CYLExampleShowcaseModel.kt`; the Showcase group is the first group of the Test panel (opened by the Test button; the panel opens at the top).
- **Card:** title, "on the phone" or "real site", one-line promise, **Switches used** as read-only CVCM tags (highlighted = on), a line saying how ON and OFF are compared, **Open demo**.
- **Open demo:** starts the app's server for a local demo, sets the demo's switches (every other live switch off, so the state is known), loads the page in the Browser tab and puts the banner under the toolbar. A `sideBySide` demo opens `CYLExampleCompareActivity` instead.
- **Banner:** "What to look at", the caption, **Hide**; a `sequential` demo also shows the state ("HTTPDNS host mapping: ON") and a button that flips the switch and reloads.
- Rules of `docs/instructions/examples.md`: tags are CVCM tags (switch tags, the ON / OFF tag of each half); there is no input field in the Showcase; the pure logic (card list from JSON, URL with `{port}` / `{token}`, banner words, half URL) is in plain Kotlin with JVM tests.

## 5. Evidence / 证据

Run on 2026-12-18 on emulator-5558 (1080x2400, API 37), debug build with the application id suffix `.show`:
- JVM: `:app:testDebugUnitTest --tests '*Showcase*'` 7 tests, 0 failures; the Test panel tests (`*Panel*`, `*Scenario*`) still pass; `node --test scripts/shared-scenarios.test.js` 16 of 16; `:app:assembleDebug` builds.
- Every demo opened on the emulator and looked at (screenshots, not committed: `C:/w/showcase-*.png`): panel with the cards (02, 05); `dns` ON (03) and OFF after the banner button (04), the iframe "host api.cyl.test:42967" (34); `bridge` with all four answers (06 to 09: call 69 ms, sync 5 ms, event, methodNotFound); `ajax` side by side, both halves five ticks (17); `cookies` after 1, 2, 1 (18, 19); `sso` route and real run with three ticks (20, 21); `network` bar at 4 s, status 503 fetch and as a page with the error page (22 to 25); `githubLogin` ON (11) and OFF (12); `redirectCookie` (15); `cleartext` error page (13). Dark mode (cmd uimode night yes, set back to no): panel, `dns`, `ajax` (30 to 33), readable.
- Real sites loaded from the emulator network: github.com/login, httpbin.org/cookies. Blocked as expected: neverssl.com (cleartext).
- Not verified: a Chinese device language, landscape (the compare activity switches to left / right in code only), `redirectCookie` and `githubLogin` with the hook compared on a second device, the other platforms, `bridge`, `cookies`, `sso` and `network` in dark mode (the same CSS variables as `dns` and `ajax`, not looked at).

## 6. Findings, open points / 发现与待办

1. **Certificate errors are silent.** With `https://expired.badssl.com/` the Browser tab keeps the previous page and the address bar stays in the loading state: the core has no `onReceivedSslError`, the default cancels without `onReceivedError`, so the placeholder and `onPageLoadFailed` never fire. A core fix (report a failed main-frame load for an SSL error) is a separate task; the Showcase has no certificate demo until then.
2. **Ajax inspector on Android shows no difference** between hook ON and OFF (both tick). That is the honest result: the hook is needed for iOS. A route that echoes the request headers (proposal: `/echo-headers`, or `headers` in `/echo`) would show who sent the request (`User-Agent` of the native connection against the web view). It is **not implemented**: it would have to be added on iOS, Android and HarmonyOS in one change.
3. The CVCM tag list draws a black board in dark mode inside a card (the library's default look). Per the examples rules that is fixed in CVCM, not in the example.
4. The address bar shows the token of the local address (as the existing Local server scenarios do).
5. `webViewPool`, `cookieSetHook`, `cookieGetHook`, hook page rules and offline package have no Showcase demo on Android (no visible effect or not on this platform).

## 7. Other platforms / 其他平台

`platforms` of each demo says where the demo makes sense, not where its UI exists.

| Platform | Status | What it needs |
|:---|:---|:---|
| Android | **done** | - |
| iOS | TODO (Mac session) | The Showcase group and banner in the example (CVCM, CYLSearch); the iOS local server of PR `feat/ios-local-server` serves the same pages; the side by side Ajax demo needs two `CYLWebView` with `enableAjaxHook` on and off (check that the hook switch is per web view on iOS); `dns` only where `CYLWebViewHttpDns`-like mapping exists. |
| Flutter | TODO | The local server wrapper (docs/Local-Server.md, TODO) first; then the group and banner in the example page, `hostMapping` and `ajaxHook` through the plugin; compare sequential only (one web view at a time in the widget tree). |
| React Native | TODO | Same as Flutter; `ajaxHook` is one setting for the process (`CYLWebViewHost.config`), so compare is sequential, not side by side. |
| HarmonyOS | TODO | The local server (task 36) exists; `bridge`, `cookies`, `sso`, `network` need no switch and can run; `ajax` and `dns` need the hook and the mapping (not ported). |
| Mini Program | not possible for local pages | A web-view page cannot be scripted and there is no server; only the real sites can be opened. |

## 8. Rubric (task 38, 100) / 评分

| Part | Points | Result |
|:---|---:|:---|
| Research table and site choice, each site verified | 15 | 15 |
| Demo pages: our own, bilingual, dark, one token snippet, shared routes only | 20 | 19: all six local pages looked at in light mode, only `dns` and `ajax` in dark mode |
| UI: first group of the panel, card, banner, ON / OFF mode said honestly | 20 | 19: side by side built for one demo, landscape not run |
| Tests and validation (JVM, node) | 15 | 15 |
| Run on the emulator, every demo looked at | 20 | 17: findings 1 and 2 stay open, Chinese language not run |
| Docs and per-platform table | 10 | 10 |
| **Total** | 100 | **95** |

TODO (`DONE` only at 100): the core's SSL error report; the echo-headers route on all three servers; the other platforms; a Chinese device language and landscape run; dark mode of the four remaining pages.
