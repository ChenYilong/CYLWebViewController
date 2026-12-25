# Example Showcase: demo sites that make each feature visible / 示例展示：让每个功能看得见的演示网站

Task 38, 2026-12-18. Branch `feat/example-showcase` (PR into `feat/android-example-token`, PR #68). Android and iOS done; the other platforms are TODO (table at the end).
任务 38，2026-12-18。分支 `feat/example-showcase`（PR 合入 `feat/android-example-token`，即 PR #68）。Android 与 iOS 已完成；其他平台待办（见文末表格）。

**Prompt (owner, Chinese, summarised) / 提示（负责人，中文摘要）：** keep designing the example UI so it is more intuitive; pick suitable websites, and where none exists write our own HTML sites and use the on-device web server to show how the component works.
继续设计示例界面，让它更直观；挑选合适的网站，没有合适的就自己写 HTML 网站，并用手机端 Web 服务来展示组件的工作方式。

**[EN]** The Test panel (docs/Example-Test-Panel.md) answers "does it still work?" with pass or fail. The **Showcase** answers "what does the component do?": a page a person who never read the docs can look at and tap for ten seconds, with the component on and off. It is the first group of the Test panel on the Android and iOS examples: one card per demo, an **Open demo** button, and a dismissable **What to look at** banner above the page while it runs.
**[CN]** 测试面板（docs/Example-Test-Panel.md）回答“还能不能用”，给出通过或失败。**展示（Showcase）** 回答“组件做了什么”：没读过文档的人看十秒、点几下就能明白的页面，并能看到组件开启与关闭的差别。它是 Android 与 iOS 示例测试面板的第一组：每个示例一张卡片、一个 **Open demo** 按钮，页面运行时上方有可关闭的 **What to look at** 横幅。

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
| Cookie sync hooks, offline package | iOS only (`notReady` on Android in the shared file). | Not shown on Android: nothing to switch. | none (TODO iOS) |
| Excluded pages | iOS, Android, HarmonyOS. | A switch of the Test panel. | no Showcase demo |
| Web view pool | The first page opens slower. | The next screen takes a ready web view. | none: the gain is milliseconds, not visible (no honest demo) |
| HTTPDNS host mapping | A name no DNS knows cannot be opened; a polluted answer sends a page to 127.0.0.1. | `api.cyl.test=127.0.0.1` opens it, the server still sees the name. | `dns` (one after the other) |
| Load lifecycle (progress bar, error page, Retry) | A white page. | Loading bar and stop button; "This page couldn't be loaded" with the reason. | `network`, `cleartext` |
| The local server itself | Pages need the internet. | Every showcase page comes from `CYLLocalServer` on the phone. | all local demos |

**[CN]**

| 功能 | 没有它 | 有它 | 展示 |
|:---|:---|:---|:---|
| JSBridge `call` + 回调 | 页面无法向应用提问。 | `CYLJSBridge.call('demo','echo',…,cb)` 约 70 ms 内应答。 | `bridge` |
| JSBridge `syncCall` | 每个答复都是稍后才到。 | 页面在同一行就拿到设备信息（5 ms）。 | `bridge` |
| JSBridge 事件（`on`） | 应用无法告诉页面发生了什么。 | 应用发送时 `on('demoEvent')` 触发。 | `bridge` |
| 未知方法 | 调用不存在的方法会卡住或崩溃。 | 页面得到 `{error:'methodNotFound'}`。 | `bridge` |
| Ajax 钩子（应用发出的 XHR / fetch / 表单；每一跳的重定向、CORS 与预检、请求体） | 在 iOS 上，URL 协议会丢失请求体。 | 请求体完整到达；钩子按 web view 生效。在 Android 上 web view 本来就保留请求体。 | `ajax`（并排）、`githubLogin` |
| 跨跳转与跨主机的 Cookie | 在多个主机之间跳转的登录会丢失 Cookie。 | 每个主机一个 Cookie 罐，每一跳都带上正确的 Cookie。Android 只有一个存储（没有开关）。 | `cookies`、`sso`、`redirectCookie` |
| 单点登录链 | 笔记中的失败场景需要原来的登录系统。 | 离线复现：`/sso/start` -> `/sso/hop` -> `/sso/final`。 | `sso` |
| Cookie 同步钩子、离线包 | 仅 iOS（共享文件中在 Android 上为 `notReady`）。 | Android 上不展示：没有可切换的开关。 | 无（iOS 待办） |
| 排除页面 | iOS、Android、HarmonyOS。 | 测试面板的开关。 | 没有展示示例 |
| Web view 池 | 第一个页面打开较慢。 | 下一屏直接取用已准备好的 web view。 | 无：收益是毫秒级，看不出来（没有诚实的示例） |
| HTTPDNS 主机映射 | 没有任何 DNS 认识的名字打不开；被污染的答复会把页面指到 127.0.0.1。 | `api.cyl.test=127.0.0.1` 可以打开，服务器仍看到这个名字。 | `dns`（先后对比） |
| 加载生命周期（进度条、错误页、重试） | 一片白页。 | 加载条与停止按钮；“This page couldn't be loaded”并给出原因。 | `network`、`cleartext` |
| 本地服务本身 | 页面需要互联网。 | 每个展示页面都来自手机上的 `CYLLocalServer`。 | 所有本地示例 |

## 2. Sites: real or ours / 网站：真实的还是自己写的

Verified with `curl` from the development machine on 2026-12-18 and, for the ones used, from the emulator:

**[CN]** 2026-12-18 在开发机上用 `curl` 验证；用到的站点也在模拟器上验证：

| Candidate | curl | Emulator | Decision |
|:---|:---|:---|:---|
| `https://github.com/login` | 200, no redirect | loaded, sign-in form visible with hook ON and OFF | used: `githubLogin` |
| `https://httpbin.org/cookies/set?showcase=1` | 200 after 1 redirect, ends on `/cookies` | loaded, JSON lists `showcase: "1"` | used: `redirectCookie` (third party: can be slow or down) |
| `https://httpbin.org/redirect/3`, `/delay/2`, `/status/503` | 200 / 200 / 503 | not run | not used: the local `/sso/*`, `/slow`, `/status/<n>` show the same offline and per hop |
| `http://neverssl.com/` | 200 | blocked: `net::ERR_CLEARTEXT_NOT_PERMITTED` (the example allows plain http only for its own server) | used: `cleartext`, to show the component's error page |
| `http://example.com/`, `https://example.com/` | 200 / 200 | `https://example.com/` used by the `network` page to say whether the internet is reachable | helper only |
| `https://expired.badssl.com/`, `self-signed`, `wrong.host` | curl refuses the certificate | **the component shows nothing**: the previous page stays and the address bar keeps its loading state (see Findings) | not a demo: platform behaviour, no component feature |
| `https://jsonplaceholder.typicode.com/todos/1` | 200 JSON | not run | not used: no component feature to show |

**[CN]**

| 候选 | curl | 模拟器 | 结论 |
|:---|:---|:---|:---|
| `https://github.com/login` | 200，无重定向 | 已加载，钩子开启与关闭时都能看到登录表单 | 已用：`githubLogin` |
| `https://httpbin.org/cookies/set?showcase=1` | 经 1 次重定向后 200，停在 `/cookies` | 已加载，JSON 列出 `showcase: "1"` | 已用：`redirectCookie`（第三方：可能很慢或不可用） |
| `https://httpbin.org/redirect/3`、`/delay/2`、`/status/503` | 200 / 200 / 503 | 未运行 | 不用：本地的 `/sso/*`、`/slow`、`/status/<n>` 离线、逐跳也能展示同样的效果 |
| `http://neverssl.com/` | 200 | 被拦截：`net::ERR_CLEARTEXT_NOT_PERMITTED`（示例只允许自己的服务器使用明文 http） | 已用：`cleartext`，用来展示组件的错误页 |
| `http://example.com/`、`https://example.com/` | 200 / 200 | `network` 页面用 `https://example.com/` 判断互联网是否可达 | 仅作辅助 |
| `https://expired.badssl.com/`、`self-signed`、`wrong.host` | curl 拒绝该证书 | **组件什么也不显示**：上一页保留，地址栏保持加载状态（见发现） | 不作示例：这是平台行为，不是组件功能 |
| `https://jsonplaceholder.typicode.com/todos/1` | 200 JSON | 未运行 | 不用：没有可展示的组件功能 |

Everything else is our own page in `Example-Shared/web/showcase/` (static HTML, CSS and JS inline, dark mode with CSS variables, bilingual visible text, no external script or style, one identical `withToken` snippet): a request for a sub-file without the token is refused by the server, so nothing is loaded by URL. They use only the routes of the Android server (`/web/`, `/echo`, `/sso/start|hop|final`, `/status/<n>`, `/slow?ms=`, `/cookie`, `/dns`), which the iOS and HarmonyOS example servers also have. The iOS demo opens the pages (section 7); HarmonyOS has no Showcase yet. The node test checks a fixed route list, not a running server.

**[CN]** 其余都是我们自己写的页面，位于 `Example-Shared/web/showcase/`（静态 HTML，CSS 和 JS 内联，用 CSS 变量支持深色模式，可见文字为双语，没有外部脚本或样式，统一使用同一个 `withToken` 代码片段）：不带令牌请求子文件会被服务器拒绝，所以不会通过 URL 加载任何东西。页面只使用 Android 服务器的路由（`/web/`、`/echo`、`/sso/start|hop|final`、`/status/<n>`、`/slow?ms=`、`/cookie`、`/dns`），iOS 与 HarmonyOS 的示例服务器也有这些路由。iOS 演示应用会打开这些页面（第 7 节）；HarmonyOS 还没有 Showcase。node 测试检查的是固定的路由列表，不是运行中的服务器。

## 3. The demos / 示例列表

Data: `showcase` of `Example-Shared/catalog/cyl_webview_scenarios.json` (id, title and promise and caption in en and cn, `site` real or local, `url` with `{port}` and `{token}`, `switches`, `mapping`, `compare`, `compareSwitch`, `platforms`). Validated by `node --test scripts/shared-scenarios.test.js` (bilingual, known switches, a compare mode needs a compareSwitch the demo turns on, a switch must have an API on every listed platform, https for real sites, local pages exist and use only server routes, one identical token snippet, no external script, dark mode).

**[CN]** 数据：`Example-Shared/catalog/cyl_webview_scenarios.json` 的 `showcase`（id，中英文的标题、承诺与说明，`site` 真实或本地，带 `{port}` 和 `{token}` 的 `url`，`switches`，`mapping`，`compare`，`compareSwitch`，`platforms`）。由 `node --test scripts/shared-scenarios.test.js` 校验（双语、开关已知、对比模式需要示例会打开的 compareSwitch、开关在每个列出的平台上都必须有 API、真实站点用 https、本地页面存在且只使用服务器路由、只有一个相同的令牌片段、没有外部脚本、深色模式）。

| Demo | Site | What you see | ON / OFF |
|:---|:---|:---|:---|
| `dns` Where did my request go? | local | Three names; `api.cyl.test` says "reached" and the server echoes the name when the mapping is on, "no answer" when it is off. | **One after the other**: the host mapping is process wide (`CYLWebViewHttpDns` is an `object`), so the banner has a "Turn OFF and reload" button. |
| `ajax` Ajax inspector | local | Five requests (JSON, text, form fields, Chinese text, an HTML form): sent next to received, a tick per row, and the state of the hook on this web view (`CYLJSBridgeConfig.ajaxHook`). | **Side by side**: `CYLExampleCompareActivity` shows two web views at once, hook ON above, OFF below (the hook is the engine's, so per web view). On Android the bodies agree in both halves, but the last line of every row says who sent the request (`sentBy` of the Android server's `/echo`): **the app** with the hook ON, **the web view** with it OFF. |
| `bridge` JSBridge playground | local | Four buttons: call + callback, sync call, event from the app, unknown method; each shows the code and the answer. | none (nothing to switch; in a normal browser the page says "No bridge"). |
| `cookies` Cookie jar | local | `document.cookie` next to the Cookie header the server got; the same page on the other host has an empty jar. | none (Android has one store). |
| `sso` Single sign-on chain | local | The route of three hops with the cookie each sets; "Run it for real" ends on a page with the Cookie header of each hop and three ticks. | none. |
| `network` Slow network and errors | local | A bar that fills during `/slow?ms=4000`, a status fetch, whether the internet is reachable, `/slow` and `/status/503` as pages (loading bar, the component's error page). | none. |
| `githubLogin` Real login page | real | The GitHub sign-in form with the Ajax hook ON, then OFF. Nothing is typed. | **One after the other** with the banner button (the same page: the hook is invisible when it works). The hook is the Browser tab's web view setting (`engine.isAjaxHookEnabled`), not process wide. |
| `redirectCookie` Real redirect with a cookie | real | httpbin sets a cookie on a redirect; the JSON of the next hop lists it. | none. |
| `cleartext` A page that cannot load | real | The component's own error page: reason, address, Retry. | none; Android only (policy of the app). |

**[CN]**

| 示例 | 站点 | 你会看到 | 开 / 关 |
|:---|:---|:---|:---|
| `dns` 我的请求去了哪里？ | 本地 | 三个名字；映射开启时 `api.cyl.test` 显示“reached”且服务器回显该名字，关闭时显示“no answer”。 | **先后对比**：主机映射对整个进程生效（`CYLWebViewHttpDns` 是 `object`），所以横幅上有“Turn OFF and reload”按钮。 |
| `ajax` Ajax 检查器 | 本地 | 五个请求（JSON、文本、表单字段、中文文本、HTML 表单）：发送的内容与收到的内容并排，每行一个勾，以及此 web view 上钩子的状态（`CYLJSBridgeConfig.ajaxHook`）。 | **并排**：`CYLExampleCompareActivity` 同时显示两个 web view，上方钩子开启，下方关闭（钩子属于引擎，所以按 web view 生效）。在 Android 上两半结果一致：钩子是为了在 iOS 上保留请求体。 |
| `bridge` JSBridge 演练场 | 本地 | 四个按钮：call + 回调、同步调用、来自应用的事件、未知方法；每个都显示代码和应答。 | 无（没有可切换的开关；在普通浏览器里页面显示“No bridge”）。 |
| `cookies` Cookie 罐 | 本地 | `document.cookie` 与服务器收到的 Cookie 头并排；另一个主机上的同一页面 Cookie 罐是空的。 | 无（Android 只有一个存储）。 |
| `sso` 单点登录链 | 本地 | 三跳的路线以及每一跳设置的 Cookie；“Run it for real”最后停在一个页面，显示每一跳的 Cookie 头和三个勾。 | 无。 |
| `network` 慢网络与错误 | 本地 | 在 `/slow?ms=4000` 期间逐渐填满的进度条、一个状态 fetch、互联网是否可达、以页面形式打开的 `/slow` 与 `/status/503`（加载条、组件的错误页）。 | 无。 |
| `githubLogin` 真实登录页 | 真实 | Ajax 钩子开启、然后关闭时的 GitHub 登录表单。不输入任何内容。 | 用横幅按钮**先后对比**（同一页面：钩子正常工作时看不见）。钩子是浏览器标签 web view 的设置（`engine.isAjaxHookEnabled`），不是对整个进程生效。 |
| `redirectCookie` 带 Cookie 的真实重定向 | 真实 | httpbin 在重定向时设置 Cookie；下一跳的 JSON 列出它。 | 无。 |
| `cleartext` 无法加载的页面 | 真实 | 组件自己的错误页：原因、地址、重试。 | 无；仅 Android（应用的策略）。 |

## 4. UI (Android) / 界面（Android）

`CYLExampleShowcase.kt` + `CYLExampleShowcaseModel.kt`; the Showcase group is the first group of the Test panel (opened by the Test button; the panel opens at the top).

**[CN]** `CYLExampleShowcase.kt` + `CYLExampleShowcaseModel.kt`；展示组是测试面板的第一组（点测试按钮打开；面板从顶部打开）。
- **Card:** title, "on the phone" or "real site", one-line promise, **Switches used** as read-only CVCM tags (highlighted = on), a line saying how ON and OFF are compared, **Open demo**.
- **Open demo:** starts the app's server for a local demo, sets the demo's switches (every other live switch off, so the state is known), loads the page in the Browser tab and puts the banner under the toolbar. A `sideBySide` demo opens `CYLExampleCompareActivity` instead.
- **Banner:** "What to look at", the caption, **Hide**; a `sequential` demo also shows the state ("HTTPDNS host mapping: ON") and a button that flips the switch and reloads.
- Rules of `docs/instructions/examples.md`: tags are CVCM tags (switch tags, the ON / OFF tag of each half); there is no input field in the Showcase; the pure logic (card list from JSON, URL with `{port}` / `{token}`, banner words, half URL) is in plain Kotlin with JVM tests.

**[CN]**
- **卡片：**标题、“on the phone”或“real site”、一句话承诺、作为只读 CVCM 标签的 **Switches used**（高亮 = 开启）、说明如何对比开启与关闭的一行文字、**Open demo**。
- **Open demo：**为本地示例启动应用的服务器，设置示例的开关（其他所有实时开关都关闭，使状态已知），在浏览器标签中加载页面，并把横幅放在工具栏下方。`sideBySide` 示例则改为打开 `CYLExampleCompareActivity`。
- **横幅：**“What to look at”、说明文字、**Hide**；`sequential` 示例还会显示状态（“HTTPDNS host mapping: ON”）和一个切换开关并重新加载的按钮。
- `docs/instructions/examples.md` 的规则：标签是 CVCM 标签（开关标签、每一半的 ON / OFF 标签）；展示中没有输入框；纯逻辑（由 JSON 生成卡片列表、带 `{port}` / `{token}` 的 URL、横幅文字、每一半的 URL）用纯 Kotlin 编写并有 JVM 测试。

## 5. Evidence / 证据

Run on 2026-12-18 on emulator-5558 (1080x2400, API 37), debug build with the application id suffix `.show`:

**[CN]** 2026-12-18 在 emulator-5558（1080x2400，API 37）上运行，调试构建，应用 id 后缀为 `.show`：
- JVM: `:app:testDebugUnitTest --tests '*Showcase*'` 7 tests, 0 failures; the Test panel tests (`*Panel*`, `*Scenario*`) still pass; `node --test scripts/shared-scenarios.test.js` 16 of 16; `:app:assembleDebug` builds.
- Every demo opened on the emulator and looked at (screenshots, not committed: `C:/w/showcase-*.png`): panel with the cards (02, 05); `dns` ON (03) and OFF after the banner button (04), the iframe "host api.cyl.test:42967" (34); `bridge` with all four answers (06 to 09: call 69 ms, sync 5 ms, event, methodNotFound); `ajax` side by side, both halves five ticks (17); `cookies` after 1, 2, 1 (18, 19); `sso` route and real run with three ticks (20, 21); `network` bar at 4 s, status 503 fetch and as a page with the error page (22 to 25); `githubLogin` ON (11) and OFF (12); `redirectCookie` (15); `cleartext` error page (13). Dark mode (cmd uimode night yes, set back to no): panel, `dns`, `ajax` (30 to 33), readable.
- Real sites loaded from the emulator network: github.com/login, httpbin.org/cookies. Blocked as expected: neverssl.com (cleartext).
- Not verified: a Chinese device language, landscape (the compare activity switches to left / right in code only), `redirectCookie` and `githubLogin` with the hook compared on a second device, the other platforms (the four pages in dark mode: looked at on 2026-12-19, see below).
- 2026-12-19, emulator-5558 (API 37), debug build with id suffix `.s69`, system dark mode (`cmd uimode night yes`): `bridge` (all four answers pressed), `cookies`, `sso` and `network` looked at in dark mode: text, cards, code lines, buttons, links and the ok / warn colours are readable, the banner and the address bar follow the theme. **No change to the pages was needed.** `ajax` in light mode with the `sent by` line (ON: the app, OFF: the web view). Screenshots are not committed (image repository needs the owner's OK).
- 2026-12-19: `:cylwebview:testDebugUnitTest` (includes the 2 new `CYLSslErrorTextTest`) and `:app:testDebugUnitTest` (includes `echoSaysWhoSentTheRequest`) pass, `:app:assembleDebug` builds; `node --test scripts/shared-scenarios.test.js` 16 of 16. Not run: landscape, a Chinese device language, the Showcase on a second device.

**[CN]**
- JVM：`:app:testDebugUnitTest --tests '*Showcase*'` 7 个测试，0 个失败；测试面板的测试（`*Panel*`、`*Scenario*`）仍然通过；`node --test scripts/shared-scenarios.test.js` 16 / 16；`:app:assembleDebug` 构建成功。
- 每个示例都在模拟器上打开并查看过（截图未提交：`C:/w/showcase-*.png`）：带卡片的面板（02、05）；`dns` 开启（03）和点横幅按钮后关闭（04），iframe “host api.cyl.test:42967”（34）；`bridge` 的四个应答（06 到 09：call 69 ms、sync 5 ms、事件、methodNotFound）；`ajax` 并排，两半都是五个勾（17）；`cookies` 在 1、2、1 之后（18、19）；`sso` 路线与真实运行的三个勾（20、21）；`network` 在 4 秒时的进度条、状态 503 的 fetch 以及作为页面的错误页（22 到 25）；`githubLogin` 开启（11）和关闭（12）；`redirectCookie`（15）；`cleartext` 错误页（13）。深色模式（cmd uimode night yes，之后改回 no）：面板、`dns`、`ajax`（30 到 33），可读。
- 从模拟器网络加载的真实站点：github.com/login、httpbin.org/cookies。按预期被拦截：neverssl.com（明文）。
- 未验证：中文设备语言、横屏（对比 Activity 只在代码中切换为左 / 右）、在第二台设备上对比钩子的 `redirectCookie` 与 `githubLogin`、其他平台（四个页面的深色模式：已于 2026-12-19 查看，见下）。
- 2026-12-19，emulator-5558（API 37），调试构建，应用 id 后缀 `.s69`，系统深色模式（`cmd uimode night yes`）：在深色模式下查看了 `bridge`（按过四个按钮）、`cookies`、`sso` 和 `network`：文字、卡片、代码行、按钮、链接以及 ok / warn 颜色都清晰可读，横幅和地址栏跟随主题。**页面无需修改。**浅色模式下的 `ajax` 带有 `sent by` 一行（开启：App，关闭：WebView）。截图未提交（图片仓库需要负责人同意）。
- 2026-12-19：`:cylwebview:testDebugUnitTest`（含 2 个新增的 `CYLSslErrorTextTest`）与 `:app:testDebugUnitTest`（含 `echoSaysWhoSentTheRequest`）通过，`:app:assembleDebug` 构建成功；`node --test scripts/shared-scenarios.test.js` 16 / 16。未运行：横屏、中文设备语言、第二台设备上的展示。

## 6. Findings, open points / 发现与待办

1. **Certificate errors were silent (fixed in the core, 2026-12-19).** The core had no `onReceivedSslError`: the default cancels without `onReceivedError`, so the placeholder and `onPageLoadFailed` never fired and the page stayed blank. `CYLWebViewContainer` now overrides it (the connection stays cancelled) and reports the failed main-frame load with the words of `CYLSslErrorText` (`SSL: the certificate is not trusted`, ...), so the component's error page with Retry shows. Verified on the emulator against a local self-signed https server (`https://10.0.2.2:8443/`): the error page says `SSL: the certificate is not trusted` and the address. Not verified: `expired.badssl.com` (from this emulator the network answers `net::ERR_CONNECTION_RESET` before any certificate), a bad certificate on a link click from a loaded page (the error is matched to the address the container was asked to load or the web view's pending address; `onPageStarted` does not come before an SSL error), and sub-resources (their errors are not reported as a page failure). The Showcase has no certificate demo: a demo needs a bad certificate that every tester can reach.
2. **Ajax inspector on Android: the bodies agree, the sender differs (done on Android, 2026-12-19).** `/echo` of the Android example server now also answers `sentBy`: `web view` when the request has `X-Requested-With` or `Sec-Fetch-*` (the web view adds them), `app` when it has not (the app's own connection of the hook does not). The page shows it on the last line of each row; on the emulator the ON half reads `sent by: the app` and the OFF half `sent by: the web view`. A JVM test pins the route (`echoSaysWhoSentTheRequest`; only `X-Requested-With` is tested, `HttpURLConnection` refuses to send `Sec-*`). iOS answers it too since 2026-12-25, with its own rule (`CYLExampleSentBy`): `web view` when the request has `Sec-Fetch-Mode` or `Priority`, else `app`. To `127.0.0.1` WKWebView sends both; to a mapped name over plain http it sends no `Sec-Fetch-*`, only `Priority`; the app's own connection of the hook sent neither. `Origin` cannot be used: the hook sets it on a cross-origin request. Measured on an iOS 26.5 simulator with POST requests only; iOS 27.2 and a device were not measured. In the side by side demo the ON half reads `the app` for the four fetch / XHR rows and `the web view` for the HTML form, which is a navigation that WebKit sends; the OFF half reads `the web view` for all five. On `api.cyl.test` with the hook off the page reads `the web view` too (two rows were read on the page; all five requests carried `Priority`). With the hook on, the requests of that page to the mapped name failed (no address for the name), so that case has no data. The HarmonyOS server has no `sentBy` yet: the page shows no sender line there.
3. The CVCM tag list draws a black board in dark mode inside a card (the library's default look). Per the examples rules that is fixed in CVCM, not in the example.
4. The address bar shows the token of the local address (as the existing Local server scenarios do).
5. `webViewPool`, `cookieSetHook`, `cookieGetHook`, hook page rules (no demo written) and offline package have no Showcase demo on Android (no visible effect or not on this platform).
6. **iOS: a call of a method that does not exist gets no answer.** `CYLJSBridgeMessageDispatcher` calls only a native caller's callback for it, so the page's callback never runs and the fourth button of `bridge` shows nothing (seen on the simulator, not changed here). The same page on a module or method that exists answers.

**[CN]**
1. **证书错误原先是静默的（2026-12-19 已在核心中修复）。**核心没有 `onReceivedSslError`：默认处理会取消加载但不触发 `onReceivedError`，所以占位页和 `onPageLoadFailed` 都不会触发，页面保持空白。`CYLWebViewContainer` 现在重写了它（连接仍被取消），并用 `CYLSslErrorText` 的文字（`SSL: the certificate is not trusted` 等）报告主框架加载失败，于是显示带“重试”的组件错误页。已在模拟器上用本机自签名 https 服务（`https://10.0.2.2:8443/`）验证：错误页显示 `SSL: the certificate is not trusted` 与地址。未验证：`expired.badssl.com`（本模拟器的网络在任何证书之前就返回 `net::ERR_CONNECTION_RESET`）；在已加载页面上点链接进入坏证书站点（错误按“容器被要求加载的地址或 WebView 待加载地址”匹配，因为 SSL 错误之前不会有 `onPageStarted`）；子资源（其错误不作为页面失败报告）。展示中没有证书示例：示例需要所有测试者都能访问的坏证书站点。
2. **Android 上的 Ajax 检查器：请求体一致，发送者不同（Android 已完成，2026-12-19）。**Android 示例服务的 `/echo` 现在还返回 `sentBy`：请求带有 `X-Requested-With` 或 `Sec-Fetch-*`（WebView 会加）时为 `web view`，没有时（钩子使用的 App 自己的连接不会加）为 `app`。页面在每行最后一行显示它；在模拟器上，开启的上半屏显示 `sent by: the app`，关闭的下半屏显示 `sent by: the web view`。一个 JVM 测试固定了该路由（`echoSaysWhoSentTheRequest`；只测了 `X-Requested-With`，`HttpURLConnection` 不允许发送 `Sec-*`）。iOS 自 2026-12-25 起也返回它，规则不同（`CYLExampleSentBy`）：请求带有 `Sec-Fetch-Mode` 或 `Priority` 时为 `web view`，否则为 `app`。WKWebView 向 `127.0.0.1` 两者都发；向明文 http 的映射域名不发 `Sec-Fetch-*`，只发 `Priority`；钩子所用的 App 自己的连接两者都没有发。不能用 `Origin`：钩子会在跨源请求上设置它。仅在 iOS 26.5 模拟器上用 POST 请求实测；iOS 27.2 与真机未测。并排示例中，开启的一半里四行 fetch / XHR 显示 `the app`，HTML 表单一行显示 `the web view`（它是由 WebKit 发送的导航）；关闭的一半五行都显示 `the web view`。钩子关闭时 `api.cyl.test` 上的页面同样显示 `the web view`（在页面上读了两行；五个请求都带有 `Priority`）。钩子开启时，该页面发往映射域名的请求失败了（域名没有地址），所以这一情形没有数据。HarmonyOS 的服务还没有 `sentBy`：该平台上页面不显示发送者一行。
3. CVCM 标签列表在深色模式下于卡片内绘制出黑色底板（库的默认外观）。按示例规则，这应在 CVCM 中修复，而不是在示例中。
4. 地址栏显示本地地址的令牌（与现有的本地服务场景一致）。
5. `webViewPool`、`cookieSetHook`、`cookieGetHook`、钩子页面规则（尚未编写示例）和离线包在 Android 上没有展示示例（没有可见效果，或不适用于该平台）。
6. **iOS：调用不存在的方法没有应答。**`CYLJSBridgeMessageDispatcher` 此时只调用原生调用方的回调，页面的回调永远不会执行，因此 `bridge` 的第四个按钮不显示任何内容（模拟器上所见，本次未改）。存在的模块与方法正常应答。

## 7. Other platforms / 其他平台

`platforms` of each demo says where the demo makes sense, not where its UI exists.

**[CN]** 每个示例的 `platforms` 表示示例在哪些平台上有意义，而不是其界面存在于哪些平台。

| Platform | Status | What it needs |
|:---|:---|:---|
| Android | **done** | - |
| iOS | Done (2026-12-25), looked at on an iOS 26.5 simulator, no device | The Showcase group, card and banner are in the demo (`CYLExampleShowcaseModel`, `CYLExampleShowcaseViewController`); data and pages are the shared ones. Looked at: `dns` (mapping ON, then OFF), `ajax` (side by side, all five rows), `bridge` (echo, sync call, event; the fourth button shows no answer, finding 6), `cookies` (both hosts), `sso` (the real run), `network` (the 4 s request and the 503 error page), `githubLogin` (hook ON, then OFF, nothing typed), `redirectCookie`. Dark mode (`dns`, the card), a large text size (`dns`, the card) and landscape (`ajax`, the halves are then left and right, the caption still says top and bottom) were each looked at once. On iOS 17.5 the `dns` demo cannot show the mapping, because WebKit sends plain http past the proxy (docs/Local-Server.md); other 17.x and 18.x versions were not measured. / iOS 17.5 上 `dns` 示例无法展示映射，因为 WebKit 发送普通 http 时绕过代理（docs/Local-Server.md）；其他 17.x 与 18.x 版本未测量。 |
| Flutter | TODO | The local server wrapper (docs/Local-Server.md, TODO) first; then the group and banner in the example page, `hostMapping` and `ajaxHook` through the plugin; compare sequential only (one web view at a time in the widget tree). |
| React Native | TODO | Same as Flutter; `ajaxHook` is one setting for the process (`CYLWebViewHost.config`), so compare is sequential, not side by side. |
| HarmonyOS | TODO (re-checked 2026-12-22) | No Showcase group exists on HarmonyOS yet. The local server (task 36) exists, and `ajaxHook` and `hostMapping` are live switches now (platform matrix in docs/Example-Test-Panel.md), so `ajax` and `dns` could run too. Since `1e0265e` (2026-12-23) the HarmonyOS example server needs a token, as Android's: a random one per process plus a Host allow-list; card URLs keep `token={token}`, filled when the card runs (`CYLExampleScenarioLogic.ts`), and the Showcase pages need the token too. HAP built by the Windows session, not run on a device. |
| Mini Program | not possible for local pages | A web-view page cannot be scripted and there is no server; only the real sites can be opened. |

**[CN]**

| 平台 | 状态 | 需要什么 |
|:---|:---|:---|
| Android | **完成** | - |
| iOS | 已完成（2026-12-25），在 iOS 26.5 模拟器上看过，未在真机上运行 | 演示应用中已有展示分组、卡片与横幅（`CYLExampleShowcaseModel`、`CYLExampleShowcaseViewController`）；数据与页面使用共享的那一份。看过：`dns`（映射开启，再关闭）、`ajax`（并排，五行全部）、`bridge`（echo、同步调用、事件；第四个按钮没有应答，见发现 6）、`cookies`（两个主机）、`sso`（真实运行）、`network`（4 秒请求与 503 错误页）、`githubLogin`（钩子开启，再关闭，未输入任何内容）、`redirectCookie`。深色模式（`dns`、卡片）、大字体（`dns`、卡片）与横屏（`ajax`，此时两半为左右排列，说明文字仍写上下）各看过一次。 |
| Flutter | 待办 | 先要有本地服务封装（docs/Local-Server.md，待办）；然后在示例页面中加入展示组与横幅，通过插件提供 `hostMapping` 和 `ajaxHook`；只做先后对比（组件树中一次只有一个 web view）。 |
| React Native | 待办 | 与 Flutter 相同；`ajaxHook` 是整个进程的单一设置（`CYLWebViewHost.config`），所以对比是先后，不是并排。 |
| HarmonyOS | 待办（2026-12-22 复查） | 鸿蒙上还没有展示组。本地服务（任务 36）已存在，`ajaxHook` 与 `hostMapping` 现在是可用开关（见 docs/Example-Test-Panel.md 的平台矩阵），因此 `ajax` 和 `dns` 也可以运行。自 `1e0265e`（2026-12-23）起鸿蒙示例服务与 Android 一样需要令牌：每个进程一个随机令牌，外加 Host 白名单；卡片 URL 保留 `token={token}`，运行卡片时填入（`CYLExampleScenarioLogic.ts`），展示页同样需要令牌。HAP 由 Windows 会话构建，未在设备上运行。 |
| 小程序 | 本地页面做不到 | web-view 页面无法编写脚本，也没有服务器；只能打开真实站点。 |

## 8. Rubric (task 38, 100) / 评分

| Part | Points | Result |
|:---|---:|:---|
| Research table and site choice, each site verified | 15 | 15 |
| Demo pages: our own, bilingual, dark, one token snippet, shared routes only | 20 | 20: all six local pages looked at in light and dark mode (2026-12-19) |
| UI: first group of the panel, card, banner, ON / OFF mode said honestly | 20 | 19: side by side built for one demo, landscape not run |
| Tests and validation (JVM, node) | 15 | 15 |
| Run on the emulator, every demo looked at | 20 | 19: findings 1 and 2 fixed and run (2026-12-19), Chinese language and landscape not run |
| Docs and per-platform table | 10 | 10 |
| **Total** | 100 | **97** (this is the task's own rubric; the PR rubric is in the PR comment) |

**[CN]**

| 部分 | 分值 | 结果 |
|:---|---:|:---|
| 调研表与站点选择，每个站点都已验证 | 15 | 15 |
| 示例页面：自己写的、双语、深色、一个令牌片段、只用共享路由 | 20 | 20：六个本地页面都在浅色和深色模式下查看过（2026-12-19） |
| 界面：面板第一组、卡片、横幅、如实说明开 / 关模式 | 20 | 19：只为一个示例做了并排，未运行横屏 |
| 测试与校验（JVM、node） | 15 | 15 |
| 在模拟器上运行，每个示例都看过 | 20 | 19：发现 1 和 2 已修复并运行（2026-12-19），未运行中文语言与横屏 |
| 文档与各平台表格 | 10 | 10 |
| **合计** | 100 | **97**（这是任务自己的评分表；PR 的评分表在 PR 评论中） |

TODO (`DONE` only at 100): `sentBy` in the HarmonyOS server; the other platforms; a Chinese device language and landscape run; a certificate demo with a bad certificate every tester can reach.

**[CN]** 待办（满 100 分才算 `DONE`）：HarmonyOS 服务的 `sentBy`；其他平台；中文设备语言与横屏运行；一个所有测试者都能访问的坏证书演示。
