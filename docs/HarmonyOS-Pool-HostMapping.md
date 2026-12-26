# HarmonyOS: web view pool and host mapping (compiled; host mapping run on the emulator, pool not run) / 鸿蒙：WebView 池与主机映射（已编译；主机映射已在模拟器运行，池未运行）

## Task record / 任务记录 (Task 33, 2026-12-18)

**Prompt (verbatim) / 原始提示：** "把 webViewPool 和 hostMapping 也静态写出来" and "开pr继续".

**[EN]** Write the two remaining HarmonyOS switches statically, mark them unverified, open a PR, hand the test run over once.
**[CN]** 静态写出鸿蒙剩下的两个开关，标记未验证，开 PR，一次性交付测试。

The API facts below were read in the OpenHarmony reference (`apis-arkweb` and `apis-network-kit`) on 2026-12-18, not recalled.

## `webViewPool`: `CYLWebViewPreloader` / 池

**[EN]** ArkWeb has **no reusable Web instance** to hand out: a Web component belongs to a page of the UI tree, so Android's
pool of `WebView` objects has no equivalent. What the platform offers, and what this switch uses:

| Call | Reference fact |
|:---|:---|
| `WebviewController.initializeWebEngine()` | loads the engine library once per process, main thread only, not in a worker |
| `WebviewController.prepareForPageLoad(url, true, n)` | DNS and sockets before the load; `n` is 1 to 6 (error 17100013), URL up to 2 MB (17100002) |
| `controller.prefetchPage(url)` | one URL; not twice within 500 ms; cached about 5 minutes |

`CYLWebViewPoolPolicy.ts` (pure, 3 node tests) holds the rules: socket clamp, http(s) check, the 500 ms gate and the 5 minute
freshness. `CYLWebViewPreloader.ets` calls ArkWeb; it does nothing while `CYLWebViewPreloader.isEnabled` is false and
returns a reason string instead of throwing. Example: the `webViewPool` tag turns it on and a scenario is prefetched before its load.

**[CN]** ArkWeb **没有可复用的 Web 实例**：Web 组件属于 UI 树中的页面，因此没有对应 Android `WebView` 对象池的东西。本开关使用平台提供的
能力：引擎预加载、预连接（1 到 6 个 socket）、页面预取（500 毫秒内不可重复，缓存约 5 分钟）。规则在纯 TypeScript 的
`CYLWebViewPoolPolicy.ts`（3 个 node 测试），ArkWeb 调用在 `CYLWebViewPreloader.ets`。

## `hostMapping`: `CYLWebHostMapping` / 主机映射

**[EN]** The design of Android (`CYLWebViewHttpDns`) and iOS (`CYLWebHostMapping`): a local CONNECT proxy sends a host name to the IP
the app resolved; TLS stays end to end, so SNI and the certificate check still use the host name.

- `ProxyController.applyProxyOverride(config, callback)` (API 15+) sets the proxy of **all web pages of the app**; `removeProxyOverride` undoes it; the reference says the new proxy may not be used at once and to wait for the callback before loading.
- The config here: `insertProxyRule('http://127.0.0.1:<port>', ...)` for `MATCH_HTTPS` and, since plain http is forwarded, for `MATCH_HTTP`.
- The proxy is a `TCPSocketServer` on `127.0.0.1` (`listen` with port 0: "randomly allocated by the system", then `getLocalAddress()` for the port, API 12+). Upstream is a `TCPSocket` to the IP.
- `CYLHostMappingProxy.ts` (pure, node tests with fake sockets): the CONNECT head parser, the session (resolve, connect, answer 200, copy bytes both ways, 400 and 502 answers, bytes sent before the connection is up are kept in order), the mapping table (unmapped hosts go to the system resolver; at first, one that resolves to a loopback, private or link-local address gets 502. To reach such a name, for example an intranet host over https, map it: `host=ip`. Since 2026-12-25 plain http goes through the proxy too).
- `CYLWebHostMapping.ets`: `enable(mappings)` (returns a Promise with null or a reason), `setHostMappings`, `disable()`, `onTunnel` for an event log. Mapping text is `host=ip` lines.
- Example: the `hostMapping` tag; the mapping comes from the debug start parameter `--ps hostMappings "github.com=<ip>"` (empty: every host goes through the proxy and the system resolver, which tests the proxy path alone).

**[CN]** 与 Android、iOS 相同的设计：本地 CONNECT 代理把主机名送到 App 解析的 IP，TLS 保持端到端。`applyProxyOverride`（API 15+）作用于应用内
**所有网页**；文档说明新代理可能不会立即生效，加载页面前应等待回调。代理为 `127.0.0.1` 上的 `TCPSocketServer`，端口由系统分配。

### Since 2026-12-23 (node-tested, not run on a device or emulator) / 2026-12-23 起（node 测试，未在设备或模拟器上运行）

- **[EN]** A mapping may list several IPs (`host=ip1,ip2`): they are tried in order until one connects (failover). When `enable()` fails, the example takes the `hostMapping` tag back; a changed mapping reloads the page (`f14ff90`).
- **[CN]** 一个映射可写多个 IP（`host=ip1,ip2`）：按顺序尝试直到某个连接成功（故障切换）。`enable()` 失败时示例取消 `hostMapping` 标签；映射改变后刷新页面（`f14ff90`）。
- **[EN]** Closing the proxy server never throws, also below API 20 where `TCPSocketServer.close` is missing or returns no promise. A panel run sets the card's `hostMapping` switch before the local server starts and puts it back after the queue (`6f15e8d`).
- **[CN]** 关闭代理服务器从不抛错，包括没有 `TCPSocketServer.close` 或它不返回 Promise 的 API 20 以下系统。面板运行在本地服务启动前设置卡片的 `hostMapping` 开关，队列结束后还原（`6f15e8d`）。

### Limits written down / 已知限制

- HTTPS is tunnelled; a plain http request is forwarded with a rewritten head, one request per connection. / HTTPS 走隧道；明文 http 请求改写请求头后转发，一个连接一个请求。
- **[EN]** Limits: with the back/forward cache on, a page restored from it has lost the answers to the calls it had open; upload progress through the proxy measures the way to the proxy, not to the server; the queue limit is per connection; a body above 16 MiB sent while connecting gets 413.
- **[CN]** 限制：开启后退/前进缓存时，从缓存恢复的页面收不到它原先未完成调用的应答；经代理的上传进度量到的是到代理而非到服务器；队列上限按连接计算；连接建立期间超过 16 MiB 的 body 返回 413。
- The proxy override is for every web page of the app, not one Web component.
- Hosts whose mapped addresses all fail are looked up with the system DNS (`fallbackToSystemDns`, default true), and `CYLWebHostMapping.bypassRules` leaves hosts out of the proxy (read by `enable`). / 映射地址全部失败的主机改用系统 DNS（`fallbackToSystemDns`，默认 true）；`CYLWebHostMapping.bypassRules` 让指定主机不经代理（由 `enable` 读取）。
- IP in a URL, HTTP/2 coalescing and DNS pollution cases of `docs/Example-DNS-Pollution.md` are not reasoned through for ArkWeb.
- The default `ajaxTransport` (Remote Communication Kit) does **not** go through this proxy as a separate decision: whether it honours `applyProxyOverride` is unchecked (the override is documented for web pages).
- Not here: IPv6 literal mapping tests beyond the head parser, proxy authentication, a cap on concurrent tunnels.

## Test conditions / 测试条件

| Gate | Condition | State |
|:---|:---|:---|
| G1 code complete | core code, example wiring, JSON `api`, docs, CHANGELOG, UNVERIFIED mark | met for both switches |
| G2 Linux checks | HarmonyOS core node tests (72), shared scenarios and checks (12), `sync-bridge-js.js --check` | met |
| G3 toolchain | a machine with `hvigorw` and an emulator | `hvigorw assembleHap` (default and emulator HAP) **BUILD SUCCESSFUL** on 2026-12-19 (head `b85b0a5`, JDK 17, DevEco SDK 6.0.1); host mapping on the emulator: run (see Score); pool: not run |
| G4 pass criteria | no CompileArkTS error; `webViewPool` tag: status shows "engine warmed up", a scenario shows "[prefetched]" (and "[no prefetch: …]" when called again within 500 ms); `hostMapping` tag: status shows the proxy port, `githubLogin` passes with the proxy ON and the page loads; with a deliberately wrong IP for `github.com` the page fails to load (proof the mapping is used) | open |

## Hand-off for the one test run / 一次性测试交付

"Check out the branch of this PR (it is stacked on `feat/harmony-parity`). 1) `hvigorw assembleHap`; first suspects: `connection.getAddressesByName`
(`@kit.NetworkKit`), `socket.TCPSocketServer.getLocalAddress().port` (optional), `TCPSocketConnection.send({data})`, `webview.ProxyController` callback
types. 2) Start with `--ps hostMappings "github.com=<a real GitHub IP>"`, open Test, switch `hostMapping` ON, run `githubLogin`; then a wrong
IP and see it fail. 3) Switch `webViewPool` ON and run a scenario twice quickly. 4) Report each G4 line in the PR."

## Score / 评分 (own estimate)

Written and node-tested (72 tests); **compiled** with `hvigorw assembleHap` (BUILD SUCCESSFUL, 2026-12-19), `hostMapping` **run on the emulator** (below), `webViewPool` and a device not run. **Estimate 74/100** (55 before the compile); `DONE` only at 100.

**[EN]** Run on the Mate 70 Pro emulator (API 21, 2026-12-19) with the HAP of PR 55 (this code plus the panel): `githubLogin` with the `hostMapping` tag ON and `--ps hostMappings "github.com=4.237.22.38"` (a GitHub address): **9 of 9 checks passed**; with `github.com=127.0.0.1` the page fails with `ERR_TUNNEL_CONNECTION_FAILED` (0 of 9), which proves the mapping is used; the proxy started and `applyProxyOverride` worked, no crash. `webViewPool` was **not run**.
**[CN]** 在 Mate 70 Pro 模拟器（API 21，2026-12-19）上用 PR 55 的 HAP（本代码加面板）运行：开启 `hostMapping` 标签并使用 `--ps hostMappings "github.com=4.237.22.38"`（GitHub 地址）时 `githubLogin` **9 项检查全部通过**；映射为 `github.com=127.0.0.1` 时页面以 `ERR_TUNNEL_CONNECTION_FAILED` 失败（0/9），证明映射确实被使用；代理已启动，`applyProxyOverride` 生效，没有崩溃。`webViewPool` **未运行**。

**[EN]** Since 2026-12-25 `bypassRules` leaves hosts out of the proxy. / **[CN]** 自 2026-12-25 起 `bypassRules` 可让指定主机不经代理。

TODO: run `webViewPool` on the emulator and a device; check that the proxy path works with ArkWeb (rule format, wait for callback); whether Remote Communication Kit uses the override; a real instance pool is not possible on ArkWeb (a dynamic Web component with `NodeController` is the nearest idea, not read yet).

## Build and hardening / 编译与加固 (2026-12-23, Windows session, commits `01352db`, `1e0265e`)

**[EN]** Note 2026-12-25: this pass is history; plain http now goes through the proxy too.
**[CN]** 2026-12-25 注：本节为历史记录；明文 http 现在也经过代理。

**[EN]** The HAP now compiles: DevEco Studio 6.0.1, hvigor 6.0.1, `hvigorw.bat assembleHap --no-daemon`, unsigned, BUILD SUCCESSFUL, ArkTS warnings only. It was **not run on a HarmonyOS device or emulator** in this pass. Proxy (`CYLHostMappingProxy.ts`, `CYLWebHostMapping.ets`): a 15 s timeout for resolve and connect (502), a 1 MiB cap on bytes buffered before the tunnel opens, an unmapped host that resolves to a loopback, private or link-local address is refused (the mapping is the allow-list, so the example's `127.0.0.1` mapping works), `disable()` closes open tunnels, `enable()` and `disable()` run in order and the example awaits `enable()` before it loads. Example local server: a random token on every request, a Host allow-list, one request deadline per connection. Node tests 125 of 125, `scripts/shared-scenarios.test.js` 20 of 20 (reported by the Windows session; read from the commit message).
**[CN]** HAP 现在可以编译：DevEco Studio 6.0.1、hvigor 6.0.1、`hvigorw.bat assembleHap --no-daemon`、未签名、BUILD SUCCESSFUL，只有 ArkTS 警告。本轮**没有在鸿蒙设备或模拟器上运行**。代理：解析与连接 15 秒超时（502），隧道打开前缓冲上限 1 MiB，解析到回环、私有或链路本地地址的未映射域名被拒绝（映射即白名单，示例的 `127.0.0.1` 映射仍可用），`disable()` 关闭已打开的隧道，`enable()` 与 `disable()` 按顺序执行且示例在加载前等待 `enable()`。示例本地服务：每个请求带随机令牌、Host 白名单、每个连接一个请求期限。node 测试 125 项全部通过，`scripts/shared-scenarios.test.js` 20 项全部通过（Windows 会话报告，取自提交说明）。

**[EN]** For app developers: an https host without a mapping that resolves to a loopback, private or link-local address (an intranet name) now gets **502**. Map it (`host=ip`) to reach it. Plain http is not proxied and is not affected.
**[CN]** 应用开发者注意：没有映射的 https 主机如果解析到回环、私有或链路本地地址（例如内网域名），现在返回 **502**。要访问它请添加映射（`host=ip`）。明文 http 不经代理，不受影响。

**[EN]** Update 2026-12-25: plain http now goes through the proxy. The rule for unmapped private addresses is being changed; this paragraph will follow.
**[CN]** 2026-12-25 更新：明文 http 现在也经过代理。未映射私有地址的规则正在修改，本段随后更新。

**[EN]** Since `aaf8b86`, `100.64.0.0/10` and a local IPv4 inside NAT64 (`64:ff9b::/96`) or 6to4 (`2002::/16`) count as local too.
**[CN]** 自 `aaf8b86` 起，`100.64.0.0/10` 以及 NAT64（`64:ff9b::/96`）或 6to4（`2002::/16`）中嵌入的本地 IPv4 也算作本地地址。
