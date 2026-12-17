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
| Platform UI (top-right button, panel) written and run | 25 | 0: not written, see TODO |
| **Total** | 100 | **72** |

TODO (missing points, `DONE` only at 100): the Test panel UI on every platform (iOS for the Mac session; Android, Flutter,
React Native, HarmonyOS, Mini Program for the Windows session); the native probe `appStoreHasSession`; the switches run
on a device; the POST scenario (needs a throwaway test account); remote delivery of the bridge script (no library API).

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
| iOS (`CYLWebViewControllerDemo`) | Test button in the Browser tab's navigation bar, panel of CVCM tags and scenarios from the JSON, native probe through `CYLWebViewCookieManager` | Mac session |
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

## Panel v2: Flutter / 面板 v2：Flutter (2026-12-18, branch `feat/panel-v2-flutter`)

**[EN]** State: **partial** (written, `flutter analyze --no-pub` clean, 15 Dart tests passed incl. 5 new logic tests; not built, not run on a device). Built from the five points of the Panel v2 brief, not from the Android Kotlin classes (the branch `feat/android-panel-v2` was not on the remote yet), so wording may differ slightly from Android.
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
