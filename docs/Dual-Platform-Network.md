# Native and web IP direct connection / 原生与网页双端 IP 直连

[EN] Plan and status of one network solution for both sides of an app: native requests and WKWebView pages.
[CN] App 两端（原生请求与 WKWebView 页面）统一网络方案的计划与状态。

## Task / 任务

- **Prompt (verbatim) / 原文:** "阅读文档，开始新的双端方案整合，新建pr。" (the document is the owner's note [nativevsweb.md](nativevsweb.md))
- **[EN]** Read the note, start integrating the two-sided solution, open a pull request.
- **Rubric:** 100 = both engines work behind traits, the three web modes are documented and verified on a device or simulator. 60 = the libcurl engine builds, the web modes are documented from code.
- **Status / 状态:** TODO (60). Verified: the full iOS workflow ran green on `fb41298` (the commit that added `injectAjaxHook(into:)` and its test; run 49970704334: manifest and library build, JavaScript bundle, demo build, shellcheck, unit tests). The later commits changed documents only, so CI skipped its jobs by design (`scripts/ci-changes.sh`). The three web modes passed on an iOS simulator on 2026-12-17 (`CYLWebNetworkModesTests`, run locally). The hooked-Ajax engine road (below) passed on the simulator on 2026-12-18. Not verified: a device. / 已验证：`fb41298`（新增 `injectAjaxHook(into:)` 与测试的提交）上完整 iOS workflow 全绿；之后的提交只改文档，CI 按设计跳过。三种用法已于 2026-12-17 在 iOS 模拟器上通过（`CYLWebNetworkModesTests`，本机运行）。未验证：真机。

## Native side / 原生端

[EN] In CYLCURLNetworking ([pull request 19](https://github.com/ChenYilong/CYLCURLNetworking/pull/19), draft): `CYLNetworkEngine`, libcurl by default, `traits: ["Cronet"]` for Cronet.
[CN] 在 CYLCURLNetworking（草稿 PR 19）：`CYLNetworkEngine`，默认 libcurl，`traits: ["Cronet"]` 切换为 Cronet。

## Web side: choose one mode / 网页端：三种用法

| Mode / 用法 | Code / 代码 | Needs / 要求 |
|:---|:---|:---|
| LocalProxy only / 仅 LocalProxy | `CYLWebHostMapping.setHostMappings(["example.com": "203.0.113.7"])` before the first load / 首次加载前 | iOS 17 |
| Ajax hook only / 仅 Ajax hook | `CYLJSBridgeEngine.injectAjaxHook(into: webView)` | The app sends the hooked XHR requests natively; to send them to an IP, set `CYLJSBridgeConfig.ajaxTransport` or `ajaxDelegateManager` / 由 App 原生发送被 hook 的请求 |
| Both / 同时使用 | both of the above / 两者都写 | |

[EN] Call `CYLWebHostMapping.setHostMappings` before the first page of that host loads. A host that was loaded directly before can go on without the mapping, over a connection WebKit already has open (measured on the iOS 26.5 simulator: 3 of 3 runs, the proxy got no CONNECT for the host). On iOS 17.5 (simulator) WebKit sends `https://` through the proxy and plain `http://` not, so a mapped `http://` host is not mapped there (`wss://` is not measured); the library's hooked requests to such a host end with -1003 there too (use the libcurl or Cronet engine for them); on iOS 26.5 `http://` works too; other 17.x and 18.x versions are not measured.  
[CN] 请在该域名的第一个页面加载之前调用 `CYLWebHostMapping.setHostMappings`。此前直连加载过的域名，可能经 WebKit 仍打开着的连接继续访问而不使用映射（iOS 26.5 模拟器实测：3 次中 3 次，代理没有收到该域名的 CONNECT）。iOS 17.5（模拟器）上 WebKit 让 `https://` 走代理，明文 `http://` 不走，因此映射的 `http://` 域名在该系统上不生效（`wss://` 未测）；该系统上本库被 hook 的请求发往此类域名同样以 -1003 结束（改用 libcurl 或 Cronet 引擎）；iOS 26.5 上 `http://` 也生效；其他 17.x 与 18.x 版本未测。

[EN] `CYLWebHostMapping.setHostAddresses` takes several addresses per host: the proxy of the web pages tries them in order, and a silent one takes 10 s (`CYLLocalProxy.shared.connectTimeout`, the default) before the next; Cronet and the libcurl engine use the first address only. `CYLWebHostMapping.fallbackToSystemDns` (default true) decides what happens when every mapped address of a host fails; a host without a mapping, or without a valid IP literal in its list, always goes to the system DNS. It is the value of `CYLLocalProxy.shared`, not a copy of its own.  
[CN] `CYLWebHostMapping.setHostAddresses` 每个域名可给多个地址：网页的代理按顺序尝试，不应答的地址占用 10 秒（`CYLLocalProxy.shared.connectTimeout` 默认值）后才试下一个；Cronet 与 libcurl 引擎只用第一个地址。某域名映射的地址全部失败时如何处理由 `CYLWebHostMapping.fallbackToSystemDns`（默认 true）决定；没有映射、或列表中没有有效 IP 字面量的域名总是使用系统 DNS。它就是 `CYLLocalProxy.shared` 的值，没有自己的副本。

Pick the mode from the call's result / 按调用结果决定用法:

```swift
CYLWebHostMapping.setHostMappings(mappings) { active in
    if !active { CYLJSBridgeEngine.injectAjaxHook(into: webView) }   // the proxy did not start / 代理未启动时退回 Ajax hook
}
```

[EN] `injectAjaxHook(into:)` is `bridge(for:)` plus `enableAjaxHook = true`. `bridge(for:)` adds the bridge and Ajax hook script (`CYLJSBridgeAJAXHook.js`) at document start, in all frames; the hook stays off until `enableAjaxHook`. Limit it by page with `ajaxHookIncludedPageRules` / `ajaxHookExcludedPageRules`. `setHostMappings` covers the default data store; for another store call `CYLWebHostMapping.apply(to:)`.
[CN] `injectAjaxHook(into:)` 等于 `bridge(for:)` 加 `enableAjaxHook = true`。`bridge(for:)` 在文档开始时向所有 frame 注入桥接与 Ajax hook 脚本，开启 `enableAjaxHook` 后 hook 才生效；可用页面规则限制范围。其他数据存储需调用 `CYLWebHostMapping.apply(to:)`。

[EN] With both modes on: a `CYLJSBridgeConfig.ajaxDelegateManager` that sends with its own `URLSession` does not use the proxy, so the mappings do not apply to the requests it takes. The bridge's own session does use it.
[CN] 两种同时开启时：用自己的 `URLSession` 发送请求的 `ajaxDelegateManager` 不经过代理，映射对它接管的请求无效；桥接自身的 session 经过代理。

## Hooked Ajax through the engine / 被 hook 的 Ajax 走引擎

| Item / 项 | Status / 状态 |
|:---|:---|
| Product `CYLWebViewControllerNetworkEngine`, `CYLJSBridgeNetworkEngine.install(hostMappings:configure:)` / `setHostMappings` / `uninstall` | Added, opt-in, off by default / 新增，需主动开启，默认关闭 |
| Dependency | `CYLCURLNetworking` by version, `.upToNextMinor(from: "1.101.2")` (until 2026-12-25 by revision `4135ac90`). An app still cannot use this package with `from:`, because CYLSearch is pinned by commit / 按版本号（2026-12-25 之前按提交 `4135ac90`）。CYLSearch 仍按提交固定，因此 App 仍不能用 `from:` 引用本包 |
| Transport | A `CYLJSBridgeAjaxTransport` over a `URLSession` that `CYLNetworkEngine.current.install(into:configuration:)` configured: real response headers, streamed body, `dnsResolver` from the host mappings / 基于由引擎装入的 `URLSession`：真实响应头、流式响应体、`dnsResolver` 来自映射. A 3xx without `Location` reaches the page with its real status and body / 不带 `Location` 的 3xx 以真实状态码和内容到达页面 |
| HTTPDNS | `install(hostMappings:)`, `setHostMappings`, and `CYLWebHostMapping.setHostMappings` (through `mappingsHandler`, so exclusive with `CYLJSBridgeCronet`: its `install` returns false and changes nothing while this transport is set) / 同左，经 `mappingsHandler`，与 `CYLJSBridgeCronet` 互斥（本传输层已设置时其 `install` 返回 false，不改变任何东西） |
| Cronet trait | The engine cannot install into a session: `install` throws `unsupported`, nothing changes; use `CYLJSBridgeCronet` / 引擎无法装入 session：`install` 抛错且无任何改变；请用 `CYLJSBridgeCronet` |
| Limits / 限制 | iOS only (Android, Flutter, React Native and HarmonyOS have their own paths). The bridge, not the engine, follows redirects (`install` switches the engine's `isBuiltInRedirectionEnabled` off): each hop is refused with `nil` and the request object starts the next hop as a new task when the old one has ended, through the same steps as the first request (cookies, `Authorization` and `Origin` decided again, preflight when the next URL is another origin and the request is not simple), with a limit of 20 hops, http(s) only (a redirect to `file:` ends as a network error), the CORS check of every cross-origin 3xx, the browser method rule (301 / 302 POST and 303 become GET; 307 / 308 keep method and body) and the host mapping on every hop. The page never sees a 3xx; a 3xx without `Location` ends as a network error, not as an empty 200 (the engine delivers nothing for it). Cookies: only the bridge handles them, with `withCredentials` (`testSetCookieRoundTripsThroughTheEngineWithCredentials`, `testNoCookiesAreSentOrStoredWithoutCredentialsThroughTheEngine`); `install` switches the engine's own cookie storage off, **globally for the process** (other libcurl traffic of the app too), and `uninstall` puts the old value back. `install` throws `anotherTransportInstalled` while another transport (for example `CYLJSBridgeCronet`) is set; a second `install` of its own replaces mappings and configuration; `uninstall` ends the session / 重定向由桥（而非引擎）跟随（`install` 关闭引擎的 `isBuiltInRedirectionEnabled`）：每一跳以 `nil` 拒绝，请求对象在旧任务结束后以新任务发起下一跳，步骤与首个请求相同（重新决定 cookie、`Authorization` 与 `Origin`，下一地址为其他源且请求非简单请求时重新预检），上限 20 跳，仅 http(s)（重定向到 `file:` 以网络错误结束），每个跨源 3xx 都做 CORS 检查，按浏览器规则改变方法（301 / 302 的 POST 与 303 变为 GET；307 / 308 保留方法与请求体），每一跳应用主机映射。页面看不到 3xx；没有 `Location` 的 3xx 以网络错误结束，而不是空的 200；Cookie 只由桥在 `withCredentials` 时处理，`install` 会全局（整个进程）关闭引擎自带的 cookie 存储，`uninstall` 恢复旧值；再次 `install` 替换映射与配置 |
| Tests / 测试 | `CYLJSBridgeNetworkEngineTests`: a hooked POST with a body reaches `CYLLocalHTTPServer` through the engine (name only the engine resolves, Host header kept, response status, body and `Content-Type` back in the page); without `install` the same request fails and a direct one works; `uninstall` restores the default; redirects, cookie round trip, refused connection, exclusion (8 tests, run locally on an own simulator, 2026-12-22); HTTPS with a mapped host (name, SNI, CA given and not given) is tested by `CYLJSBridgeNetworkEngineTLSTests` with `caFilePath` / 见左 |

## Open / 待办

- [x] Run the three modes on a simulator (2026-12-17, `CYLWebNetworkModesTests`). / 三种用法已在模拟器上验证。
- [ ] Run them on a device. / 真机验证。
- [x] Route the hooked requests through `CYLNetworkEngine` (libcurl): DONE, see "Hooked Ajax through the engine" below (simulator-verified; not on a device). / 让被 hook 的请求走 libcurl 引擎：已完成，见下文“被 hook 的 Ajax 走引擎”（已在模拟器验证，未在真机）。
- [ ] libcurl HTTPDNS mapping in the unified entry (CYLCURLNetworking). / 统一入口支持 HTTPDNS。
- [ ] The note says iOS 10+ for CYLCurl; both packages require a newer iOS (WebView library: 17). / 笔记写 iOS 10+，实际两个包要求更高版本。
