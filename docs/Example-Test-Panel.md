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
| iOS (`CYLWebViewControllerDemo`) | Test button in the Browser tab's navigation bar, panel of CVCM tags and scenarios from the JSON, native probe through `CYLWebViewCookieManager` | Mac session |
| Android (`Example-Android/app`) | same panel; switches map to `CYLJSBridgeEngine.isAjaxHookEnabled`, `CYLWebViewHttpDns.enable/disable`, `CYLWebViewContainer.usesWebViewPool` | **partial (2026-12-18)**: written and built; unit tests 3/3; on the emulator the panel opens from the top-right Test item and `githubLogin` passed 8/8. Live: `ajaxHook`, `hostMapping`, `webViewPool` (next Browser view); the other ten disabled with the file's reason. Not run: the other scenarios, the off-switch comparison, a typed `host=ip`, the pool switch. Evidence in [Examples.md](Examples.md), "Android Test panel". [CN] 部分完成：已编写并构建，单元测试 3/3，模拟器上 `githubLogin` 8/8 通过；其余场景、关闭开关对照、`host=ip`、复用池开关未运行。 |
| Flutter, React Native | same panel on the host APIs named in `api` | Windows session |
| HarmonyOS, Mini Program | same panel; unserved switches show their `notReady` reason | Windows session |

Hand-off prompt (copy as is) / 转交提示：
"Implement the Test panel of docs/Example-Test-Panel.md on your platform: read
Example-Shared/catalog/cyl_webview_scenarios.json, a top-right Test button, one CVCM tag per switch, CYLSearch for
inputs, run a scenario with its runWith switches and show each probe. Public API only; compile check only; record
evidence in docs/Examples.md."
