# DNS pollution test cases and plain Enhancements checks / DNS 污染测试用例与通俗的 Enhancements 检查

Part of the Test panel ([Example-Test-Panel.md](Example-Test-Panel.md)). Data: `dnsPollutionCases` in
`Example-Shared/catalog/cyl_webview_scenarios.json` (validated by `scripts/shared-scenarios.test.js`).
属于测试面板的一部分；数据在共用 JSON 的 `dnsPollutionCases`。

## Task / 任务 (Task 32, 2026-12-18)

> 更新example 文档，全网寻找 dns污染的测试用例，要求直观。以及enhancement提及的场景的测试用例要更直观。不能集成方看不懂。

**[EN]** Update the example documents; search the web for DNS pollution test cases, which must be intuitive; make the test cases
of the scenarios in the Enhancements notes more intuitive. An integrator must be able to understand them.
**[CN]** 见上方原文。

Rubric (100; never stop below 60) / 评分：sources searched and cited 25 · each case says what you do, what you see and what it proves 30 ·
data in the shared file and validated 15 · Enhancements scenarios turned into on / off checks 20 · panels run the cases 10.
Score: **70** (the last 10 are TODO: the panels do not run these cases yet; nothing here was run on a device).
Update 2026-12-24: the Android, Flutter, React Native and HarmonyOS panels now read these cases; the iOS panel does not. Not scored again. / 2026-12-24 更新：Android、Flutter、React Native、HarmonyOS 的面板现在读取这些用例，iOS 面板不读取。未重新评分。

## How to read a case / 如何读一个用例

Every case has four plain lines: **Situation** (what really happens on a polluted network), **Do** (the switches and the mapping typed
in the panel's field `host=ip`), **You should see**, **It proves**. If what you see differs, the line under "proves" is what broke.
每个用例有四行：情境、操作、应当看到、证明了什么。看到的和写的不同，就说明“证明了什么”那一行出了问题。

## DNS pollution cases / DNS 污染用例

Use `github.com` as the site: its pollution is documented in practice (see sources) and its login page is the panel's real-site test.
`<real IP>` is an address from a clean resolver (for example `nslookup github.com 8.8.8.8`) or your HTTPDNS service.
用 `github.com`：它的污染有大量实际记录，登录页也是面板的真实站点用例。`<real IP>` 来自干净的解析器或你的 HTTPDNS 服务。

| # | Case / 用例 | Do / 操作 | You should see / 应当看到 | It proves / 证明 |
|:---|:---|:---|:---|:---|
| A | Baseline / 基线 | mapping off; open `https://github.com/login` | the sign-in page. On a polluted network: fails or another site = real pollution | the page works; later failures are the lookup |
| B | Simulated pollution / 模拟污染 | mapping `github.com=127.0.0.1`, system-DNS fallback **off** (`fallbackToSystemDns: false`) | the page does **not** open (panel: Passed, "Page did not load: expected"); with the fallback on it would open through the system DNS, which is case D's job | the mapping is really used and a polluted answer is not hidden |
| C | The fix / 修复 | mapping `github.com=<real IP>` | the sign-in page; address bar still `github.com`; valid padlock | bypassing DNS keeps SNI and the certificate check |
| D | Dead answer / 失效答案 | mapping `github.com=203.0.113.10` (TEST-NET-3, nothing answers), system-DNS fallback **on** by design (the default) | after a timeout the page opens through the system DNS (fallback); on a polluted network it fails | one bad HTTPDNS answer does not take the page down |
| E | IP in the URL / URL 里写 IP | open `https://<real IP>/login`, mapping off | a certificate error (certificate is for the name, like badssl.com `wrong.host`) | why the library maps the name instead |
| F | NXDOMAIN hijack / NXDOMAIN 劫持 | open `https://cyl-nonexistent-0001.invalid/` | "cannot find the server"; a real page means the resolver rewrites NXDOMAIN | the local DNS is honest about names that do not exist |
| G | Broken device DNS (manual) / 设备 DNS 改坏（手动） | set the Wi-Fi DNS to `1.2.3.4`; open the login page with mapping on, then off | on: opens; off: fails | HTTPDNS bypasses an unusable local DNS |

**[EN]** Tests that run without any network: the device test `CYLWebViewHttpDnsInstrumentedTest` (Android) loads `http://api.cyl.test:<port>/`,
a name no DNS knows, through the mapping to 127.0.0.1 (case B and C in miniature, API 37 emulator, 2026-12-17).
**[CN]** 无需网络的测试：Android 设备测试 `CYLWebViewHttpDnsInstrumentedTest` 经映射 127.0.0.1 加载任何 DNS 都不认识的 `api.cyl.test`（B、C 的缩影）。

**[EN]** Case B and the system-DNS fallback. `CYLLocalProxy` falls back to the system DNS when every mapped IP fails, so on a clean network a polluted
mapping to `127.0.0.1` would still open the page and B would differ from what a polluted network shows (Android showed Failed, the first Flutter and React Native ports copied it).
B is made deterministic without relying on the fallback: its entry in the shared file has `"fallbackToSystemDns": false`, the panel sets
`CYLWebViewHttpDns.fallbackToSystemDns = false` before the run and puts back the value from before the run after it (the default true unless the app changed it). Case D keeps the fallback on and says so: it is the
case that tests the fallback. Compare ON vs OFF for B: ON (mapping on, fallback off) must not load, OFF (mapping off) loads, so the verdict is "the switch matters".
**[CN]** 用例 B 与“回退到系统 DNS”。映射的 IP 全部失败时 `CYLLocalProxy` 会回退到系统 DNS，所以在干净网络上，指向 `127.0.0.1` 的污染映射仍会打开页面，
B 就与被污染网络上的表现不同（Android 显示 Failed，最初的 Flutter 与 React Native 移植照抄了它）。B 不再依赖回退：共用文件中它的条目带
`"fallbackToSystemDns": false`，面板运行前设置 `CYLWebViewHttpDns.fallbackToSystemDns = false`，运行后恢复运行前的值（App 未改动时为默认值 true）。用例 D 保持回退开启并在文字中说明：
它正是测试回退的用例。B 的“对比开 / 关”：开（映射开、回退关）必须加载失败，关（映射关）能加载，因此结论是 “the switch matters”。

**[EN]** Evidence (Android API 37 emulator-5558, 2026-12-18, build with applicationId suffix `.dnsb`): `:cylwebview:testDebugUnitTest --tests '*HttpDns*'` 10 tests, 0 failures (including the real proxy on loopback: a dead mapped answer is served through the fallback and fails without it);
`:app:testDebugUnitTest --tests '*Panel*'` 7 tests, 0 failures; `node --test scripts/shared-scenarios.test.js` 12 of 12; `:app:assembleDebug`. Panel: B alone **Passed** ("Page did not load: expected", `net::ERR_TUNNEL_CONNECTION_FAILED`);
Compare for B `ON 1/1, OFF 0/1: the switch matters (changed: page did not load: expected)`; A (baseline) Passed. Case D: Compare `ON 0/1, OFF 1/1: the switch matters`, but D alone is **Failed** with `net::ERR_TIMED_OUT` on
this emulator, the same on the build before this change (`feat/android-panel-v2`), so D is unchanged: the page did not open through the fallback within Chromium's own tunnel timeout. That is a known open item of case D, not caused by B.
**[CN]** 证据（Android API 37 模拟器 emulator-5558，2026-12-18，applicationId 后缀 `.dnsb` 构建）：`:cylwebview:testDebugUnitTest --tests '*HttpDns*'` 10 项，0 失败（含回环上的真实代理：映射到失效 IP 的答案经回退能打开，关闭回退则失败）；
`:app:testDebugUnitTest --tests '*Panel*'` 7 项，0 失败；`node --test scripts/shared-scenarios.test.js` 12/12；`:app:assembleDebug`。面板：B 单独运行 **Passed**（“Page did not load: expected”，`net::ERR_TUNNEL_CONNECTION_FAILED`）；
B 的对比 `ON 1/1, OFF 0/1: the switch matters`；A（基线）Passed。用例 D：对比 `ON 0/1, OFF 1/1: the switch matters`，但 D 单独运行在本模拟器上是 **Failed**（`net::ERR_TIMED_OUT`），
本次改动之前的构建（`feat/android-panel-v2`）结果相同，所以 D 没有变化：页面没有在 Chromium 自己的隧道超时内经回退打开。这是用例 D 已知的未解决事项，与 B 无关。

**[EN]** Case D, 2026-12-23: the Android, React Native and Flutter examples set `CYLWebViewHttpDns.connectTimeoutMillis` to 3000, so the page opens through the system DNS while the web view still waits; case D passed on all three on emulators at `513f568`. HarmonyOS has no fallback to the system DNS for a mapped host: its Test panel shows case D as not available, not as passed.
**[CN]** 用例 D（2026-12-23）：Android、React Native 与 Flutter 示例把 `CYLWebViewHttpDns.connectTimeoutMillis` 设为 3000，因此页面能在 WebView 仍在等待时经系统 DNS 打开；`513f568` 上三者在模拟器上用例 D 均通过。HarmonyOS 对映射主机没有系统 DNS 回退：其测试面板把用例 D 显示为不可用，而不是通过。
**[EN]** Update 2026-12-25: HarmonyOS now falls back to the system DNS (`fallbackToSystemDns`, default true); case D was not run there.
**[CN]** 2026-12-25 更新：HarmonyOS 现在可回退到系统 DNS（`fallbackToSystemDns`，默认 true）；用例 D 未在该平台运行。

Not run: cases A to G on the real site, on any platform. The Android panel (Panel v2, PR 61) reads `dnsPollutionCases` and runs them on the emulator
(see docs/Example-Test-Panel.md); the Flutter, React Native and HarmonyOS panels (PRs 64 to 66) follow. Mini Program: none of them can run, IP direct connection is impossible there.
未运行：A 到 G 在真实站点上的运行。Android 面板（Panel v2，PR 61）读取 `dnsPollutionCases` 并在模拟器上运行（见 docs/Example-Test-Panel.md）；Flutter、React Native、HarmonyOS 的面板（PR 64 至 66）随后跟进；小程序无法运行任何一条（无法 IP 直连）。

## Cases taken from HTTPDNSLib / 取自 HTTPDNSLib 的用例

**[EN]** [CNSRE/HTTPDNSLib](https://github.com/CNSRE/HTTPDNSLib) (Sina Weibo's Android HTTPDNS SDK, last push 2015-11-26) was read on 2026-12-18: the
repository has **no automated tests and no licence file**. Its only test artefact is the APK `apk/DNSCacheTest_2015-07-14.apk`, which simulates app
requests and logs statistics (not opened here). So nothing was copied; the cases below are the *behaviours its README states*, written as tests
of our stack (HTTPDNS answer, then CYLLocalProxy). Problems it names: local DNS hijack, latency, connection failure rate.
**[CN]** 2026-12-18 读了 HTTPDNSLib（新浪微博的 Android HTTPDNS SDK，最后一次推送 2015-11-26）：仓库**没有自动化测试，也没有许可证文件**；
唯一的测试产物是 APK `apk/DNSCacheTest_2015-07-14.apk`（模拟请求并记录统计，本次未打开）。因此没有复制任何代码，下面的用例是它 README
所述**行为**在我们方案（HTTPDNS 答案 + CYLLocalProxy）上的测试。它要解决的问题：LocalDNS 劫持、访问延迟、连接失败率。

| # | Case / 用例 | What the old library did / 旧库的做法 | Test here / 这里的测试 | State / 状态 |
|:---|:---|:---|:---|:---|
| H | Several A records, first dead / 多条 A 记录，首条失效 | returns several, sorted, use the first | `CYLWebViewHttpDnsFailoverTest`: `setHostAddresses(api.cyl.test -> [127.0.0.2, 127.0.0.1])` loads from the second; only `127.0.0.2`: 502, because the system-DNS fallback (`fallbackToSystemDns`, on by default) has no answer for the test name (a real host would open through it) / 仅 `127.0.0.2`：502，因为系统 DNS 回退（默认开启）对测试域名没有答案（真实域名会经它打开） | automated (JVM, loopback); no panel runs it (one IP per host in the shared file) |
| I | HTTPDNS server down / HTTPDNS 服务故障 | result null, request with the host name | resolver returns null, no mapping: opens through the system DNS | manual |
| J | Answer expires (TTL) / 答案过期 | `ttl` 60 s in the sample, library refreshes | the app calls `setHostMappings` again; the next connection uses it. On a clean network a dead mapping shows only as a connect-timeout delay (the system-DNS fallback opens the page) / App 再次调用 `setHostMappings`，下一次连接即使用；干净网络上失效映射只表现为连接超时的延迟（系统 DNS 回退会打开页面） | manual (app code; no panel runs it) |
| K | Network switch / 网络切换 | answers cached per carrier or Wi-Fi name | switch Wi-Fi to cellular, reload, the app asks again | manual |
| L | Ranking, carrier answers / 排序与运营商答案 | speed, success and error counts, `device_sp`, `priority` | **not ported**: ranking belongs to the app's HTTPDNS SDK; we take an ordered list | stated, nothing to run |
| M | Burst of requests / 并发请求 | (lizhangqu/HttpDNS) simulation task: 50 requests, 3 at a time | `burst.html?path=/status/200&host=api.cyl.test`, the page served from 127.0.0.1. Mapping on: OK 50; off: the page loads and counts Failed 50. The server's `/status/` sends `Access-Control-Allow-Origin` (iOS, Android, HarmonyOS). Run on the iOS 26.5 simulator 2026-12-25: 50 / 0 with the mapping, 0 / 50 without | the page script is tested in `scripts/shared-scenarios.test.js` (stub page, Node server, run in CI); no run on a phone: that needs a local server with `/web/` and `/status/<n>` (PR 51 Android, PR 57 iOS, PR 62 HarmonyOS). Input is bounded (`n` at most 500, `c` at most 16, `path` must start with a single `/`, default `/status/200`), tested in the same file. The page sends no `token`: with the token server of PR 68 the same page carries it (PR 68 changes `burst.html`; merge this PR first, the two edits do not overlap). [CN] 输入有上限（`n` ≤ 500、`c` ≤ 16、`path` 必须以单个 `/` 开头，默认 `/status/200`），测试在同一文件中；本页不带 `token`，PR 68 的令牌服务会让同一页面带上它（先合并本 PR，两处修改不重叠）。 |
| N | Speed test ranking / 测速排序 | (lizhangqu/HttpDNS) ping and port-80 plug-ins | **not ported** | stated |

**[EN]** New API for H: `CYLWebViewHttpDns.setHostAddresses(map of host to ordered IP list)`; it wraps `CYLLocalProxy.setHostAddresses`. **[CN]** 用例 H 新增接口：
`CYLWebViewHttpDns.setHostAddresses(域名到有序 IP 列表)`，对应 `CYLLocalProxy.setHostAddresses`。

### Second source: lizhangqu/HttpDNS / 第二个来源：lizhangqu/HttpDNS

**[EN]** [lizhangqu/HttpDNS](https://github.com/lizhangqu/HttpDNS) (last push 2016-01-27) is HttpDNSLib moved to an Android Studio Gradle project
with OkHttp 3.0.1 under it. Read on 2026-12-18. It also has **no licence file** and its tests are stubs (`2 + 2 == 4`, an empty `ApplicationTest`), so again
only behaviour was taken. What it adds, and how it maps to this project:

| lizhangqu/HttpDNS | Here / 本项目 |
|:---|:---|
| `INetworkRequests.requests(url)` and `requests(url, host)`: the project's own network library behind a small interface; the second form puts the IP in the URL and the name in the `Host` header | The same idea at our seam: `CYLJSBridgeAjaxConnectionFactory` (one `open(url)` per hop) and `CYLCronet.request(url, method, headers, body, callback)`. We keep the **name in the URL** and map it (case C), because the IP-in-URL form is case E |
| `OkHttpClient` with `followRedirects(false)` | Same reason, same choice: `CYLJSBridgeXMLHttpRequest` follows redirects itself so every hop is opened with its own host and cookies |
| `hostnameVerifier { true }` (HTTPS is **not** verified against the name) | **Not ported on purpose.** With CYLLocalProxy the WebView does the TLS handshake with the real name; the IP must serve a certificate for it (case E shows the failure) |
| Gradle: library module `dnscache` + `dnscache-sample`, `compile 'com.squareup.okhttp3:okhttp:3.0.1'` (2016 syntax) | Same shape: library `cylwebview` + `app`; one line `implementation(libs.cyllocalproxy)`, repository pinned by commit in `settings.gradle.kts` (see [HTTPDNS-Android.md](HTTPDNS-Android.md)) |
| Sample "simulation task": `url.txt`, thread pool (default 3 concurrent, 50 requests), graphs of time and success | Case M: `Example-Shared/web/dns/burst.html` runs `n` requests `c` at a time and publishes `window.cylBurstResult`; the Node run of its script gave `{"ok":50,"failed":0,"avgMs":33,"maxMs":80,"totalMs":590}` against a local server with 20 ms delay and `path=ping` (script only, not a browser, not a phone) |
| Ping and port-80 speed test, success and error counts, server priority | **Not ported** (case N), same reason as L |

**[CN]** [lizhangqu/HttpDNS](https://github.com/lizhangqu/HttpDNS)（最后推送 2016-01-27）是把 HttpDNSLib 改成 Android Studio Gradle 工程、底层换成 OkHttp 3.0.1 的版本。
2026-12-18 已读。它同样**没有许可证**，测试只是桩（`2 + 2 == 4`、空的 `ApplicationTest`），所以只借用行为。上表给出它新增的内容与对应关系。
重点：它的 `hostnameVerifier { true }` 不校验 HTTPS 域名，**有意不移植**；它的“模拟任务”移植为用例 M；测速排序不移植（用例 N）。

## Enhancements scenarios as on / off checks / Enhancements 场景改写成“开 / 关”检查

Each row: the user-visible symptom, the switch, and what changes when you flip it. "Panel" names the scenario or probe in the Test panel.
每行：用户能看到的现象、开关、翻转后的变化。

| Scenario of the notes / 笔记中的场景 | Symptom you can see / 能看到的现象 | Switch | On → | Off → | Panel / 面板 | State |
|:---|:---|:---|:---|:---|:---|:---|
| Single sign-on across redirects / 单点登录跨重定向 | open a page that needs login; you land on the login page and the session cookie of every hop is kept | `ajaxHook`, `cookieSetHook`, `cookieGetHook` | scenario `githubRedirect`: landed on `/login`, `return_to` set, native probe finds `_gh_sess` | not observed yet: the panel has not been run with the switches off | `githubRedirect` | Android run 2026-12-17 (8/8 on `githubLogin`); other platforms not run |
| Form POST loses its body / 表单 POST 丢 body | submit a form through the hook; the server echoes what it got | `ajaxHook` | body arrives complete | iOS NSURLProtocol road loses it; Android WebView sends it itself | `localSelfCheck` (23 cases) | iOS: tests; Android: instrumented test; panel run not done |
| HTTPDNS / IP direct / HTTPDNS 与 IP 直连 | the page opens although the local DNS is polluted | `hostMapping` (+ `cronetTransport` for native requests) | cases B to D above | polluted names fail | `dnsPollutionCases` | see the table above |
| Page that must not be hooked / 不能被 hook 的页面 | a payment or login page misbehaves when hooked | `hookExcludedPages` | the page runs un-hooked | the page is hooked | switch `hookExcludedPages` with an origin rule | iOS, Android, HarmonyOS; Flutter and React Native have the call, not the switch |
| Reuse of web views / WebView 复用 | the next Browser view is a reused web view, cleaned | `webViewPool` | reused view, cleaned | new view each time (applies to the next view) | none yet | tested in `CYLWebViewPoolInstrumentedTest`; not shown in the panel |
| Remote bridge script / 远程下发 bridge 脚本 | the bridge script comes from a server | `remoteBridgeScript` | TODO: no API | built-in script | disabled tag with the reason | TODO |

**[EN]** "State" is what exists, not a promise: a row without "run" has never been run through the panel. **[CN]** “状态”只写已有的事实。

## Sources / 来源

These are forum posts, blogs and vendor documents, 2015 to 2024; addresses and operator behaviour change, so re-verify before relying on one.
这些是论坛帖、博客与厂商文档（2015 到 2024 年）；IP 与运营商行为会变，使用前请重新验证。

- [V2EX: github.com answered with 127.0.0.1 and ::1](https://v2ex.com/t/855574) (case B)
- [GitHub network troubleshooting: `ssh -v` connects to ::1 and 127.0.0.1, hosts file as the fix](https://alsritter.github.io/docs/开发工具/Git/Github 网络排查) (cases A, B)
- [PaoPaoDNS test script: an answer of 127.0.0.1 is judged "DNS hijack"](https://www.github.com/kkkgo/PaoPaoDNS/discussions/120) (case B)
- [Alibaba Cloud HTTPDNS: simulate local DNS failure by setting the Wi-Fi DNS to an invalid address](https://help.aliyun.com/zh/document_detail/2995862.html) (cases C, G)
- [APNIC Labs: Chrome probes the resolver with random names to detect NXDOMAIN substitution](https://labs.apnic.net/?p=1761) (case F)
- [Ubuntu: basic DNSSEC troubleshooting (`+cd`, validating or not)](https://ubuntu.com/server/docs/how-to/networking/dnssec-troubleshooting) (background; DNSSEC is not tested here)
- [badssl.com: `wrong.host`, `expired`, `self-signed` certificate pages](https://github.com/lgarron/badssl.com) (case E)

## Platform matrix of the system-DNS flag / 系统 DNS 开关的平台矩阵

| Platform / 平台 | Flag / 开关 | Status / 状态 |
|:---|:---|:---|
| Android | `CYLWebViewHttpDns.fallbackToSystemDns` | implemented, unit-tested / 已实现并有单元测试 |
| React Native (Android) | `setFallbackToSystemDns`, `enable(map, { fallbackToSystemDns })` | implemented; optional on older native modules; restored when `enable` fails; node-tested, no device run / 已实现；旧原生模块可缺；`enable` 失败时恢复；有 node 测试，未在设备上运行 |
| iOS | `CYLWebHostMapping.fallbackToSystemDns` | implemented; `CYLWebHostMappingTests` 7 of 7 on the iOS 26.5 simulator (2026-12-25) / 已实现；`CYLWebHostMappingTests` 在 iOS 26.5 模拟器上 7/7 通过（2026-12-25） |
| React Native (iOS), other platforms / 其他平台 | no native side / 无原生侧 | no-op, `enable` gives false / 不做任何事，`enable` 返回 false |
| Flutter | see PR 64 / 见 PR 64 | separate PR / 单独 PR |
| HarmonyOS | see PR 66 / 见 PR 66 | separate PR / 单独 PR |
