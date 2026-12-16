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
| Sources read: MKWebResources, the Alibaba article, Chromium | 25 | 23 | MKWebResources read (README and 4 source files). The Alibaba page was read in full on 2026-12-14 ([section](#the-alibaba-cloud-page-read--阿里云页面已读)), after the session's network was opened for `help.aliyun.com`. The owner's PDF of a juejin article on IP-direct connection ([read](#the-owners-pdf-ip-direct-connection-on-ios-juejin-2023-12-13--负责人提供的-pdfios-ip-直连掘金-2023-12-13)) was read too. Chromium's `host_mapping_rules.h` and `mapped_host_resolver.h` read on googlesource ([section](#chromium-as-the-network-library--用-chromium-作为本地网络库)); the SNI behaviour itself is stated in none of the files read: -2 |
| Our road compared with each option | 25 | 22 | [Compare](#compare--对比) |
| Claims separated into read / reasoned / unverified | 20 | 18 | [Evidence levels](#evidence-levels--证据等级) |
| Verdict and staged plan with reasons | 20 | 17 | [Verdict](#verdict--结论) |
| Not run: nothing was built or measured | 10 | 0 | [TODO](#todo) |
| Follow-up: the two sample projects read and judged | (extra, not scored) | | [section](#wkwebviewconfiguration-road-and-two-sample-projects-2026-12-14--wkwebviewconfiguration-方案与两个示例项目2026-12-14) |
| **Total** | **100** | **82** | |

## Evidence levels / 证据等级

- **[EN]** **Read** = seen in a page or in code during this task. **Reasoned** = my reading of how the platform works,
  not found in a page here; check before relying on it. **Unverified** = needs the missing source.
- **[CN]** **已读** = 本任务中在页面或代码里看到。**推断** = 我对平台行为的判断，本次未在页面中找到，使用前需核对。**未验证** = 需要缺失的来源。

## The Alibaba Cloud page (read) / 阿里云页面（已读）

- **[EN]** Source: https://help.aliyun.com/en/dns/httpdns-best-practice-of-accessing-alibaba-cloud-httpdns-sdk-in-ios-webview-scenario (fetched 2026-12-14).
  - **iOS 17.0 and later (recommended)**: Apple's *ProxyConfiguration APIs*, "including the `proxyConfigurations` property of **`WKWebViewConfiguration`**" (the page's wording; I had
    recalled it on `WKWebsiteDataStore`, so **check the exact owner type against Apple's headers**). An app-sandbox **local proxy** receives all WKWebView traffic and resolves host names with HTTPDNS at the proxy layer.
  - Claims on the page: public APIs only (no private API); transparent for HTTP, HTTPS and WebSocket, "without separate handling" of cookies, redirects and CORS; the port is not reachable from outside the app; forwarding is in memory (one extra copy).
    iOS 17+ is said to be more than 93% of active iPhones (Apple statistics of 2026-06-07, as quoted by the page).
  - The sample uses Alibaba's own SDK component `PDNSLocalHttpProxy` (`setDNSResolverBlock:`, `installIntoWebViewConfiguration:`, `isProxyReady`); the page does not say whether its source is open. The resolver block calls HTTPDNS synchronously (a semaphore) with a cache first.
  - **Before iOS 17**: the page says WKWebView has no mature IP-direct solution; it shows `NSURLProtocol` registered through the **private** `WKBrowsingContextController` `registerSchemeForCustomProtocol:`
    (register early, in `+load`), warns that private APIs may get an app rejected in review, and lists what you must then take over yourself: transfer, redirects, decoding, cookies, caching. This is the road this library uses today.
  - Cookies after IP-direct: cookie `Domain` becomes the IP; copy `NSHTTPCookieStorage` into `WKHTTPCookieStore` before `loadRequest:`.
- **[CN]** 来源见上（2026-12-14 读取）。iOS 17.0 及以上（推荐）：用苹果的 ProxyConfiguration API，页面写的是 `WKWebViewConfiguration` 的 `proxyConfigurations`
  （我原先记成 `WKWebsiteDataStore`，**需对照苹果头文件确认所属类型**）。在 App 沙盒内起本地代理，接管 WKWebView 的全部流量，在代理层用 HTTPDNS 解析。页面声明：只用公开 API；对 HTTP、HTTPS、WebSocket 透明，
  “无需单独处理” cookie、重定向、CORS；端口不对外；内存转发。示例使用阿里云自家的 `PDNSLocalHttpProxy`，页面未说明是否开源。iOS 17 以下：页面称 WKWebView 没有成熟的 IP 直连方案，给出的是经私有
  `WKBrowsingContextController` 注册 `NSURLProtocol` 的做法（与本库现状相同），并提示审核风险，以及需要自己接管传输、重定向、解码、cookie、缓存。

## The owner's PDF: IP-direct connection on iOS (juejin, 2023-12-13) / 负责人提供的 PDF：iOS IP 直连（掘金，2023-12-13）

- **[EN]** Read (10 pages; this is a juejin article by "ttz", **not** the Alibaba Cloud page, which is read in the section above). Its points:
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
- **[CN]** 已读（10 页；这是掘金文章，作者 ttz，**不是**阿里云页面（阿里云页面见上一节））。要点：(1) 把 URL 的 host 换成 IP 并信任证书：iOS 17 以下可用，但云服务器按 SNI 返回多证书时会失败，
  因为 `URLSession` 握手只看 **URL 的 host**，不看 `Host` 头；(2) **iOS 17 起 ATS 默认禁止连接 IP**（-1200），需 `NSAllowsArbitraryLoads` 或 `NSExceptionDomains` 加 IP / CIDR；
  (3) CFNetwork 可设握手 host（`kCFStreamSSLPeerName`），但是底层且已废弃的 API，要自己封装；(4) curl 需自己编译，SSURLSession 用 `resolve` / `connectTo` 头保留 URL host，
  但 `URLAuthenticationChallenge` 未完成（无法做 SSL pinning）、包体积变大、仅 Swift；(5) 文章结论：IP 直连目前没有好的解法；评论区提到 Chromium（有人说 iOS 版似乎不再维护、`URLSession` 代理回调不触发）和七牛 HappyDNS。
- **[EN]** What this changes in the research: (a) the **iOS 17 ATS rule for IP addresses** is a real constraint on any IP-in-URL approach (stated in the article from Apple's release notes, not checked
  against Apple's page here); (b) it **supports** the local-proxy idea (reasoned): a raw socket to the IP from the proxy is not an ATS-governed `URLSession` load, and WebKit still
  talks TLS with the real host name; (c) it **confirms** the Chromium-on-iOS maintenance risk already read in Cronet's README; (d) the juejin article only mentions the iOS 17 **ATS change**; the "iOS 17 new API" of the prompt is the `proxyConfigurations` one, found on the Alibaba page above.
- **[CN]** 对本调研的影响：(a) iOS 17 对 IP 的 ATS 规则是任何“URL 里放 IP”方案的真实约束（文章引自苹果发布说明，此处未核对苹果原页）；(b) 支持本地代理的思路（推断）：代理对 IP 建原始 socket，不属于 ATS 管控的
  `URLSession` 请求，WebKit 的 TLS 仍用真实域名；(c) 印证 Cronet README 已读到的 Chromium iOS 维护风险；(d) 掘金文章只讲 iOS 17 的 **ATS 变化**；提示里的“iOS 17 新 API”就是上面阿里云页面里的 `proxyConfigurations`。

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

- **[EN]** Read (Alibaba page): iOS 17 `proxyConfigurations` plus a local proxy is the recommended HTTPDNS road for iOS 17+. Reasoned: it takes a Network framework `ProxyConfiguration`
  (HTTP CONNECT or SOCKS5 to an endpoint such as `127.0.0.1:<port>`), the proxy tunnels bytes, so HTTPS stays end to end. **Not tested here** (no Xcode in this container).
- **[CN]** 已读（阿里云页面）：iOS 17 的 `proxyConfigurations` 加本地代理，是 iOS 17+ 推荐的 HTTPDNS 路线。推断：它接收 Network 框架的 `ProxyConfiguration`（HTTP CONNECT / SOCKS5），代理只转发字节，HTTPS 保持端到端。**本环境没有 Xcode，未实测。**

## Chromium as the network library / 用 Chromium 作为本地网络库

- **[EN]** Read: Chromium's own Cronet README says Cronet **dropped its best-effort iOS implementation as of M108**
  (https://github.com/chromium/chromium/blob/main/components/cronet/README.md); the Cronet build instructions list only Android targets; the
  header `components/cronet/ios/Cronet.h` is gone on `main` (404). The only prebuilt iOS Cronet found is the third-party CocoaPods
  `Cronet` (Chromium 89, **archived** in 2024; its README says iOS 15+ supports QUIC natively; it plugs in as a URL protocol, with known
  `NSURLSession` delegate gaps). So there is **no maintained, official iOS network library** to adopt; we would build `//net` from a
  Chromium checkout ourselves, own a C++ to Swift bridge, and carry its size, build time and security-update burden (size and build
  time not measured: **unverified**).
- **[EN]** Read (googlesource, `net/base/host_mapping_rules.h` and `net/dns/mapped_host_resolver.h`, 2026-12-14): Chromium has host mapping rules, `"MAP" <hostname_pattern> <replacement_host> [":" <replacement_port>]` and `"EXCLUDE" <hostname_pattern>`, where the replacement
  can be a host name or an **IP literal**. `MappedHostResolver` wraps a resolver and "modifies the request before passing it off", at the resolver layer, "able to preserve the effectiveness of the cache".
  So a name-to-IP mapping is a built-in feature of the stack, applied during name resolution.
  Reasoned (these files do not say it): because the rewrite is in the resolver, the URL keeps its host name, so the TLS layer takes SNI and certificate checks from the original host. That is the
  advantage the owner's prompt names; it is **not shown in the files read** and needs a test. Also read: `components/cronet/README.md` on googlesource says the same as the GitHub mirror about iOS (dropped as of M108), and `components/cronet/ios/Cronet.h` is 404 there too.
  Using this on iOS still means building `//net` ourselves; the mapping feature does not change the maintenance cost above.
- **[EN]** Reasoned, and cheaper: on iOS the **Network framework** can set the SNI explicitly
  (`sec_protocol_options_set_tls_server_name`) on a TLS connection to an IP, and `URLSession` cannot (it sends SNI from the URL host, so a URL with an IP has none).
  So SNI is **not** a reason, by itself, to bring in Chromium.
- **[CN]** 已读：Chromium 官方 Cronet README 写明 **M108 起放弃了 iOS 实现**；构建文档只有 Android 目标；`ios/Cronet.h` 在 `main` 上已不存在。
  唯一的预编译 iOS Cronet 是第三方 CocoaPods `Cronet`（Chromium 89，2024 年已归档，以 URL protocol 方式接入，`NSURLSession` 代理有已知缺口）。
  所以**没有可采用的官方、仍在维护的 iOS 网络库**；要用就得自己从 Chromium 源码构建 `//net`、自写 C++ 到 Swift 桥接，并承担体积、构建时间与安全更新。
  已读（googlesource）：Chromium 内置 host mapping 规则（`MAP <主机模式> <替换主机或 IP> [:端口]`、`EXCLUDE`），由 `MappedHostResolver` 在解析层改写请求，且不影响缓存效果；
  推断（这些文件没写）：改写发生在解析层，URL 的域名不变，所以 TLS 的 SNI 与证书校验仍用原域名——需要实测。这并不改变上面的维护成本。
  推断：Network 框架可显式设置 SNI（`sec_protocol_options_set_tls_server_name`），因此“支持 SNI”本身不足以引入 Chromium。

## `WKWebViewConfiguration` road and two sample projects (2026-12-14) / `WKWebViewConfiguration` 方案与两个示例项目（2026-12-14）

- **Owner prompt (verbatim) / 负责人原话:** "以上我们的调研需要写入文档，再次调研追加WKWebViewConfiguration 方案，帮我分析下面的用法是否有利于 我们的代码实现 https://github.com/SimoneScoop/Stardew-Desk/blob/main/mac/host.js https://github.com/yurizhang/zave/blob/main/src/macwin.m"
- **[EN]** Read in full: `mac/host.js` (1962 lines; a macOS desktop-wallpaper app written in JXA, JavaScript for Automation) and `src/macwin.m` (184 lines; a small macOS window that hosts a WKWebView
  for a local server). Both are **macOS** apps, neither is licensed here for copying (licence files not checked), and **neither uses `proxyConfigurations`, a URL scheme handler, an `NSURLProtocol`, or anything for DNS or SNI**
  (searched: `proxyConfig`, `URLSchemeHandler`, `NSURLProtocol`, `ProxyConfiguration`, `websiteDataStore`, `WKProcessPool`: no hit). So they say **nothing** about the HTTPDNS road above; the answer to
  "do they help" is: **not for HTTPDNS, a little for other parts**.
- **[CN]** 已读全文：`mac/host.js`（1962 行，JXA 写的 macOS 桌面壁纸 App）和 `src/macwin.m`（184 行，承载本地服务的 macOS WKWebView 窗口）。两者都是 **macOS** 程序，未检查其许可证，
  **都没有用到 `proxyConfigurations`、URL scheme handler、`NSURLProtocol`，也没有任何 DNS / SNI 相关代码**（已搜索，无命中）。结论：**对 HTTPDNS 路线没有帮助，对其他部分有少量参考价值。**
- **What each file does with `WKWebViewConfiguration` / 各自怎么用 `WKWebViewConfiguration`**

| | `host.js` (Stardew Desk) | `macwin.m` (Zave) |
|:---|:---|:---|
| Configuration | `WKWebViewConfiguration` with a `WKUserContentController`: a document-start `WKUserScript` (`window.SDV_HOST = role`) and `addScriptMessageHandler(handler, "sdv")`; line 219 sets the private preference `allowFileAccessFromFileURLs` through KVC inside `try` | A bare `WKWebViewConfiguration` with nothing set |
| Page source | `loadFileURLAllowingReadAccessToURL(index.html, sceneDir)`: local files, no server | `loadRequest` of a local HTTP server (child process); the child is killed on quit |
| Network code | Only native `NSURLSession`-style calls for weather (`open-meteo`); the web view itself is not intercepted | None |
| Other | Several web views, `WKScriptMessageHandler`, `drawsBackground` by KVC | `WKUIDelegate` for JS alert / confirm / prompt, `createWebViewWith…` opens `_blank` links in the default browser |

- **[EN]** What is of use to **our** code (each is a small point, none changes the design):
  1. **Where the proxy would be set.** The library already has one hook for configuration: `CYLWebViewPool.makeWebViewConfiguration(_:)` and the pool's own `WKWebViewConfiguration()` (`CYLWebViewPool.swift:90`, `:384`), plus
     two places that create a bare `WKWebViewConfiguration()` (`CYLWebBrowserViewController.swift:62`, `CYLWebViewPreloader.swift:64`). An HTTPDNS option must be applied in **all** of them, or a preloaded
     or browser-screen web view bypasses it. **This is the only reuse for the HTTPDNS road, and it is in our code, not in the samples.** Whether the property belongs to the configuration or to its data store matters here:
     a data store is shared by every web view that uses it (reasoned), so one setting could cover the pool; a per-configuration property needs the block above. **Check the header first** (open item above).
  2. **Private KVC behind `try`** (`host.js:219`) is the same pattern as our opt-in private API, but the repository rule applies: opt-in switch, off by default, public fallback. Nothing to copy.
  3. **Local files vs a local server for offline resources.** `host.js` uses `loadFileURLAllowingReadAccessToURL` (`file://`, no cookies, origin `null`); `macwin.m` uses a loopback HTTP server (a real origin, cookies and CORS behave as on the web, but a
     port, a process and, on iOS, the sandbox and ATS local-networking rules come with it; the iOS side of that is **reasoned, not tested**). For our offline-package mode, a scheme handler stays the better fit
     because it keeps the page's real `https` origin; these two samples are the two alternatives, and both change the origin or add a server.
  4. **Smaller ideas**: `WKUIDelegate` JS dialogs (`macwin.m`) are a macOS example; our `CYLWebView` already has `createWebViewWith…` (`CYLWebView.swift:327`). The document-start user script plus a named message handler
     in `host.js` is the same transport our JSBridge uses, so it confirms the approach and adds nothing.
- **[CN]** 对**我们**的代码有用的点（都很小，不改变设计）：(1) **代理要设置的位置**：库里已有配置入口 `CYLWebViewPool.makeWebViewConfiguration(_:)` 和复用池自己的 `WKWebViewConfiguration()`
  （`CYLWebViewPool.swift:90`、`:384`），另有两处直接新建空配置（`CYLWebBrowserViewController.swift:62`、`CYLWebViewPreloader.swift:64`）。HTTPDNS 选项必须在**所有**这些位置生效，否则预加载或浏览器页的 WebView 会绕过代理。
  这是 HTTPDNS 路线唯一的复用点，而且在我们自己的代码里，不在示例里。`proxyConfigurations` 属于 configuration 还是 data store 影响很大：data store 由使用它的所有 WebView 共享（推断），一次设置可覆盖复用池；
  属于单个 configuration 则要用上面的 block。**先对照头文件。** (2) `host.js:219` 用 KVC 设私有偏好并包在 `try` 里，与我们的私有 API 可选开关同类，但仓库规则要求默认关闭并有公开 API 兜底，没有可拷贝的东西。
  (3) 离线资源：`host.js` 用 `file://`（无 cookie，origin 为 null），`macwin.m` 用本机回环 HTTP 服务（origin 真实，但要多一个端口和进程，iOS 上还涉及沙盒与 ATS 本地网络规则，**为推断，未测试**）。
  我们的离线包模式仍以 scheme handler 更合适，因为它保留页面真实的 https origin；这两个示例是两种替代做法，都会改变 origin 或增加服务。(4) 其余：JS 弹窗的 `WKUIDelegate` 是 macOS 示例，`CYLWebView` 已有 `createWebViewWith…`
  （`CYLWebView.swift:327`）；文档开始处的 user script 加命名消息通道与我们的 JSBridge 一致，只是印证。
- **[EN]** Verdict on the question: the two links **do not make the HTTPDNS or proxy implementation easier**, and they are not iOS code. They are worth a line only for the "where is the configuration built" list in point 1.
  The `WKWebViewConfiguration` road itself (iOS 17 `proxyConfigurations` + local proxy) is analysed in the sections above; it still needs the Apple header check and a device spike.
- **[CN]** 对问题的结论：这两个链接**不会让 HTTPDNS / 代理的实现更容易**，也不是 iOS 代码，只有第 (1) 点“配置在哪里创建”的清单有参考价值。`WKWebViewConfiguration` 方案本身（iOS 17 `proxyConfigurations` + 本地代理）见上文各节，
  仍需核对苹果头文件并在真机上验证。

## Verdict / 结论

- **[EN]** Not decided by me; this is the recommendation. **Do not replace the NSURLProtocol road in one step, and do not adopt Chromium now.**
  1. **HTTPDNS first, as a separate module**, on iOS 17+: local proxy + `proxyConfigurations`, the road the Alibaba page recommends (a device spike must prove it, and its
     claims on cookies, redirects and WebSocket are the page's, not tested here). No body loss, no private API, the SNI stays right. iOS 16 and older keep today's road.
  2. **Offline resources**: add an opt-in `WKURLSchemeHandler` mode (our own design after MKWebResources, no code copied), with the swizzle
     and private redirect selector behind the opt-in switch the repository rules require (AGENTS.md, code rules), off by default.
  3. **Chromium**: only if a requirement the system stack cannot meet appears (own QUIC control, own DNS cache, one stack on iOS and Android).
     Then a separate package, not the core. Today: no.
  4. **Fusing** MKWebResources and the NSURLProtocol road: both end up needing the same Ajax body hook, which exists here already; the real gain is
     the scheme handler's better body behaviour, not a merged code base.
- **[CN]** 建议（非最终决定）：**不要一步替换 NSURLProtocol，现在也不要引入 Chromium。** (1) HTTPDNS 先做成独立模块，iOS 17+ 用本地代理 +
  `proxyConfigurations`（阿里云页面推荐的路线，需真机验证）；iOS 16 及以下沿用现路径。(2) 离线资源另加可选的 `WKURLSchemeHandler` 模式，参考其设计自行实现，
  swizzle 与私有重定向 selector 放在默认关闭的开关后。(3) Chromium 仅在系统网络栈无法满足需求（自管 QUIC、DNS 缓存、两端统一）时另开独立包。
  (4) 两套方案共用同一套 Ajax body hook，真正的收益是 scheme handler 丢 body 更少，而不是代码合并。

## TODO

- Check the owner type of `proxyConfigurations` (`WKWebViewConfiguration` per the Alibaba page, `WKWebsiteDataStore` per my recollection) against Apple's headers, and build our own local proxy (the page's `PDNSLocalHttpProxy` is Alibaba's SDK; licence and source unknown).
- Decide what the proxy means for offline resources: an https tunnel cannot be answered from local files; that stays with the scheme-handler mode.
- Check Apple's release notes for the iOS 17 ATS IP rule, and whether a `127.0.0.1` proxy needs `NSAllowsLocalNetworking`.
- Test (not just read) that a `MAP host IP` rule keeps SNI and certificate checks on the original host; no file read here states it.
- Spike on a device: `proxyConfigurations` with a local CONNECT proxy: HTTPS page, WebSocket, a POST with a body, cookies.
- Spike: `WKURLSchemeHandler` on https on the iOS versions we support (it is unverified here whether newer systems accept it without the swizzle).
- Measure Chromium `//net` size and build time before any further talk of adopting it.
- Add the `proxyConfigurations` option to every place that builds a `WKWebViewConfiguration` (pool, preloader, browser screen) once the owner type is known.
- Add the offline-resource licence question: MKWebResources has no LICENSE; ask its author before reusing any code.

- **[EN]** Checked on 2026-12-15 (passing simulator test, iOS 26.5): `proxyConfigurations` is a property of `WKWebsiteDataStore`, not `WKWebViewConfiguration`; the page's wording is wrong. Offline packages use `CYLOfflinePackage` (own scheme).
- **[CN]** 2026-12-15 已核实（模拟器测试通过，iOS 26.5）：`proxyConfigurations` 是 `WKWebsiteDataStore` 的属性，不是 `WKWebViewConfiguration`，该页面的写法有误。离线包使用 `CYLOfflinePackage`（自有 scheme）。
