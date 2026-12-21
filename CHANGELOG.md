# Changelog

## Unreleased
- **[EN]** iOS `CYLLocalServer` (review of #57): a route prefix matches whole path segments (`/echo` no longer answers `/echoes`); a failed restart after the app returns from the background is kept for the next `start()` instead of dropped; the demo `/status/<n>` accepts only 200–599; stale "not compiled" notes removed. Compile-checked by CI only.
  **[CN]** iOS `CYLLocalServer`（#57 评审）：路由前缀按完整路径段匹配；App 回到前台时重启失败会留给下一次 `start()`；演示的 `/status/<n>` 只接受 200–599；删除过时的“未编译”说明。仅由 CI 编译检查。

- **[EN]** HarmonyOS: `CYLWebViewPreloader` (engine warm-up, preconnect, page prefetch; ArkWeb has no reusable Web instance, so this is not an instance pool) and `CYLWebHostMapping` (a local CONNECT proxy on `TCPSocketServer` plus `ProxyController.applyProxyOverride`, HTTPDNS for ArkWeb pages), **UNVERIFIED static code** (task 33): the rules and the proxy session have 9 node tests; **compiled with `hvigorw assembleHap` (2026-12-19, BUILD SUCCESSFUL, head `b85b0a5`)**, `hostMapping` run on the emulator (githubLogin 9 of 9 with a GitHub IP, `ERR_TUNNEL_CONNECTION_FAILED` with a wrong IP), `webViewPool` and a device not run. See [docs/HarmonyOS-Pool-HostMapping.md](docs/HarmonyOS-Pool-HostMapping.md).
- **[CN]** 鸿蒙：`CYLWebViewPreloader`（引擎预热、预连接、页面预取；ArkWeb 没有可复用的 Web 实例，因此不是实例池）与 `CYLWebHostMapping`（`TCPSocketServer` 上的本地 CONNECT 代理加 `ProxyController.applyProxyOverride`，ArkWeb 页面的 HTTPDNS），**未验证的静态代码**（任务 33）：规则与代理会话有 9 个 node 测试；**已用 `hvigorw assembleHap` 编译通过（2026-12-19，BUILD SUCCESSFUL）**，`hostMapping` 已在模拟器运行（GitHub IP 时 githubLogin 9/9，错误 IP 时 `ERR_TUNNEL_CONNECTION_FAILED`），`webViewPool` 与真机未运行。见 [docs/HarmonyOS-Pool-HostMapping.md](docs/HarmonyOS-Pool-HostMapping.md)。
- **[EN]** HarmonyOS default Ajax transport: at most 6 `net.http` clients at once, the rest wait in order (UNVERIFIED on a run; compiled together with the hook, see `docs/HarmonyOS-Parity.md`). **[CN]** HarmonyOS 默认 Ajax 传输层：同时最多 6 个 `net.http` 客户端，其余按顺序等待（未在运行中验证；已随 hook 一起编译，见 `docs/HarmonyOS-Parity.md`）。
- **[EN]** iOS: `CYLLocalServer` on Network.framework `NWListener` in a new SwiftPM target / product `CYLLocalServerKit` (the library `CYLWebViewController` stays server-free): bound to 127.0.0.1 with a system port, `start(token:)` waits until `.ready`, `stop()`, `port`, `origin(host:)`, longest-prefix routes, `assetRoute` (MIME, `..` refused), token, repeated `Set-Cookie`, restart on foreground; the demo gets the Android example routes (`CYLExampleLocalServer`), two home rows and `NSAllowsLocalNetworking`; 13 XCTest cases. **Written without a Swift toolchain; compiled by CI on a macOS runner (library, demo app) and the 13 XCTest cases passed on an iOS simulator there (run 50181726793); NOT run in the demo app or on a device**; the owner's remaining test steps are in [docs/Local-Server.md](docs/Local-Server.md) (task 34). The Test panel group waits for the Mac-side panel.
- **[CN]** iOS：基于 Network.framework `NWListener` 的 `CYLLocalServer`，放在新的 SwiftPM target / product `CYLLocalServerKit`（库 `CYLWebViewController` 仍不含服务器）：绑定 127.0.0.1 与系统端口，`start(token:)` 等到 `.ready`，`stop()`、`port`、`origin(host:)`、最长前缀路由、`assetRoute`（MIME、拒绝 `..`）、令牌、重复 `Set-Cookie`、回到前台时重启；演示应用获得 Android 示例的路由（`CYLExampleLocalServer`）、首页两个条目与 `NSAllowsLocalNetworking`；13 个 XCTest 用例。**在没有 Swift 工具链的机器上编写；CI 已在 macOS 上编译（库、演示应用），13 个 XCTest 用例在那里的 iOS 模拟器上通过（run 50181726793）；未在演示应用或真机中运行**；负责人剩余的测试步骤见 [docs/Local-Server.md](docs/Local-Server.md)（任务 34）。测试面板组等待 Mac 端的面板。
- **[EN]** Android core, review items of #60: `CYLLocalServer` keeps the request log under one lock (no over-trimming from several handler threads). CI: new job `android-r8` builds `:app:assembleMinified` (a debug-signed `minified` build type with R8 on), which guards `cylwebview/consumer-rules.pro`. Not done: emulator A to H on this head and the `shrinkResources` crash (see the PR).
- **[CN]** Android 核心，#60 的评审项：`CYLLocalServer` 用同一把锁维护请求记录（多个处理线程下不会过度裁剪）。CI：新增 `android-r8` 任务，构建 `:app:assembleMinified`（开启 R8、使用 debug 签名的 `minified` 构建类型），守住 `cylwebview/consumer-rules.pro`。未完成：此提交上的模拟器 A 至 H 与 `shrinkResources` 崩溃（见 PR）。
- **[EN]** React Native `CYLWebViewHttpDns`: `setFallbackToSystemDns` is optional on the native type (an older native module without it still enables); a failed `enable` (false or thrown) puts the flag back to the value this API set before (default true). Tested in `src/__tests__/CYLWebViewHttpDns.test.mjs`.
- **[CN]** React Native `CYLWebViewHttpDns`：原生类型中 `setFallbackToSystemDns` 为可选（没有它的旧原生模块仍可启用）；`enable` 失败（返回 false 或抛错）时，把开关恢复为本 API 之前设置的值（默认 true）。测试在 `src/__tests__/CYLWebViewHttpDns.test.mjs`。
- **[EN]** React Native: `CYLWebViewHttpDns.setFallbackToSystemDns` and `enable(map, { fallbackToSystemDns })` over the new Android option (native method `setFallbackToSystemDns`); the example panel applies the case field `fallbackToSystemDns` (DNS case B off, default restored after the run), so B no longer opens through the system DNS and behaves like Android. Node tests with a fake native module and for the panel logic (15 pass); the changed files pass `tsc --strict`; the Kotlin module and the panel `.tsx` were not compiled (no Gradle or Metro run).
- **[CN]** React Native：在新的 Android 选项之上新增 `CYLWebViewHttpDns.setFallbackToSystemDns` 与 `enable(map, { fallbackToSystemDns })`（原生方法 `setFallbackToSystemDns`）；示例面板应用用例字段 `fallbackToSystemDns`（DNS 用例 B 关闭，运行后恢复默认值），因此 B 不再经系统 DNS 打开，与 Android 表现一致。使用假原生模块的 node 测试与面板逻辑测试（15 项通过）；改动的文件通过 `tsc --strict`；Kotlin 模块与面板 `.tsx` 未编译（没有运行 Gradle 或 Metro）。
- **[EN]** Android: `CYLWebViewHttpDns.fallbackToSystemDns` (default true; applies to the running proxy and a later one; `docs/HTTPDNS-Android.md`). DNS case B now runs with it off (new optional case field `fallbackToSystemDns` in `cyl_webview_scenarios.json`, checked by `scripts/shared-scenarios.test.js`), so it fails the same way on every platform and clean network; case D keeps it on and says so; the Android panel sets it before a run and restores the default. Texts of B and D rewritten (`docs/Example-DNS-Pollution.md`, task 37).
- **[CN]** Android：新增 `CYLWebViewHttpDns.fallbackToSystemDns`（默认 true；作用于正在运行的代理和之后创建的代理；`docs/HTTPDNS-Android.md`）。DNS 用例 B 现在关闭它运行（`cyl_webview_scenarios.json` 新增可选用例字段 `fallbackToSystemDns`，由 `scripts/shared-scenarios.test.js` 校验），因此在各平台、干净网络上失败的方式一致；用例 D 保持开启并说明；Android 面板运行前设置、运行后恢复默认值。B 与 D 的文字已重写（`docs/Example-DNS-Pollution.md`，任务 37）。
- **[EN]** React Native example: fixed the one type error of the Test panel (`setTimeout(resolve, ...)` in `loadAndProbe`) found by the first `tsc` run over `example/src` and `App.tsx`; the package now type-checks clean.
- **[CN]** React Native 示例：修复测试面板唯一的类型错误（`loadAndProbe` 中的 `setTimeout(resolve, ...)`），它在首次对 `example/src` 与 `App.tsx` 运行 `tsc` 时发现；整个包现在类型检查通过。
- **[EN]** React Native Test panel v2: a 30 s timeout is its own result "Timed out" (`timedOut` of the run, shared with the Android wording), never a pass for `expectLoadFail`; the empty switch list says "None: every switch is off for this scenario." The late end of a previous page already could not end a run here (the wait matches the address by origin, and `about:blank` first). Node tests added (26 pass); `tsc --strict` on the logic files.
- **[CN]** React Native 测试面板 v2：30 秒超时是单独的结果“Timed out（超时）”（运行的 `timedOut`，措辞与 Android 相同），对 `expectLoadFail` 绝不算通过；空开关列表显示 “None: every switch is off for this scenario.”。上一个页面迟到的结束事件在这里本来就不能结束本次运行（等待按地址的 origin 匹配，且先加载 `about:blank`）。新增 node 测试（26 项通过）；逻辑文件通过 `tsc --strict`。
- **[EN]** Flutter: `CYLWebViewHttpDns.setFallbackToSystemDns` and `enable(..., fallbackToSystemDns:)` over the new Android option; the example panel applies the case field `fallbackToSystemDns` (DNS case B off, default restored after the run), so B no longer opens through the system DNS and behaves like Android. Dart tests (mocked channel, panel logic); `flutter analyze --no-pub` clean; the Kotlin plugin change was not compiled.
- **[CN]** Flutter：在新的 Android 选项之上新增 `CYLWebViewHttpDns.setFallbackToSystemDns` 与 `enable(..., fallbackToSystemDns:)`；示例面板应用用例字段 `fallbackToSystemDns`（DNS 用例 B 关闭，运行后恢复默认值），因此 B 不再经系统 DNS 打开，与 Android 表现一致。Dart 测试（模拟 channel、面板逻辑）；`flutter analyze --no-pub` 无问题；Kotlin 插件的改动未编译。
- **[EN]** Flutter example Android build: fixed `Namespace 'com.cyl.tabbar' is used in multiple modules` (the follow-up of #46). `example/android/settings.gradle.kts` sets `cylAndroidRoot` for the `cyl_tab_bar_controller` plugin only (to a folder without `cyltabbar/src/main/kotlin`), so the plugin uses the published coordinate, which the included build already resolves to `:cyltabbar`; the sources are built once. Verified: `flutter build apk --debug --no-pub` of the example succeeds. Not run: the app on an emulator or device.
- **[CN]** Flutter 示例 Android 构建：修复 `Namespace 'com.cyl.tabbar' is used in multiple modules`（#46 的后续）。`example/android/settings.gradle.kts` 只对 `cyl_tab_bar_controller` 插件设置 `cylAndroidRoot`（指向没有 `cyltabbar/src/main/kotlin` 的目录），插件因此使用已发布的坐标，而 included build 已把它解析为 `:cyltabbar`；源码只构建一次。已验证：示例的 `flutter build apk --debug --no-pub` 成功。未运行：模拟器或设备上的应用。
- **[EN]** Flutter Test panel v2: the late end of a previous page can no longer end a run (the wait takes the end of `about:blank` only while it waits for `about:blank`, and ignores it while it waits for the target, as Android's `blankFirst`); a 30 s timeout is its own result "Timed out", never a pass for `expectLoadFail`; the empty switch list says "None: every switch is off for this scenario." Dart tests added; `flutter analyze --no-pub` clean.
- **[CN]** Flutter 测试面板 v2：上一个页面迟到的结束事件不再能结束本次运行（等待 `about:blank` 时只认它自己的结束，等待目标页面时忽略它，同 Android 的 `blankFirst`）；30 秒超时是单独的结果“Timed out（超时）”，对 `expectLoadFail` 绝不算通过；空开关列表显示 “None: every switch is off for this scenario.”。新增 Dart 测试；`flutter analyze --no-pub` 无问题。
- **[EN]** Android Test panel v2: a run that neither finishes nor fails in 30 s is now its own result, "Timed out" (never a pass, not even for `expectLoadFail`: a hanging page is not a refused one; before, the limit counted as "Page did not load: expected"), with `CYLPanelRun.timedOut` and a JVM test; the detail view of a scenario with no switch on says "None: every switch is off for this scenario." instead of "needs no switch" (`docs/Example-Test-Panel.md`).
- **[CN]** Android 测试面板 v2：30 秒内既没有结束也没有失败的运行现在是单独的结果“Timed out（超时）”（绝不算通过，即使有 `expectLoadFail`：一直挂起的页面不等于被拒绝的页面；此前该上限被计为“Page did not load: expected”），新增 `CYLPanelRun.timedOut` 与 JVM 测试；没有开启任何开关的场景，详情页显示 “None: every switch is off for this scenario.”，不再写 “needs no switch”（`docs/Example-Test-Panel.md`）。
- **[EN]** Android example: Test panel v2 (task 34, `docs/Example-Test-Panel.md` section Panel v2). Scenario cards (title by device language, one sentence, state as a CVCM tag) for the real pages, the local server and the DNS pollution cases; a detail view (what happens / what you should see / what it proves, the switches as CVCM tags, the mapping in CYLSearch); a **Compare ON vs OFF** button that runs a scenario with its key switch on and off and shows two columns with a tick or cross per check and a one-line verdict; manual cases as a checklist with I saw it / I did not; a summary strip with Run all automated (30 s per scenario). Logic in `CYLExamplePanelModel.kt` with 7 JVM tests; optional `compareSwitch` / `expectLoadFail` in the shared file (validated in CI). On the emulator: local DNS case ON 2/2, OFF 0/2; echo and GitHub login same with the Ajax hook off; Run all 16 scenarios, 15 passed, DNS case B failed (the library falls back to the system DNS, the case text says the page must not open). Other platforms are TODO.
- **[CN]** Android 示例：测试面板 v2（任务 34，`docs/Example-Test-Panel.md` 的 Panel v2 一节）。真实页面、本地服务、DNS 污染用例都是场景卡片（标题随设备语言、一句话、状态为 CVCM 标签）；详情页（发生了什么 / 你应该看到什么 / 它证明什么，开关用 CVCM 标签，映射用 CYLSearch）；**对比开 / 关** 按钮：以关键开关开启和关闭各运行一次，显示两列、每项检查一个对勾或叉号和一行结论；手动用例为带“我看到了 / 我没看到”的清单；汇总条带“全部自动运行”（每个场景 30 秒）。逻辑在 `CYLExamplePanelModel.kt`，7 个 JVM 测试；共用文件新增可选 `compareSwitch` / `expectLoadFail`（CI 校验）。模拟器上：本地 DNS 用例开 2/2、关 0/2；回显与 GitHub 登录在关闭 Ajax 钩子后结果相同；全部运行 16 个场景，15 通过，DNS 用例 B 失败（库回退到系统 DNS，而用例文字写页面不应打开）。其他平台待办。

- **[EN]** React Native example: Test panel v2. Scenarios and DNS cases are cards with a status chip (Not run / Passed / Failed / Manual / Not ported / Not available here), a detail view (what happens, what you should see, what it proves, the switches as live tags, the host mapping in a CYLSearch field), "Compare ON vs OFF" with two columns and a verdict line, a checklist for manual cases, and a strip with "Run all automated". Pure logic in `example/src/cylPanelV2Logic.ts` (6 node tests pass; `tsc --strict` clean for it and for the panel against the library sources); not run on an emulator.
- **[CN]** React Native 示例：测试面板 v2。场景与 DNS 用例是带状态标签（未运行 / 通过 / 失败 / 手动 / 未移植 / 本平台不可用）的卡片，详情页（发生了什么、应该看到什么、证明了什么、开关标签、CYLSearch 中的主机映射）、两列并排并带结论行的 "Compare ON vs OFF"、手动用例的检查清单，以及带 "Run all automated" 的统计条。纯逻辑在 `example/src/cylPanelV2Logic.ts`（6 个 node 测试通过；它与面板对照库源码的 `tsc --strict` 均无错误）；未在模拟器上运行。
- **[EN]** React Native example: Test panel v2 aligned with the Android panel v2 (PR #61, 2026-12-18): same statuses (Not run / Passed / Failed / Manual / Not ported; "Not available here" is gone), summary strip, verdict sentences, plain-word checks with the value found, the load as the first row, `expectLoadFail` and `compareSwitch` from the shared file, `about:blank` before each run, 30 s per run, I saw it / I did not checklist, `<real IP>` refusal and the Run all queue; the cards now include the 8 local server scenarios (Not run, "Cannot run yet"). The logic is in `cylPanelV2Logic.ts` with 9 Node tests.
- **[CN]** React Native 示例：测试面板 v2 与 Android 面板 v2（PR #61，2026-12-18）对齐：状态相同（Not run / Passed / Failed / Manual / Not ported，取消 "Not available here"）、汇总条、结论句、带找到的值的白话检查项、“页面是否加载”为第一行、使用共用文件的 `expectLoadFail` 与 `compareSwitch`、每次运行前加载 `about:blank`、每次运行 30 秒、I saw it / I did not 清单、`<real IP>` 拒绝提示与 Run all 队列；卡片现包含 8 个本地服务场景（Not run，"Cannot run yet"）。逻辑在 `cylPanelV2Logic.ts`，有 9 个 Node 测试。
- **[EN]** Flutter example: Test panel v2. Scenario cards with a status chip (Not run / Passed / Failed / Manual / Not ported / Not available here), a detail view (what happens, what you should see, what it proves, the switches, host mapping prefilled), `Compare ON vs OFF` with two columns and a summary, a manual checklist, and a Passed / Failed / Not run strip with `Run all automated`. Pure logic in `example/lib/cyl_example_panel_logic.dart` with tests. Aligned with the Android panel v2 (PR #61, 2026-12-18): same status wording (`✓ Passed` / `✗ Failed`), verdict sentences (`ON 4/4, OFF 2/4: the switch matters (changed: form, fields)`, `Same result (ON 4/4, OFF 4/4): this switch does not matter here`, `Page did not load: expected`), the page-loads first row, `expectLoadFail` and `compareSwitch` of the shared file, `about:blank` before each run, Run all rules, refusal messages and group headings; kept for Flutter: `Not available here` for cases that need Android's local server and native probes shown as skipped.
- **[CN]** Flutter 示例：测试面板 v2。带状态标签（未运行 / 通过 / 失败 / 人工 / 未移植 / 此处不可用）的场景卡片，详情页（发生什么、应看到什么、证明什么、所用开关、预填域名映射），两列并排并给出结论的“开/关对照”，人工清单，以及带“Run all automated”的通过 / 失败 / 未运行汇总条。纯逻辑在 `example/lib/cyl_example_panel_logic.dart`，附测试。已与 Android 面板 v2（PR #61，2026-12-18）对齐：状态文字（`✓ Passed` / `✗ Failed`）、结论句子（`ON 4/4, OFF 2/4: the switch matters (changed: form, fields)`、`Same result (ON 4/4, OFF 4/4): this switch does not matter here`、`Page did not load: expected`）、首行“页面是否加载”、共用文件的 `expectLoadFail` 与 `compareSwitch`、每次运行前加载 `about:blank`、全部运行规则、拒绝运行提示与分组标题；Flutter 保留：需要 Android 本地服务的用例显示 `Not available here`，原生检查显示为跳过。

- **[EN]** Android core: a certificate error on the main frame now shows the component's error page (`CYLWebViewContainer.onReceivedSslError`, words in `CYLSslErrorText`, 2 JVM tests); it was a blank page without any callback. Example: `/echo` answers `sentBy` (`app` or `web view`) and the Showcase Ajax inspector shows it, so hook ON and OFF differ on Android. Checked on the emulator: the error page against a local self-signed server, `sent by` ON / OFF, dark mode of `bridge`, `cookies`, `sso`, `network` (no change needed). `docs/Example-Showcase.md` has its Chinese text in every section; the root README names the Showcase.
- **[CN]** Android 核心：主框架上的证书错误现在显示组件的错误页（`CYLWebViewContainer.onReceivedSslError`，文字在 `CYLSslErrorText`，2 个 JVM 测试）；此前是没有任何回调的空白页。示例：`/echo` 返回 `sentBy`（`app` 或 `web view`），Showcase 的 Ajax 检查器显示它，因此 Android 上钩子开启与关闭有了差别。已在模拟器上验证：对本机自签名服务的错误页、开启 / 关闭的 `sent by`、`bridge`、`cookies`、`sso`、`network` 的深色模式（无需修改）。`docs/Example-Showcase.md` 每一节都有中文文本；根 README 提到了 Showcase。
- **[EN]** Android example: the Showcase (task 38, `docs/Example-Showcase.md`), the first group of the Test panel. Nine demo sites that make a feature visible: our own pages in `Example-Shared/web/showcase/` on the app's own server (where did my request go with the host mapping on and off, Ajax inspector, JSBridge playground, cookie jar, single sign-on chain, slow network and errors; bilingual, dark mode, one `withToken` snippet, only routes of the Android server, which the iOS and HarmonyOS servers of #57 and #62 also have) and three real sites (GitHub login, an httpbin redirect with a cookie, a plain http page that the component's error page answers). Cards with a promise, the switches as CVCM tags and Open demo; a dismissable "What to look at" banner; ON / OFF side by side for the Ajax inspector (`CYLExampleCompareActivity`, two web views, the hook is per web view) and one after the other with a banner button for the host mapping (process wide) and the Browser tab's Ajax hook. Data: `showcase` in `cyl_webview_scenarios.json`, validated in `scripts/shared-scenarios.test.js` (16 tests); 7 JVM tests; every demo looked at on the emulator. `local/sso.html` shows each hop as a card (ids kept). Found, not fixed: a certificate error shows nothing (no `onReceivedSslError` in the core). Other platforms are TODO.
- **[CN]** Android 示例：展示（Showcase，任务 38，`docs/Example-Showcase.md`），测试面板的第一组。九个让功能看得见的演示网站：我们自己的页面在 `Example-Shared/web/showcase/`、由 App 自带的服务提供（主机映射开 / 关下“请求去了哪里”、Ajax 检查器、JSBridge 试验场、Cookie 罐、单点登录链、慢网络与错误；双语、深色模式、统一的 `withToken` 代码、只用 Android 服务的路由，#57 与 #62 的 iOS 与 HarmonyOS 服务也有这些路由），以及三个真实网站（GitHub 登录、带 Cookie 的 httpbin 重定向、由组件错误页回应的明文 http 页面）。卡片含承诺、用 CVCM 标签显示的开关和 Open demo；可隐藏的“What to look at”横幅；Ajax 检查器的开 / 关并排显示（`CYLExampleCompareActivity`，两个 WebView，钩子属于单个 WebView），主机映射（作用于整个进程）与 Browser 页的 Ajax 钩子则先后各一次并用横幅按钮切换。数据：`cyl_webview_scenarios.json` 的 `showcase`，由 `scripts/shared-scenarios.test.js` 校验（16 项）；7 个 JVM 测试；每个示例都在模拟器上看过。`local/sso.html` 把每一跳显示为卡片（保留 id）。发现但未修复：证书错误时什么都不显示（核心没有 `onReceivedSslError`）。其他平台待办。
- **[EN]** Android example server token, tests: a JVM test runs the real `CYLExampleLocalServer` object (`startWithoutPages`, `stopForTest`) and expects 403 without its token on every route; the `/web/` prefix needs the token; `scripts/shared-scenarios.test.js` checks the referrer meta of the four pages, the link and form rewriting, and `token={token}` of the local `dnsPollutionCases`.
- **[CN]** Android 示例服务令牌，测试：JVM 测试运行真实的 `CYLExampleLocalServer` 对象（`startWithoutPages`、`stopForTest`），在没有令牌时每条路由都应返回 403；`/web/` 前缀需要令牌；`scripts/shared-scenarios.test.js` 检查四个页面的 referrer meta、链接与表单的改写，以及本地 `dnsPollutionCases` 的 `token={token}`。
- **[EN]** Example (token server): the four shared pages send no Referer (`<meta name="referrer" content="no-referrer">`, the token is in their address); the redirect handlers go through `CYLExampleLocalServer.redirectWithToken`; tests for a wrong token on every step of the `/sso` chain.
- **[CN]** 示例（令牌服务）：四个共享页面不发送 Referer（令牌在它们的地址里）；重定向处理器统一走 `CYLExampleLocalServer.redirectWithToken`；新增 `/sso` 链每一步错误令牌的测试。
- **[EN]** Android example: the local server now runs with `CYLLocalServer.randomToken()` (task 35). The panel resolves `{token}` in scenario URLs, the shared pages (`Example-Shared/web/local/*.html`, `dns/burst.html`) carry the `token` of their address into every request and link (no token: unchanged), the `/sso/*` redirects copy it into `Location`. No core change; works with the pre-Ktor and the Ktor core. JVM tests for the placeholder, the redirect copy and the 403 without a token; `shared-scenarios.test.js` checks `{token}` and the page snippet. Still open: an app that can read the WebView address or sniff loopback is not stopped (`docs/Local-Server.md`).
- **[CN]** Android 示例：本地服务现在使用 `CYLLocalServer.randomToken()`（任务 35）。面板解析场景 URL 中的 `{token}`，共用页面（`Example-Shared/web/local/*.html`、`dns/burst.html`）把自己地址里的 `token` 带进每个请求与链接（没有令牌则不变），`/sso/*` 重定向把它复制进 `Location`。核心不变；预 Ktor 与 Ktor 核心都可用。新增占位符、重定向复制、无令牌 403 的 JVM 测试；`shared-scenarios.test.js` 检查 `{token}` 与页面代码。仍未解决：能读取 WebView 地址或嗅探回环的 App 挡不住（`docs/Local-Server.md`）。
- **[EN]** Android example: Test panel v2 (task 34, `docs/Example-Test-Panel.md` section Panel v2). Scenario cards (title by device language, one sentence, state as a CVCM tag) for the real pages, the local server and the DNS pollution cases; a detail view (what happens / what you should see / what it proves, the switches as CVCM tags, the mapping in CYLSearch); a **Compare ON vs OFF** button that runs a scenario with its key switch on and off and shows two columns with a tick or cross per check and a one-line verdict; manual cases as a checklist with I saw it / I did not; a summary strip with Run all automated (30 s per scenario). Logic in `CYLExamplePanelModel.kt` with 8 JVM tests; optional `compareSwitch` / `expectLoadFail` in the shared file (validated in CI). On the emulator: local DNS case ON 2/2, OFF 0/2; echo and GitHub login same with the Ajax hook off; Run all 16 scenarios, 15 passed, DNS case B failed (the library falls back to the system DNS, the case text says the page must not open). Other platforms are TODO.
- **[CN]** Android 示例：测试面板 v2（任务 34，`docs/Example-Test-Panel.md` 的 Panel v2 一节）。真实页面、本地服务、DNS 污染用例都是场景卡片（标题随设备语言、一句话、状态为 CVCM 标签）；详情页（发生了什么 / 你应该看到什么 / 它证明什么，开关用 CVCM 标签，映射用 CYLSearch）；**对比开 / 关** 按钮：以关键开关开启和关闭各运行一次，显示两列、每项检查一个对勾或叉号和一行结论；手动用例为带“我看到了 / 我没看到”的清单；汇总条带“全部自动运行”（每个场景 30 秒）。逻辑在 `CYLExamplePanelModel.kt`，8 个 JVM 测试；共用文件新增可选 `compareSwitch` / `expectLoadFail`（CI 校验）。模拟器上：本地 DNS 用例开 2/2、关 0/2；回显与 GitHub 登录在关闭 Ajax 钩子后结果相同；全部运行 16 个场景，15 通过，DNS 用例 B 失败（库回退到系统 DNS，而用例文字写页面不应打开）。其他平台待办。

- **[EN]** Android core: `CYLLocalServer` reads at most `maxConnections` request bodies at once (a `Semaphore` around the body read; test `onlyMaxConnectionsBodiesAreReadAtOnce`); `docs/Local-Server.md` says that the server was run only on an API 37 emulator.
- **[CN]** Android 核心：`CYLLocalServer` 同时最多读取 `maxConnections` 个请求体（读取外加 `Semaphore`；测试 `onlyMaxConnectionsBodiesAreReadAtOnce`）；`docs/Local-Server.md` 注明该服务只在 API 37 模拟器上运行过。
- **[EN]** Android core (task 35, owner decision 2026-12-18): `CYLLocalServer` now runs on the Ktor server with the CIO engine (3.3.5, the newest release built with Kotlin 2.2; the project stays on Kotlin 2.2.20) instead of its own socket code. The public API is unchanged and shows no Ktor type; the 8 existing JVM tests pass unchanged, 8 were added (16 in total: 413 for declared and chunked bodies over 8 MiB, malformed request = 400, `Content-Type` header overrides, request log capped at 200, `startAsync`; `start()` waits 3 s at most). Costs measured: +0.70 MiB in a minified release APK (+2.0 MiB unminified), +8,290 method references minified, `start()` 71 to 399 ms in a debug build on the emulator and 9 ms minified; Ktor, kotlinx-coroutines and slf4j are now `implementation` dependencies of the core (they reach the app's APK). New `cylwebview/consumer-rules.pro` (`-dontwarn java.lang.management.**`, without it R8 stops), `slf4j-nop` added to silence slf4j's "no providers" lines. Test panel groups A to H give the same results as before, in debug and minified builds. iOS (`NWListener`), the Flutter / React Native / HarmonyOS wrappers are TODO. See [docs/Local-Server.md](docs/Local-Server.md).
- **[CN]** Android 核心（任务 35，负责人 2026-12-18 的决定）：`CYLLocalServer` 现在运行在 Ktor server 的 CIO 引擎上（3.3.5，用 Kotlin 2.2 构建的最新版本；项目仍使用 Kotlin 2.2.20），不再用自己的 socket 代码。公开 API 不变且不出现 Ktor 类型；原来的 8 项 JVM 测试不改全部通过，新增 8 项（共 16 项：声明与分块请求体超过 8 MiB 返回 413、格式错误请求返回 400、`Content-Type` 头覆盖、请求记录上限 200、`startAsync`；`start()` 最多等 3 秒）。实测代价：R8 压缩的 release APK 增加 0.70 MiB（未压缩 +2.0 MiB），压缩后方法引用 +8,290，模拟器上调试版 `start()` 71 至 399 ms、压缩版 9 ms；Ktor、kotlinx-coroutines、slf4j 成为核心的 `implementation` 依赖（会进入 App 的 APK）。新增 `cylwebview/consumer-rules.pro`（`-dontwarn java.lang.management.**`，没有它 R8 会中止），并加入 `slf4j-nop` 以消除 slf4j 的“找不到 provider”输出。测试面板 A 至 H 组在调试版与压缩版中的结果与此前相同。iOS（`NWListener`）、Flutter / React Native / HarmonyOS 封装为待办。见 [docs/Local-Server.md](docs/Local-Server.md)。
- **[EN]** Android core (first version, replaced by the Ktor version above): `CYLLocalServer`, a small dependency-free HTTP server on JDK sockets (127.0.0.1 only, system port, routes by path prefix, optional token, `assetRoute` serving Android assets with MIME by extension incl. `.wasm`, `origin("127.0.0.1")` / `origin("localhost")` as two origins), for test pages and `http://localhost` needs; not NanoHTTPD / AndroidAsync (stale). Example: `CYLExampleLocalServer` with `/echo`, an SSO redirect chain over two origins, `/status`, `/slow`, `/cookie`, `/dns`; pages in `Example-Shared/web/local`; a Test panel group "Local server" from the new key `localServerScenarios` (8 scenarios, all run on the emulator); the example's Network Security Config moved from debug to main (adds `api.cyl.test`). Fixed in the panel: the Ajax hook switch showed a false "no web view" error. Docs: [docs/Local-Server.md](docs/Local-Server.md) (task 33). iOS, Flutter / React Native wrappers and HarmonyOS are TODO; Mini Program is impossible.
- **[CN]** Android 核心（第一版，已被上面的 Ktor 版本取代）：`CYLLocalServer`，基于 JDK socket 的无依赖小型 HTTP 服务（仅 127.0.0.1、系统分配端口、按路径前缀路由、可选令牌、`assetRoute` 从 Android assets 提供文件并按扩展名设置 MIME（含 `.wasm`）、`origin("127.0.0.1")` / `origin("localhost")` 两个来源），用于测试页面与 `http://localhost` 需求；不使用已停更的 NanoHTTPD / AndroidAsync。示例：`CYLExampleLocalServer`（`/echo`、跨两个来源的 SSO 重定向链、`/status`、`/slow`、`/cookie`、`/dns`）；页面在 `Example-Shared/web/local`；测试面板新增“Local server”组，数据来自新键 `localServerScenarios`（8 个场景，均已在模拟器上运行）；示例的 Network Security Config 由 debug 移到 main（新增 `api.cyl.test`）。面板中修复：Ajax 钩子开关的错误提示“no web view”。文档：[docs/Local-Server.md](docs/Local-Server.md)（任务 33）。iOS、Flutter / React Native 封装与 HarmonyOS 待办；小程序无法实现。
- **[EN]** Docs: HarmonyOS added to the local web server plan (`TCPSocketServer`, `WebSchemeHandler`, `ProxyController`), with a spike list; documentation only, nothing tried on HarmonyOS. See [docs/Local-Server-CrossPlatform.md](docs/Local-Server-CrossPlatform.md).
- **[CN]** 文档：把 HarmonyOS 加入本地 Web 服务方案（`TCPSocketServer`、`WebSchemeHandler`、`ProxyController`）并列出探针清单；仅文档，未在 HarmonyOS 上试过。见 [docs/Local-Server-CrossPlatform.md](docs/Local-Server-CrossPlatform.md)。
- **[EN]** Docs: Android has no official HTTP server (only sockets, `WebViewAssetLoader`, `ProxyController`, `NsdManager`); table in [docs/Local-Server.md](docs/Local-Server.md).
- **[CN]** 文档：Android 没有官方 HTTP 服务端（只有 socket、`WebViewAssetLoader`、`ProxyController`、`NsdManager`），对照表见 [docs/Local-Server.md](docs/Local-Server.md)。
- **[EN]** Docs: iOS as a web server with Network.framework (`NWListener`): answer, comparison with BSD sockets and GCDWebServer, rules and a hand-off for the Mac session, in [docs/Local-Server.md](docs/Local-Server.md). The Swift sketch is not compiled.
- **[CN]** 文档：iOS 用 Network.framework（`NWListener`）当 Web 服务器：结论、与 BSD socket 和 GCDWebServer 的对比、规则与给 Mac 会话的转交提示，见 [docs/Local-Server.md](docs/Local-Server.md)。Swift 示意代码未编译。
- **[EN]** Android core: `CYLLocalServer`, a small dependency-free HTTP server on JDK sockets (127.0.0.1 only, system port, routes by path prefix, optional token, `assetRoute` serving Android assets with MIME by extension incl. `.wasm`, `origin("127.0.0.1")` / `origin("localhost")` as two origins), for test pages and `http://localhost` needs; not NanoHTTPD / AndroidAsync (stale). Example: `CYLExampleLocalServer` with `/echo`, an SSO redirect chain over two origins, `/status`, `/slow`, `/cookie`, `/dns`; pages in `Example-Shared/web/local`; a Test panel group "Local server" from the new key `localServerScenarios` (8 scenarios, all run on the emulator); the example's Network Security Config moved from debug to main (adds `api.cyl.test`). Fixed in the panel: the Ajax hook switch showed a false "no web view" error. Docs: [docs/Local-Server.md](docs/Local-Server.md) (task 33). iOS, Flutter / React Native wrappers and HarmonyOS are TODO; Mini Program is impossible.
- **[CN]** Android 核心：`CYLLocalServer`，基于 JDK socket 的无依赖小型 HTTP 服务（仅 127.0.0.1、系统分配端口、按路径前缀路由、可选令牌、`assetRoute` 从 Android assets 提供文件并按扩展名设置 MIME（含 `.wasm`）、`origin("127.0.0.1")` / `origin("localhost")` 两个来源），用于测试页面与 `http://localhost` 需求；不使用已停更的 NanoHTTPD / AndroidAsync。示例：`CYLExampleLocalServer`（`/echo`、跨两个来源的 SSO 重定向链、`/status`、`/slow`、`/cookie`、`/dns`）；页面在 `Example-Shared/web/local`；测试面板新增“Local server”组，数据来自新键 `localServerScenarios`（8 个场景，均已在模拟器上运行）；示例的 Network Security Config 由 debug 移到 main（新增 `api.cyl.test`）。面板中修复：Ajax 钩子开关的错误提示“no web view”。文档：[docs/Local-Server.md](docs/Local-Server.md)（任务 33）。iOS、Flutter / React Native 封装与 HarmonyOS 待办；小程序无法实现。
- **[EN]** `burst.html` bounds its input: `n` at most 500, `c` at most 16, `path` only a path of this origin (default `/status/200`); tested in `scripts/shared-scenarios.test.js`.
- **[CN]** `burst.html` 限制输入：`n` ≤ 500、`c` ≤ 16、`path` 只接受本源路径（默认 `/status/200`）；测试在 `scripts/shared-scenarios.test.js`。
- **[EN]** HarmonyOS default Ajax transport: at most 6 `net.http` clients at once, the rest wait in order (UNVERIFIED, not compiled). **[CN]** HarmonyOS 默认 Ajax 传输层：同时最多 6 个 `net.http` 客户端，其余按顺序等待（未验证，未编译）。
- **[EN]** HarmonyOS Ajax hook review fixes (PR 59): 4 compile errors (no global `URL`, `Base64Helper` instance), `abort` by request id, `PATCH` an explicit error, default `Content-Type`, status text, no leak after abort before send; limits of `@ohos.net.http` documented (no `PATCH`, POST stays POST after 302); `--pb ajaxHook true` debug parameter; `scripts/origin-test-server.js` checks `redirectCookie`, `twoCookies`.
- **[CN]** 鸿蒙 Ajax hook 评审修复（PR 59）：4 个编译错误（无全局 `URL`、`Base64Helper` 为实例类）、`abort` 按请求 id、`PATCH` 明确报错、默认 `Content-Type`、状态文本、先 abort 后不泄漏；记录 `@ohos.net.http` 的限制（无 `PATCH`，POST 遇 302 仍为 POST）；调试参数 `--pb ajaxHook true`；`scripts/origin-test-server.js` 新增检查 `redirectCookie`、`twoCookies`。
- **[EN]** HarmonyOS: the Ajax hook, **compiled and run on the emulator** (task 32): `CYLJSBridgeConfig.enableAjaxHook` sends the page's XMLHttpRequest and fetch from native code (module `ajax`, port of Android's; `@ohos.net.http`, ArkWeb cookie store, replaceable `ajaxTransport` for HTTPDNS). Synchronous XMLHttpRequest is not supported. The HarmonyOS suite has 67 node tests (14 for the Ajax module); compiled with `hvigorw assembleHap` (the 6-client cap included, 2026-12-19); on the emulator 100 parallel requests reach the server at most 6 at a time (12 with the hook off), and a cross-origin redirect carries no cookie or `Authorization` header. See [docs/HarmonyOS-Parity.md](docs/HarmonyOS-Parity.md).
- **[CN]** 鸿蒙：Ajax hook，**已编译并在模拟器上运行**（任务 32）：`CYLJSBridgeConfig.enableAjaxHook` 让页面的 XMLHttpRequest 与 fetch 由原生发送（模块 `ajax`，移植自 Android；`@ohos.net.http`、ArkWeb Cookie 存储、可替换的 `ajaxTransport` 用于 HTTPDNS）。不支持同步 XMLHttpRequest。鸿蒙套件有 67 个 node 测试（Ajax 模块 14 个）；已用 `hvigorw assembleHap` 编译（含 6 个客户端上限，2026-12-19），并在模拟器上验证：100 个并发请求在服务端同时最多 6 个（关闭 hook 时 12 个），跨源重定向不带 Cookie 与 `Authorization` 头。见 [docs/HarmonyOS-Parity.md](docs/HarmonyOS-Parity.md)。
- **[EN]** Examples: `Example-Shared/web/dns/burst.html` (n requests, c at a time, result in `window.cylBurstResult`) and DNS cases M (burst) and N (speed ranking, not ported), taken from the simulation task of lizhangqu/HttpDNS (no licence, stub tests: behaviour only; its non-verifying hostname check is deliberately not ported). See [docs/Example-DNS-Pollution.md](docs/Example-DNS-Pollution.md).
- **[CN]** 示例：新增 `Example-Shared/web/dns/burst.html`（n 个请求、每次并发 c 个、结果在 `window.cylBurstResult`）与 DNS 用例 M（并发）、N（测速排序，未移植），来自 lizhangqu/HttpDNS 的模拟任务（无许可证、测试只是桩：只借用行为；其不校验域名的做法有意不移植）。见 [docs/Example-DNS-Pollution.md](docs/Example-DNS-Pollution.md)。
- **[EN]** Android: `CYLWebViewHttpDns.setHostAddresses` (several ordered IPs per host; the proxy uses the next one when a connection fails), tested on loopback (`CYLWebViewHttpDnsFailoverTest`). Docs: DNS pollution cases H to L taken from the behaviour of CNSRE/HTTPDNSLib (no tests and no licence there: nothing copied), see [docs/Example-DNS-Pollution.md](docs/Example-DNS-Pollution.md).
- **[CN]** Android：新增 `CYLWebViewHttpDns.setHostAddresses`（每个域名多个有序 IP，连接失败时代理使用下一个），已在回环上测试（`CYLWebViewHttpDnsFailoverTest`）。文档：取自 CNSRE/HTTPDNSLib 行为的 DNS 污染用例 H 到 L（该仓库没有测试也没有许可证：未复制任何内容），见 [docs/Example-DNS-Pollution.md](docs/Example-DNS-Pollution.md)。
- **[EN]** Docs: corrected the HarmonyOS HTTPDNS status: the earlier text read as if HarmonyOS had no WebView proxy; only CYLCURLNetworking lacks one, ArkWeb itself documents `ProxyController.applyProxyOverride` (API 15+). Still not integrated, not tried on a device.
- **[CN]** 文档：更正 HarmonyOS HTTPDNS 状态：之前的写法像是 HarmonyOS 没有 WebView 代理；实际只有 CYLCURLNetworking 没有，ArkWeb 本身提供 `ProxyController.applyProxyOverride`（API 15+）。仍未集成，未在设备上试过。
- **[EN]** Docs and data: DNS pollution test cases (7: baseline, simulated 127.0.0.1 pollution, the fix, a dead answer, IP in the URL, NXDOMAIN hijack, broken device DNS) with sources, in `dnsPollutionCases` of the shared scenarios file, and the Enhancements scenarios rewritten as on / off checks: [docs/Example-DNS-Pollution.md](docs/Example-DNS-Pollution.md). The panels do not run them yet; nothing was run on a device.
- **[CN]** 文档与数据：DNS 污染测试用例（7 个：基线、模拟 127.0.0.1 污染、修复、失效答案、URL 写 IP、NXDOMAIN 劫持、设备 DNS 改坏），含来源，写在共用场景文件的 `dnsPollutionCases` 中；Enhancements 中的场景改写为“开 / 关”检查：[docs/Example-DNS-Pollution.md](docs/Example-DNS-Pollution.md)。面板尚未运行它们；未在设备上运行。
- **[EN]** Android example: the Test panel (task 31). A "Test" item at the top right of the Browser tab opens CVCM tags for the switches (live: `ajaxHook`, `hostMapping` with a CYLSearch `host=ip` field, `webViewPool` for the next Browser view; the other ten disabled with the reason of the shared file) and a list of scenarios that runs the GitHub login page with exactly its `runWith` switches and shows PASS / FAIL per probe. Logic in `CYLExampleScenarios` with 3 JVM unit tests (run, pass). Built; on the emulator the GitHub login scenario passed 8 of 8; the other scenarios and the off-switch comparison were not run.
- **[CN]** Android 示例：测试面板（任务 31）。Browser 页右上角的“Test”打开面板：开关用 CVCM 标签（可用：`ajaxHook`、带 CYLSearch `host=ip` 输入框的 `hostMapping`、对之后 Browser 视图生效的 `webViewPool`；其余十项禁用并显示共用文件中的原因）和场景列表：以恰好其 `runWith` 的开关运行 GitHub 登录页，并逐项显示 PASS / FAIL。逻辑在 `CYLExampleScenarios`，有 3 个 JVM 单元测试（已运行，通过）。已构建；在模拟器上 GitHub 登录场景 8 项全部通过；其余场景与关闭开关的对照未运行。
- **[EN]** Mini Program example: Test panel (`pages/test`, opened by the Test tag at the top right of the Browser tab; `docs/Example-Test-Panel.md`). Data read from `cyl_webview_scenarios.json` through `shared/cyl_shared.js`. All 13 switches are disabled tags with the platform's `notReady` reason (a web-view page cannot be scripted and the library has none of these features); a scenario opens its url in the web-view page; its probes are listed as unavailable with the reason (no evaluateJavaScript for a web-view). 92 node tests pass (2 new); not run in WeChat DevTools.
- **[CN]** 小程序示例：测试面板（`pages/test`，由 Browser 页右上角的“Test”标签打开；`docs/Example-Test-Panel.md`）。数据经 `shared/cyl_shared.js` 读取 `cyl_webview_scenarios.json`。13 个开关全部显示为带本平台 `notReady` 原因的不可用标签（web-view 页面无法被脚本控制，库也没有这些功能）；场景在 web-view 页面打开其 url；探针显示为“不可用”并给出原因（web-view 没有 evaluateJavaScript）。92 个 node 测试通过（新增 2 个）；未在微信开发者工具中运行。
- **[EN]** HarmonyOS example: Test panel (task 31). A top-right Test button on the Browser tab opens the 13 switches of `cyl_webview_scenarios.json` as tags (all disabled with their `notReady` reason: the file names no HarmonyOS API) and the scenarios, which load their URL and show PASS / FAIL per probe (`runJavaScript`, `WebCookieManager`). Compiled (ArkTS), not run on a device.
- **[CN]** 鸿蒙示例：测试面板（任务 31）。浏览器标签页右上角的 Test 按钮打开面板：`cyl_webview_scenarios.json` 的 13 个开关以标签显示（全部不可用并给出 `notReady` 原因：文件未给出鸿蒙 API），以及场景（加载其 URL，逐项显示 PASS / FAIL，使用 `runJavaScript`、`WebCookieManager`）。ArkTS 已编译，未在设备上运行。
- **[EN]** React Native example (Android): the top-right Test button and panel of docs/Example-Test-Panel.md (CVCM tag per switch, CYLSearch input, scenarios with page probes). New `CYLWebViewHostControl` (native module `CYLWebViewHostControl`: `getState`, `setAjaxHook`, `setUsesWebViewPool`, `evaluateJavaScript`) over `CYLJSBridgeEngine.isAjaxHookEnabled`, `CYLWebViewHost.usesWebViewPool` and `evaluateJavascript`. Live switches: `ajaxHook`, `webViewPool`, `hostMapping`; the others are disabled with their reason. Only the Node tests were run; the TypeScript and Kotlin were not compiled.
- **[CN]** React Native 示例（Android）：docs/Example-Test-Panel.md 的右上角测试按钮与面板（每个开关一个 CVCM 标签、CYLSearch 输入、带页面探针的场景）。新增 `CYLWebViewHostControl`（原生模块 `CYLWebViewHostControl`：`getState`、`setAjaxHook`、`setUsesWebViewPool`、`evaluateJavaScript`），封装 `CYLJSBridgeEngine.isAjaxHookEnabled`、`CYLWebViewHost.usesWebViewPool` 与 `evaluateJavascript`。可用开关：`ajaxHook`、`webViewPool`、`hostMapping`；其余禁用并显示原因。只运行了 Node 测试；TypeScript 与 Kotlin 未编译。
- **[EN]** Flutter example: Test button at the top right of the Browser tab opening the Test panel of `docs/Example-Test-Panel.md` (switches as CVCM tags, host mapping input in CYLSearch, scenarios with per-probe pass or fail). Live: `ajaxHook`, `webViewPool`, `hostMapping` (`CYLWebViewHttpDns`); the other switches are disabled with their reason. New plugin call `CYLWebViewController.evaluateJavascript` (Android `WebView.evaluateJavascript`). Compiled only, not run on a device.
- **[CN]** Flutter 示例：Browser 页右上角的测试按钮，打开 `docs/Example-Test-Panel.md` 的测试面板（开关为 CVCM 标签，域名映射输入用 CYLSearch，场景逐项显示探针通过或失败）。可用：`ajaxHook`、`webViewPool`、`hostMapping`（`CYLWebViewHttpDns`）；其余开关不可用并给出原因。插件新增 `CYLWebViewController.evaluateJavascript`（Android 的 `WebView.evaluateJavascript`）。仅编译，未在设备上运行。
- **[EN]** Example redesign (task 31, score 72): shared data `Example-Shared/catalog/cyl_webview_scenarios.json` (13 feature switches, GitHub login and redirect scenarios, a TODO switch for remote bridge script delivery) validated by `scripts/shared-scenarios.test.js` in CI; design in [docs/Example-Test-Panel.md](docs/Example-Test-Panel.md). The Test panel UI of every platform is TODO, not written or run.
- **[CN]** 示例重新设计（任务 31，72 分）：共享数据 `Example-Shared/catalog/cyl_webview_scenarios.json`（13 个功能开关、GitHub 登录与重定向场景、远程下发 bridge 脚本的待办开关），由 CI 中的 `scripts/shared-scenarios.test.js` 校验；设计见 [docs/Example-Test-Panel.md](docs/Example-Test-Panel.md)。各平台测试面板界面为待办，未编写也未运行。
- **[EN]** Docs: `issues/enhancement` TODO markers re-checked against the code (task 30): no TODO can be removed (HarmonyOS steps, unwatched videos, the sso login system); 16 "done" rows that cited code removed in #25 now say what replaced them; `docs/Enhancements.md` has a "Fourth pass" table.
- **[CN]** 文档：`issues/enhancement` 的 TODO 标记已对照代码复核（任务 30）：没有 TODO 可以移除（HarmonyOS 步骤、未观看的视频、sso 登录系统）；16 行引用了 #25 已移除代码的“done”现在写明了替代方式；`docs/Enhancements.md` 新增“第四轮”表。
- **[EN]** Fix: the Flutter and React Native Android wrappers (`CrossPlatform/flutter_cylwebview/android/build.gradle.kts`, `CrossPlatform/react-native-cylwebview/android/build.gradle`) compile the core's sources but did not declare `api("io.github.chenyilong:cyl-tab-bar-controller:pinned")` as `Example-Android/cylwebview` does, so `CYLWebBrowser.kt` failed with 46 unresolved `CYLTabBar` / `CYLTabBarItem` errors (`flutter build apk --debug`). The app's settings substitute the coordinate (`Example-Android/cyl-search.settings.gradle.kts`). The Kotlin compile of the plugin now passes; the Flutter example's APK still stops at the manifest merge (namespace `com.cyl.tabbar` in both `:cyl_tab_bar_controller` and the included build's `:cyltabbar`), not fixed here. React Native not built.
- **[CN]** 修复：Flutter 与 React Native 的 Android 封装（`CrossPlatform/flutter_cylwebview/android/build.gradle.kts`、`CrossPlatform/react-native-cylwebview/android/build.gradle`）直接编译核心源码，却没有像 `Example-Android/cylwebview` 那样声明 `api("io.github.chenyilong:cyl-tab-bar-controller:pinned")`，导致 `CYLWebBrowser.kt` 出现 46 个 `CYLTabBar` / `CYLTabBarItem` 未解析错误（`flutter build apk --debug`）。App 的 settings 会替换该坐标（`Example-Android/cyl-search.settings.gradle.kts`）。插件的 Kotlin 编译现已通过；Flutter 示例的 APK 仍卡在清单合并（`:cyl_tab_bar_controller` 与 included build 的 `:cyltabbar` 命名空间同为 `com.cyl.tabbar`），此处未修复。React Native 未构建。

- **[EN]** Flutter and React Native (Android): opt-in HTTPDNS switch `CYLWebViewHttpDns` (`enable(hostMappings)`, `setHostMappings`, `disable`, `isEnabled()`) over the Android core's `CYLWebViewHttpDns`; method channel `com.cyl.webview/CYLWebViewHttpDns` (Flutter) and native module `CYLWebViewHttpDns` (React Native); other platforms do nothing and report false. Tested with a mocked channel / fake native side; not run on a device.
- **[CN]** Flutter 与 React Native（Android）：可选启用的 HTTPDNS 开关 `CYLWebViewHttpDns`（`enable(hostMappings)`、`setHostMappings`、`disable`、`isEnabled()`），封装 Android 核心的 `CYLWebViewHttpDns`；Flutter 用 method channel `com.cyl.webview/CYLWebViewHttpDns`，React Native 用原生模块 `CYLWebViewHttpDns`；其他平台不做任何事并返回 false。用模拟 channel / 假原生侧做了测试；未在设备上运行。

- **[EN]** Docs: Android native `ajax` requests through Cronet with the existing `ajaxConnectionFactory` (no core dependency on cylcronet), see [docs/HTTPDNS-Android.md](docs/HTTPDNS-Android.md); not compiled or run.
- **[CN]** 文档：Android 原生 `ajax` 请求经现有 `ajaxConnectionFactory` 使用 Cronet（核心不依赖 cylcronet），见 [docs/HTTPDNS-Android.md](docs/HTTPDNS-Android.md)；未编译、未运行。
- **[EN]** iOS demo: the iOS 17 checks are data. The 23 cases (A1–D3: body, redirect, cookie, events) are `Example-Shared/catalog/cyl_webview_checks.json` (steps and expectations, one file for every platform), run by the shared page `Example-Shared/web/checks.html`; the demo bundles `Example-Shared` as a folder reference (no copy) and shows the results as a CollectionViewClassifyMenu tag list with Liquid Glass tags (a check or a cross per case, why and detail on a long press). `Resources/ios17-checks.html` is gone. `scripts/shared-checks.test.js` checks the ids, the step and operator names and the paths of the JSON against the page; changing one expectation in the JSON flips exactly that tag (seen on the simulator). Other platforms: not wired yet.
- **[CN]** iOS 示例：iOS 17 检查改为数据驱动。23 个用例（A1–D3：body、重定向、cookie、事件）放在 `Example-Shared/catalog/cyl_webview_checks.json`（步骤与期望，各平台共用一个文件），由共享页面 `Example-Shared/web/checks.html` 运行；示例把 `Example-Shared` 作为文件夹引用打进 App（不复制），结果以 CollectionViewClassifyMenu 液态玻璃标签列表展示（每个用例一个对勾或叉号，长按看原因与详情）。删除 `Resources/ios17-checks.html`。`scripts/shared-checks.test.js` 校验 JSON 的 id、步骤与运算符名称、路径与页面一致；在 JSON 中改一个期望，恰好该标签翻成失败（已在模拟器上验证）。其他平台：尚未接入。

- **[EN]** iOS side-effect check of the `proxyConfigurations` road (simulator, iOS 26.5): hosts that are not mapped still load through the proxy; offline-package pages (own scheme) are not touched; nothing changes until `setHostMappings`; `stop()` restores direct loading, but WebKit applies the removal asynchronously (a load right after `stop()` can still use the proxy, about 3 s in the test). Known limits: the proxy sits on `WKWebsiteDataStore.default()`, so an app's own web views that use the default store are proxied too (call `stop()` or use your own store); requests the bridge takes over do not use the proxy (they need `CYLJSBridgeCronet` or `ajaxDelegateManager` for HTTPDNS); the first load right after the proxy starts can lose the race once on a cold simulator.
- **[CN]** iOS 对 `proxyConfigurations` 方案的副作用核对（模拟器 iOS 26.5）：未映射的域名照常经代理加载；离线包页面（自有 scheme）不受影响；调用 `setHostMappings` 之前不改变任何行为；`stop()` 恢复直连，但 WebKit 异步生效（`stop()` 后立即加载仍可能走代理，测试中等待约 3 秒）。已知限制：代理设在 `WKWebsiteDataStore.default()` 上，App 自己使用默认数据存储的 web view 也会被代理（调用 `stop()` 或使用自己的数据存储）；被桥接接管的请求不走代理（HTTPDNS 需 `CYLJSBridgeCronet` 或 `ajaxDelegateManager`）；冷启动模拟器上代理刚启动后的首次加载可能输掉一次竞争。
- **[EN]** iOS **BREAKING**: iOS 17 is the minimum (was 15). The NSURLProtocol road is removed: `CYLJSBridgeAjaxURLProtocol`, `ajaxHookMode` / `CYLJSBridgeAjaxHookMode`, `cylRegisterScheme` / `cylUnregisterScheme`, the pause/resume API, `ajaxHookBodySizeReportThreshold`, `syncsCookiesForInterceptedRequests` and the body-cache events. The Ajax hook (native sends the request) is the only one; HTTPDNS uses Apple's `proxyConfigurations` (on `WKWebsiteDataStore`).
- **[CN]** iOS **破坏性变更**：最低系统升到 iOS 17（原 15）。移除 NSURLProtocol 方案：`CYLJSBridgeAjaxURLProtocol`、`ajaxHookMode` / `CYLJSBridgeAjaxHookMode`、`cylRegisterScheme` / `cylUnregisterScheme`、暂停/恢复 API、`ajaxHookBodySizeReportThreshold`、`syncsCookiesForInterceptedRequests` 与 body 缓存事件。仅保留 Ajax hook（由原生发送请求）；HTTPDNS 使用苹果的 `proxyConfigurations`（在 `WKWebsiteDataStore` 上）。
- **[EN]** iOS: the behaviours of the removed protocol road are covered on the native road: `navigator.sendBeacon` and submit-button forms are sent by WebKit with their body (no hook needed: the loss was a NSURLProtocol problem); the app-to-page `document.cookie` read works again (`CYLJSBridgeConfig.ajaxHook` is now set by the page script); `responseURL` carries the URL after redirects; `requestFailed` is reported; a synchronous XHR raises `readystatechange` 1; the page's `enableAjaxHook(0 / 1)` reaches the app again. Android keeps switching the hook directly (the relay starts only when the native side calls with a second argument).
- **[CN]** iOS：已移除的协议方案的行为在原生方案上全部覆盖：`navigator.sendBeacon` 与提交按钮表单由 WebKit 带 body 发送（无需 hook：丢失的原因是 NSURLProtocol）；App 到页面的 `document.cookie` 读取恢复（`CYLJSBridgeConfig.ajaxHook` 现由页面脚本设置）；`responseURL` 为重定向之后的 URL；上报 `requestFailed`；同步 XHR 触发 `readystatechange` 1；页面的 `enableAjaxHook(0 / 1)` 重新到达 App。Android 仍直接切换 hook（只有原生端带第二个参数调用后才开始转发）。
- **[EN]** iOS: offline packages return as `CYLOfflinePackage`, a `WKURLSchemeHandler` on its own scheme (`cyl-offline://host/path`, files from `directory/host/path`, optional network fallback to https); an https tunnel cannot be answered from files. Registered in every web view the library makes.
- **[CN]** iOS：离线包以 `CYLOfflinePackage` 回归，是挂在自有 scheme（`cyl-offline://host/path`，文件取自 `directory/host/path`，可选回退 https）上的 `WKURLSchemeHandler`；https 隧道无法用文件应答。本库创建的每个 WebView 都会注册。
- **[EN]** iOS: our own network library CYLCURLNetworking (pinned by commit 2358b7b), opt-in. `CYLWebHostMapping.setHostMappings` gives web pages HTTPDNS through `CYLLocalProxy` (iOS 17+). `CYLJSBridgeConfig.ajaxTransport` plus the optional product `CYLWebViewControllerCronet` (`CYLJSBridgeCronet.install(hostMappings:)`) send the requests the JavaScript bridge takes over through Cronet with the same mapping; Cronet follows redirects itself and returns the whole response. A first-level browser shows no back button; level 2 and deeper do (`isFirstLevel`).
- **[CN]** iOS：集成自家网络库 CYLCURLNetworking（按提交 2358b7b 固定），需主动开启。`CYLWebHostMapping.setHostMappings` 经 `CYLLocalProxy` 为网页提供 HTTPDNS（iOS 17+）。`CYLJSBridgeConfig.ajaxTransport` 与可选产品 `CYLWebViewControllerCronet`（`CYLJSBridgeCronet.install(hostMappings:)`）让 JavaScript 桥所接管的请求经 Cronet 以同一映射发出；Cronet 自行跟随重定向并整体返回响应。一级浏览器不显示返回按钮，二级及以上显示（`isFirstLevel`）。
- **[EN]** Android: opt-in HTTPDNS for WebView pages, `CYLWebViewHttpDns.enable(hostMappings)` (CYLCURLNetworking's `CYLLocalProxy` 0.1.0, pinned by commit `2358b7bd`): a local proxy relays `CONNECT host:443` to the mapped IP, so SNI and the certificate check stay on the host name. Default behaviour is unchanged; nothing starts until the app calls it. Flutter and React Native (Android) compile the core and got the same dependency. HarmonyOS has no WebView proxy in CYLCURLNetworking; a Mini Program cannot connect to an IP at all. Details: [docs/HTTPDNS-Android.md](docs/HTTPDNS-Android.md).
- **[CN]** Android：可选启用的 WebView 页面 HTTPDNS，`CYLWebViewHttpDns.enable(hostMappings)`（CYLCURLNetworking 的 `CYLLocalProxy` 0.1.0，按提交 `2358b7bd` 固定）：本地代理把 `CONNECT host:443` 转发到映射的 IP，SNI 与证书校验仍以域名进行。默认行为不变；App 不调用就不启动。Flutter 与 React Native（Android）编译该核心，已加入同样的依赖。CYLCURLNetworking 没有 HarmonyOS 的 WebView 代理；小程序根本无法连接 IP。详见 [docs/HTTPDNS-Android.md](docs/HTTPDNS-Android.md)。
- **[EN]** iOS: a failed load shows CYLSearch's error page over the page, and its Retry button reloads (`addressBar.loadRetryHandler`); each page's refresh handler is removed when the page deallocates, through CYLSearch's `CYLSearchPageLifecycle` (CYLDeallocBlockExecutor). CYLSearch is pinned by its master commit `0f06d696` until it tags 0.1.6.
- **[CN]** iOS：加载失败时在页面上显示 CYLSearch 的错误页，其“重试”按钮重新加载（`addressBar.loadRetryHandler`）；页面释放时经 CYLSearch 的 `CYLSearchPageLifecycle`（CYLDeallocBlockExecutor）移除其刷新回调。CYLSearch 在发布 0.1.6 前按 master 提交 `0f06d696` 固定。
- **[EN]** iOS fix: `CYLWebBrowserViewController` no longer takes the navigation delegate slot of the web views it opens: an app's own delegate set in `makeWebView` hears failures again. `CYLWebView.navigationFailureHandler` reports every navigation failure before the app's delegate.
- **[CN]** iOS 修复：`CYLWebBrowserViewController` 不再占用其打开的 WebView 的 navigation delegate：App 在 `makeWebView` 中设置的 delegate 重新能收到加载失败回调。`CYLWebView.navigationFailureHandler` 在 App 的 delegate 之前报告每次导航失败。
- **[EN]** Examples: the Browser rows of the demo catalog (tab bar, search bar) are now in the one shared file `Example-Shared/catalog/cyl_webview_catalog.json` as a section `Browser` whose rows have the new optional field `native` (`browser.tabBar`, `browser.searchBar`) and no `page`. Android reads them from the file and opens `CYLExampleWebBrowserActivity` in the matching style (the code that added them is removed); Flutter, React Native, HarmonyOS and the Mini Program skip rows with `native` (and a section left empty). The iOS reader must open or skip them too.
- **[CN]** 示例：目录中的 Browser 行（TabBar、SearchBar 两种样式）现在写在唯一的共用文件 `Example-Shared/catalog/cyl_webview_catalog.json` 的 `Browser` 分组中，行带新的可选字段 `native`（`browser.tabBar`、`browser.searchBar`），没有 `page`。Android 从该文件读取并以对应样式打开 `CYLExampleWebBrowserActivity`（移除了原先在代码中追加的写法）；Flutter、React Native、HarmonyOS 与小程序跳过带 `native` 的行（以及因此变空的分组）。iOS 读取方也须打开或跳过这些行。
- **[EN]** Android: `CYLWebBrowser` follows iOS `CYLWebBrowserViewController` more closely. While the address is edited the field has a cross in a grey circle that ends editing; in the `SearchBar` style a cross at the start of the bar leaves the browser (`closeHandler`, default: the context's `Activity` finishes) and hides while typing. New `suggestionView` (a `CYLTagListView` of Liquid Glass tags over the page) lists the addresses submitted in the browser from CYLSearch's suggestion cache (`suggestionCache`, named `CYLWebBrowser`, kept between launches); a tap loads one. The example app lists the browser (tab bar and search bar styles) in a section Browser of the Demos and About tabs; `--ez browser true` still works.
- **[CN]** Android：`CYLWebBrowser` 与 iOS `CYLWebBrowserViewController` 更接近。编辑地址时地址框带灰色圆形的 ✕，点击结束编辑；`SearchBar` 样式中栏首的 ✕ 离开浏览器（`closeHandler`，默认结束 context 所属的 `Activity`），输入时隐藏。新增 `suggestionView`（页面之上的液态玻璃标签 `CYLTagListView`），列出本浏览器提交过的地址（来自 CYLSearch 的建议缓存 `suggestionCache`，名为 `CYLWebBrowser`，重启后仍在），点击即加载。示例 App 在 Demos 与 About 页的 Browser 分组中列出浏览器（TabBar 与搜索栏两种样式）；`--ez browser true` 仍可用。
- **[EN]** iOS: `CYLWebBrowserViewController` shows the load of a page. `pageLoadState` (CYLSearch's `CYLSearchPageLoadState`) holds one value from 0 to 1 (`estimatedProgress`); the top progress bar (CYLTableViewPlaceHolder's HUD, through CYLSearch) and the search button's animated magnifier follow it. `CYLWebPlusButton` (context `CYLWeb.browser`) is the tab bar's plus button: larger than the items, on their centre line, a tap adds a page, no plus child view controller. The app names the animated icon engine with `browser.addressBar.preferredSearchIconEngine`; with several engines and none named, frames play. CYLSearch is pinned by commit (pull request 67) until it releases.
- **[CN]** iOS：`CYLWebBrowserViewController` 展示页面加载。`pageLoadState`（CYLSearch 的 `CYLSearchPageLoadState`）保存 0 到 1 的唯一进度值（`estimatedProgress`），顶部进度条（CYLTableViewPlaceHolder 的 HUD，经 CYLSearch）与搜索按钮的放大镜动画都由它驱动。`CYLWebPlusButton`（context `CYLWeb.browser`）是 TabBar 的加号按钮：比其他按钮大、与其中心线对齐、点击新增页面、无 PlusChildViewController。App 用 `browser.addressBar.preferredSearchIconEngine` 指定动效库；多个且未指定时播放帧动画。CYLSearch 在发布前按提交固定（PR 67）。
- **[EN]** Android: `CYLWebBrowser` (`Example-Android/cylwebview`), the twin of iOS `CYLWebBrowserViewController`, on CYLTabBarController's standalone `CYLTabBar`: back, forward, new page and the page list have their own click actions (`CYLTabBarItem.cyl_tapBlock`); `navigationStyle` `TabBar` (default) or `SearchBar`. The tab bar library is pinned by commit (CYLTabBarController pull request 852) until it is merged. iOS: the safe dictionary enumeration test is stable.
- **[CN]** Android：新增 `CYLWebBrowser`（`Example-Android/cylwebview`），对应 iOS 的 `CYLWebBrowserViewController`，使用 CYLTabBarController 单独的 `CYLTabBar`：后退、前进、新建页面、页面列表各有点击动作（`CYLTabBarItem.cyl_tapBlock`）；`navigationStyle` 为 `TabBar`（默认）或 `SearchBar`。TabBar 库在 CYLTabBarController 的 PR 852 合并前按提交固定。iOS：安全字典枚举测试已稳定。
- **[EN]** Docs: research `docs/HTTPDNS-Network-Research.md` (replace the NSURLProtocol road, iOS 17 API, HTTPDNS, Chromium); no code changed.
- **[CN]** 文档：新增调研 `docs/HTTPDNS-Network-Research.md`（替换 NSURLProtocol 方案、iOS 17 新 API、HTTPDNS、Chromium）；未改代码。
- **[EN]** Docs: FAQ section "WKWebView processes and why a request body is lost" (Network / Storage / WebContent processes, how `NSURLProtocol` and `WKURLSchemeHandler` lose the body).
- **[CN]** 文档：FAQ 新增“WKWebView 的进程与请求 body 丢失”（Network / Storage / WebContent 进程，`NSURLProtocol` 与 `WKURLSchemeHandler` 丢 body 的原因）。
- **[EN]** iOS: `CYLJSBridgeConfig.sessionConfigurationHandler`, called once with the configuration of the shared
  session of intercepted requests before it is made. The app can install another network stack there (for example
  Cronet, for HTTPDNS with the right SNI) and keep the built-in path: redirects of issue #66, cookie sync and the
  connection limit. Details: [docs/AjaxHook.md](docs/AjaxHook.md).
- **[CN]** iOS：新增 `CYLJSBridgeConfig.sessionConfigurationHandler`，在被拦截请求的共享 session 创建前以其配置调用一次。App 可在
  此装入其他网络栈（例如 Cronet，用于 SNI 正确的 HTTPDNS），同时保留内置路径：issue #66 的重定向处理、Cookie 同步与连接数上限。
  详见 [docs/AjaxHook.md](docs/AjaxHook.md)。

- **[EN]** iOS: `CYLWebBrowserViewController` reports a failed main frame load to `pageLoadState.pageFailed(_:description:)` (not -999, not WebKit's 102 download) and has `retry()` (`retryStarted()`, then reload). Every page's scroll view has CYLSearch's pull to refresh (`CYLSearchView.setRefreshHandler(_:for:)`): `refreshStarted()` and a reload; the end of the load ends it. The error page itself is not shown yet: CYLSearch has no error page view on iOS (docs/Lifecycle.md). Lifecycle through CYLDeallocBlockExecutor is not wired: CYLSearch does not expose it.
- **[CN]** iOS：`CYLWebBrowserViewController` 把主框架加载失败（排除 -999 与 WebKit 的 102 下载）上报给 `pageLoadState.pageFailed(_:description:)`，并提供 `retry()`（`retryStarted()` 后重新加载）。每个页面的滚动视图带 CYLSearch 的下拉刷新（`CYLSearchView.setRefreshHandler(_:for:)`）：`refreshStarted()` 并重新加载，加载结束时结束刷新。错误页面本身暂不显示：CYLSearch 在 iOS 上尚无错误页视图（见 docs/Lifecycle.md）。通过 CYLDeallocBlockExecutor 管理生命周期尚未接入：CYLSearch 未对外暴露它。
- **[EN]** iOS: `CYLWebBrowserViewController`, a browser screen after Chrome, with two navigation styles
  (`CYLWebNavigationStyle`): `tabBar` (CYLTabBarController's flat tab bar: back, forward, `+` for a new page, an optional
  page count, the app's own items) and `searchBar` (back and forward on CYLSearch's address field, hidden while typing). In a navigation controller the address field is in the navigation
  bar. Suggestions while
  typing are CollectionViewClassifyMenu Liquid Glass tags. The core now depends on CYLTabBarController (`traits: []`) and
  on CYLSearch (0.1.5 up to, not including, 0.2.0). **Breaking for older toolchains:** `Package.swift` moves from tools 5.9 to 6.1
  (Xcode 16.3 or later) for `traits`; the sources stay in Swift 5 mode. The demo web pages draw their links and buttons
  with CollectionViewClassifyMenu's `<cyl-tag-list>` (copied at `c55592da`).
- **[CN]** iOS：新增 `CYLWebBrowserViewController`，参考 Chrome 的浏览器页面，两种导航样式（`CYLWebNavigationStyle`）：`tabBar`
  （CYLTabBarController 扁平 TabBar：后退、前进、`+` 新增页面、可选的页面计数、App 自定义项）与 `searchBar`（后退、前进位于
  CYLSearch 地址栏上，输入时隐藏）。在导航控制器中地址栏位于导航栏。输入时备选地址为 CollectionViewClassifyMenu 液态玻璃标签。核心库新增依赖 CYLTabBarController
  （`traits: []`）与 CYLSearch（0.1.5 起，低于 0.2.0）。**旧工具链不兼容：** `Package.swift` 的 tools 版本从 5.9 升到 6.1（Xcode 16.3
  或更高版本），以使用 `traits`；源码仍为 Swift 5 模式。示例网页的链接与按钮改用 CollectionViewClassifyMenu 的 `<cyl-tag-list>`
  （复制自 `c55592da`）。

- **[EN]** iOS: `CYLWebBrowserViewController()` (also `new` from Objective-C) is the tab bar style: the navigation bar is
  too narrow for more buttons, so back and forward are in the navigation bar only with `.searchBar`. Edge swipes go back
  and forward on every page by default (`allowsBackForwardNavigationGestures`); while the page can go back, the
  navigation controller's swipe to pop is paused.
- **[CN]** iOS：`CYLWebBrowserViewController()`（Objective-C 中为 `new`）即 TabBar 样式：导航栏空间太窄，只有 `.searchBar`
  才在导航栏放后退、前进。默认开启边缘滑动后退、前进（`allowsBackForwardNavigationGestures`）；网页可后退时暂停导航控制器的滑动返回。

- **[EN]** iOS: in the `.searchBar` style the navigation bar's back button shows a cross (it leaves the browser) and hides
  while typing, so the field's chevron is the only one.
- **[CN]** iOS：`.searchBar` 样式中导航栏返回按钮显示 ✕（离开浏览器），输入时隐藏，只保留地址框的后退箭头。

- **[EN]** iOS: the browser's address field no longer capitalizes or autocorrects what is typed.
- **[CN]** iOS：浏览器地址栏不再把首字母大写，也不自动纠错。

- **[EN]** iOS example: a search history item on the tab bar (every submitted search and address, kept in a local database,
  shown as CollectionViewClassifyMenu tags; a tap opens a new page).
- **[CN]** iOS 示例：TabBar 上的搜索记录（提交过的搜索与网址存入本地数据库，以 CollectionViewClassifyMenu 标签展示，点击新建页面打开）。

- **[EN]** Android, Flutter, React Native: the web view pool refills itself. A pooled `CYLWebViewContainer`
  (`usesWebViewPool`, Flutter `useWebViewPool`, React Native `CYLWebViewHost.usesWebViewPool`) that leaves the pool
  empty makes a spare when the main thread is idle; the app no longer needs `CYLWebViewPool.prepare`. Turn it off with
  `CYLWebViewPool.refillsWhenIdle = false`.
- **[CN]** Android、Flutter、React Native：WebView 复用池自行补充。使用复用池的 `CYLWebViewContainer`（`usesWebViewPool`、Flutter
  `useWebViewPool`、React Native `CYLWebViewHost.usesWebViewPool`）在取用使复用池变空时，会在主线程空闲时补充一个；App 不再需要调用
  `CYLWebViewPool.prepare`。用 `CYLWebViewPool.refillsWhenIdle = false` 关闭。
- **[EN]** Android, Flutter, React Native, third pass over the notes (task 21, 2026-12-13; run on an API 35
  emulator).
  - New (Android): `CYLJSBridgeEngine.isAjaxHookEnabled` (run-time switch, from the next page);
    `CYLWebViewPreloader.preload`, `prerender`, `takePrerenderedWebView`; `CYLJSBridgeAjaxConnectionFactory` / `CYLJSBridgeConfig.ajaxConnectionFactory`
    (HTTPDNS entry point); `CYLWebViewContainer.usesWebViewPool`; `onPermissionRequest` of `CYLWebChromeClient` and
    `CYLWebViewContainer` (camera and microphone are refused by default); `scripts/android-cookie-restart-test.sh`.
  - New (Flutter, React Native, Android side): `useWebViewPool` / `CYLWebViewHost.usesWebViewPool`;
    `CYLWebViewContainer.loadPage(url)` with the opt-in `usesPrerenderedPages` shows the web view
    `CYLWebViewPreloader.prerender` holds for the address (no second page request); Flutter
    `CYLWebView(usePrerenderedPage:)` and the Dart class `CYLWebViewPreloader`; React Native
    `CYLWebViewHost.usesPrerenderedPages`; examples: a content height page (`Example-Shared/web/height.html`) and a
    prerender case.
  - Fixed (Flutter, React Native): after a lost render process the modules and callbacks were only on the first web
    view, so the recovered page could not reach them.
  - Fixed (all platforms but iOS): the shared tail script turned the Ajax hook off with a call that now goes to native
    code first (`enableAjaxHook(false, true)`).
- **[CN]** Android、Flutter、React Native，笔记第三轮复核（任务 21，2026-12-13；在 API 35 模拟器上运行）。
  - 新增（Android）：`CYLJSBridgeEngine.isAjaxHookEnabled`（运行期开关，自下一个页面起生效）；`CYLWebViewPreloader.preload`、`prerender`、`takePrerenderedWebView`；
    `CYLJSBridgeAjaxConnectionFactory` / `CYLJSBridgeConfig.ajaxConnectionFactory`（HTTPDNS 接入点）；
    `CYLWebViewContainer.usesWebViewPool`；`CYLWebChromeClient` 与 `CYLWebViewContainer` 的 `onPermissionRequest`
    （摄像头与麦克风默认拒绝）；`scripts/android-cookie-restart-test.sh`。
  - 新增（Flutter、React Native 的 Android 侧）：`useWebViewPool` / `CYLWebViewHost.usesWebViewPool`；
    `CYLWebViewContainer.loadPage(url)` 与可选开关 `usesPrerenderedPages` 直接显示 `CYLWebViewPreloader.prerender` 为该地址保存的
    WebView（不会再次请求页面）；Flutter `CYLWebView(usePrerenderedPage:)` 与 Dart 类 `CYLWebViewPreloader`；React Native
    `CYLWebViewHost.usesPrerenderedPages`；示例：新增内容高度页面（`Example-Shared/web/height.html`）与预渲染用例。
  - 修复（Flutter、React Native）：渲染进程丢失后模块与回调只在第一个 WebView 上，恢复后的页面调不到。
  - 修复（iOS 之外的所有平台）：共用的收尾脚本关闭 Ajax hook 的调用现在会先发给原生，已改为 `enableAjaxHook(false, true)`。
- **[EN]** iOS, third pass over the notes (task 21, 2026-12-13; every row below has a test in
  `CYLWebViewControllerSecondPassTests` or `CYLWebViewControllerAjaxHookSwitchTests`).
  - Breaking, private API: `_removeAllItems`, `_clear` (back list) and `_userAgent` are now only called with
    `WKWebView.cylAllowsPrivateWebKitAPI = true` (default false). With the default the pool hands out only the web
    views it made ahead; a web view that has shown a page is not reused. `cylConfigCustomUA(.append)` reads the user
    agent with JavaScript and registers a moment later (new variant with `completion`); when the system value cannot
    be read nothing is registered (it was " <custom>").
  - Breaking, page script: `window.CYLJSBridgeConfig.enableAjaxHook(value)` with one argument no longer changes the
    page flag by itself; it asks the app (see "New" below). An app that evaluated `enableAjaxHook(true)` in JavaScript
    to turn the hook on sets `CYLJSBridgeEngine.bridge(for:).config.enableAjaxHook = true` instead; with the app's
    switch off the page's call is refused.
  - New: a page can turn the hook of its web view off and on (`window.CYLJSBridgeConfig.enableAjaxHook(0 / 1)`
    reaches `CYLJSBridgeConfig.pageRequestedAjaxHook`); page white list / black list
    (`ajaxHookIncludedPageRules`, `ajaxHookExcludedPageRules`, `cookieHookExcludedPageRules`,
    `isAjaxHookActive`, `applyPageRules(forPageURL:)`); reporting (`ajaxHookEventHandler`,
    `ajaxHookBodySizeReportThreshold`); `syncsCookiesForInterceptedRequests`; `maximumConnectionsPerHost`;
    `CYLWebViewPreloader` (HTTP cache preload, off-screen prerender); `CYLWebView.mediaCapturePermissionHandler`;
    `CYLWebViewCookieManager.cookieCopyTimeout`; `CYLWebViewPool.isWaitingInPool`, `waitingWebViewCount(with:)`.
  - Fixed: a CORS preflight took the cached body of the POST that followed it (the POST then went out empty); forty
    requests of a page opened forty connections (one session per request; now one shared session, six per host);
    a synchronous body over 512 KB went through `prompt` and its callback came late (now sent in parts);
    `cylInvalid` was never set, so the pool handed out web views without a web content process; a cookie set inside
    an iframe got the top page's host and path; a copy between the cookie stores never completed when WebKit did not
    answer; the multipart body stream hopped to the main thread with `main.sync` (deadlock when the main thread
    waited for the reader); `CYLJSBridgeSafeDictionary` handed its own enumerator out of its queue; an engine
    released on a background thread touched WebKit there; `ajaxDelegateManager` was an unguarded global;
    `reloadAllReusableWebViews` called the web views while it held the pool's lock.
- **[CN]** iOS，笔记第三轮复核（任务 21，2026-12-13；以下每一项在 `CYLWebViewControllerSecondPassTests` 或
  `CYLWebViewControllerAjaxHookSwitchTests` 中都有测试）。
  - 破坏性变更，私有 API：`_removeAllItems`、`_clear`（返回列表）与 `_userAgent` 现在只在
    `WKWebView.cylAllowsPrivateWebKitAPI = true` 时调用（默认 false）。默认情况下复用池只发放提前创建的 WebView，
    展示过页面的 WebView 不再复用。`cylConfigCustomUA(.append)` 改用 JavaScript 读取 user agent，稍后完成注册
    （新增带 `completion` 的方法）；读不到系统值时不注册任何内容（此前会注册 " <自定义>"）。
  - 不兼容变更，页面脚本：只带一个参数的 `window.CYLJSBridgeConfig.enableAjaxHook(value)` 不再自行修改页面标志，而是先询问 App
    （见下方“新增”）。此前通过执行 JavaScript `enableAjaxHook(true)` 开启 hook 的 App 请改为设置
    `CYLJSBridgeEngine.bridge(for:).config.enableAjaxHook = true`；App 的开关关闭时，页面的调用会被拒绝。
  - 新增：页面可以关闭并重新开启所在 WebView 的 hook（`window.CYLJSBridgeConfig.enableAjaxHook(0 / 1)` 会到达
    `CYLJSBridgeConfig.pageRequestedAjaxHook`）；页面白名单 / 黑名单（`ajaxHookIncludedPageRules`、
    `ajaxHookExcludedPageRules`、`cookieHookExcludedPageRules`、`isAjaxHookActive`、`applyPageRules(forPageURL:)`）；
    上报（`ajaxHookEventHandler`、`ajaxHookBodySizeReportThreshold`）；`syncsCookiesForInterceptedRequests`；
    `maximumConnectionsPerHost`；`CYLWebViewPreloader`（HTTP 缓存预加载、离屏预渲染）；
    `CYLWebView.mediaCapturePermissionHandler`；`CYLWebViewCookieManager.cookieCopyTimeout`；
    `CYLWebViewPool.isWaitingInPool`、`waitingWebViewCount(with:)`。
  - 修复：CORS 预检取走了随后 POST 的缓存 body（POST 因此不带 body）；一个页面的四十个请求会打开四十个连接
    （每个请求一个 session；现为一个共享 session，单主机六个）；超过 512 KB 的同步请求 body 走 `prompt`，回调变晚
    （现改为分段传递）；`cylInvalid` 从未被设置，复用池会发放没有 WebContent 进程的 WebView；iframe 内设置的 cookie
    使用了顶层页面的主机与 path；WebKit 不应答时 cookie 存储之间的复制永远不会完成；multipart body 流用 `main.sync`
    切到主线程（主线程等待读取线程时死锁）；`CYLJSBridgeSafeDictionary` 把自身的枚举器交到队列之外；在后台线程释放的
    engine 在该线程访问 WebKit；`ajaxDelegateManager` 是无保护的全局变量；`reloadAllReusableWebViews` 在持有复用池锁时
    调用 WebView。
- **[EN]** iOS `.ajaxHook` mode and Android's native `ajax` module (task 25). Breaking on iOS for pages that call
  another origin through the mode: as on Android, such a request carries cookies only with `withCredentials`, its
  answer needs `Access-Control-Allow-Origin`, and `Authorization` is dropped on a cross-origin redirect. Both
  platforms now send a CORS preflight (`OPTIONS`) before a non-simple request to another origin, and the `Origin`
  header with every cross-origin request. iOS: `responseType` `arraybuffer` / `blob` get bytes (`responseBase64`);
  new `CYLJSBridgeXMLHttpRequest.open(_:url:userAgent:referer:async:pageUrl:withCredentials:)`.
- **[CN]** iOS `.ajaxHook` 模式与 Android 原生 `ajax` 模块（任务 25）。对经该模式访问其他源的 iOS 页面是破坏性变更：与
  Android 一致，这类请求只在 `withCredentials` 时携带 cookie，应答需要 `Access-Control-Allow-Origin`，跨源重定向时去掉
  `Authorization`。两个平台在发往其他源的非简单请求之前都会发送 CORS 预检（`OPTIONS`），所有跨源请求都带 `Origin` 头。
  iOS：`responseType` 为 `arraybuffer` / `blob` 时得到字节（`responseBase64`）；新增
  `CYLJSBridgeXMLHttpRequest.open(_:url:userAgent:referer:async:pageUrl:withCredentials:)`。
- **[EN]** Android, native `ajax` module (pull request 4 review). Breaking for pages that call another origin through
  it: such a request carries cookies only with `withCredentials`, and its answer needs `Access-Control-Allow-Origin`
  (as in a browser); `Authorization` is dropped on a cross-origin redirect. Also: `responseType` `arraybuffer` /
  `blob` get bytes (`responseBase64`); a synchronous XMLHttpRequest no longer blocks the main thread (new
  `CYLJSBridgeModule.syncCallExecutor`); a new page gets no late message of the old page's requests; request ids start
  at a random value below 10^9 in every frame.
- **[CN]** Android 原生 `ajax` 模块（PR 4 评审）。对经它访问其他源的页面是破坏性变更：这类请求只在 `withCredentials`
  时携带 cookie，应答需要 `Access-Control-Allow-Origin`（与浏览器一致）；跨源重定向时去掉 `Authorization`。另外：
  `responseType` 为 `arraybuffer` / `blob` 时得到字节（`responseBase64`）；同步 XMLHttpRequest 不再阻塞主线程（新增
  `CYLJSBridgeModule.syncCallExecutor`）；新页面不会收到旧页面请求迟到的消息；每个 frame 的请求 id 从 10^9 以下的随机值开始。
- **[EN]** Breaking: removed the legacy alias `window.KK…` and the event `KK…Ready` on every platform. Only
  `window.CYLJSBridge` and `CYLJSBridgeReady` exist; a page written for the upstream project must switch to them.
- **[CN]** 破坏性变更：各平台删除旧别名 `window.KK…` 与事件 `KK…Ready`，只保留 `window.CYLJSBridge` 与
  `CYLJSBridgeReady`；为上游项目编写的页面需改用新名称。
- **[EN]** Fixed, found when every note was replayed by tests (`docs/Enhancements.md`):
  - iOS, redirects: the `Cookie` header written for the first URL stayed on the redirected request, so a cookie of one
    host went to another host, and the hop after a redirect missed the cookies that the redirect set (default mode
    and `.ajaxHook` mode). The header is written again for the new URL at every hop.
  - iOS, `.ajaxHook` mode: a cookie received by a native `XMLHttpRequest` is also written to the web view's store, so
    the next page load carries it. Default mode: when the hook is switched off, the app's cookies are copied to the
    web view's store.
  - iOS, hook switch: a value of `enableAjaxHook` set after the first page was ready was lost on the next page;
    replacing one user script removed all the others (the bridge script too); the schemes stayed registered after the
    last hooked web view was released.
  - iOS, pages that must not be hooked: new `CYLJSBridgeConfig.pauseAjaxHookInterception()` /
    `resumeAjaxHookInterception()`; a `CYLWebView` whose hook is off pauses the interception while it is shown
    (`pausesAjaxHookForShownUnhookedWebView`). Before, such a page lost its POST bodies while a hooked web view was
    alive.
  - iOS, cookie hook: `document.cookie = 'a=1'` without a path gets the page's directory as its path (it was "/").
  - iOS, pool: the first page a reused web view opened was missing from the back list, so the page after it had no
    way back (the issue #78 clean-up removed the current item too; it now keeps it, private `_clear`, with the old
    call as the fallback).
  - Android: `CYLWebViewContainer` makes a new web view and loads the page again after the render process is gone
    (`renderProcessRebuildCount`, `onWebViewRenderProcessGone`); `CYLWebViewPool` drops such web views
    (`CYLWebView.isRenderProcessGone`) and clears `sessionStorage` on reuse.
  - Tests: `CYLWebViewControllerLoginRedirectTests` (both modes), `CYLWebViewControllerAjaxHookSwitchTests`,
    `CYLWebViewControllerNoteReviewTests`; Android `CYLWebViewPoolInstrumentedTest`.
- **[CN]** 修复（用测试重放每篇笔记时发现，见 `docs/Enhancements.md`）：
  - iOS，重定向：按第一个 URL 写入的 `Cookie` 头被留在重定向后的请求上，导致某个主机的 cookie 被发往另一个主机，
    且重定向后的下一跳不带重定向刚设置的 cookie（默认模式与 `.ajaxHook` 模式）。现在每一跳都按新 URL 重新写入。
  - iOS，`.ajaxHook` 模式：原生 `XMLHttpRequest` 收到的 cookie 同时写入 WebView 的存储，下一次页面加载即可带上。
    默认模式：关闭 hook 时把 App 的 cookie 复制到 WebView 的存储。
  - iOS，hook 开关：第一个页面就绪后设置的 `enableAjaxHook` 在下一个页面丢失；替换一个用户脚本时其余脚本（包括 bridge 脚本）
    全部被移除；最后一个被 hook 的 WebView 释放后 scheme 仍保持注册。
  - iOS，不应被 hook 的页面：新增 `CYLJSBridgeConfig.pauseAjaxHookInterception()` / `resumeAjaxHookInterception()`；
    hook 关闭的 `CYLWebView` 在显示期间自动暂停拦截（`pausesAjaxHookForShownUnhookedWebView`）。此前只要有被 hook 的
    WebView 存活，这类页面的 POST body 就会丢失。
  - iOS，cookie hook：未指定 path 的 `document.cookie = 'a=1'` 以页面所在目录为 path（此前为 "/"）。
  - iOS，复用池：复用的 WebView 打开的第一个页面不在返回列表中，之后的页面无法返回到它（issue #78 的清理把当前项也
    移除了；现在保留当前项，使用私有的 `_clear`，不存在时回退到原来的调用）。
  - Android：渲染进程退出后 `CYLWebViewContainer` 新建 WebView 并重新加载页面（`renderProcessRebuildCount`、
    `onWebViewRenderProcessGone`）；`CYLWebViewPool` 丢弃这类 WebView（`CYLWebView.isRenderProcessGone`），复用时清除
    `sessionStorage`。
  - 测试：`CYLWebViewControllerLoginRedirectTests`（两种模式）、`CYLWebViewControllerAjaxHookSwitchTests`、
    `CYLWebViewControllerNoteReviewTests`；Android `CYLWebViewPoolInstrumentedTest`。
- **[EN]** From the owner's notes, on all platforms (`docs/Enhancements.md`, section "All platforms"). iOS: the
  Ajax body cache is bounded (`maximumCachedBodyAge`, `maximumCachedBodyCount`). Android: `CYLWebViewPool` (web views created ahead of time), `onRenderProcessGone` is
  handled (`CYLWebView.onRenderProcessGone`), cookies received by the native `ajax` module are flushed to disk. New
  FAQ answers: cookie limits, single sign-on, white screen, content height, prefetch, user agent. Fixed: in the default
  hook mode the callback of a synchronous `XMLHttpRequest` ran after the code that follows `send`; the body now
  reaches the app without `window.prompt` (bodies up to 512 KB after encoding). Tests: the cases of the Ajax hook
  note are replayed (`CYLWebViewControllerAjaxNoteCaseTests`). Android: cookie tests on a real WebView
  (`CYLWebViewCookieInstrumentedTest`, `gradle :cylwebview:connectedDebugAndroidTest`).
- **[CN]** 来自负责人笔记、面向所有平台的改进（`docs/Enhancements.md`“所有平台”一节）。iOS：Ajax body 缓存设上限
  （`maximumCachedBodyAge`、`maximumCachedBodyCount`）。Android：新增 `CYLWebViewPool`
  （提前创建 WebView），处理 `onRenderProcessGone`（`CYLWebView.onRenderProcessGone`），原生 `ajax` 模块收到的 cookie 立即落盘。
  FAQ 新增：cookie 限制、单点登录、白屏、内容高度、预取、UA。修复：默认 hook 模式下同步
  `XMLHttpRequest` 的回调在 `send` 之后的代码之后才执行；现在 body 不再经过 `window.prompt` 交给 App（编码后不超过 512 KB）。
  测试：重放 Ajax hook 笔记中的用例（`CYLWebViewControllerAjaxNoteCaseTests`）。Android：在真实 WebView 上运行的 Cookie 测试
  （`CYLWebViewCookieInstrumentedTest`，`gradle :cylwebview:connectedDebugAndroidTest`）。
- **[EN]** Android: the native `ajax` module. `CYLJSBridgeConfig(enableAjaxHook = true)` (off by default) lets native
  code send the page's `XMLHttpRequest` and `fetch`, as `.ajaxHook` does on iOS: WebView cookies, redirects,
  multipart bodies, timeout, abort, synchronous requests. No same-origin / CORS check: trusted pages only. Flutter:
  `CYLWebView(enableAjaxHook: true)`; React Native: `CYLWebViewHost.config`. Details: `docs/AjaxHook.md`.
- **[CN]** Android：新增原生 `ajax` 模块。`CYLJSBridgeConfig(enableAjaxHook = true)`（默认关闭）让原生代码发送页面的
  `XMLHttpRequest` 与 `fetch`，与 iOS 的 `.ajaxHook` 相同：WebView Cookie、重定向、multipart body、超时、中止、同步请求。
  不做同源 / CORS 检查：仅用于受信任的页面。Flutter：`CYLWebView(enableAjaxHook: true)`；React Native：`CYLWebViewHost.config`。
  详见 `docs/AjaxHook.md`。
- **[EN]** `.ajaxHook` mode (iOS): the hook now runs on ajax-hook 3.1.0 with its open issues and pull requests
  applied (the folder `cyl-ajax-hook`, merged into `TS/src/hook/CYLJSBridgeAjaxHook.ts`). A page now gets `error`,
  `timeout`, `abort` and `loadend`, also through `addEventListener`; `xhr.timeout` is honoured; an xhr can be used
  again; `open(method, url)` is asynchronous. The native `ajax` module reports `errorType` and takes `timeout`.
  The default mode is not affected. Details: `docs/AjaxHook.md`.
- **[CN]** `.ajaxHook` 模式（iOS）：hook 改为运行在应用了未关闭 issue 与 PR 的 ajax-hook 3.1.0 之上（`cyl-ajax-hook`
  文件夹，已合并进 `TS/src/hook/CYLJSBridgeAjaxHook.ts`）。页面现在能收到 `error`、`timeout`、`abort`、`loadend`
  （包括通过 `addEventListener`）；`xhr.timeout` 生效；同一个 xhr 可以重复使用；`open(method, url)` 为异步。原生 `ajax`
  模块上报 `errorType` 并接收 `timeout`。默认模式不受影响。详见 `docs/AjaxHook.md`。

- **[EN]** Renamed the remaining `KK…` names to `CYLJSBridge` on every platform: `window.CYLJSBridge`, `window.CYLJSBridgeConfig`,
  `window._CYLJSBridgeXHR`, the handler `CYLJSBridgeMessage`, the prompt key, `CYLJSBridge-RequestId` and the event `CYLJSBridgeReady`.
  A page that talks to the bridge through its own handler name or URL key must change.
- **[CN]** 各平台剩余的 `KK…` 名称统一改为 `CYLJSBridge`：`window.CYLJSBridge`、`window.CYLJSBridgeConfig`、`window._CYLJSBridgeXHR`、
  消息处理器 `CYLJSBridgeMessage`、prompt 键、`CYLJSBridge-RequestId` 与事件 `CYLJSBridgeReady`。
  自行使用处理器名或 URL 键的页面需要修改。

- **[EN]** CYLWebViewController is now based on the upstream project 1.3.9 (karosLi, MIT): JSBridge, Ajax / Fetch / form body
  hooks, offline resources, Cookie sync and a web view pool. The 2015 demo moved to `CYLWebViewControllerExample/`.
  Details: `docs/CYLWebViewController-Port.md`.
- **[CN]** CYLWebViewController 改为基于上游项目 1.3.9（karosLi，MIT）：JSBridge、Ajax / Fetch / 表单 body hook、
  离线资源、Cookie 同步与 WebView 复用池。2015 年的示例移到 `CYLWebViewControllerExample/`。详见
  `docs/CYLWebViewController-Port.md`。
- **[EN]** The whole project is Swift now (core, tests, demo; the 2015 example is `CYLBrowserViewController` in the
  demo). Installation is Swift Package Manager only; the podspec and CocoaPods support are removed. The two Ajax
  variants are chosen with `CYLJSBridgeEngine.ajaxHookMode`. Objective-C class names and selectors are unchanged.
- **[CN]** 整个项目改为 Swift（核心、测试、示例；2015 年的示例成为示例 App 中的 `CYLBrowserViewController`）。仅支持
  Swift Package Manager 安装；podspec 与 CocoaPods 支持已移除。两种 Ajax 方案通过 `CYLJSBridgeEngine.ajaxHookMode`
  选择。Objective-C 类名与 selector 保持不变。
- **[EN]** Fix (the upstream project #82): a typed array or `DataView` request body (`XMLHttpRequest.send`, `sendBeacon`) was
  sent as text; it is sent as bytes now, in both hook modes. Google reCAPTCHA works with the hook on.
- **[CN]** 修复（上游项目 #82）：类型化数组或 `DataView` 的请求 body（`XMLHttpRequest.send`、`sendBeacon`）曾被当作
  文本发送；现在两种 hook 模式下都按字节发送。开启 hook 时 Google reCAPTCHA 可正常使用。
- **[EN]** Tests: an Objective-C caller test and a weak proxy test; GitHub workflow `ios.yml` (package tests, demo
  build). The demo gif files moved to the image repository. Demo launch argument `-CYLDemoOpenBrowser <url>`.
- **[CN]** 测试：新增 Objective-C 调用方测试与弱引用代理测试；新增 GitHub workflow `ios.yml`（包测试、示例构建）。
  示例 gif 文件移到图片仓库。示例启动参数 `-CYLDemoOpenBrowser <url>`。
- **[EN]** Fix (the upstream project #66): a 301 / 302 / 303 redirect of a hooked request could be dropped, ending the
  XMLHttpRequest with status 0; the protocol no longer reports a failure after reporting the redirect.
- **[CN]** 修复（上游项目 #66）：被 hook 的请求遇到 301 / 302 / 303 重定向时可能被丢弃，XMLHttpRequest 以 status 0
  结束；协议在报告重定向之后不再报告失败。
