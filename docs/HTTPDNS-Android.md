# HTTPDNS on Android and the other platforms (CYLCURLNetworking) / Android 与其他平台的 HTTPDNS（CYLCURLNetworking）

Opt-in; nothing changes unless the app calls it. Research behind it: [HTTPDNS-Network-Research.md](HTTPDNS-Network-Research.md).
可选启用；App 不调用就没有任何变化。背景调研见上述文档。

## Task / 任务

- Owner task relayed by the Mac session (2026-12-15): "integrate our own network library CYLCURLNetworking into the CYLWebViewController core on your platforms (Android, Flutter, React Native, HarmonyOS; mini program: say plainly IP direct connect is impossible). Skill: https://raw.githubusercontent.com/ChenYilong/CYLCURLNetworking/master/skills/cylcurlnetworking/SKILL.md … The core is a WebView library, so the integration is CYLLocalProxy (Android: com.chenyilong:cyllocalproxy:0.1.0 + CYLLocalProxyWebView.apply, raw Maven URL, INTERNET + ACCESS_NETWORK_STATE); Cronet only where the core makes native requests. Opt-in host mappings, default behaviour unchanged. Pin by commit/URL, no branch pin. Own branch + task log first; compile checks only; HarmonyOS compiles-only."
- **[EN]** WebView pages: `CYLWebViewHttpDns` starts CYLLocalProxy and routes every WebView of the process through it.
- **[CN]** WebView 页面：`CYLWebViewHttpDns` 启动 CYLLocalProxy，并让本进程所有 WebView 经它转发。

## Android: `CYLWebViewHttpDns`

```kotlin
// [EN] The app asks its HTTPDNS service and passes IP literals. [CN] App 向自己的 HTTPDNS 服务查询，并传入 IP 字面量。
val ok = CYLWebViewHttpDns.enable(mapOf("api.example.com" to "203.0.113.10"))   // main thread
CYLWebViewHttpDns.setHostMappings(mapOf("api.example.com" to "203.0.113.11"))   // when the answers change
// [EN] Several A records, in order: the next one is tried when a connection fails. [CN] 多条 A 记录，按顺序：连接失败时尝试下一条。
CYLWebViewHttpDns.setHostAddresses(mapOf("api.example.com" to listOf("203.0.113.10", "203.0.113.11")))
CYLWebViewHttpDns.disable()
```

- **[EN]** `setHostAddresses` (Android only; from Dart and JavaScript: `await CYLWebViewHttpDns.setHostAddresses({'api.example.com': ['203.0.113.10', '203.0.113.11']})`) is a no-op while the proxy is not
  running. When every listed address fails, the system DNS is tried, as for `setHostMappings`. Tested on loopback:
  `CYLWebViewHttpDnsFailoverTest` (case H of [Example-DNS-Pollution.md](Example-DNS-Pollution.md)).
- **[CN]** `setHostAddresses`（仅 Android；Dart 与 JavaScript 中调用：`await CYLWebViewHttpDns.setHostAddresses({'api.example.com': ['203.0.113.10', '203.0.113.11']})`）在代理未运行时不做任何事。列出的地址全部失败时，与
  `setHostMappings` 一样回退到系统 DNS。已在回环上测试：`CYLWebViewHttpDnsFailoverTest`（见上述文档用例 H）。

- **[EN]** Requests that the Ajax hook sends (`enableAjaxHook`) do not use the host mapping by default: they use the system DNS.
  `CYLWebViewHttpDns.proxiesAjax = true` (off by default, Kotlin only) sends them through the local proxy while it runs, so
  they use the same mapping and fallback as the page. Requests to the device itself, and requests with no running proxy, go as
  usual, and an app's own `CYLJSBridgeConfig.ajaxConnectionFactory` wins. With the switch on, the system's proxy settings do
  not apply to these requests, and an unreachable plain `http://` server gives the page HTTP 502 instead of status 0. `https://`
  through the proxy was not run on a device. On iOS the built-in session of hooked requests follows the mapping.
- **[CN]** Ajax hook 发出的请求（`enableAjaxHook`）默认不使用主机映射，而是使用系统 DNS。`CYLWebViewHttpDns.proxiesAjax = true`
  （默认关闭，仅 Kotlin）让这些请求在代理运行期间经由本地代理，使用与页面相同的映射与回退。发往本机的请求，或代理未运行时的请求，
  按原方式发送；App 自己的 `CYLJSBridgeConfig.ajaxConnectionFactory` 优先。开启时系统代理设置不作用于这些请求，无法连接的明文
  `http://` 服务器让页面得到 HTTP 502 而不是状态 0。经代理的 `https://` 未在设备上运行过。iOS 上被 hook 请求的内置 session
  遵循该映射。
- **[EN]** `CYLWebViewHttpDns.connectTimeoutMillis` (`Int?`, default `null` = 10000 ms, main thread): the time allowed for one
  connection attempt of the proxy. It counts for every address: mapped hosts, unmapped hosts and the system DNS fallback. Addresses
  are tried one after another, so a shorter value reaches the next one sooner (the examples use 3000). It is applied to a running
  proxy. From Dart and JavaScript: `await CYLWebViewHttpDns.setConnectTimeoutMillis(3000)`; a value is 1 to 2147483647, or null for the default; another value is refused (Kotlin throws `IllegalArgumentException`, the Dart and JavaScript calls fail) and the old one stays.
- **[CN]** `CYLWebViewHttpDns.connectTimeoutMillis`（`Int?`，默认 `null` 即 10000 毫秒，主线程）：代理单次连接尝试的时限。它对每个
  地址生效：有映射的域名、没有映射的域名以及系统 DNS 回退。地址逐个尝试，因此较小的值能更快换到下一个（示例使用 3000）。
  对正在运行的代理立即生效。Dart 与 JavaScript 中调用：`await CYLWebViewHttpDns.setConnectTimeoutMillis(3000)`；取值为 1 到 2147483647，null 为默认值；其他值会被拒绝（Kotlin 抛出 `IllegalArgumentException`，Dart 与 JavaScript 的调用失败），原值保留。
- **[EN]** `enable` returns false and starts nothing when the installed WebView has no proxy override; keep the current approach then. A
  host without a mapping, or whose IPs all fail, uses the system DNS. The server at the IP must hold a certificate for the host name: the
  WebView's TLS keeps SNI and the certificate check on the host name. Loopback stays direct.
- **[CN]** 当前 WebView 不支持代理覆盖时 `enable` 返回 false 且不启动任何东西，此时保持原有方式。没有映射的域名，或其 IP 全部失败时，使用系统 DNS。
  IP 上的服务器必须持有该域名的证书：WebView 的 TLS 仍以域名做 SNI 与证书校验。回环地址保持直连。
- **[EN]** `CYLWebViewHttpDns.fallbackToSystemDns` (var, default `true`, main thread): whether a mapped host whose IPs all fail is
  then looked up with the system DNS. Set it to `false` when a polluted or wrong answer must fail visibly instead of being hidden
  by the system DNS (DNS case B of [Example-DNS-Pollution.md](Example-DNS-Pollution.md)). `false` stops mapped hosts only: a host
  without a mapping is still resolved by the system DNS (proxy library 1.101.2). It reaches the running proxy at once and a proxy
  created later, and stays across `disable` / `enable`. It maps to `CYLLocalProxy.fallbackToSystemDns` (a volatile property of the
  library, so a proxy thread sees the change).
- **[CN]** `CYLWebViewHttpDns.fallbackToSystemDns`（var，默认 `true`，主线程）：有映射的域名在其 IP 全部失败后，是否改用系统 DNS
  解析。需要让被污染或错误的答案明确失败、而不被系统 DNS 掩盖时设为 `false`（[Example-DNS-Pollution.md](Example-DNS-Pollution.md)
  的 DNS 用例 B）。`false` 只阻止有映射的域名：没有映射的域名仍由系统 DNS 解析（代理库 1.101.2）。它立即作用于正在运行的代理，
  也作用于之后创建的代理，并在 `disable` / `enable` 之后保持。对应 `CYLLocalProxy.fallbackToSystemDns`（库中的 volatile 属性，
  代理线程能看到变化）。
- **[EN]** The library depends on `io.github.chenyilong:cyl-curl-networking-local-proxy:1.101.2` from the CYLCURLNetworking static Maven repository, pinned by
  commit `dc46c8d1` in `Example-Android/settings.gradle.kts` (exclusive content for this one module). It needs `INTERNET`
  (the core declares it) and `ACCESS_NETWORK_STATE` (the app declares it). The Kotlin package is unchanged.
- **[CN]** 库依赖 CYLCURLNetworking 静态 Maven 仓库中的 `io.github.chenyilong:cyl-curl-networking-local-proxy:1.101.2`，在 `Example-Android/settings.gradle.kts` 中按提交 `dc46c8d1` 固定
  （仅这一个模块由该仓库独占）。需要 `INTERNET`（核心已声明）与 `ACCESS_NETWORK_STATE`（由 App 声明）。Kotlin 包名不变。
- **[EN]** An app that named the old group `com.chenyilong` in its own Gradle files changes the repository address and the filter to the ones below. The filter names the module, not the group, because the other CYL Android libraries have the same group `io.github.chenyilong`. An app that also uses the Cronet example below adds a second line, `includeModule("io.github.chenyilong", "cyl-curl-networking-cronet")`, because that artifact comes from the same repository.
- **[CN]** 在自己的 Gradle 文件里写过旧 group `com.chenyilong` 的 App，需要把仓库地址与过滤改成下面的内容。过滤写模块而不是 group，因为其他 CYL Android 库使用同一个 group `io.github.chenyilong`。同时使用下面 Cronet 示例的 App 再加一行 `includeModule("io.github.chenyilong", "cyl-curl-networking-cronet")`，因为该构件来自同一个仓库。

```kotlin
// settings.gradle.kts, dependencyResolutionManagement.repositories
// [EN] CYLLocalProxy (CYLCURLNetworking): a static Maven repository inside the GitHub repository, pinned by commit (not by branch).
// [CN] CYLLocalProxy（CYLCURLNetworking）：GitHub 仓库内的静态 Maven 仓库，按提交固定（不按分支）。
exclusiveContent {
    forRepository { maven("https://raw.githubusercontent.com/ChenYilong/CYLCURLNetworking/dc46c8d1532a8065394e45f496620eb0998ece30/Binaries/android/maven") }
    filter { includeModule("io.github.chenyilong", "cyl-curl-networking-local-proxy") }
}
```

- **[EN]** Verified on a device (2026-12-17, API 37 emulator, `CYLWebViewHttpDnsInstrumentedTest`): a page of `http://api.cyl.test:<port>/`, a name no DNS knows, loads in a real WebView only through the mapping to 127.0.0.1. HTTPS with SNI is covered by the library's own tests, not by this one.
- **[CN]** 已在设备上验证（2026-12-17，API 37 模拟器，`CYLWebViewHttpDnsInstrumentedTest`）：任何 DNS 都不认识的域名 `http://api.cyl.test:<port>/` 的页面，在真实 WebView 中只有经映射到 127.0.0.1 才能加载。HTTPS 与 SNI 由库自己的测试覆盖，不在本测试中。
- **[EN]** Not verified: WebSocket, POST with a body, cookies, background and foreground switches, mapping updates (the library's own status).
  No device test of this integration yet; unit tests only.
- **[CN]** 未验证：WebSocket、带 body 的 POST、Cookie、前后台切换、映射更新（库自身的状态）。本集成尚未在设备上测试，只有单元测试。

- **[EN]** Fixed by CYLCURLNetworking 1.101.2: with `cyllocalproxy` 0.1.0, an app that turns HTTPDNS on could stop with an uncaught
  `SocketException` "Socket is closed" (`CYLLocalProxy.kt:155`), seen once each in the React Native and Flutter examples.
- **[CN]** 已由 CYLCURLNetworking 1.101.2 修复：使用 `cyllocalproxy` 0.1.0 时，启用 HTTPDNS 的 App 可能因未捕获的
  `SocketException` “Socket is closed”（`CYLLocalProxy.kt:155`）崩溃，React Native 与 Flutter 示例中各出现过一次。

## Android: native `ajax` requests through Cronet (no core change) / Android：原生 `ajax` 请求经 Cronet（核心无改动）

```kotlin
// [EN] build.gradle: implementation("io.github.chenyilong:cyl-curl-networking-cronet:1.101.2") (minSdk 24; 4 to 8 MB of native code per ABI: the core does NOT depend on it).
// [CN] build.gradle：implementation("io.github.chenyilong:cyl-curl-networking-cronet:1.101.2")（minSdk 24；每个 ABI 增加 4 到 8 MB 原生代码：核心不依赖它）。
CYLCronet.start(application, CYLCronetOptions(hostMappings = mapOf("api.example.com" to "203.0.113.10")))
val config = CYLJSBridgeConfig(
    ajaxConnectionFactory = CYLJSBridgeAjaxConnectionFactory { url -> CYLCronet.engine().openConnection(URL(url)) as? HttpURLConnection },
)
```

- **[EN]** `CYLCronet.engine()` is read on every call, so a new engine after `CYLCronet.setHostMappings` is used by the next hop. Give Cronet and `CYLWebViewHttpDns` the same HTTPDNS answers. The module still sets method, headers, cookies and body and follows redirects itself (one `open` per hop). Not run: this snippet was not compiled or run on a device; Cronet has no certificate pinning and no HTTP cache.
- **[CN]** 每次调用都会读取 `CYLCronet.engine()`，因此 `CYLCronet.setHostMappings` 之后的新引擎会用于下一跳。请让 Cronet 与 `CYLWebViewHttpDns` 使用同一份 HTTPDNS 结果。方法、请求头、Cookie 与 body 仍由模块设置，重定向仍由模块处理（每跳一次 `open`）。未验证：该片段未编译、未在设备上运行；Cronet 没有证书固定与 HTTP 缓存。

## Other platforms / 其他平台

| Platform | Status |
|:---|:---|
| Flutter, React Native (Android) | They compile the Android core's sources, so they need the same dependency and repository (see their Gradle files). Switch: Flutter `CYLWebViewHttpDns.enable(hostMappings)` / `setHostMappings` / `disable` / `isEnabled()` (method channel `com.cyl.webview/CYLWebViewHttpDns`); React Native `CYLWebViewHttpDns.enable(hostMappings)` / `setHostMappings` / `disable` / `isEnabled()` (native module `CYLWebViewHttpDns`, a classic module that the New Architecture loads through interop). All return Promises / Futures, run on the main thread, and do nothing (`enable` and `isEnabled` give false) on other platforms. Only compiled and unit-tested with a mocked channel, not run on a device. / 它们直接编译 Android 核心源码，因此需要同样的依赖与仓库。开关：Flutter `CYLWebViewHttpDns.enable(hostMappings)` / `setHostMappings` / `disable` / `isEnabled()`（method channel `com.cyl.webview/CYLWebViewHttpDns`）；React Native `CYLWebViewHttpDns.enable(hostMappings)` / `setHostMappings` / `disable` / `isEnabled()`（原生模块 `CYLWebViewHttpDns`，经典模块，新架构经 interop 加载）。均返回 Promise / Future，在主线程运行，其他平台不做任何事（`enable` 与 `isEnabled` 返回 false）。仅编译并用模拟 channel 做了单元测试，未在设备上运行。 |
| HarmonyOS | **[EN]** CYLCURLNetworking has no HarmonyOS WebView proxy (only a request API over RCP), but the **platform** does: ArkWeb documents `ProxyController.applyProxyOverride` (API 15+, with `insertBypassRule`) [doc](https://gitcode.com/openharmony/docs/blob/master/en/application-dev/reference/apis-arkweb/arkts-apis-webview-ProxyController.md), and `@ohos.net.socket` has `TCPSocketServer` / `TCPSocket`. So the same design as Android (a local CONNECT proxy, then the proxy override) looks possible, but it would be **our own code**, not CYLCURLNetworking. Read in the docs on 2026-12-18; **not tried on a device or emulator** then; since integrated as our own `CYLWebHostMapping` (run on the emulator, see [HarmonyOS-Pool-HostMapping.md](HarmonyOS-Pool-HostMapping.md)). See the plan in `docs/Local-Server-CrossPlatform.md`. **[CN]** CYLCURLNetworking 没有 HarmonyOS 的 WebView 代理（只有基于 RCP 的请求 API），但**平台**有：ArkWeb 文档提供 `ProxyController.applyProxyOverride`（API 15+，可配 `insertBypassRule`），`@ohos.net.socket` 有 `TCPSocketServer` / `TCPSocket`。因此与 Android 相同的设计（本地 CONNECT 代理加代理覆盖）看起来可行，但需要**我们自己写**，不是 CYLCURLNetworking。2026-12-18 据文档阅读；当时**未在真机或模拟器上试过**；之后已作为自研的 `CYLWebHostMapping` 集成（在模拟器上运行过，见 [HarmonyOS-Pool-HostMapping.md](HarmonyOS-Pool-HostMapping.md)）。方案见 `docs/Local-Server-CrossPlatform.md`。 |
| Mini Program | **IP direct connection is impossible**: requests go through `wx.request`, which only accepts the host names in the domain whitelist and gives no control over DNS or SNI. / **无法做 IP 直连**：请求只能经 `wx.request`，只接受域名白名单中的域名，无法控制 DNS 与 SNI。 |

## Note: the local server behind scenarios G and H (task 35) / 说明：场景 G、H 背后的本地服务（任务 35）

**[EN]** The offline HTTPDNS scenarios of the Test panel (G: `api.cyl.test` maps to `127.0.0.1`, H: the same URL without the mapping fails) answer from the core's `CYLLocalServer`, which has run on the Ktor server (CIO) since 2026-12-18 ([Local-Server.md](Local-Server.md)). The HTTPDNS proxy (`CYLLocalProxy`) did not change; both scenarios gave the same results on the Ktor version (G 1/1, H `net::ERR_NAME_NOT_RESOLVED`), also in a minified build. Not checked: whether requests to `127.0.0.1` itself bypass the proxy.
**[CN]** 测试面板的离线 HTTPDNS 场景（G：`api.cyl.test` 映射到 `127.0.0.1`，H：同一 URL 无映射则失败）由核心的 `CYLLocalServer` 应答，它自 2026-12-18 起运行在 Ktor server（CIO）上（[Local-Server.md](Local-Server.md)）。HTTPDNS 代理（`CYLLocalProxy`）没有改动；两个场景在 Ktor 版本上结果相同（G 1/1，H `net::ERR_NAME_NOT_RESOLVED`），压缩构建中也一样。未核对：对 `127.0.0.1` 本身的请求是否绕过代理。
