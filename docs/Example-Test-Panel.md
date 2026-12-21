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

**TODO (not verified) / 未验证：** the effect of `cronetTransport`, `webViewPool`, `eventLog` (no event was shown),
`removeCookiesMissingInWebView`, `offlinePackage` and the three page-rule switches; an origin rule typed into a field;
the hook on a POST (`githubLoginPost`); a device; screenshots in the image repository.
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

**[EN]** New top-level key `localServerScenarios` in the shared file (other platforms read only `toggles` and `scenarios` and ignore it): `id`, `title`, `path` (against `http://127.0.0.1:{port}`) or `url` with `{port}`, `switches` (id to true / false; the true ones run), optional `mapping` (host to IP), optional `expectLoadFail` (a failed load is the pass), `situation` / `expect` / `proves` (en and cn), page `probes` (same operators). Android reads it and lists the group **Local server** after the scenarios; the others: iOS TODO (Mac), Flutter, React Native, HarmonyOS TODO, Mini Program impossible (no listening sockets). See [Local-Server.md](Local-Server.md). Android state: done, 8 of 8 scenarios run on the emulator.
**[CN]** 共用文件新增顶层键 `localServerScenarios`（其他平台只读 `toggles` 与 `scenarios`，忽略它）：`id`、`title`、`path`（相对 `http://127.0.0.1:{port}`）或带 `{port}` 的 `url`、`switches`（id 对应 true / false，true 的运行时开启）、可选 `mapping`（域名到 IP）、可选 `expectLoadFail`（加载失败即通过）、`situation` / `expect` / `proves`（中英文）、页面 `probes`（运算符相同）。Android 已读取并在场景之后列出“Local server”组；其他平台：iOS 待办（Mac），Flutter、React Native、HarmonyOS 待办，小程序无法实现（不能监听 socket）。见 [Local-Server.md](Local-Server.md)。Android：已完成，8 个场景均在模拟器上运行。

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
| Flutter, React Native | same panel on the host APIs named in `api` | Windows session |
| HarmonyOS, Mini Program | same panel; unserved switches show their `notReady` reason | Windows session |

Hand-off prompt (copy as is) / 转交提示：
"Implement the Test panel of docs/Example-Test-Panel.md on your platform: read
Example-Shared/catalog/cyl_webview_scenarios.json, a top-right Test button, one CVCM tag per switch, CYLSearch for
inputs, run a scenario with its runWith switches and show each probe. Public API only; compile check only; record
evidence in docs/Examples.md."

## Mini Program status / 小程序状态

**[EN]** partial (compile and node tests only, DevTools not run): the Test tag and panel are written (`pages/test`); 13 of 13 switches are disabled with the `notReady.miniProgram` reason (a web-view cannot be scripted; no library API); scenarios open their url; probes are shown as unavailable with the reason, not evaluated. Evidence: 92 node tests pass, details in `docs/Examples.md`.
**[CN]** 部分完成（仅编译与 node 测试，未运行开发者工具）：已写 Test 标签与面板（`pages/test`）；13 个开关全部以 `notReady.miniProgram` 原因显示为不可用（web-view 无法被脚本控制，库无对应 API）；场景打开其 url；探针显示为“不可用”并给出原因，未求值。证据：92 个 node 测试通过，详见 `docs/Examples.md`。
## Platform status / 平台状态

| Platform | State | Evidence |
|:---|:---|:---|
| HarmonyOS | partial (2026-12-18) | Test button, 13 disabled switches with `notReady`, scenarios with page and cookie probes: `hvigorw assembleHap` `CompileArkTS` finished without error; packaging failed (`spawn java ENOENT`); not run on the emulator. [EN] No switch is live: the data file has no HarmonyOS `api`. [CN] 没有可用开关：数据文件没有鸿蒙 `api`。 See [Examples.md](Examples.md), "HarmonyOS: Test panel". |
## Status: React Native (2026-12-18) / 状态：React Native

| Platform | State | Evidence |
|:---|:---|:---|
| React Native (`CrossPlatform/react-native-cylwebview/example`) | partial: Test button, panel and scenario runner written; 3 of 13 switches live (`ajaxHook`, `webViewPool`, `hostMapping`), 10 disabled with their reason; native probes skipped | Node tests of the pure logic and the shared data ran; `tsc`, Gradle and an emulator run did not (docs/Examples.md, "Test panel, React Native") |

**[CN]** React Native：部分完成。测试按钮、面板与场景运行器已编写；13 个开关中 3 个可用（`ajaxHook`、`webViewPool`、`hostMapping`），10 个禁用并显示原因；原生探针跳过。证据：纯逻辑与共享数据的 Node 测试已运行；`tsc`、Gradle 与模拟器运行未做。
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
