# Example redesign: the Test panel / 示例重新设计：右上角“测试”面板

## Task record / 任务记录 (Task 31, 2026-12-17)

**Prompt (verbatim) / 原始提示：**

> 重点关注todo，模仿这个思路设计多种example，要求直观，切换各种方案的按钮需要尽可能完整。重新设计example ，更加直观：比如，单点登录：笔记里的原始失败场景和真实 TLS 登录需要原登录系统；远程下发 bridge 脚本没做。 使用GitHub登陆页面作为测试用例。右上角添加测试按钮，开启关闭不同功能测试页面是否正常运行

**[EN]** Focus on the TODOs. Design several examples in the same spirit; they must be intuitive, and the buttons that switch
between the solutions must be as complete as possible. Redesign the example so it is more intuitive, for example single
sign-on (the original failing scenario of the note and the real TLS login need the original login system; remote
delivery of the bridge script is not done). Use the GitHub login page as the test case. Put a test button at the top
right that switches the features on and off and checks whether the page still works.

### Rubric / 评分标准 (100; below 60 never stop)

| Part | Points | Result |
|:---|---:|:---|
| Switch for every library feature, per platform, with a reason where a platform has none | 25 | 25: 13 switches, every platform served or explained (tested) |
| Real-site scenarios (GitHub login, redirect) with checks that read the page | 20 | 17: page probes run in headless Chromium; the native probe was not run |
| Data shared by all platforms, validated in CI | 15 | 15: `scripts/shared-scenarios.test.js`, 6 tests, in `cross-platform.yml` |
| TODOs of Enhancements mapped to a switch or scenario | 15 | 15 (table below) |
| Platform UI (top-right button, panel) written and run | 25 | 0 on 2026-12-17; written since, see the platform rows below and "Task: the iOS panel" |
| **Total** | 100 | **72** (as scored on 2026-12-17) |

TODO (missing points, `DONE` only at 100): what each platform row below still lists (Windows session: Android, Flutter, React Native, HarmonyOS, Mini Program); the
switches run on a device; the POST scenario (needs a throwaway test account); remote delivery of the bridge script (no library API).

## Task: the iOS panel (item 18 of Merge-Followups, 2026-12-18) / 任务：iOS 面板

**Prompt / 原始提示** (the hand-off prompt below, for iOS; given in English by the coordinating session): "Implement the iOS
Test panel (item 18 of docs/Merge-Followups.md) of the CYLWebViewController example app."
**[CN]** 实现 CYLWebViewController 示例 App 的 iOS 测试面板（docs/Merge-Followups.md 第 18 项）。

| Part / 部分 | Points | Result |
|:---|---:|:---|
| Test button, panel, one CVCM tag per switch, CYLSearch inputs, public API only | 40 | 40 |
| Scenarios run with their `runWith` switches and show each probe | 30 | 30: githubLogin, githubRedirect, localSelfCheck run; githubLoginPost is TODO in the data |
| Every live switch checked for its effect on the simulator | 20 | 8: see "not verified" below |
| Docs, logic test, screenshots in the image repository | 10 | 7: screenshots are local only |
| **Total** | 100 | **85** |

**What it is / 实现** (`CYLWebViewControllerDemo/CYLWebViewControllerDemo/CYLExample*.swift`): the iOS demo has no root
tab bar yet, so its "Browser tab" is the `CYLWebBrowserViewController` page ("Browser with tab bar" / "Browser with
search bar buttons"); the Test button is that page's top-right bar button. The panel is a sheet: a `CYLSearchBarView`
for each of the four live switches with an input, then one tag list (switches, scenarios, last result, hook events).
12 of 13 switches are live; `remoteBridgeScript` is disabled. The demo now links the `CYLWebViewControllerCronet`
product for `cronetTransport`. A scenario puts exactly its `runWith` switches on (as on Android), opens a new page and
runs the probes; before a native probe it deletes that host's cookies, and the probe reads `HTTPCookieStorage` after
`CYLWebViewCookieManager` copied the web view's cookies. A switch tapped on reloads the page (`webViewPool` and
`offlinePackage` hold for the next page made). Launch arguments: `-CYLDemoOpenTabBar <url>` with `-CYLDemoTestPanel YES`,
`-CYLDemoRunScenario <id>`, `-CYLDemoHostMapping host=ip`.

**[CN]** iOS 示例还没有根标签栏，因此它的“浏览器页”即 `CYLWebBrowserViewController` 页面，Test 按钮是该页右上角的导航栏按钮。
面板是一个 sheet：四个带输入的可用开关各有一个 `CYLSearchBarView`，下面是一个标签列表（开关、场景、上次结果、hook 事件）。
13 个开关中 12 个可用，`remoteBridgeScript` 禁用。示例现在链接 `CYLWebViewControllerCronet` 产品。场景恰好开启其 `runWith`
开关（与 Android 相同），打开新页面并执行检查；原生检查前删除该主机的 cookie，并在 `CYLWebViewCookieManager` 复制之后读取
`HTTPCookieStorage`。

**Verified (2026-12-18, own iOS 26.5 iPhone 17 simulator, Xcode 27.2, fresh derived data) / 已验证：** demo build succeeded;
`githubLogin` 8/8 (with `github.com=<its IP>` typed, and again with nothing typed: the proxy then runs with no mapping, as on
Android), `githubRedirect` 3/3 (IP typed); `localSelfCheck` 21/23 with the scenario's switches (nothing typed), C3 and C8 failing because `cookieSetHook` / `cookieGetHook` are not in its `runWith`; after tapping
both on (an earlier build, host mapping off), the reloaded page shows 23 PASS of 23. `cronetTransport`, `webViewPool`, `eventLog` turn on by tap without a
crash. `scripts/ios-scenarios-test.sh` 19/19; `node --test scripts/shared-scenarios.test.js` 6/6; the package tests (`CYLWebViewController-Package`)
162 with 3 skipped and 0 failures, plus 2 in the Objective-C target.
Since 2026-12-25 the case with nothing typed runs with the mapping off and its result says `hostMapping not applied`, as on Android; the Showcase is the first group of the panel, and `-CYLDemoShowcase <id>` opens a demo. / 自 2026-12-25 起，未输入映射时该用例在映射关闭状态下运行，结果中注明 `hostMapping not applied`，与 Android 一致；展示组是面板的第一组，`-CYLDemoShowcase <id>` 打开某个示例。

**Verified by taps (2026-12-25, own iOS 26.5 iPhone 15 simulator, load average 300 to 1000; screenshots and server log kept outside the repository) / 2026-12-25 用点击验证：**

| Item / 项目 | What was done, what was seen / 做了什么，看到什么 |
|:---|:---|
| `cronetTransport` | A hooked POST to a local test server, switch off, on, off: with it on the request headers change (`Accept-Encoding` gains `br`, no `Accept` or `Accept-Language`). / 开关关、开、关各发一次 hook POST：开启时请求头改变。 |
| `webViewPool` | Reopened the browser 3 times with it on: each time the web view on screen existed before the open. 3 times with it off: each time a new one. / 开启时 3 次重开浏览器，屏幕上的 web view 都是打开前已存在的；关闭时 3 次都是新建的。 |
| `eventLog` | A request to a closed port: the panel lists `requestFailed http://127.0.0.1:1/x`. / 请求未监听端口后，面板列出该事件。 |
| `removeCookiesMissingInWebView` | A cookie set by the page, then deleted with the write hook off. Switch off: the app's request still sent it after reloads. Switch on: after a reload it sent no cookie. / 关闭时页面删掉的 cookie 仍随请求发送；开启并重新加载后不再发送。 |
| `offlinePackage` | Typed `cyl-offline://shop.example.com/` in a new browser: the page shows 4 PASS. / 页面显示 4 项 PASS。 |
| Page rules, typed into the fields / 在输入框中键入规则 | `hookIncludedPages` = another origin: `fetch` is not hooked; `hookExcludedPages` = the page's origin: not hooked; `cookieHookExcludedPages` = the page's origin: the page's set and get flags are 0. Off again: hooked, flags 1. / 三个开关都按预期生效，关闭后恢复。 |
| Pull to refresh / 下拉刷新 | A swipe down: the server got a second request and the page's load counter went up. / 服务器收到第二次页面请求。 |
| Retry | On the error page, after starting the server, a tap on Retry loaded the page. / 错误页上点击 Retry 后页面加载成功。 |
| A load WebKit refuses / WebKit 拒绝的加载 | `http://127.0.0.1:9/`, once typed and once opened at launch: a blank page, the field shows `about:blank`, no error page (cause not located). / 输入一次、启动时打开一次：空白页，地址栏显示 `about:blank`，没有错误页（原因未定位）。 Measured before the repair; the browser now shows its error page ([Lifecycle.md](Lifecycle.md), not run again here). / 此为修复前的结果；现在浏览器显示错误页（本处未重新运行）。 |

**TODO (not verified) / 未验证：** the hook on a POST of a real login (`githubLoginPost`); a device; screenshots in the image repository.
The data file's `verified` texts of the two GitHub scenarios still say the native probe was not run.

## Design / 设计

**[EN]** The root tab bar and the Browser tab stay as in `docs/Examples.md`. New: a **Test** button at the top right of
the Browser tab (title and icon from `topRightButton` of the data file). It opens one panel with two parts:

1. **Switches**: one CVCM tag per switch (default Liquid Glass look, a selected tag is on). A switch that has an input
   (for example `host=ip` of the host mapping, or an origin rule) takes it in a `CYLSearchBarView`; there is no platform
   text field. A switch the platform cannot serve is shown disabled with its `notReady` reason, never hidden.
2. **Scenarios**: a list of pages to run. A scenario names the switches it runs with (`runWith`), loads its URL in the
   Browser tab with exactly those switches on, then runs its probes and shows pass / fail per probe. Turning a switch
   off and running again shows which probe breaks, which is the point of the example.

**[CN]** 根标签栏与浏览器标签页保持 `docs/Examples.md` 的设计。新增：浏览器标签页右上角的“测试”按钮（标题与图标取自数据文件的
`topRightButton`），打开一个面板：

1. **开关**：每个开关一个 CVCM 标签（默认 Liquid Glass 样式，选中即开启）。带输入的开关（如 HTTPDNS 的 `host=ip`、来源规则）
   用 `CYLSearchBarView` 输入，不用平台文本框。平台不支持的开关显示为不可用并给出 `notReady` 原因，不隐藏。
2. **场景**：要运行的页面列表。场景声明 `runWith` 开关，在浏览器标签页以这些开关加载其 URL，然后执行探针并逐项显示通过 / 失败。
   关掉一个开关再运行，就能看到哪项探针失败，这就是示例的意义。

### Data / 数据

`Example-Shared/catalog/cyl_webview_scenarios.json` (one file for all platforms, validated by
`node --test scripts/shared-scenarios.test.js`):

| Key | Meaning |
|:---|:---|
| `topRightButton` | title, icon and action of the Test button |
| `toggles` | 13 switches; each has `api` (per platform) and `notReady` (per platform); a `status: "todo"` switch has a `todo` text and no `api` |
| `scenarios` | `url`, `runWith`, `probes` (page probes: JavaScript expression, operator, expected value; native probes), `todoRef`, `verified` |
| operators | `equals`, `contains`, `greaterThan`, `containsAll` |

Switches: `ajaxHook`, `hookIncludedPages`, `hookExcludedPages`, `cookieSetHook`, `cookieGetHook`,
`cookieHookExcludedPages`, `removeCookiesMissingInWebView`, `hostMapping`, `cronetTransport`, `offlinePackage`,
`webViewPool`, `eventLog`, `remoteBridgeScript` (TODO).

Scenarios: `githubLogin` (`https://github.com/login`), `githubRedirect` (`https://github.com/settings/profile`, redirects
to the login with `return_to`), `githubLoginPost` (TODO), `localSelfCheck` (the 23 cases of `web/checks.html`).

**[EN]** DNS pollution cases and plain on / off checks for the Enhancements scenarios: [Example-DNS-Pollution.md](Example-DNS-Pollution.md). **[CN]** DNS 污染用例与 Enhancements 场景的“开 / 关”检查见该文档。

### Why GitHub / 为什么用 GitHub

**[EN]** It is a real TLS login with a form post, a CSRF token, HttpOnly and Secure cookies and a redirect chain: the
original failing scenario of the single-sign-on notes, without needing the original login system. Verified on 2026-12-17
in headless Chromium: `/login` returns 200, the form posts to `/session`, `login` and `password` fields and an
`authenticity_token` of 88 characters exist, `document.cookie` shows only `_octo` while the cookie store also holds
`_gh_sess`, `logged_in` (HttpOnly). `/settings/profile` answers 302 to `/login?return_to=…`. The assets host was blocked by
the proxy of this session, so only the page probes ran, not the styling.

**[CN]** GitHub 登录页是真实的 TLS 登录：表单 POST、CSRF 令牌、HttpOnly / Secure Cookie、重定向链，正好重现单点登录笔记中的原始
失败场景，而不需要原登录系统。2026-12-17 已在无头 Chromium 验证（见上）；样式资源域名被本会话代理拦截，只跑了页面探针。

## Local server group (task 33, 2026-12-18) / 本地服务场景组

**[EN]** New top-level key `localServerScenarios` in the shared file (other platforms read only `toggles` and `scenarios` and ignore it): `id`, `title`, `path` (against `http://127.0.0.1:{port}`) or `url` with `{port}`, `switches` (id to true / false; the true ones run), optional `mapping` (host to IP), optional `expectLoadFail` (a failed load is the pass), `situation` / `expect` / `proves` (en and cn), page `probes` (same operators). Android and HarmonyOS (task 36) read it and list the group **Local server** after the scenarios; the others: iOS TODO (Mac), Flutter, React Native, Mini Program impossible (no listening sockets). See [Local-Server.md](Local-Server.md). Android state: done, 8 of 8 scenarios run on the emulator.
**[CN]** 共用文件新增顶层键 `localServerScenarios`（其他平台只读 `toggles` 与 `scenarios`，忽略它）：`id`、`title`、`path`（相对 `http://127.0.0.1:{port}`）或带 `{port}` 的 `url`、`switches`（id 对应 true / false，true 的运行时开启）、可选 `mapping`（域名到 IP）、可选 `expectLoadFail`（加载失败即通过）、`situation` / `expect` / `proves`（中英文）、页面 `probes`（运算符相同）。Android 与鸿蒙（任务 36）已读取并在场景之后列出“Local server”组；其他平台：iOS 待办（Mac），Flutter、React Native 待办，小程序无法实现（不能监听 socket）。见 [Local-Server.md](Local-Server.md)。Android：已完成，8 个场景均在模拟器上运行。
**[EN]** New top-level key `localServerScenarios` in the shared file (other platforms read only `toggles` and `scenarios` and ignore it): `id`, `title`, `path` (against `http://127.0.0.1:{port}`, the panel appends `?token={token}`) or `url` with `{port}` and `token={token}`, `switches` (id to true / false; the true ones run), optional `mapping` (host to IP), optional `expectLoadFail` (a failed load is the pass), `situation` / `expect` / `proves` (en and cn), page `probes` (same operators). Android reads it and lists the group **Local server** after the scenarios; the others: iOS TODO (Mac), Flutter, React Native, HarmonyOS TODO, Mini Program impossible (no listening sockets). See [Local-Server.md](Local-Server.md). Android state: done, 8 of 8 scenarios run on the emulator.
**[CN]** 共用文件新增顶层键 `localServerScenarios`（其他平台只读 `toggles` 与 `scenarios`，忽略它）：`id`、`title`、`path`（相对 `http://127.0.0.1:{port}`，面板会追加 `?token={token}`）或带 `{port}` 与 `token={token}` 的 `url`、`switches`（id 对应 true / false，true 的运行时开启）、可选 `mapping`（域名到 IP）、可选 `expectLoadFail`（加载失败即通过）、`situation` / `expect` / `proves`（中英文）、页面 `probes`（运算符相同）。Android 已读取并在场景之后列出“Local server”组；其他平台：iOS 待办（Mac），Flutter、React Native、HarmonyOS 待办，小程序无法实现（不能监听 socket）。见 [Local-Server.md](Local-Server.md)。Android：已完成，8 个场景均在模拟器上运行。

## Enhancements TODO → switch or scenario / 待办对应关系

| Open TODO | Served by | State |
|:---|:---|:---|
| Single sign-on: original failure scenario, real TLS login (TODO 4) | `githubLogin`, `githubRedirect` with `ajaxHook`, `cookieSetHook`, `cookieGetHook`, `hostMapping` | scenarios written; native probe and device run TODO |
| Real login POST | `githubLoginPost` | TODO: throwaway account typed into a CYLSearch field, never stored or committed |
| Remote delivery of the bridge script | switch `remoteBridgeScript` | TODO: no library API yet; shown as a disabled tag with the reason |
| HTTPDNS / host mapping | `hostMapping`, `cronetTransport` | switches only; device run TODO |
| Offline package, view pool | `offlinePackage`, `webViewPool` | switches only; device run TODO |

## Per-platform plan and hand-off / 各平台计划与转交

No session for this repository exists on the Mac or Windows machine (checked with `ListAgents` and `list_sessions`), so
these are TODO rows, not sent messages. iOS belongs to the Mac session, the other platforms to the Windows session;
only compile checks are kept, the integrator runs the rest.

| Platform | TODO | Owner |
|:---|:---|:---|
| iOS (`CYLWebViewControllerDemo`) | DONE (2026-12-18), see "Task: the iOS panel" above / 已完成 | Mac session |
| Android (`Example-Android/app`) | same panel; switches map to `CYLJSBridgeEngine.isAjaxHookEnabled`, `CYLWebViewHttpDns.enable/disable`, `CYLWebViewContainer.usesWebViewPool` | **partial (2026-12-18)**: written and built; unit tests 3/3; on the emulator the panel opens from the top-right Test item and `githubLogin` passed 8/8. Live: `ajaxHook`, `hostMapping`, `webViewPool` (next Browser view); the other ten disabled with the file's reason. Not run: the other scenarios, the off-switch comparison, a typed `host=ip`, the pool switch. Evidence in [Examples.md](Examples.md), "Android Test panel". [CN] 部分完成：已编写并构建，单元测试 3/3，模拟器上 `githubLogin` 8/8 通过；其余场景、关闭开关对照、`host=ip`、复用池开关未运行。 |
| Flutter, React Native | same panel on the host APIs named in `api` | Windows session; Flutter v2: aligned with Android (PR #61) on 2026-12-18 |
| HarmonyOS, Mini Program | same panel; unserved switches show their `notReady` reason | Windows session |

Hand-off prompt (copy as is) / 转交提示：
"Implement the Test panel of docs/Example-Test-Panel.md on your platform: read
Example-Shared/catalog/cyl_webview_scenarios.json, a top-right Test button, one CVCM tag per switch, CYLSearch for
inputs, run a scenario with its runWith switches and show each probe. Public API only; compile check only; record
evidence in docs/Examples.md."

## A card that could not start / 未能启动的卡片

**[EN]** Android, HarmonyOS, Flutter and React Native (2026-12-25): such a card keeps no older status, and the end line of `Run all automated` counts only the scenarios that ran, followed by one line for each card that did not, with its title and the reason (`Not run: …`; Android takes the text from its string resources).  
**[CN]** Android、HarmonyOS、Flutter 与 React Native（2026-12-25）：此类卡片不保留旧状态；`Run all automated` 的结束行只计实际运行的场景，之后为每张未运行的卡片给出一行标题与原因（`Not run: …`；Android 的文字来自字符串资源）。

## Mini Program status / 小程序状态

**[EN]** partial (compile and node tests only, DevTools not run): the Test tag and panel are written (`pages/test`); 13 of 13 switches are disabled with the `notReady.miniProgram` reason (a web-view cannot be scripted; no library API); scenarios open their url; probes are shown as unavailable with the reason, not evaluated. Evidence: 92 node tests pass, details in `docs/Examples.md`.
**[CN]** 部分完成（仅编译与 node 测试，未运行开发者工具）：已写 Test 标签与面板（`pages/test`）；13 个开关全部以 `notReady.miniProgram` 原因显示为不可用（web-view 无法被脚本控制，库无对应 API）；场景打开其 url；探针显示为“不可用”并给出原因，未求值。证据：92 个 node 测试通过，详见 `docs/Examples.md`。
## Platform status / 平台状态

| Platform | State | Evidence |
|:---|:---|:---|
| HarmonyOS | partial (2026-12-18) | Test button, 13 disabled switches with `notReady`, scenarios with page and cookie probes: `hvigorw assembleHap` (JDK 17, entry default and emulator HAP) BUILD SUCCESSFUL on 2026-12-19; the panel with these switches was run on the emulator (see "Update 2026-12-19" below); the Local server group also ran on the emulator (task 36, section below). [EN] Three switches are live (2026-12-19): `ajaxHook` (PR #59: compiled and run on the emulator), `hostMapping` and `webViewPool` (PR #70: compiled; `hostMapping` run on the emulator); every other switch is disabled with its `notReady` reason (`eventLog` too: the library has the hook, the example has no event tags). [CN] 三个开关可用（2026-12-19）：`ajaxHook`（PR #59：已编译并在模拟器上运行）、`hostMapping` 与 `webViewPool`（PR #70：已编译；`hostMapping` 已在模拟器运行）；其余开关均禁用并显示 `notReady` 原因（`eventLog` 也是：库有该钩子，示例还没有事件标签）。 See [Examples.md](Examples.md), "HarmonyOS: Test panel". **Panel v2: aligned with Android (PR #61) on 2026-12-18** (wording and rules of the Android panel, see "Panel v2: HarmonyOS" below / 措辞与规则与 Android 面板一致，见下文). |
## Platform matrix of the switches (2026-12-25) / 各平台开关矩阵

[EN] Generated from `Example-Shared/catalog/cyl_webview_scenarios.json` (`notReady` per platform, 2026-12-25; the two page-rule switches are live on Android and HarmonyOS since that day): **live** = the switch works on that platform, **n/a** = it cannot exist there (the reason is in the file), **TODO** = not written yet; a disabled switch is shown with its reason, never hidden and never faked. Cards with a native probe (`githubLogin`, `githubRedirect`) read the app's cookie store on iOS and Android. Flutter skips that probe and shows "native probe, not read here"; React Native shows "skipped: React Native cannot read the cookie store"; the card still runs its page probes. The Local server group needs the platform's local server. Android and HarmonyOS have one. iOS has one too (`CYLLocalServerKit`), and its panel lists both groups. Flutter and React Native have none (TODO in docs/Local-Server-CrossPlatform.md): those cards are "Not available here" on Flutter and "Not run" on React Native, with the reason.
[CN] 由 `Example-Shared/catalog/cyl_webview_scenarios.json`（各平台 `notReady`，2026-12-25；两个页面规则开关自当日起在 Android 与鸿蒙可用）生成：**live** = 该平台开关可用，**n/a** = 该平台不可能有（原因见文件），**TODO** = 尚未编写；不可用的开关显示原因，不隐藏也不伪造。带原生检查的卡片（`githubLogin`、`githubRedirect`）在 iOS 与 Android 读取应用的 cookie 存储。Flutter 跳过该检查并显示 “native probe, not read here”，React Native 显示 “skipped: React Native cannot read the cookie store”，卡片仍运行页面检查。本地服务组需要该平台的本地服务。Android 与鸿蒙有。iOS 也有（`CYLLocalServerKit`），其面板列出这两组。Flutter 与 React Native 没有（见 docs/Local-Server-CrossPlatform.md 的 TODO）：这些卡片在 Flutter 上显示 “Not available here”，在 React Native 上显示 “Not run”，并给出原因。

| Switch | iOS | Android | Flutter | React Native | HarmonyOS | Mini Program |
|:---|:---:|:---:|:---:|:---:|:---:|:---:|
| `ajaxHook` | live | live | live | live | live | n/a |
| `hookIncludedPages` | live | live | TODO | TODO | live | n/a |
| `hookExcludedPages` | live | live | TODO | TODO | live | n/a |
| `cookieSetHook` | live | n/a | TODO | TODO | n/a | n/a |
| `cookieGetHook` | live | n/a | TODO | TODO | n/a | n/a |
| `cookieHookExcludedPages` | live | n/a | TODO | TODO | n/a | n/a |
| `removeCookiesMissingInWebView` | live | n/a | TODO | TODO | n/a | n/a |
| `hostMapping` | live | live | live | live | live | n/a |
| `cronetTransport` | live | TODO | TODO | TODO | TODO | n/a |
| `offlinePackage` | live | n/a | n/a | n/a | n/a | n/a |
| `webViewPool` | live | live | live | live | live | n/a |
| `eventLog` | live | TODO | TODO | TODO | TODO | n/a |
| `remoteBridgeScript` | TODO | TODO | TODO | TODO | TODO | TODO |

## Run rules tested (2026-12-23) / 运行规则的测试

**[EN]** Android (commit `10517ec`, Windows session): the queue, restore, load timeout, stale-event and probe-deadline rules of the panel are in `CYLExamplePanelRunner.kt` and tested on the JVM (`CYLExamplePanelRunnerTest`); the panel's own words are string resources (`values`, `values-zh`); Compare restores the declared switch value, not `on`; the verdict and status wording stays English; `CYLExampleTestPanel.kt` is split into three files since commit `61e544c` (no behaviour change). React Native (commit `8f4492d`): `cylTestPanelRunFlow.test.mjs` renders the panel with react-test-renderer under `node --test` (a loader transpiles the TSX and stubs the native modules) and runs Run, Compare, the 30 s cut and Run all; Compare restores the declared switch value. Flutter (Mac, 2026-12-23): plugin 21 tests and example 20 tests pass, `flutter analyze` clean. None of this was run on a phone or emulator.
**[CN]** Android（提交 `10517ec`，Windows 会话）：面板的队列、恢复、加载超时、过期事件与探针期限规则放进 `CYLExamplePanelRunner.kt`，并在 JVM 上测试（`CYLExamplePanelRunnerTest`）；面板文字改为字符串资源（`values`、`values-zh`）；Compare 恢复声明的开关值而不是 `on`；结论与状态文字仍为英文；`CYLExampleTestPanel.kt` 自提交 `61e544c` 起拆成三个文件（行为不变）。React Native（提交 `8f4492d`）：`cylTestPanelRunFlow.test.mjs` 在 `node --test` 下用 react-test-renderer 渲染面板（加载器转译 TSX 并替换原生模块），运行 Run、Compare、30 秒截断与 Run all；Compare 恢复声明的开关值。Flutter（Mac，2026-12-23）：插件 21 项、示例 20 项测试通过，`flutter analyze` 无问题。以上均未在手机或模拟器上运行。

## Status: React Native (2026-12-18) / 状态：React Native

| Platform | State | Evidence |
|:---|:---|:---|
| React Native (`CrossPlatform/react-native-cylwebview/example`) | aligned with Android (PR #61) on 2026-12-18 (see "React Native: aligned with Android" below); partial: Test button, panel and scenario runner written; 3 of 13 switches live (`ajaxHook`, `webViewPool`, `hostMapping`), 10 disabled with their reason; native probes skipped | Node tests of the pure logic and the shared data ran; `tsc`, Gradle and an emulator run did not (docs/Examples.md, "Test panel, React Native") |

**[CN]** React Native：部分完成。测试按钮、面板与场景运行器已编写；13 个开关中 3 个可用（`ajaxHook`、`webViewPool`、`hostMapping`），10 个禁用并显示原因；原生探针跳过。证据：纯逻辑与共享数据的 Node 测试已运行；`tsc`、Gradle 与模拟器运行未做。
### React Native: Panel v2 / 面板 v2

**[EN]** React Native, Panel v2 (branch `feat/panel-v2-rn`, base `feat/example-test-panel-rn`): **partial, written and statically checked, not run on an emulator or device**. The panel shows 18 cards (4 `scenarios` plus 14 `dnsPollutionCases`; the file has no `localServerScenarios` key yet, a card is built for each entry once it does): 8 automatic (Not run / Passed / Failed), 4 manual (checklist, I saw it / I did not), 3 Not ported, 3 Not available here (`localSelfCheck`, `dnsFailoverNextIp`, `dnsBurst`: needs the local web server, TODO for this platform). Points: 1 cards with chips and the strip (Passed / Failed / Not run, Run all automated, 30 s per scenario) done; 2 detail view (what happens / what you should see / what it proves, the case's switches as live on / off tags, the host mapping in a CYLSearch field prefilled from `mapping`) done; 3 Compare ON vs OFF done (ON as declared, then the key switch off: `ajaxHook` for scenarios, `hostMapping` for DNS cases; two columns with a check or a cross per probe; the verdict line, for example "ON 3/3, OFF 1/3: the switch matters (changed: form, fields)" or "same result: this switch does not matter here"; a switch RN cannot serve disables the half and the button names it); 4 manual checklist and Not ported text done; 5 done. The DNS cases have no probes in the data file, so `cylDnsProbes` derives them (opens: page loaded and host name kept; blocked: page did not load). Android's v2 branch did not exist when this was written, so the wording follows the task spec. Logic: `example/src/cylPanelV2Logic.ts` (no imports). Ran: `node --test --experimental-strip-types example/src/__tests__/cylPanelV2Logic.test.mjs` (6 tests, pass), the v1 test (3, pass), `tsc --strict` on `cylPanelV2Logic.ts` (clean), and `tsc --strict` on `CYLExampleTestPanel.tsx` against the real sources of CollectionViewClassifyMenu (`C:/w/cm-05ba`), CYLSearchViewController (`C:/w/csrn`) and this package (clean; those checkouts are not the pinned commits of `package.json`). Not run: Metro, Gradle, an emulator, so no screenshots; with the DNS cases, the verdict of "page did not open" relies on the load state `failed` for connection errors and certificate errors, unverified.

**[CN]** React Native 面板 v2（分支 `feat/panel-v2-rn`，基于 `feat/example-test-panel-rn`）：**部分完成，已编写并静态检查，未在模拟器或设备上运行**。面板显示 18 张卡片（4 个 `scenarios` 加 14 个 `dnsPollutionCases`；数据文件还没有 `localServerScenarios` 键，有了之后每项各生成一张卡片）：8 个自动（未运行 / 通过 / 失败）、4 个手动（检查清单，I saw it / I did not）、3 个未移植、3 个本平台不可用（`localSelfCheck`、`dnsFailoverNextIp`、`dnsBurst`：需要本地 Web 服务器，本平台待办）。五点：1 卡片、状态标签与顶部统计条（通过 / 失败 / 未运行、Run all automated、每个场景 30 秒）已完成；2 详情页（发生了什么 / 应该看到什么 / 证明了什么、用例的开关以可操作的开 / 关标签显示、CYLSearch 输入框中的主机映射由 `mapping` 预填）已完成；3 Compare ON vs OFF 已完成（先按声明开启，再关掉关键开关：场景用 `ajaxHook`、DNS 用例用 `hostMapping`；两列并排每个探针一个对勾或叉；一行结论，如 "ON 3/3, OFF 1/3: the switch matters (changed: form, fields)" 或 "same result: this switch does not matter here"；RN 不能提供的开关会禁用对应的一半，按钮会说明是哪一半）；4 手动检查清单与未移植文字已完成；5 已完成。DNS 用例在数据文件中没有探针，由 `cylDnsProbes` 推导（应能打开：页面加载完成且主机名不变；应被拦截：页面没有加载）。写作时 Android 的 v2 分支尚不存在，措辞按任务说明。逻辑：`example/src/cylPanelV2Logic.ts`（无任何 import）。已运行：`node --test --experimental-strip-types example/src/__tests__/cylPanelV2Logic.test.mjs`（6 个测试，通过）、v1 测试（3 个，通过）、对 `cylPanelV2Logic.ts` 的 `tsc --strict`（无错误）、以及对 `CYLExampleTestPanel.tsx` 用 CollectionViewClassifyMenu（`C:/w/cm-05ba`）、CYLSearchViewController（`C:/w/csrn`）与本包真实源码做的 `tsc --strict`（无错误；这些检出不是 `package.json` 固定的提交）。未运行：Metro、Gradle、模拟器，因此没有截图；DNS 用例中"页面未打开"的判定依赖连接错误与证书错误时加载状态为 `failed`，尚未验证。

**[EN]** Update 2026-12-25: the local server cards of the Flutter and React Native examples run on Android (not looked at here).
**[CN]** 2026-12-25 更新：Flutter 与 React Native 示例的本地服务器卡片可在 Android 上运行（此处未实际查看）。

## Flutter status / Flutter 状态 (2026-12-18, branch `feat/example-test-panel-flutter`)

**[EN]** State: **partial** (written, compiled, not run on a device). The Browser tab has a **Test** button at the top right
(title from `topRightButton`); it opens `CYLExampleTestPanel` (`example/lib/cyl_example_test_panel.dart`): the host mapping
input in a `CYLSearchBarView`, then one tag list with the 13 switches, the scenarios and the result of the last run (a
tag per probe, passed or failed). The data is read at runtime from `catalog/cyl_webview_scenarios.json` through the same
channel as the catalog. Live: `ajaxHook` (`CYLWebView.enableAjaxHook`, a creation parameter, so a change makes a new view),
`webViewPool` (`CYLWebView.useWebViewPool`, same), `hostMapping` (`CYLWebViewHttpDns.enable(hostMappings)` / `disable()`,
input `host=ip`). Disabled with the reason of the data file (never hidden): `hookIncludedPages`, `hookExcludedPages`,
`cookieSetHook`, `cookieGetHook`, `cookieHookExcludedPages`, `removeCookiesMissingInWebView`, `cronetTransport`,
`offlinePackage`, `eventLog`, `remoteBridgeScript`; the scenario `githubLoginPost` is disabled (TODO). A scenario with a
switch Flutter cannot serve lists it as `not applied`. Native probes (`appStoreHasSession`) are shown `skipped`: the Flutter
wrapper has no cookie store call. New in the plugin (the core owns missing capabilities): `CYLWebViewController.evaluateJavascript`
(Dart) over `WebView.evaluateJavascript` (Kotlin, method `evaluateJavascript` of `CYLFlutterWebView`). The data file now names
the Flutter API of `hostMapping` (it existed since PR 36). The Browser tab starts with the pool on (as before) and the Ajax hook
off, so those two tags show that state, not the `default` of the data file.
Evidence: see `docs/Examples.md`, section "Flutter: Test panel (2026-12-18)".

**[EN]** **Aligned with Android (PR #61) on 2026-12-18.** The first Flutter v2 was written from the brief alone; the logic and the panel now use Android's strings and rules (`CYLExamplePanelModel.kt`). Same as Android: status wording and the `✓ Passed` / `✗ Failed` tag titles; the summary strip `Passed N   Failed N   Not run N` (Manual and Not ported are not counted); group headings; the first row `Page loads` (`Page did not load: expected` with `expectLoadFail`, so a DNS case without probes has a verdict, and `cylDnsPageOpens` is gone); `ON a/b, OFF c/d: the switch matters (changed: ...)` / `Same result (ON a/b, OFF c/d): this switch does not matter here` (at most 4 names, then `...`); `a/b checks passed[, failed: ...]`; `compareSwitch` (file field, else `hostMapping` with a mapping, else `ajaxHook`); `about:blank` before each run; one second after the load for scripts (300 ms without probes); 30 s per load; Run all (automated, no `<real IP>`, 30 s each, `Running i of n: title`, `Run all finished: n scenarios run`); the refusal `Type the real IP in the field first (replace <real IP>)`; the manual checklist (Do / You should see, `I saw it` / `I did not`); `Not ported: there is nothing to run on this platform.`; `Cannot run yet: ...`; `Checked by the JVM test X, not on the phone: nothing to run here.`; `Switches it uses`, `None: this scenario needs no switch.`, `Compare turns off: ...`; host mappings are comma separated `host=ip` (malformed: `type host=ip pairs, separated by commas`); the English or Chinese pick with a fallback when blank. Flutter only (platform reasons, Android's sentence shape): status `Not available here` and `Cannot run yet: needs the local web server, TODO for this platform` for the local server cases; native probes (`appStoreHasSession`) are shown as skipped and not counted; the switch tags show the declared state with a tick (`on = ticked`), and `Not available on Flutter: ...` lists the switches the platform cannot serve; the Browser view is made again when `ajaxHook` or `webViewPool` changes. Android behaviours reported, not copied: DNS case B (page opens, because the library falls back to the system DNS) is a wording problem of the case for the owner; `localSelfCheck` has no probes, so Flutter shows `Page loads` only (it needs `offlinePackage`, unavailable here). Not run: the app on an emulator.

**[CN]** 状态：**部分完成**（已编写、已编译，未在设备上运行）。Browser 页右上角有 **Test** 按钮（标题取自 `topRightButton`），
打开 `CYLExampleTestPanel`（`example/lib/cyl_example_test_panel.dart`）：域名映射输入框（`CYLSearchBarView`），其下一个标签列表，
含 13 个开关、场景与最近一次运行的结果（每个探针一个标签，通过或失败）。数据在运行时经与目录相同的通道从
`catalog/cyl_webview_scenarios.json` 读取。可用：`ajaxHook`（`CYLWebView.enableAjaxHook`，创建参数，变化会生成新视图）、
`webViewPool`（`CYLWebView.useWebViewPool`，同上）、`hostMapping`（`CYLWebViewHttpDns.enable(hostMappings)` / `disable()`，输入
`host=ip`）。其余开关按数据文件给出原因显示为不可用（不隐藏）；场景 `githubLoginPost` 不可用（TODO）。场景中 Flutter 无法提供的
开关列为 `not applied`。原生探针（`appStoreHasSession`）显示 `skipped`：Flutter 封装没有读取 Cookie 存储的调用。插件新增（缺失的能力放进核心）：
`CYLWebViewController.evaluateJavascript`（Dart），对应 Kotlin 侧 `CYLFlutterWebView` 的 `evaluateJavascript` 方法
（`WebView.evaluateJavascript`）。数据文件现在写明 `hostMapping` 的 Flutter API（PR 36 起即存在）。Browser 页启动时复用池开启（与此前一致）、
Ajax hook 关闭，因此这两个标签显示的是该状态，而非数据文件的 `default`。
证据：见 `docs/Examples.md`「Flutter: Test panel (2026-12-18)」。

## Panel v2: HarmonyOS / Panel v2：鸿蒙

**[EN]** Branch `feat/panel-v2-harmony` (base `feat/example-test-panel-harmony`). **Aligned with Android (PR #61) on 2026-12-18**: every sentence, status name and verdict rule of the Android panel (`CYLExamplePanelModel.kt`) is now the HarmonyOS one; where HarmonyOS cannot do something the platform's reason text is kept in Android's sentence shape ('Cannot run yet: <reason>', 'Not available on HarmonyOS: <switches>'). The pure logic is `entry/src/main/ets/example/CYLExampleScenarioLogic.ts`, tested by `entry/test/CYLExampleScenarioLogic.test.mjs` (12 tests, with the same expected sentences as `CYLExamplePanelTest.kt`).

| Point | HarmonyOS |
|:---|:---|
| 1 Cards | one card per `scenarios`, `localServerScenarios` and `dnsPollutionCases` entry in Android's order and with Android's section titles ('Real pages (n)', 'Local server (the app's own web server, offline) (n)', 'DNS pollution cases (n)'): title (cn on a Chinese device, else en), the first sentence of the situation (`why` for a scenario), tag Not run / ✓ Passed / ✗ Failed / Manual / Not ported; a TODO card and a card covered by another test stay Not run, as on Android. The one label Android does not have is **Not available here**: DNS cases that need the unserved `hostMapping` ON and the cases that need the local web server ('needs the local web server, TODO for this platform'), with 'Cannot run yet: <reason>' in the detail. |
| 2 Detail | What happens / What you should see / What it proves (a block only when it has text); 'Switches it uses (on = highlighted)', 'None: every switch is off for this scenario.', 'Not available on HarmonyOS: <switches>', 'Compare turns off: <switch>'; the CYLSearch field ('Host mapping (host=ip)' or 'IP for the URL') prefilled from `mapping`, else `<real IP>`; a run with `<real IP>` still in the field is refused: 'Type the real IP in the field first (replace <real IP>)'. |
| 3 Compare ON vs OFF | shown for a case with a compare switch (`compareSwitch`, else `hostMapping` for a case with its own mapping, else `ajaxHook`). **Disabled on HarmonyOS, also with live switches**: the compare run (switch the key tag, run twice, compare) is not written for HarmonyOS yet; the line below says 'this platform cannot flip this switch (the compare run is not written for HarmonyOS yet: switch the tag by hand and press Run twice)'. Seen on the emulator on 2026-12-19. The wording is Android's and tested: 'ON 4/4, OFF 2/4: the switch matters (changed: form, fields)', 'Same result (ON 4/4, OFF 4/4): this switch does not matter here', 'Page did not load: expected', 'Page loaded, but this scenario expects it not to load', '3/3 checks passed', '0/2 checks passed, failed: page loads, host'. |
| 4 Manual / not ported | manual: Do / You should see as a checklist (one ☐ line per sentence), 'What it proves', buttons 'I saw it' / 'I did not' (plus this example's 'Open the page'); not ported: 'Not ported: there is nothing to run on this platform.', no buttons; covered by another test: 'Checked by the JVM test <name>, not on the phone: nothing to run here.' |
| 5 Run | every run loads `about:blank` first (3 s fallback if its end is not reported), then the address; the first row is always 'Page loads' (or 'Page did not load: expected' with `expectLoadFail`), so a case without probes has a verdict; 30 s per case ('did not finish loading in 30 s'). Summary strip 'Passed n   Failed n   Not run n' and 'Run all automated': not manual, not ported, no TODO, not covered, no real IP; 'Running 2 of 5: <title>', 'Run all finished: 5 scenarios run'. |

**[CN]** 分支 `feat/panel-v2-harmony`（基于 `feat/example-test-panel-harmony`）。**2026-12-18 已与 Android（PR #61）对齐**：Android 面板（`CYLExamplePanelModel.kt`）的每个句子、状态名与结论规则现在都是鸿蒙的；鸿蒙做不到的地方保留平台自己的原因文字，但使用 Android 的句式（“Cannot run yet: <原因>”、“Not available on HarmonyOS: <开关>”）。纯逻辑在 `entry/src/main/ets/example/CYLExampleScenarioLogic.ts`，由 `entry/test/CYLExampleScenarioLogic.test.mjs`（12 个测试，期望句子与 `CYLExamplePanelTest.kt` 相同）覆盖。卡片、详情、清单、运行规则见上表；鸿蒙没有任何可用开关，所以 Compare ON vs OFF 按钮禁用并明确写出“this platform cannot flip this switch”及原因，对比逻辑与句子已有并经测试，但这里不会运行两次。Android 没有的唯一标签是 **Not available here**（需要未提供的 `hostMapping` 或本地 Web 服务器的用例）。

## HarmonyOS: Local server group (2026-12-18, task 36) / 鸿蒙：Local server 场景组

**[EN]** State: **done for the cards that can run, G not available**. The panel reads `localServerScenarios` (`path` against `http://127.0.0.1:{port}`, `expectLoadFail`); a tap on **Run** starts the example's own `CYLLocalServer` (on `TCPSocketServer`) and loads the page; a card that needs `hostMapping` ON shows 'Not available here' with the switch's reason (G); D and H pass by a failed load; Compare ON vs OFF stays disabled with 'this platform cannot flip this switch' (PR 55's rule: no switch is live). Evidence (Mate 70 Pro emulator, API 21): A 3/3, B 6/6, C 4/4, D pass (HTTP 503 reported as a failed load), E 1/1, F 1/1, H pass (`ERR_NAME_NOT_RESOLVED`), summary Passed 7 / Failed 0; node tests 16 (panel logic) and 15 (HTTP). Details: [Local-Server.md](Local-Server.md). Not run: a real phone, the Ajax hook comparison.
**[CN]** 状态：**可运行的卡片已完成，G 不可用**。面板读取 `localServerScenarios`（`path` 相对 `http://127.0.0.1:{port}`、`expectLoadFail`）；点击 **Run** 会启动示例自己的 `CYLLocalServer`（基于 `TCPSocketServer`）并加载页面；需要 `hostMapping` 开启的卡片（G）显示 “Not available here” 及该开关的原因；D 与 H 以加载失败为通过；Compare ON vs OFF 仍禁用并写明 “this platform cannot flip this switch”（沿用 PR 55 的规则：没有可用开关）。证据（Mate 70 Pro 模拟器，API 21）：A 3/3、B 6/6、C 4/4、D 通过（HTTP 503 被报告为加载失败）、E 1/1、F 1/1、H 通过（`ERR_NAME_NOT_RESOLVED`），汇总 Passed 7 / Failed 0；node 测试：面板逻辑 16 项、HTTP 15 项。详见 [Local-Server.md](Local-Server.md)。未运行：真机、Ajax 钩子对照。

**[EN]** Update 2026-12-25: HarmonyOS now forwards plain http through its proxy, falls back to the system DNS and reads `fallbackToSystemDns` of a case (read in the code; card G and case B were not run again).
**[CN]** 2026-12-25 更新：鸿蒙的代理现在也转发明文 http、可回退到系统 DNS，并读取用例的 `fallbackToSystemDns`（依据代码；卡片 G 与用例 B 未重新运行）。

**[EN]** After merging `feat/panel-v2-harmony` (2026-12-18) the local cards use the Android wording and rules of that branch: plain probe words ("Form", "CSRF token"), the first row 'Page loads' / 'Page did not load: expected' (`expectLoadFail`), verdict sentences such as '3/3 checks passed' and 'Page did not load: expected', `about:blank` before each run, and 'Run all automated' runs them (server started on the first local card). Restart server stays as written above. Checked after the merge: `node --test --experimental-strip-types` on `CYLExampleScenarioLogic.test.mjs` and `CYLLocalHttp.test.mjs` (33 tests), `node --test scripts/shared-scenarios.test.js` (11), `hvigorw assembleHap` for `entry@default` (BUILD SUCCESSFUL); not run on the emulator.
**[CN]** 合并 `feat/panel-v2-harmony`（2026-12-18）后，本地卡片采用该分支与 Android 一致的措辞与规则：白话检查名（“Form”、“CSRF token”）、第一行“Page loads” / “Page did not load: expected”（`expectLoadFail`）、结论句如“3/3 checks passed”、每次运行前加载 `about:blank`，且“Run all automated”会运行它们（第一张本地卡片时启动服务器）。Restart server 保持不变。合并后已检查：两个鸿蒙 node 测试文件（33 项）、`scripts/shared-scenarios.test.js`（11 项）、`entry@default` 的 `hvigorw assembleHap`（BUILD SUCCESSFUL）；未在模拟器上运行。

**[EN]** Update 2026-12-19 (review of this PR): the branch now carries the Ajax hook (PR #59) and the pool and host mapping (PR #70), so three switches are live; Compare ON vs OFF stays disabled (the compare run is not written for HarmonyOS yet; the panel says so). The data file listed `eventLog` as served, but the example has no event tags, so the tag would have done nothing: it is disabled again with a `notReady` reason (a switch that is shown enabled must call its API). Evidence: `node --test --experimental-strip-types` on `entry/test/*.mjs` and `cylwebview/test/*.test.mjs` 90 tests, 90 pass; `scripts/shared-scenarios.test.js` 11 of 11, `shared-checks.test.js` 5 of 5, `sync-bridge-js.js --check` exit 0; `hvigorw assembleHap` BUILD SUCCESSFUL on the head before the last merge (JDK 17, default and emulator HAP). **Run on the emulator (Mate 70 Pro, API 21, 2026-12-19, HAP of head `f81b499`):** the panel opens from the Test button and shows the cards; GitHub login page with the `hostMapping` tag ON and a GitHub address in `--ps hostMappings`: 9 of 9 checks passed; with `github.com=127.0.0.1` it fails with `ERR_TUNNEL_CONNECTION_FAILED` (0 of 9); the disabled switches list their reasons (`eventLog` included). The same panel code on the PR 62 build: Run all automated, 14 scenarios run, Passed 12, Failed 2, Not run 4 (the two failures were not looked at). **A defect found by the run and fixed:** DNS case B (`github.com=127.0.0.1`) FAILED with "Page loaded, but this scenario expects it not to load", because the panel ignored the mapping field and the proxy kept the (empty) mapping of the start parameter; `runOne` now applies the field's mapping while `hostMapping` is on. After the fix (HAP of the same branch, rebuilt) case B: **Passed**, "Page did not load: expected", `ERR_TUNNEL_CONNECTION_FAILED`. Not run: a device, Compare ON vs OFF (disabled), `webViewPool`.
**[CN]** 更新 2026-12-19（本 PR 的评审）：分支现在包含 Ajax hook（PR #59）与池和主机映射（PR #70），因此三个开关可用；Compare ON vs OFF 仍为禁用（鸿蒙的对比运行尚未编写，面板会说明）。数据文件曾把 `eventLog` 列为可用，但示例没有事件标签，该标签不会有任何作用：已重新禁用并给出 `notReady` 原因（显示为可用的开关必须调用其 API）。证据：`entry/test/*.mjs` 与 `cylwebview/test/*.test.mjs` 的 `node --test --experimental-strip-types` 共 90 项，全部通过；`scripts/shared-scenarios.test.js` 11 项、`shared-checks.test.js` 5 项通过，`sync-bridge-js.js --check` 退出码 0；`hvigorw assembleHap` 在最后一次合并之前的头提交上 BUILD SUCCESSFUL（JDK 17，default 与 emulator HAP）。**已在模拟器上运行（Mate 70 Pro，API 21，2026-12-19，头提交 `f81b499` 的 HAP）：**测试按钮打开面板并显示卡片；GitHub login page 开启 `hostMapping` 标签并在 `--ps hostMappings` 中给出 GitHub 地址：9/9 检查通过；映射为 `github.com=127.0.0.1` 时以 `ERR_TUNNEL_CONNECTION_FAILED` 失败（0/9）；被禁用的开关列出原因（含 `eventLog`）。同一面板代码在 PR 62 的构建上：Run all automated 运行 14 个场景，Passed 12、Failed 2、Not run 4（未查看这两个失败）。**运行发现并已修复的缺陷：**DNS 用例 B（`github.com=127.0.0.1`）失败，提示 "Page loaded, but this scenario expects it not to load"，原因是面板忽略了映射输入框，代理仍使用启动参数的（空）映射；`runOne` 现在在 `hostMapping` 开启时应用输入框中的映射。修复后（同一分支重新构建的 HAP）用例 B：**Passed**，"Page did not load: expected"，`ERR_TUNNEL_CONNECTION_FAILED`。未运行：真机、Compare ON vs OFF（禁用）、`webViewPool`。

## Panel v2: Flutter / 面板 v2：Flutter (2026-12-18, branch `feat/panel-v2-flutter`)

**[EN]** State: **partial** (written, `flutter analyze --no-pub` clean, 15 Dart tests passed incl. 5 new logic tests; the example's Android debug APK builds (`flutter build apk --debug --no-pub`, 2026-12-19, after the tab bar namespace fix); not run on an emulator or device). Built from the five points of the Panel v2 brief, not from the Android Kotlin classes (the branch `feat/android-panel-v2` was not on the remote yet), so wording may differ slightly from Android.
1. Cards: every entry of `scenarios` and `dnsPollutionCases` (and `localServerScenarios` if present) is a card with title (cn on a `zh` device, else en), one sentence and a chip Not run / Passed / Failed / Manual / Not ported / Not available here. Cards that need the local web server (`{port}` URL, `needs`, no probes) show `needs the local web server, TODO for this platform`.
2. Detail: What happens, What you should see, What it proves; the switches it uses as the example's on/off tags (live); the host mapping in a `CYLSearchBarView`, prefilled from `mapping` (`<real IP>` left for the user; a run is refused until it is replaced).
3. `Compare ON vs OFF`: runs as declared, then with the key switch off (`hostMapping` for DNS cases, `ajaxHook` for the others); two columns with a check or cross per probe and a summary like `ON 8/8, OFF 3/8: the switch matters (changed: form, fields)` or `same result: this switch does not matter here`. Disabled with the half that cannot run when the switch is unavailable or the case declares it off. DNS cases have no probes in the data file: one probe `pageOpens` compares the load result with the table `cylDnsPageOpens` (from each case's `expect`).
4. `manual`: Do / You should see lines with `I saw it` / `I did not`; `notPorted`: text and chip, no buttons.
5. Summary strip: Passed / Failed / Not run (Manual counts as not run) and `Run all automated` (30 s per scenario; skips manual, not ported, not available).
Pure logic (`example/lib/cyl_example_panel_logic.dart`, no Flutter import) has its test `example/test/cyl_example_panel_logic_test.dart`. Not run: the app on an emulator, the compare on a real page, screenshots.

**[CN]** 状态：**部分完成**（已编写，`flutter analyze --no-pub` 无问题，15 个 Dart 测试通过，其中 5 个为新增逻辑测试；未构建、未在设备上运行）。依据面板 v2 任务书的五点实现，未参照 Android 的 Kotlin 类（`feat/android-panel-v2` 当时尚未在远端），措辞可能与 Android 略有出入。
1. 卡片：`scenarios`、`dnsPollutionCases`（以及存在时的 `localServerScenarios`）的每一项为一张卡片，含标题（`zh` 设备取 cn，否则 en）、一句话与状态标签（未运行 / 通过 / 失败 / 人工 / 未移植 / 此处不可用）。需要本地服务的卡片（URL 含 `{port}`、有 `needs`、无探针）显示 `needs the local web server, TODO for this platform`。
2. 详情：发生什么、应看到什么、证明什么；所用开关为示例原有的开/关标签（实时生效）；域名映射用 `CYLSearchBarView`，按 `mapping` 预填（`<real IP>` 留给用户；未替换前拒绝运行）。
3. `Compare ON vs OFF`：先按声明运行，再关闭其关键开关（DNS 用例为 `hostMapping`，其余为 `ajaxHook`）；两列并排，每个探针一个对勾或叉，并给出如 `ON 8/8, OFF 3/8: the switch matters (changed: form, fields)` 或 `same result: this switch does not matter here` 的结论。开关不可用或用例声明为关闭时按钮禁用并说明哪一半无法运行。数据文件中的 DNS 用例没有探针：用一个 `pageOpens` 探针把加载结果与表 `cylDnsPageOpens`（取自各用例的 `expect`）比较。
4. `manual`：Do / You should see 两行与 `I saw it` / `I did not` 按钮；`notPorted`：文字与标签，无按钮。
5. 顶部汇总条：通过 / 失败 / 未运行（人工算未运行）与 `Run all automated`（每个场景 30 秒；跳过人工、未移植、不可用）。
纯逻辑（`example/lib/cyl_example_panel_logic.dart`，不引用 Flutter）有测试 `example/test/cyl_example_panel_logic_test.dart`。未运行：模拟器上的应用、真实页面上的对照、截图。

**[CN]** **2026-12-18 已与 Android（PR #61）对齐。** Flutter 第一版 v2 仅依据任务书编写；逻辑与面板现在采用 Android 的文字与规则（`CYLExamplePanelModel.kt`）。与 Android 相同：状态文字与 `✓ Passed` / `✗ Failed` 标签标题；汇总条 `Passed N   Failed N   Not run N`（手动、未移植不计）；分组标题；首行 `Page loads`（带 `expectLoadFail` 时为 `Page did not load: expected`，因此没有 probes 的 DNS 用例也有结论，`cylDnsPageOpens` 已删除）；`ON a/b, OFF c/d: the switch matters (changed: ...)` / `Same result (ON a/b, OFF c/d): this switch does not matter here`（最多 4 个名称，之后 `...`）；`a/b checks passed[, failed: ...]`；`compareSwitch`（文件字段；否则带映射时为 `hostMapping`；再否则 `ajaxHook`）；每次运行前加载 `about:blank`；加载后等待 1 秒（无 probes 时 300 毫秒）；每次加载 30 秒；全部运行（可自动、不含 `<real IP>`、每个 30 秒，`Running i of n: title`、`Run all finished: n scenarios run`）；拒绝提示 `Type the real IP in the field first (replace <real IP>)`；手动清单（Do / You should see，`I saw it` / `I did not`）；`Not ported: there is nothing to run on this platform.`；`Cannot run yet: ...`；`Checked by the JVM test X, not on the phone: nothing to run here.`；`Switches it uses`、`None: this scenario needs no switch.`、`Compare turns off: ...`；域名映射为逗号分隔的 `host=ip`（格式错误：`type host=ip pairs, separated by commas`）；中英文选择，为空时退回另一种。仅 Flutter（平台原因，句式用 Android 的）：需要本地服务的用例显示状态 `Not available here` 与 `Cannot run yet: needs the local web server, TODO for this platform`；原生检查（`appStoreHasSession`）显示为跳过且不计数；开关标签以对勾显示声明状态（`on = ticked`），`Not available on Flutter: ...` 列出本平台无法提供的开关；`ajaxHook` 或 `webViewPool` 变化时重建 Browser 视图。Android 的行为：报告而非照搬：DNS 用例 B（页面能打开，因为库回退到系统 DNS）是用例文字问题，交负责人决定；`localSelfCheck` 没有 probes，Flutter 只显示 `Page loads`（它需要本平台不可用的 `offlinePackage`）。未运行：模拟器上的应用。

## Panel v2 (Android, task 34, 2026-12-18) / 面板 v2（Android，任务 34）

**[EN]** Why: the first panel showed a monospace text dump; an integrator could not see at a glance what a scenario checks or which switch changes the result. v2 (Android example; the only core change is `CYLWebViewHttpDns.setHostAddresses`, merged in from #49 / #50; branch `feat/android-panel-v2`) changes the view, not the data:
1. **Cards.** Every scenario of `scenarios`, `localServerScenarios` and `dnsPollutionCases` is a card: title (the `cn` field when the device language is Chinese, else `en`), the first sentence of its situation, and its state as one CVCM tag (Not run, Passed, Failed, Manual, Not ported: rule 16, a state is a tag). The cards are plain views; no chip or field of our own.
2. **Detail.** A tap opens What happens / What you should see / What it proves, the switches it uses as CVCM on / off tags (a switch Android cannot serve is listed as not available, never shown as on), and the host mapping in a CYLSearch field prefilled from `mapping`; `<real IP>` stays until the person types an IP (a run is refused with that message).
3. **Compare ON vs OFF** (the key button, next to Run). It runs the scenario as declared, then with its key switch off (optional `compareSwitch` in the file, validated by `scripts/shared-scenarios.test.js`; default `hostMapping` when the scenario brings a mapping, else `ajaxHook`), puts the switches back, and shows two columns, a tick or cross per check with the value found, and one line: `ON 2/2, OFF 0/2: the switch matters (changed: page loads, host)` or `Same result (ON 9/9, OFF 9/9): this switch does not matter here`. A case with `expectLoadFail` shows `Page did not load: expected`. The load itself is always the first row, so a case without probes (the DNS cases) still has a verdict. New optional field `expectLoadFail` on DNS cases B, E, F.
4. **Manual and not ported.** A `manual` case is a checklist (Do / You should see, one line per sentence) with I saw it / I did not, which set the tag; a `notPorted` case shows its text and the tag Not ported, no buttons; a case covered by a JVM test (`automated`, DNS H) says so and has no Run button.
5. **Summary strip.** Passed / Failed / Not run over all scenarios and Run all automated: every case that is not manual, not ported, not a TODO, not JVM-covered and needs no real IP, in turn; each is capped at 30 s, so the queue always ends. Each run first loads `about:blank`: the first version let a late page-finished of the previous scenario end the next one (a dead-IP case passed in 3 s).
Logic is in plain Kotlin (`CYLExamplePanelModel.kt`: status, locale pick, probe words, verdict, comparison, run-all queue) with 8 JVM tests (`CYLExamplePanelTest`); the views are in `CYLExampleTestPanel.kt`.
**Verified** (emulator-5558, light and dark): `:app:testDebugUnitTest --tests '*Panel*' --tests '*Scenario*'` 11 tests, 0 failures; `node --test scripts/shared-scenarios.test.js` 11 of 11; `:app:assembleDebug`. Compare ON vs OFF: local DNS case G ON 2/2, OFF 0/2 (`net::ERR_NAME_NOT_RESOLVED`): the switch matters; echo ON 7/7, OFF 7/7 and GitHub login page ON 9/9, OFF 9/9 with the Ajax hook off: same result, the hook does not matter for those pages. Run all automated: 16 scenarios in 32 s, 15 passed, 1 failed (below), 4 not run (login POST TODO, cases C and E need a real IP, H is JVM-covered). Manual case G: I saw it set the tag to Passed. Two findings of the new view: (a) DNS case B ("github.com answers 127.0.0.1", expects the page not to open) fails: the page opens, because the library falls back to the system DNS when every mapped IP fails (`CYLWebViewHttpDns` KDoc), so the text of case B, not the library, needs a decision by the owner; (b) case D (dead IP 203.0.113.10) ended with `net::ERR_TIMED_OUT` when run alone (84 s) but passed inside Run all, probably through a pooled connection from the earlier github.com loads: order dependent, not investigated.
**Not done:** other platforms (iOS, Flutter, React Native, HarmonyOS, Mini Program: TODO, the JSON additions are ignored by them); I did not press I did not, did not look at the detail view of a not ported case, and did not run with a Chinese device language (the pick is unit tested only); one emulator size.

**[CN]** 原因：第一版面板是等宽文本堆叠，使用者无法一眼看出场景检查什么、哪个开关改变结果。v2（Android 示例；核心唯一的改动是从 #49 / #50 合入的 `CYLWebViewHttpDns.setHostAddresses`；分支 `feat/android-panel-v2`）只改视图，不改数据：
1. **卡片。** `scenarios`、`localServerScenarios`、`dnsPollutionCases` 的每个场景是一张卡片：标题（设备语言为中文用 `cn`，否则 `en`）、situation 的第一句、状态为一个 CVCM 标签（未运行、通过、失败、手动、未移植；规则 16：状态就是标签）。卡片是普通视图，不自造 chip 或输入框。
2. **详情。** 点击进入：发生了什么 / 你应该看到什么 / 它证明什么；用到的开关以 CVCM 开 / 关标签显示（Android 无法提供的开关列为不可用，不显示为开启）；主机映射填在 CYLSearch 输入框中，预填 `mapping`，`<real IP>` 保留到使用者填入 IP 为止（否则拒绝运行并提示）。
3. **对比开 / 关**（核心按钮，在“运行”旁）。先按声明运行，再关闭关键开关运行（文件可选字段 `compareSwitch`，由 `scripts/shared-scenarios.test.js` 校验；默认：场景自带映射时为 `hostMapping`，否则 `ajaxHook`），随后恢复开关，显示两列、每项检查一个对勾或叉号及找到的值，以及一行总结：`ON 2/2, OFF 0/2: the switch matters (changed: page loads, host)` 或 `Same result (ON 9/9, OFF 9/9): this switch does not matter here`。带 `expectLoadFail` 的用例显示 `Page did not load: expected`。“页面是否加载”始终是第一行，因此没有 probes 的 DNS 用例也有结论。DNS 用例 B、E、F 新增可选字段 `expectLoadFail`。
4. **手动与未移植。** `manual` 用例是清单（Do / You should see，每句一行），带“我看到了 / 我没看到”按钮来设置标签；`notPorted` 用例只显示文字与“未移植”标签，无按钮；由 JVM 测试覆盖的用例（`automated`，DNS H）如实说明且无运行按钮。
5. **汇总条。** 全部场景的通过 / 失败 / 未运行计数，以及“全部自动运行”：依次运行所有非手动、已移植、非 TODO、非 JVM 覆盖且不需要真实 IP 的用例；每个最多 30 秒，队列一定会结束。每次运行先加载 `about:blank`：第一版曾让上一场景迟到的 page-finished 结束下一场景（失效 IP 用例 3 秒就“通过”）。
逻辑在纯 Kotlin（`CYLExamplePanelModel.kt`：状态、语言选择、检查项白话名、结论、对比、全部运行队列），有 8 个 JVM 测试（`CYLExamplePanelTest`）；视图在 `CYLExampleTestPanel.kt`。
**已验证**（emulator-5558，浅色与深色）：`:app:testDebugUnitTest --tests '*Panel*' --tests '*Scenario*'` 11 项 0 失败；`node --test scripts/shared-scenarios.test.js` 11/11；`:app:assembleDebug`。对比开 / 关：本地 DNS 用例 G 开 2/2、关 0/2（`net::ERR_NAME_NOT_RESOLVED`）：开关有影响；回显 7/7 对 7/7、GitHub 登录页 9/9 对 9/9（关闭 Ajax 钩子）：结果相同，这两个页面不依赖钩子。全部自动运行：32 秒运行 16 个，15 个通过、1 个失败（见下），4 个未运行（登录 POST 为 TODO，C 与 E 需要真实 IP，H 由 JVM 测试覆盖）。手动用例 G：“我看到了”把标签设为通过。新视图发现两点：(a) DNS 用例 B（“github.com 解析成 127.0.0.1”，期望页面打不开）失败：页面能打开，因为所有映射 IP 失败时库会回退到系统 DNS（`CYLWebViewHttpDns` 注释），需要负责人决定修改的是用例 B 的文字，而不是库；(b) 用例 D（失效 IP 203.0.113.10）单独运行时以 `net::ERR_TIMED_OUT` 结束（84 秒），在“全部运行”中却通过，可能是此前 github.com 加载留下的复用连接：与顺序有关，未深究。
**未做：** 其他平台（iOS、Flutter、React Native、HarmonyOS、小程序：待办，它们忽略这些 JSON 新字段）；未按“我没看到”，未查看“未移植”用例的详情页，未在中文设备语言下运行（语言选择仅有单元测试）；只测了一个模拟器尺寸。

**[EN]** DNS case field `fallbackToSystemDns` (optional boolean, task 37). The panel sets `CYLWebViewHttpDns.fallbackToSystemDns` to it before the run and puts back the value the app had before the run (the default true unless the app changed it)
after the run, whatever the result; a case without the field runs with true. Only case B sets it, to `false`, so the pollution is not hidden by the system-DNS fallback; case D keeps the
fallback on by design and says so. `scripts/shared-scenarios.test.js` checks that it is a boolean and that only B turns it off. The Mini Program has no host mapping and ignores it. HarmonyOS does not read it either: its proxy (`CYLHostMappingProxy`, static code, UNVERIFIED) never falls back from a mapped IP to the system DNS, so case B already behaves as `false`. Run on the emulator (Mate 70 Pro, API 21, 2026-12-19, build of the PR 62 head `0700d7a`, which has the same HarmonyOS code as this branch): case B with `github.com=127.0.0.1` and the `hostMapping` tag on: **Passed**, "Page did not load: expected", `ERR_TUNNEL_CONNECTION_FAILED` (the run also found that the panel ignored the mapping field; fixed in PR 55).
The Flutter panel also limits `about:blank` to 5 s and all probes of one run together to 10 s (missing rows read "timed out").
**[CN]** DNS 用例字段 `fallbackToSystemDns`（可选布尔，任务 37）。面板在运行前把 `CYLWebViewHttpDns.fallbackToSystemDns` 设为该值，运行后无论结果如何都恢复运行前的值（App 未改动时为默认值 true）；
没有该字段的用例以 true 运行。只有用例 B 把它设为 `false`，使污染不被系统 DNS 回退掩盖；用例 D 有意保持回退开启并在文字中说明。`scripts/shared-scenarios.test.js` 校验它是布尔值，
且只有 B 把它关闭。小程序没有域名映射，忽略该字段。鸿蒙也不读取它：其代理（`CYLHostMappingProxy`，静态代码，未验证）对已映射的 IP 从不回退到系统 DNS，所以用例 B 本来就等同于 `false`。在模拟器上运行（Mate 70 Pro，API 21，2026-12-19，PR 62 头提交 `0700d7a` 的构建，其鸿蒙代码与本分支相同）：用例 B 使用 `github.com=127.0.0.1` 并开启 `hostMapping` 标签：**Passed**，"Page did not load: expected"，`ERR_TUNNEL_CONNECTION_FAILED`（运行还发现面板忽略了映射输入框，已在 PR 55 修复）。

**[EN]** Update 2026-12-25: HarmonyOS now forwards plain http through its proxy, falls back to the system DNS and reads `fallbackToSystemDns` of a case (read in the code; card G and case B were not run again).
**[CN]** 2026-12-25 更新：鸿蒙的代理现在也转发明文 http、可回退到系统 DNS，并读取用例的 `fallbackToSystemDns`（依据代码；卡片 G 与用例 B 未重新运行）。
Flutter 面板还把 `about:blank` 限时 5 秒、一次运行的全部检查合计限时 10 秒（缺失的行显示 “timed out”）。

### React Native: aligned with Android (PR #61) on 2026-12-18 / 与 Android（PR #61）对齐，2026-12-18

**[EN]** The wording and rules of the React Native panel v2 are aligned with the Android panel v2 (`CYLExamplePanelModel.kt`); where this section and the paragraph above differ, this section wins. Merged `origin/feat/android-panel-v2` (the shared file now has `expectLoadFail` on DNS cases B, E, F and the optional `compareSwitch`). Changes: 26 cards in Android's order and groups (Real pages 4, Local server 8, DNS pollution cases 14); statuses are exactly Not run / Passed / Failed / Manual / Not ported (the sixth status "Not available here" is gone: a case that cannot run here is Not run and says "Cannot run yet: <reason>" like Android's TODO cases; `dnsFailoverNextIp` says "Checked by the JVM test ..., not on the phone: nothing to run here."); the summary strip is "Passed N   Failed N   Not run N" (a Manual card is not counted as Not run); every run loads `about:blank` first, then the address, waits 1 s (300 ms without checks) and is cut off after 30 s ("did not finish loading in 30 s"); the load is always the first row ("Page loads" / "Page did not load: expected"), so the DNS cases need no derived probes (`cylDnsProbes` is removed) and `expectLoadFail` of the file decides; checks are labelled in plain words ("CSRF token") with the value found; verdicts are "3/3 checks passed", "0/2 checks passed, failed: page loads, host", "ON 2/2, OFF 0/2: the switch matters (changed: page loads, host)", "Same result (ON 9/9, OFF 9/9): this switch does not matter here", "Page did not load: expected"; the Compare switch is `compareSwitch` of the file, else `hostMapping` when the case brings a mapping, else `ajaxHook`, else no Compare button; a manual case is a checklist (Do / You should see, one line per sentence) with one I saw it / I did not pair that sets the tag; the field is prefilled with the `mapping` joined by commas or `<real IP>`, and a run is refused with "Type the real IP in the field first (replace <real IP>)"; Run all automated runs every automatic card that needs no real IP ("Running 2 of 6: ...", "Run all finished: 6 scenarios run"). Kept from React Native: the reason text of what it cannot do ("needs the local web server, TODO for this platform"; native checks are skipped and not counted, "skipped: React Native cannot read the cookie store"; a switch without a JavaScript call is listed under "Not available on React Native" and a run goes on without it, only Compare is refused with "<switch title>: <reason>" when its compare switch cannot be served). Two things differ from Android on purpose: the 5 s cap of the `about:blank` wait, and the read-only switch tags are rebuilt after a tap instead of reset by the library. Ran: `node --test --experimental-strip-types example/src/__tests__/cylPanelV2Logic.test.mjs` (9 tests, pass), `node --test scripts/shared-scenarios.test.js`, `tsc --strict` on `cylPanelV2Logic.ts` (clean) and on `CYLExampleTestPanel.tsx` against the real sources of CollectionViewClassifyMenu (`C:/w/cap-tag`), CYLSearchViewController (`C:/w/csrn`) and this package (clean; not the pinned commits). Not run: `App.tsx` was not type-checked (it needs the tab bar library and safe-area context, not installed in any checkout), Metro, Gradle, an emulator: no screenshots.

**[CN]** React Native 面板 v2 的措辞与规则已与 Android 面板 v2（`CYLExamplePanelModel.kt`）对齐；本节与上一段不一致处以本节为准。已合并 `origin/feat/android-panel-v2`（共用文件的 DNS 用例 B、E、F 现有 `expectLoadFail`，另有可选的 `compareSwitch`）。变更：26 张卡片，顺序与分组同 Android（真实页面 4、本地服务 8、DNS 污染用例 14）；状态恰为 Not run / Passed / Failed / Manual / Not ported（第六种状态“Not available here”取消：本平台不能运行的用例为 Not run，并像 Android 的 TODO 用例一样显示 "Cannot run yet: <原因>"；`dnsFailoverNextIp` 显示 "Checked by the JVM test ..., not on the phone: nothing to run here."）；汇总条为 "Passed N   Failed N   Not run N"（Manual 不计入 Not run）；每次运行先加载 `about:blank`，再加载地址，等待 1 秒（没有检查项时 300 毫秒），30 秒后强制结束（"did not finish loading in 30 s"）；“页面是否加载”始终是第一行（"Page loads" / "Page did not load: expected"），因此 DNS 用例不再需要推导探针（已删除 `cylDnsProbes`），由文件中的 `expectLoadFail` 决定；检查项以白话命名（"CSRF token"）并显示找到的值；结论句为 "3/3 checks passed"、"0/2 checks passed, failed: page loads, host"、"ON 2/2, OFF 0/2: the switch matters (changed: page loads, host)"、"Same result (ON 9/9, OFF 9/9): this switch does not matter here"、"Page did not load: expected"；对比开关为文件的 `compareSwitch`，否则场景自带映射时为 `hostMapping`，再否则 `ajaxHook`，都没有则不显示对比按钮；手动用例是检查清单（Do / You should see，每句一行），只有一对 I saw it / I did not 来设置标签；输入框预填以逗号连接的 `mapping` 或 `<real IP>`，运行时若仍有占位符则拒绝并提示 "Type the real IP in the field first (replace <real IP>)"；Run all automated 依次运行所有不需要真实 IP 的自动卡片（"Running 2 of 6: ..."、"Run all finished: 6 scenarios run"）。React Native 保留的部分：做不到的事的原因文字（"needs the local web server, TODO for this platform"；原生检查被跳过且不计数，"skipped: React Native cannot read the cookie store"；没有 JavaScript 调用的开关列在 "Not available on React Native" 下，运行照常进行，只有对比开关不可用时才拒绝对比，提示 "<开关标题>: <原因>"）。有意与 Android 不同的两点：`about:blank` 的等待上限为 5 秒；只读开关标签在点击后重建，而不是由库恢复。已运行：`node --test --experimental-strip-types example/src/__tests__/cylPanelV2Logic.test.mjs`（9 个测试，通过）、`node --test scripts/shared-scenarios.test.js`、对 `cylPanelV2Logic.ts` 的 `tsc --strict`（无错误）、以及对 `CYLExampleTestPanel.tsx` 用 CollectionViewClassifyMenu（`C:/w/cap-tag`）、CYLSearchViewController（`C:/w/csrn`）与本包真实源码做的 `tsc --strict`（无错误；不是固定的提交）。未运行：`App.tsx` 未做类型检查（需要标签栏库与 safe-area-context，没有任何检出安装了它们）、Metro、Gradle、模拟器，因此没有截图。

**[EN]** DNS case field `fallbackToSystemDns` (optional boolean, task 37). The panel sets `CYLWebViewHttpDns.fallbackToSystemDns` to it before the run and puts back the value the app had before the run (the default true unless the app changed it)
after the run, whatever the result; a case without the field runs with true. Only case B sets it, to `false`, so the pollution is not hidden by the system-DNS fallback; case D keeps the
fallback on by design and says so. `scripts/shared-scenarios.test.js` checks that it is a boolean and that only B turns it off. HarmonyOS has a host mapping but does not read the field (its proxy never falls back from a mapped IP, see above); the Mini Program has no host mapping and ignores it.
**[CN]** DNS 用例字段 `fallbackToSystemDns`（可选布尔，任务 37）。面板在运行前把 `CYLWebViewHttpDns.fallbackToSystemDns` 设为该值，运行后无论结果如何都恢复运行前的值（App 未改动时为默认值 true）；
没有该字段的用例以 true 运行。只有用例 B 把它设为 `false`，使污染不被系统 DNS 回退掩盖；用例 D 有意保持回退开启并在文字中说明。`scripts/shared-scenarios.test.js` 校验它是布尔值，
且只有 B 把它关闭。鸿蒙有域名映射但不读取该字段（其代理对已映射的 IP 从不回退，见上文）；小程序没有域名映射，忽略该字段。

**[EN]** Update 2026-12-25: HarmonyOS now forwards plain http through its proxy, falls back to the system DNS and reads `fallbackToSystemDns` of a case (read in the code; card G and case B were not run again).
**[CN]** 2026-12-25 更新：鸿蒙的代理现在也转发明文 http、可回退到系统 DNS，并读取用例的 `fallbackToSystemDns`（依据代码；卡片 G 与用例 B 未重新运行）。

### The `{token}` placeholder (task 35) / 占位符 `{token}`（任务 35）

**[EN]** A local-server scenario URL may hold `{token}` next to `{port}`: the Android and HarmonyOS panels replace both (their example servers run with a random token, [Local-Server.md](Local-Server.md)); a `path` scenario gets `?token={token}` (or `&token=`) appended. The shared pages copy `token` from their own address into every request they make; without it they behave as before, so platforms whose server has no token ignore the placeholder (they resolve it to nothing or do not read `localServerScenarios`). `node --test scripts/shared-scenarios.test.js` requires `token={token}` in every `url` and checks that the four pages carry one identical snippet. To see the 403, open the same page without the token.

**[CN]** 本地服务场景的 URL 可以在 `{port}` 旁带 `{token}`：Android 与鸿蒙面板把两者都替换（它们的示例服务使用随机令牌，见 [Local-Server.md](Local-Server.md)）；`path` 场景自动追加 `?token={token}`（或 `&token=`）。共用页面把自己地址里的 `token` 带进它发出的每个请求；没有令牌时行为不变，所以服务没有令牌的平台可以忽略该占位符（解析为空或不读取 `localServerScenarios`）。`node --test scripts/shared-scenarios.test.js` 要求每个 `url` 含 `token={token}`，并检查四个页面带有同一段代码。要看到 403，打开不带令牌的同一页面。
### Timeout and empty switch list (all four panels) / 超时与空开关列表（四个面板）

**[EN]** A run that neither finishes nor fails in 30 s is its own result: **Timed out**. It is never a pass, not even for a case with `expectLoadFail`, because a hanging page is not a refused one and proves nothing about the mapping (before this, the 30 s limit counted as "page did not load: expected"). The first row reads "Page ended within 30 s: timed out: neither loaded nor refused", the verdict "Timed out after 30 s: the page neither loaded nor was refused, so this is not a pass", the status Failed. A refusal (`net::ERR_...`, `HTTP 5xx`) still passes such a case. The detail view of a scenario with no switch on says "None: every switch is off for this scenario." (it used to say "needs no switch", which was wrong: the baseline cases run with every switch off on purpose). The same two changes for the Flutter, React Native and HarmonyOS panels, with the same texts, are in their own pull requests (#64, #65, #66), not in this branch.
**[CN]** 30 秒内既没有结束也没有失败的运行是单独的结果：**Timed out（超时）**。它绝不算通过，即使用例带 `expectLoadFail`：一直挂起的页面不等于被拒绝的页面，对映射什么也证明不了（此前 30 秒的上限被计为“页面没有加载：符合预期”）。第一行为 “Page ended within 30 s: timed out: neither loaded nor refused”，结论为 “Timed out after 30 s: the page neither loaded nor was refused, so this is not a pass”，状态为 Failed。被拒绝（`net::ERR_...`、`HTTP 5xx`）仍让这类用例通过。没有开启任何开关的场景，详情页显示 “None: every switch is off for this scenario.”（此前写的是 “needs no switch”，这是错的：基线用例有意让所有开关保持关闭）。Flutter、React Native、HarmonyOS 面板的相同两处改动（文字相同）在各自的拉取请求（#64、#65、#66）中，不在本分支。

### Known gap: the state of a card is not a CVCM tag yet (React Native) / 已知差距：卡片状态还不是 CVCM 标签（React Native）

**[EN]** `docs/instructions/examples.md` rule 16 says every tag-shaped item is a CollectionViewClassifyMenu tag. On Android the state of a card (Not run, Passed, ...) is one; in the React Native panel it is a small rounded label drawn by hand (`Chip` in `CYLExampleTestPanel.tsx`). The text above that says "state as a CVCM tag" describes Android's behaviour and the target, not this panel. TODO (needs a run on a device or emulator, so it is not done here): show the state as a read-only CVCM tag per card, as `ReadOnlyTags` already does for the switches of the detail view. Also still true: this panel was written and statically checked (node tests, `tsc`), not run on an emulator or device.
**[CN]** `docs/instructions/examples.md` 第 16 条规定所有标签形状的元素都用 CollectionViewClassifyMenu 标签。Android 上卡片的状态（Not run、Passed 等）是 CVCM 标签；React Native 面板中它是手绘的小圆角标签（`CYLExampleTestPanel.tsx` 的 `Chip`）。上文“状态为 CVCM 标签”描述的是 Android 的行为和目标，不是本面板的现状。待办（需要在设备或模拟器上运行，因此此处未做）：像详情页的开关那样，用只读的 CVCM 标签（`ReadOnlyTags`）显示每张卡片的状态。另外仍然成立：本面板只做了编写与静态检查（node 测试、`tsc`），没有在模拟器或设备上运行。

**[EN]** Type check (2026-12-19): the whole React Native package, including `example/src/*.tsx` and `App.tsx`, was type-checked for the first time against the pinned library versions (`react-native` 0.88.0, TypeScript 6.0.3, the vendored CYLSearch / CYLTabBar / CollectionViewClassifyMenu sources of another checkout, not the exact pinned commits): `npx tsc -p tsconfig.json --noEmit` found one error, `new Promise((resolve) => setTimeout(resolve, ...))` in `loadAndProbe` (`resolve` takes one argument, `setTimeout` wants `() => void`); fixed with `new Promise<void>((resolve) => setTimeout(() => resolve(), ...))`; afterwards exit 0. The 13 example Node tests pass. CI's `React Native typecheck` uses `tsconfig.build.json`, which leaves `example/` out, so CI does not cover these files. Still not run: Metro, Gradle, an emulator.

**[CN]** 类型检查（2026-12-19）：整个 React Native 包（含 `example/src/*.tsx` 与 `App.tsx`）首次对固定版本的库做了类型检查（`react-native` 0.88.0、TypeScript 6.0.3，CYLSearch / CYLTabBar / CollectionViewClassifyMenu 的 vendor 源码来自另一个检出，不是确切的固定提交）：`npx tsc -p tsconfig.json --noEmit` 发现一个错误，即 `loadAndProbe` 中的 `new Promise((resolve) => setTimeout(resolve, ...))`（`resolve` 需要一个参数，`setTimeout` 要求 `() => void`）；已改为 `new Promise<void>((resolve) => setTimeout(() => resolve(), ...))`，之后退出码为 0。example 的 13 个 Node 测试通过。CI 的 `React Native typecheck` 使用 `tsconfig.build.json`，它排除了 `example/`，因此 CI 不覆盖这些文件。仍未运行：Metro、Gradle、模拟器。

### Known gap: the state of a card is not a CVCM tag yet (Flutter) / 已知差距：卡片状态还不是 CVCM 标签（Flutter）

**[EN]** `docs/instructions/examples.md` rule 16 says every tag-shaped item is a CollectionViewClassifyMenu tag. On Android the state of a card (Not run, Passed, ...) is one; in the Flutter panel it is a small rounded label drawn by hand (`_Chip`). The text above that says "state as a CVCM tag" describes Android's behaviour and the target, not this panel. TODO (needs a run on a device or emulator, so it is not done here): show the state as a read-only CVCM tag per card, as `ReadOnlyTags` already does for the switches of the detail view.
**[CN]** `docs/instructions/examples.md` 第 16 条规定所有标签形状的元素都用 CollectionViewClassifyMenu 标签。Android 上卡片的状态（Not run、Passed 等）是 CVCM 标签；Flutter 面板中它是手绘的小圆角标签（`_Chip`）。上文“状态为 CVCM 标签”描述的是 Android 的行为和目标，不是本面板的现状。待办（需要在设备或模拟器上运行，因此此处未做）：像详情页的开关那样，用只读的 CVCM 标签显示每张卡片的状态。

## Showcase group (task 38, 2026-12-18) / 展示组（任务 38）

**[EN]** The panel has a first group above the scenarios: the **Showcase** (`showcase` of the shared file, details in [Example-Showcase.md](Example-Showcase.md)). It does not run probes: **Open demo** sets the demo's switches (every other live switch off), loads the page in the Browser tab and shows the **What to look at** banner; the person looks and taps. A demo that compares ON and OFF says how: `sideBySide` (two web views at once, `CYLExampleCompareActivity`) or `sequential` (the banner button flips the switch and reloads). Android and iOS so far; the panel opens scrolled to the top.
**[CN]** 面板在场景列表之上多了第一组：**展示（Showcase）**（共用文件的 `showcase`，详见 [Example-Showcase.md](Example-Showcase.md)）。它不运行探针：**Open demo** 设置示例的开关（其他可用开关一律关闭）、在 Browser 页加载页面并显示 **What to look at** 横幅，由人来看、来点。会对比开 / 关的示例会说明方式：`sideBySide`（同时两个 WebView，`CYLExampleCompareActivity`）或 `sequential`（横幅按钮切换开关并刷新）。目前有 Android 与 iOS；面板打开时回到顶部。

## iOS run of 2026-12-25 / 2026-12-25 的 iOS 运行

- **[EN]** iOS 26.5 simulator, one run. The panel now lists `localServerScenarios` and `dnsPollutionCases`; the self-check scenario also turns on `cookieSetHook` and `cookieGetHook`. `-CYLDemoRunScenario` also takes a group name and a comma separated list.
  - Self-check: 23 of 23. Local server: 6 of 8. DNS cases: 4 of 5 run; the other 9 are manual, not ported, left to a JVM test or need a typed IP.
  - Failed: `localEcho` (the form result stayed empty, fetch and XHR passed; cause not examined), `localStatus` (the 503 page loaded; the iOS browser showed no error page), `dnsPollutedLoopback` (the page loaded; cause not examined). Not run on a device.
- **[CN]** iOS 26.5 模拟器，运行一次。面板现在列出 `localServerScenarios` 与 `dnsPollutionCases`；自检场景同时开启 `cookieSetHook` 与 `cookieGetHook`。`-CYLDemoRunScenario` 也接受分组名和逗号分隔的列表。
  - 自检：23/23。本地服务：6/8。DNS 用例：运行 5 个，通过 4 个；另外 9 个为手动、未移植、由 JVM 测试覆盖或需要手填 IP。
  - 失败：`localEcho`（表单结果一直为空，fetch 与 XHR 通过；原因未排查）、`localStatus`（503 页面正常加载，iOS 浏览器未显示错误页）、`dnsPollutedLoopback`（页面打开了；原因未排查）。未在真机上运行。

- **[EN]** Later the same day, causes measured and the panel changed: a failed probe is now asked again for up to 10 s (the echo form's hidden frame can load after the probes; with the answer delayed 3 s the old check failed the same way, and a lost body still fails), and each DNS case gets its own non-persistent data store (after the baseline, `github.com` loaded without the proxy getting a CONNECT). Local server: 7 of 8 (`localStatus` remains). DNS cases: 5 of 5 run.
- **[CN]** 同日晚些时候测得原因并修改了面板：失败的检查项现在会重新查询，最长 10 秒（回显表单的隐藏框架可能在检查之后才加载完；把应答延迟 3 秒时旧的检查以同样方式失败，请求体丢失时仍判失败）；每个 DNS 用例使用自己的非持久化数据存储（基线用例之后，`github.com` 不经代理收到 CONNECT 就能加载）。本地服务：7/8（剩 `localStatus`）。DNS 用例：运行的 5 个全部通过。
