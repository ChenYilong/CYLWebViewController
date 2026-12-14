# Replace the NSURLProtocol road: WKURLSchemeHandler, iOS 17 API, HTTPDNS, Chromium network stack / 替换 NSURLProtocol 方案：WKURLSchemeHandler、iOS 17 新 API、HTTPDNS、Chromium 网络库

Research only: no code of the library changed. Related: [FAQ.md](FAQ.md) (processes and body loss), [AjaxHook.md](AjaxHook.md), [AjaxHook-Proxy-Research.md](AjaxHook-Proxy-Research.md).
仅为调研，未修改库代码。

## Task / 任务

- Owner prompt (verbatim, 2026-12-14): "写一个调研文档iOS 我想改为下面的方案： 将下面的方案融合替换我们现有的NSURLProtocol方案https://github.com/zhengmiaokai/MKWebResources 并引入iOS17新API来完成优化。https://help.aliyun.com/en/dns/httpdns-best-practice-of-accessing-alibaba-cloud-httpdns-sdk-in-ios-webview-scenario?spm=a2c4g.11186623.help-menu-29697.d_1_4_8_2_2.55af66a0JoNcz7 针对本地网络库，我想采用https://github.com/chromium/chromium 因为他支持sni设置，我需要对本库支持httpdns"
- **[EN]** Write a research document for iOS: fuse MKWebResources into our NSURLProtocol road and replace it, bring in the
  iOS 17 new API for the optimisation (the Alibaba Cloud HTTPDNS WebView article), and use Chromium as the local network
  library because it supports SNI settings; the library must support HTTPDNS.
- **[CN]** 见上方原文。

Rubric (100; never stop below 60) / 评分（100 分；低于 60 不停止）:

| Item | Points | Got | Evidence |
|:---|---:|---:|:---|
| Sources read: MKWebResources, the Alibaba article, Chromium | 25 | 17 | MKWebResources read (README and 4 source files). The Alibaba page could **not** be read (host blocked in this session): -6, partly made up by the owner's PDF of a juejin article on IP-direct connection ([read](#the-owners-pdf-ip-direct-connection-on-ios-juejin-2023-12-13--负责人提供的-pdfios-ip-直连掘金-2023-12-13)). Chromium's DNS / SNI docs (googlesource) could **not** be read, only the GitHub mirror: -2 |
| Our road compared with each option | 25 | 22 | [Compare](#compare--对比) |
| Claims separated into read / reasoned / unverified | 20 | 18 | [Evidence levels](#evidence-levels--证据等级) |
| Verdict and staged plan with reasons | 20 | 17 | [Verdict](#verdict--结论) |
| Not run: nothing was built or measured | 10 | 0 | [TODO](#todo) |
| **Total** | **100** | **74** | |

## Evidence levels / 证据等级

- **[EN]** **Read** = seen in a page or in code during this task. **Reasoned** = my reading of how the platform works,
  not found in a page here; check before relying on it. **Unverified** = needs the missing source.
- **[CN]** **已读** = 本任务中在页面或代码里看到。**推断** = 我对平台行为的判断，本次未在页面中找到，使用前需核对。**未验证** = 需要缺失的来源。

## The owner's PDF: IP-direct connection on iOS (juejin, 2023-12-13) / 负责人提供的 PDF：iOS IP 直连（掘金，2023-12-13）

- **[EN]** Read (10 pages; this is a juejin article by "ttz", **not** the Alibaba Cloud page; the Alibaba page is still unread). Its points:
  1. **Replace the host with the IP** and trust the certificate in `urlSession(_:didReceive:)`: fine below iOS 17, and wrong for cloud servers that
     serve many certificates by SNI, because `URLSession` handshakes with the **URL host only** and ignores the `Host` header (no SNI for an IP).
  2. **iOS 17 breaks this**: ATS no longer allows connections to IP addresses by default (error -1200); the fix is `NSAllowsArbitraryLoads` = YES, or
     IP / CIDR entries in `NSExceptionDomains`. If neither is possible and the server needs SNI, the article has no answer.
  3. **CFNetwork** can set the handshake host (`kCFStreamSSLPeerName`) but is a low-level, deprecated API that you must wrap yourself; Tencent's HTTPDNS SDK contains such an
     implementation (closed source, not tried by the author).
  4. **curl** has to be built for iOS; **SSURLSession** (the author's extraction from swift-corelibs-foundation) accepts `resolve` / `connectTo` headers
     so the URL keeps its host. Drawbacks: unfinished parts (`URLAuthenticationChallenge`, so no SSL pinning), larger package, Swift only.
  5. Conclusion of the article: IP-direct is **still not solved well**. Reader comments: Chromium's network library is suggested, and another reader says Chromium on iOS looks
     unmaintained and the `URLSession` delegate callbacks (for example download progress) do not fire; HappyDNS (Qiniu) is named.
- **[CN]** 已读（10 页；这是掘金文章，作者 ttz，**不是**阿里云页面，阿里云页面仍未读）。要点：(1) 把 URL 的 host 换成 IP 并信任证书：iOS 17 以下可用，但云服务器按 SNI 返回多证书时会失败，
  因为 `URLSession` 握手只看 **URL 的 host**，不看 `Host` 头；(2) **iOS 17 起 ATS 默认禁止连接 IP**（-1200），需 `NSAllowsArbitraryLoads` 或 `NSExceptionDomains` 加 IP / CIDR；
  (3) CFNetwork 可设握手 host（`kCFStreamSSLPeerName`），但是底层且已废弃的 API，要自己封装；(4) curl 需自己编译，SSURLSession 用 `resolve` / `connectTo` 头保留 URL host，
  但 `URLAuthenticationChallenge` 未完成（无法做 SSL pinning）、包体积变大、仅 Swift；(5) 文章结论：IP 直连目前没有好的解法；评论区提到 Chromium（有人说 iOS 版似乎不再维护、`URLSession` 代理回调不触发）和七牛 HappyDNS。
- **[EN]** What this changes in the research: (a) the **iOS 17 ATS rule for IP addresses** is a real constraint on any IP-in-URL approach (stated in the article from Apple's release notes, not checked
  against Apple's page here); (b) it **supports** the local-proxy idea (reasoned): a raw socket to the IP from the proxy is not an ATS-governed `URLSession` load, and WebKit still
  talks TLS with the real host name; (c) it **confirms** the Chromium-on-iOS maintenance risk already read in Cronet's README; (d) "iOS 17 new API" in the owner's prompt is still not found in a page: the article mentions
  the iOS 17 **ATS change**, not a new WebKit API, so the `proxyConfigurations` idea remains my recollection, **unverified**.
- **[CN]** 对本调研的影响：(a) iOS 17 对 IP 的 ATS 规则是任何“URL 里放 IP”方案的真实约束（文章引自苹果发布说明，此处未核对苹果原页）；(b) 支持本地代理的思路（推断）：代理对 IP 建原始 socket，不属于 ATS 管控的
  `URLSession` 请求，WebKit 的 TLS 仍用真实域名；(c) 印证 Cronet README 已读到的 Chromium iOS 维护风险；(d) 你提示里的“iOS 17 新 API”仍没在任何页面里找到：文章讲的是 iOS 17 的 **ATS 变化**，不是 WebKit 新 API，
  所以 `proxyConfigurations` 仍只是我的记忆，**未验证**。

## What MKWebResources does (read) / MKWebResources 做了什么（已读）

- **[EN]** Source: https://github.com/zhengmiaokai/MKWebResources (24 stars, 11 commits, files dated 2023; Objective-C; depends
  on MJExtension; **no LICENSE file found**, so its code cannot be copied: we may only take the design).
  - Interception: `WKURLSchemeHandler` registered on the configuration for `http` and `https`. WebKit refuses a handler for a scheme it
    handles itself (`handlesURLScheme:`), so the project swizzles `+[WKWebView handlesURLScheme:]` to return NO for http / https.
  - Private API: redirects through `_didPerformRedirection:newRequest:` on the scheme task (selector name hidden as base64), and
    `_setLoadResourcesSerially` only on iOS 13 as an XHR-upload crash workaround.
  - Remote requests: a shared `NSURLSession` data task, streamed back to the scheme task. Local files: `obtainLocalResource:` is a stub; the
    repository only provides the hook point.
  - Body and cookies: it injects its own Ajax / fetch hook script and a message handler, stores the body (`MKAjaxBodyStorage`) and
    syncs cookies, then attaches both when the scheme handler starts. That is the same design as this library's Ajax hook.
  - iOS: `@available(iOS 11.0, *)`.
- **[CN]** 来源见上。要点：用 `WKURLSchemeHandler` 注册 http / https（需 swizzle `handlesURLScheme:`）；私有 API 处理重定向；远程请求走共享
  `NSURLSession`；本地资源只给了接口，没有实现；body 与 cookie 靠自己的 Ajax hook + 消息通道，与本库思路相同。**没有 LICENSE，代码不能拷贝，只能借鉴设计。**

## Compare / 对比

| | Today: `NSURLProtocol` (private registration) | `WKURLSchemeHandler` on http / https (MKWebResources) | Local proxy with the iOS 17 data-store proxy API (reasoned) |
|:---|:---|:---|:---|
| Where it runs | App process; Network process forwards to it ([FAQ](FAQ.md)) | App process, called by WebKit | Local socket in the app; WebKit connects to it |
| Request body | Lost; we hook Ajax / fetch / form | Lost in fewer cases (owner's Q&A); still needs the hook | Not touched: bytes pass through |
| Private API | Yes (`WKBrowsingContextController`; changed in iOS 18, FIX #87) | Yes (swizzle + redirect selector) | No (public API, if it exists as recalled) |
| Offline resources | Yes | Yes | **No for https**: a CONNECT tunnel is encrypted end to end |
| HTTPDNS | Need our own network call per request | Same | **Natural**: the proxy resolves the host with HTTPDNS and dials the IP; WebKit's TLS keeps the real host name, so SNI and certificate checks stay correct |
| Streaming, WebSocket, media | Poor | Medium | Good (it is a socket) |
| Minimum iOS | all we support | 11 | 17 |

- **[EN]** Reasoned, not read: iOS 17 added `WKWebsiteDataStore.proxyConfigurations` (an array of Network framework
  `ProxyConfiguration`: HTTP CONNECT or SOCKS5 to a given endpoint). If it works as I recall, a web view can be pointed at a
  proxy that the library runs on `127.0.0.1`; the proxy resolves names with HTTPDNS. This is probably what the Alibaba article
  uses for iOS 17+, but **I could not read that article**, so this is **unverified** until someone pastes the page or the host is allowed.
- **[CN]** 推断（非已读）：iOS 17 新增 `WKWebsiteDataStore.proxyConfigurations`（Network 框架的 `ProxyConfiguration`，HTTP CONNECT / SOCKS5）。
  可在 App 内起本地代理，由代理用 HTTPDNS 解析并直连 IP；WebKit 的 TLS 仍使用原域名，SNI 与证书校验保持正确。阿里云文档**未能读取**，该点**未验证**。

## Chromium as the network library / 用 Chromium 作为本地网络库

- **[EN]** Read: Chromium's own Cronet README says Cronet **dropped its best-effort iOS implementation as of M108**
  (https://github.com/chromium/chromium/blob/main/components/cronet/README.md); the Cronet build instructions list only Android targets; the
  header `components/cronet/ios/Cronet.h` is gone on `main` (404). The only prebuilt iOS Cronet found is the third-party CocoaPods
  `Cronet` (Chromium 89, **archived** in 2024; its README says iOS 15+ supports QUIC natively; it plugs in as a URL protocol, with known
  `NSURLSession` delegate gaps). So there is **no maintained, official iOS network library** to adopt; we would build `//net` from a
  Chromium checkout ourselves, own a C++ to Swift bridge, and carry its size, build time and security-update burden (size and build
  time not measured: **unverified**).
- **[EN]** Reasoned: Chromium can map a host name to an IP while the URL keeps the host name (`host_resolver_rules` style), which
  is why SNI and certificate verification stay correct; I could not read the docs that state this (googlesource is blocked here).
- **[EN]** Reasoned, and cheaper: on iOS the **Network framework** can set the SNI explicitly
  (`sec_protocol_options_set_tls_server_name`) on a TLS connection to an IP, and `URLSession` cannot (it sends SNI from the URL host, so a URL with an IP has none).
  So SNI is **not** a reason, by itself, to bring in Chromium.
- **[CN]** 已读：Chromium 官方 Cronet README 写明 **M108 起放弃了 iOS 实现**；构建文档只有 Android 目标；`ios/Cronet.h` 在 `main` 上已不存在。
  唯一的预编译 iOS Cronet 是第三方 CocoaPods `Cronet`（Chromium 89，2024 年已归档，以 URL protocol 方式接入，`NSURLSession` 代理有已知缺口）。
  所以**没有可采用的官方、仍在维护的 iOS 网络库**；要用就得自己从 Chromium 源码构建 `//net`、自写 C++ 到 Swift 桥接，并承担体积、构建时间与安全更新。
  推断：Network 框架可显式设置 SNI（`sec_protocol_options_set_tls_server_name`），因此“支持 SNI”本身不足以引入 Chromium。

## Verdict / 结论

- **[EN]** Not decided by me; this is the recommendation. **Do not replace the NSURLProtocol road in one step, and do not adopt Chromium now.**
  1. **HTTPDNS first, as a separate module**, on iOS 17+: local proxy + `proxyConfigurations` (after reading the Alibaba article and a spike
     proves it on a device). No body loss, no private API, the SNI stays right. iOS 16 and older keep today's road.
  2. **Offline resources**: add an opt-in `WKURLSchemeHandler` mode (our own design after MKWebResources, no code copied), with the swizzle
     and private redirect selector behind the opt-in switch the repository rules require (AGENTS.md, code rules), off by default.
  3. **Chromium**: only if a requirement the system stack cannot meet appears (own QUIC control, own DNS cache, one stack on iOS and Android).
     Then a separate package, not the core. Today: no.
  4. **Fusing** MKWebResources and the NSURLProtocol road: both end up needing the same Ajax body hook, which exists here already; the real gain is
     the scheme handler's better body behaviour, not a merged code base.
- **[CN]** 建议（非最终决定）：**不要一步替换 NSURLProtocol，现在也不要引入 Chromium。** (1) HTTPDNS 先做成独立模块，iOS 17+ 用本地代理 +
  `proxyConfigurations`（先读阿里云文档，真机验证）；iOS 16 及以下沿用现路径。(2) 离线资源另加可选的 `WKURLSchemeHandler` 模式，参考其设计自行实现，
  swizzle 与私有重定向 selector 放在默认关闭的开关后。(3) Chromium 仅在系统网络栈无法满足需求（自管 QUIC、DNS 缓存、两端统一）时另开独立包。
  (4) 两套方案共用同一套 Ajax body hook，真正的收益是 scheme handler 丢 body 更少，而不是代码合并。

## TODO

- Read the Alibaba page itself (paste it, or allow `help.aliyun.com` for this session) and re-score; the owner's PDF is a different (juejin) article, and the `proxyConfigurations` claim is still unverified.
- Check Apple's release notes for the iOS 17 ATS IP rule, and whether a `127.0.0.1` proxy needs `NSAllowsLocalNetworking`.
- Read Chromium's host resolver and SNI docs (allow `chromium.googlesource.com`).
- Spike on a device: `proxyConfigurations` with a local CONNECT proxy: HTTPS page, WebSocket, a POST with a body, cookies.
- Spike: `WKURLSchemeHandler` on https on the iOS versions we support (it is unverified here whether newer systems accept it without the swizzle).
- Measure Chromium `//net` size and build time before any further talk of adopting it.
- Add the offline-resource licence question: MKWebResources has no LICENSE; ask its author before reusing any code.
