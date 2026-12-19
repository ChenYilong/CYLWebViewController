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
- The config here: `insertProxyRule('http://127.0.0.1:<port>', MATCH_HTTPS)` and `insertDirectRule(MATCH_HTTP)`.
- The proxy is a `TCPSocketServer` on `127.0.0.1` (`listen` with port 0: "randomly allocated by the system", then `getLocalAddress()` for the port, API 12+). Upstream is a `TCPSocket` to the IP.
- `CYLHostMappingProxy.ts` (pure, 6 node tests with fake sockets): the CONNECT head parser, the session (resolve, connect, answer 200, copy bytes both ways, 400 and 502 answers, bytes sent before the connection is up are kept in order), the mapping table (unmapped hosts go to the system resolver).
- `CYLWebHostMapping.ets`: `enable(mappings)` (returns a Promise with null or a reason), `setHostMappings`, `disable()`, `onTunnel` for an event log. Mapping text is `host=ip` lines.
- Example: the `hostMapping` tag; the mapping comes from the debug start parameter `--ps hostMappings "github.com=<ip>"` (empty: every host goes through the proxy and the system resolver, which tests the proxy path alone).

**[CN]** 与 Android、iOS 相同的设计：本地 CONNECT 代理把主机名送到 App 解析的 IP，TLS 保持端到端。`applyProxyOverride`（API 15+）作用于应用内
**所有网页**；文档说明新代理可能不会立即生效，加载页面前应等待回调。代理为 `127.0.0.1` 上的 `TCPSocketServer`，端口由系统分配。

### Limits written down / 已知限制

- HTTPS only is proxied; http goes direct. The proxy override is for every web page of the app, not one Web component.
- IP in a URL, HTTP/2 coalescing and DNS pollution cases of `docs/Example-DNS-Pollution.md` are not reasoned through for ArkWeb.
- The default `ajaxTransport` (`@ohos.net.http`) does **not** go through this proxy as a separate decision: whether it honours `applyProxyOverride` is unchecked (the override is documented for web pages).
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

TODO: run `webViewPool` on the emulator and a device; check that the proxy path works with ArkWeb (rule format, wait for callback); whether `net.http` uses the override; excluded hosts; a real instance pool is not possible on ArkWeb (a dynamic Web component with `NodeController` is the nearest idea, not read yet).
