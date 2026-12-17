# Native and web IP direct connection / 原生与网页双端 IP 直连

[EN] Plan and status of one network solution for both sides of an app: native requests and WKWebView pages.
[CN] App 两端（原生请求与 WKWebView 页面）统一网络方案的计划与状态。

## Task / 任务

- **Prompt (verbatim) / 原文:** "阅读文档，开始新的双端方案整合，新建pr。" (the document is the owner's note [nativevsweb.md](nativevsweb.md))
- **[EN]** Read the note, start integrating the two-sided solution, open a pull request.
- **Rubric:** 100 = both engines work behind traits, the three web modes are documented and verified on a device or simulator. 60 = the libcurl engine builds, the web modes are documented from code.
- **Status / 状态:** TODO (60). Verified: the full iOS workflow ran green on `fb41298` (the commit that added `injectAjaxHook(into:)` and its test; run 49970704334: manifest and library build, JavaScript bundle, demo build, shellcheck, unit tests). The later commits changed documents only, so CI skipped its jobs by design (`scripts/ci-changes.sh`). The three web modes passed on an iOS simulator on 2026-12-17 (`CYLWebNetworkModesTests`, run locally). Not verified: a device. / 已验证：`fb41298`（新增 `injectAjaxHook(into:)` 与测试的提交）上完整 iOS workflow 全绿；之后的提交只改文档，CI 按设计跳过。三种用法已于 2026-12-17 在 iOS 模拟器上通过（`CYLWebNetworkModesTests`，本机运行）。未验证：真机。

## Native side / 原生端

[EN] In CYLCURLNetworking ([pull request 19](https://github.com/ChenYilong/CYLCURLNetworking/pull/19), draft): `CYLNetworkEngine`, libcurl by default, `traits: ["Cronet"]` for Cronet.
[CN] 在 CYLCURLNetworking（草稿 PR 19）：`CYLNetworkEngine`，默认 libcurl，`traits: ["Cronet"]` 切换为 Cronet。

## Web side: choose one mode / 网页端：三种用法

| Mode / 用法 | Code / 代码 | Needs / 要求 |
|:---|:---|:---|
| LocalProxy only / 仅 LocalProxy | `CYLWebHostMapping.setHostMappings(["example.com": "203.0.113.7"])` before the first load / 首次加载前 | iOS 17 |
| Ajax hook only / 仅 Ajax hook | `CYLJSBridgeEngine.injectAjaxHook(into: webView)` | The app sends the hooked XHR requests natively; to send them to an IP, set `CYLJSBridgeConfig.ajaxTransport` or `ajaxDelegateManager` / 由 App 原生发送被 hook 的请求 |
| Both / 同时使用 | both of the above / 两者都写 | |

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

## Open / 待办

- [x] Run the three modes on a simulator (2026-12-17, `CYLWebNetworkModesTests`). / 三种用法已在模拟器上验证。
- [ ] Run them on a device. / 真机验证。
- [ ] Route the hooked requests through `CYLNetworkEngine` (libcurl), after CYLCURLNetworking PR 19 merges and the revision in `Package.swift` is bumped. / 让被 hook 的请求走 libcurl 引擎。
- [ ] libcurl HTTPDNS mapping in the unified entry (CYLCURLNetworking). / 统一入口支持 HTTPDNS。
- [ ] The note says iOS 10+ for CYLCurl; both packages require a newer iOS (WebView library: 17). / 笔记写 iOS 10+，实际两个包要求更高版本。
