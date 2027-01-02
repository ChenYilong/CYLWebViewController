# CYLWebViewController

[![iOS](https://github.com/ChenYilong/CYLWebViewController/actions/workflows/ios.yml/badge.svg)](https://github.com/ChenYilong/CYLWebViewController/actions/workflows/ios.yml)
[![Cross-platform](https://github.com/ChenYilong/CYLWebViewController/actions/workflows/cross-platform.yml/badge.svg)](https://github.com/ChenYilong/CYLWebViewController/actions/workflows/cross-platform.yml)

- **[EN]** A WKWebView toolkit for iOS 17+: a modular JSBridge (async and sync calls), an Ajax hook that sends the
  page's requests natively, HTTPDNS through the official iOS 17 proxy road, Cookie sync between the WebContent process
  and the app, and a reusable web view pool.
- **[CN]** iOS 17+ 的 WKWebView 工具库：模块化 JSBridge（异步与同步调用）；由原生发送页面请求的 Ajax hook；
  经 iOS 17 官方代理方案实现的 HTTPDNS；WebContent 进程与 App 之间的 Cookie 同步；WebView 复用池。

## ⭐ 首选集成方式：用 Skill 让编码助手集成 / Recommended: integrate with the skill

> **[CN]** 这是**首选**的集成方式，排在 SwiftPM 手动集成之前。Skill 文件：
> [docs/instructions/integrator-skills/cyl-integrate-webview/SKILL.md](docs/instructions/integrator-skills/cyl-integrate-webview/SKILL.md)。
> **[EN]** This is the **recommended** way to integrate, ahead of the manual SwiftPM steps. Skill file:
> [docs/instructions/integrator-skills/cyl-integrate-webview/SKILL.md](docs/instructions/integrator-skills/cyl-integrate-webview/SKILL.md).

**Claude Code**（在你的工程根目录执行 / run in your project root）:

```bash
mkdir -p .claude/skills/cyl-integrate-webview
curl -fsSL https://raw.githubusercontent.com/ChenYilong/CYLWebViewController/master/docs/instructions/integrator-skills/cyl-integrate-webview/SKILL.md \
  -o .claude/skills/cyl-integrate-webview/SKILL.md
```

然后对助手说 / then tell the assistant: “用 cyl-integrate-webview 集成 CYLWebViewController” / "integrate
CYLWebViewController with cyl-integrate-webview".

**其他助手 / Other assistants**（Codex、Cursor …）：把 `SKILL.md` 的地址或内容贴给它 / paste the address or the content
of `SKILL.md`.

- **[CN]** Skill 内容：SwiftPM 安装、WebView 复用池、引擎与模块、来源规则、Ajax hook、从上游项目迁移，
  以及与 CYLTabBarController、CollectionViewClassifyMenu、CYLSearchViewController、CYLTableViewPlaceHolder
  组合使用的写法和检查清单（第 6 节是 2026-12-16 在提交 `a8194f9` 上对照代码核对过的事实）。第 3、4 节的 Swift 代码块在 2026-12-25 用 Xcode 27.2（27B52）编译过（通用 iOS 模拟器目标，Swift 5 语言模式），没有运行；用编码助手执行本 skill 尚未试过。集成后请自己编译一次。
- **[EN]** What the skill covers: the SwiftPM install, the web view pool, the engine and a module, the origin rules, the
  Ajax hook, the upstream migration, composing it with CYLTabBarController, CollectionViewClassifyMenu,
  CYLSearchViewController and CYLTableViewPlaceHolder, and a checklist (section 6 holds facts checked against the code
  on 2026-12-16 at commit `a8194f9`). The Swift code blocks of sections 3 and 4.1 to 4.4 were compiled on 2026-12-25 with Xcode 27.2 (27B52), for the generic iOS Simulator destination in Swift 5 language mode, and not run; using the skill with a coding assistant is untested. Build once after integrating.
- **[CN]** 不用编码助手？见下方 [安装](#安装--installation)。**[EN]** No coding assistant? See
  [Installation](#安装--installation) below.

### Step by step: integrate with the skill / 逐步说明：用 skill 集成

**[EN]** Read this list top to bottom; each step says what you do and how you know it worked. Facts below were checked
against the code on 2026-12-16 (commit `a8194f9`); nothing was built or run for this section.
**[CN]** 自上而下阅读；每一步写明做什么、如何确认成功。下列事实于 2026-12-16 在提交 `a8194f9` 上对照代码核对；本节没有编译或运行任何内容。

1. **Check the prerequisites / 先确认前提.** A Mac with Xcode 16.3 or later (Swift tools 6.1), an app that targets iOS 17 or
   later, and Swift Package Manager (CocoaPods was removed). 需要 Mac、Xcode 16.3 及以上（Swift tools 6.1）、部署目标 iOS 17 及以上、
   只支持 SwiftPM。*Success / 成功标志:* `xcodebuild -version` prints 16.3 or later.
2. **Install the skill into your project / 把 skill 装进你的工程.** Run the `curl` commands above in your project root.
   On Claude Code the skill is then available as `cyl-integrate-webview`. Other assistants: paste the content of
   `SKILL.md`. 执行上面的 `curl`；Claude Code 里可直接以 `cyl-integrate-webview` 调用；其他助手粘贴 `SKILL.md` 内容。
   *Success / 成功标志:* `.claude/skills/cyl-integrate-webview/SKILL.md` exists. (A `claude plugin` install from the
   Swift mirror `ChenYilong/CYLWebViewController-Swift` is prepared in this repository but **not available yet**: the mirror
   has not been created. 镜像仓库尚未创建，`claude plugin` 安装方式暂不可用。)
3. **Ask the assistant / 向助手提出要求.** Use one request at a time, for example / 一次一个请求，例如:
   - "Use cyl-integrate-webview to add CYLWebViewController to my app through SwiftPM."
   - "Use cyl-integrate-webview: write a JSBridge module that the page calls."
   - "Use cyl-integrate-webview to turn the Ajax hook on and allow only my own origins."
   - "Use cyl-integrate-webview to compose a browser tab with a search field around the web view."
4. **What the assistant should do for the SwiftPM step / SwiftPM 步骤中助手应做的事.** Use
   `.package(url: "https://github.com/ChenYilong/CYLWebViewController.git", branch: "master")`, product `CYLWebViewController`.
   The tag **1.101.2** cannot be used with `from:`: that release depends on two packages by revision, and SwiftPM refuses it.
   标签 **1.101.2** 不能用 `from:` 引入（该版本按提交依赖两个包，SwiftPM 会拒绝解析）；目前请用 `branch:`。
   *Success / 成功标志:* the project resolves and `import CYLWebViewController` compiles.
5. **Prepare the web view pool at launch / 启动时准备复用池.** Once: set `CYLWebView.cylConfigCustomUA` and the pool's web
   view configuration, then `CYLWebViewPool.sharedInstance().enqueueWebView(with: CYLWebView.self)`. 启动时执行一次。
   *Pitfall / 注意:* with the default `WKWebView.cylAllowsPrivateWebKitAPI = false` a web view that has shown a page is **not**
   handed out again; the pool only keeps web views made ahead. Decide on the private API before shipping (the FAQ has an
   App Store review section). 默认下展示过页面的 WebView 不会被再次发放；上架前请决定是否开启私有 API。
6. **Create the web view and its bridge / 创建 WebView 与桥.** In your view controller: dequeue a `CYLWebView` from the pool,
   add it to the view, then `let engine = CYLJSBridgeEngine.bridge(for: webView)` and **keep `engine` in a property** (the web
   view holds it weakly). After **every** dequeue call `bridge(for:)` again: entering the pool clears the engine and all user
   scripts. 引擎要用属性持有；每次从池里取出后都要重新 `bridge(for:)`。
7. **Set the origin rules / 设置来源规则.** `engine.allowedOriginRules = ["https://www.example.com", "https://*.example.com"]`.
   The default is `["*"]` (every page and frame); narrow it whenever the app shows pages it does not own. 默认 `["*"]`，展示非自有页面时务必收窄。
   *Success / 成功标志:* a page outside the rules cannot reach a module and the console shows `CYLJSBridge Warning`.
8. **Register a module / 注册模块.** A module has a static `moduleName()` and methods with the Objective-C selector
   `<method>:params:responseCallback:`; register it with `engine.moduleRegister.registerModuleClass(_:withContext:)`.
   *Success / 成功标志:* in the page, `window.CYLJSBridge.call('app', 'title', {}, cb)` runs `cb` with `{title: ...}`, the `CYLJSBridgeReady` event
   fires and `engine.bridgeReadyCallback` is called. An answer with the key `error` means that the module or method was
   not found. / 应答带 `error` 键表示未找到该模块或方法。
9. **Optional: turn the Ajax hook on / 可选：开启 Ajax hook.** It is **off** by default: `engine.config.enableAjaxHook = true`.
   Requests then go out natively, in this order: `CYLJSBridgeConfig.ajaxDelegateManager`, then `ajaxTransport` (Cronet, Swift only,
   optional product `CYLWebViewControllerCronet`, about 20 MB, or the optional product `CYLWebViewControllerNetworkEngine`: libcurl through
   CYLNetworkEngine), then the library's shared URLSession. 默认关闭。
   *Success / 成功标志:* an XHR / fetch POST with a body reaches your server whole.
10. **Optional: a plain `WKWebView` instead of `CYLWebView` / 可选：用普通 WKWebView.** Forward the JS prompt to
    `webView.cylHandleSyncCall(withPrompt:defaultText:initiatedBy:completionHandler:)` (this is what makes `syncCall` work) and
    call `engine.config.applyPageRules(forPageURL:)` on every main-frame navigation and `engine.config.pageCommitted(forPageURL:)` from
    `webView(_:didCommit:)`. Call `engine.cancelAjaxRequests()` from
    `webView(_:didCommit:)`, so the requests of the replaced page end / 在 `webView(_:didCommit:)` 中调用它，结束被取代页面的请求。
11. **Optional: HTTPDNS, offline packages, tab bar, search field / 可选：HTTPDNS、离线包、Tab、搜索栏.** `CYLWebHostMapping.setHostMappings`,
    `CYLOfflinePackage` (`cyl-offline://` scheme) and the compositions with the sibling libraries are in the skill, sections 3 and 4.
12. **Build, then run the checklist / 编译并执行清单.** Build once on a Mac (the skill's snippets were compiled with Xcode 27.2 only), then go through
    the skill's section 5 checklist. If something fails, read [docs/Issues.md](docs/Issues.md) and [docs/FAQ.md](docs/FAQ.md) first.
13. **Update the skill later / 以后更新 skill.** Run the same `curl` again after you move to a newer commit of the library, so the
    skill matches the code you build. 升级库之后重新执行同一条 `curl`。

**[EN] Other platforms.** Android (`Example-Android/cylwebview`), HarmonyOS and the WeChat Mini Program share the page API
`window.CYLJSBridge`; Flutter and React Native wrap the Android and iOS libraries (iOS: Swift Package Manager only, from a checkout of this
repository). None of them is published to a package registry, so you build them from this repository. See
[docs/CrossPlatform.md](docs/CrossPlatform.md). **[CN]** Flutter 与 React Native 封装 Android 与 iOS 库（iOS 仅支持 Swift Package Manager，需使用本仓库的检出）；均未发布到包仓库，需从本仓库构建。

**[EN]** Android also has `CYLLocalServer`, a small web server on the phone (127.0.0.1 only, optional token) for test pages and `http://localhost` needs. It runs on the Ktor server (CIO engine, `io.ktor:ktor-server-cio` 3.3.5, about +0.7 MiB in a minified release build); `start()` blocks up to 3 s, `startAsync { result -> }` does not; the library ships `consumer-rules.pro` (`-dontwarn java.lang.management.**`) so R8 needs no rule from the app. See [docs/Local-Server.md](docs/Local-Server.md).  
**[CN]** Android 另有 `CYLLocalServer`：手机上的小型 Web 服务（仅 127.0.0.1，可选令牌），用于测试页面与 `http://localhost` 需求，运行在 Ktor server（CIO 引擎，`io.ktor:ktor-server-cio` 3.3.5，压缩后的 release 包约增加 0.7 MiB）上；`start()` 最多阻塞 3 秒，`startAsync { result -> }` 不阻塞；库自带 `consumer-rules.pro`（`-dontwarn java.lang.management.**`），App 无需为 R8 写规则。见 [docs/Local-Server.md](docs/Local-Server.md)。

**[EN]** The Android example has a Test panel (switches, scenarios, ON / OFF compare) and a **Showcase**: nine demo sites that make each feature visible; see [docs/Example-Showcase.md](docs/Example-Showcase.md) and [docs/Example-Test-Panel.md](docs/Example-Test-Panel.md).   The iOS demo has the Showcase too (eight demos, without `cleartext`).
**[CN]** Android 示例带有测试面板（开关、场景、开 / 关对比）和 **Showcase**（九个让功能看得见的演示网站）；见 [docs/Example-Showcase.md](docs/Example-Showcase.md) 与 [docs/Example-Test-Panel.md](docs/Example-Test-Panel.md)。 iOS 演示应用同样带有 Showcase（八个示例，没有 `cleartext`）。
- **[CN]** 不用编码助手？见下方 [安装](#安装--installation)。**[EN]** No coding assistant? See
  [Installation](#安装--installation) below.

This library includes MIT licensed code; the copyright notice is in `LICENSE`. / 本库包含 MIT 协议代码，版权声明见 `LICENSE`。

| Document | [EN] | [CN] |
|:---|:---|:---|
| [docs/Issues.md](docs/Issues.md) | Fixed upstream issues, with tests | 已修复的上游 issue 与测试 |
| [docs/FAQ.md](docs/FAQ.md) | Answers to common questions | 常见问题 |
| [docs/Enhancements.md](docs/Enhancements.md) | Form submit, cookie, redirect, white screen and pool improvements, with a table for all platforms | 表单提交、Cookie、重定向、白屏、复用池等改进，附所有平台对照表 |
| [docs/CYLWebViewController-Port.md](docs/CYLWebViewController-Port.md) | Port log and the `KK` to `CYL` name map | 移植记录与改名对照表 |
| [docs/instructions/integrator-skills/cyl-integrate-webview/SKILL.md](docs/instructions/integrator-skills/cyl-integrate-webview/SKILL.md) | The skill for third-party integrators: install, code, use with the sibling projects | 给第三方集成方的 skill：安装、写法、与同系列项目一起使用 |

- **[EN]** The page API is `window.CYLJSBridge` (event `CYLJSBridgeReady`, handler `CYLJSBridgeMessage`, prompt key `CYLJSBridge`,
  URL key `CYLJSBridge-RequestId`). There is one name only: the legacy
  alias `window.KK…` and the event `KK…Ready` were removed, so a page written for KK… must switch to `CYLJSBridge`.
- **[CN]** 页面 API 为 `window.CYLJSBridge`（事件 `CYLJSBridgeReady`，消息处理器 `CYLJSBridgeMessage`，prompt 键 `CYLJSBridge`，
  URL 键 `CYLJSBridge-RequestId`）。只保留一个名称：旧别名 `window.KK…` 与事件 `KK…Ready` 已删除，为 KK… 编写的页面需改用 `CYLJSBridge`。

## 支持的功能 / Features
- JSBridge 相关

    - 基于 MessageHandler 搭建通信层

    - 支持模块化的管理 JSAPI

    - 支持模块共享上下文信息

    - 支持模块消息转发

    - 支持 JSBridge 同步调用
    
    - 兼容 WebViewJavascriptBridge

- 请求相关

    - 支持离线资源

    - 支持 ajax/fetch hook 避免 body 丢失
    
    - 支持 ajax/fetch 同步请求

    - Native 侧控制 ajax/fetch hook

    - 支持表单数据，支持图片上传

    - 支持 ajax/fetch 请求外部代理
    
    - 分别提供了 ajax hook 和 ajax urlprotocol hook 两种方案，可以根据具体需求自由选择
     

- WebView 相关

    - Cookie 统一管理

    - WKWebView 复用

- 浏览器 / Browser

    - `CYLWebBrowserViewController`：参考 Chrome 的浏览器页面。TabBar（CYLTabBarController 扁平样式）第 1、2 项为后退、前进，中间是 `CYLWeb` PlusButton（比其他按钮大、与其他按钮中心线对齐，点击新增页面，无 PlusChildViewController；位于宿主 CYLTabBarController 内时为普通按钮），其余由 App 自定义；另一种样式把后退、前进放在地址栏（CYLSearch 的 `CYLSearchBarView`）上。输入时以 CollectionViewClassifyMenu 液态玻璃标签展示备选地址。在导航控制器中，地址栏默认位于导航栏（CYLSearch 的默认行为）；`searchBar` 样式在输入时隐藏后退、前进。见 [docs/TabBar-Navigation.md](docs/TabBar-Navigation.md)、[docs/Address-Field-Suggestions.md](docs/Address-Field-Suggestions.md)。 默认 `CYLWebBrowserViewController()` 在底部 TabBar 上后退、前进：导航栏空间太窄，放不下更多按钮，故由 TabBar 承载操作；只有显式传入 `.searchBar` 时按钮才进导航栏。`keepsServerErrorPage`（默认关闭）保留服务器为 401、403、404 发来的页面并按已加载处理；`Content-Length: 0` 的应答仍显示错误页。默认开启边缘滑动后退、前进，`allowsBackForwardNavigationGestures = false` 关闭。`searchBar` 样式中导航栏返回按钮显示 ✕（离开浏览器）。 主框架加载失败时调用 `pageLoadState.pageFailed`，`retry()` 重新加载；每个页面带 CYLSearch 的下拉刷新（`refreshStarted()` 并重新加载）。加载失败时显示 CYLSearch 的错误页，见 [docs/Lifecycle.md](docs/Lifecycle.md)。

    - [EN] `CYLWebBrowserViewController`: a browser screen after Chrome. Tab bar items 1 and 2 (CYLTabBarController's flat style) go back and forward, then the `CYLWeb` plus button (larger, level with the items, a tap adds a page, no plus child view controller; inside a host's CYLTabBarController it is a flat item), the rest are the app's; a second style puts back and forward on the address field (CYLSearch's `CYLSearchBarView`). While typing, suggested addresses show as CollectionViewClassifyMenu Liquid Glass tags. In a navigation controller the address field is in the navigation bar (CYLSearch's default); the `searchBar` style hides back and forward while typing. The default, `CYLWebBrowserViewController()`, has back and forward on the bottom tab bar, because the navigation bar is too narrow for more buttons; they go into the navigation bar only with `.searchBar`. `keepsServerErrorPage` (off by default) keeps the page the server sent for 401, 403 or 404, which then counts as loaded; an answer with `Content-Length: 0` still shows the error page. Swiping from an edge goes back and forward by default; set `allowsBackForwardNavigationGestures = false` to turn it off. In the `searchBar` style the navigation bar's back button shows a cross: it leaves the browser. A main frame failure calls `pageLoadState.pageFailed`, `retry()` reloads, and every page has CYLSearch's pull to refresh (`refreshStarted()` and a reload). A failed load shows CYLSearch's error page ([docs/Lifecycle.md](docs/Lifecycle.md)).
    - [CN] 嵌入单个页面：`showsTabBar = false`（另有 `showsAddressBar`、`allowsPullToRefresh`、`pageEventHandler`、`loadPage(_:)`）；以闭包注册模块：`engine.moduleRegister.registerModule(name:methods:mapper:handler:)`；`engine.isPageBridgeReady` 按页面重置。
    - [EN] One embedded page: `showsTabBar = false` (also `showsAddressBar`, `allowsPullToRefresh`, `pageEventHandler`, `loadPage(_:)`); a module from closures: `engine.moduleRegister.registerModule(name:methods:mapper:handler:)`; `engine.isPageBridgeReady` is reset for every page.



### 下载 / Downloads

- **[EN]** Downloads are not supported: none of the libraries handles a download that a page starts.
  - iOS: a download that a page starts is not handled.
  - Android: a download that a page starts is not handled.
  - HarmonyOS: a download that a page starts is not handled.
  - Flutter: a download that a page starts is not handled.
  - React Native: a download that a page starts is not handled.
  - WeChat Mini Program: a download that a page starts is not handled.
- **[CN]** 不支持下载：各库都不处理页面发起的下载。
  - iOS：不处理页面发起的下载。
  - Android：不处理页面发起的下载。
  - HarmonyOS：不处理页面发起的下载。
  - Flutter：不处理页面发起的下载。
  - React Native：不处理页面发起的下载。
  - 微信小程序：不处理页面发起的下载。

## Demo
[EN] Real screenshots of `CYLWebViewControllerDemo` (iOS 26.5, iPhone 17 Pro simulator, Xcode 27.2, 48e44c4, 2026-12-16). Each image is stitched with a header and a footer (platform, environment, commit, purpose, result). [CN] `CYLWebViewControllerDemo` 的真实截图（iOS 26.5 模拟器，iPhone 17 Pro，Xcode 27.2，提交 `48e44c4`，2026-12-16）；每张图带页眉与页脚（平台、环境、提交、目的、结果）。

### iOS 17 checks: JSON cases, CVCM Liquid Glass tags / JSON 用例与 CVCM 液态玻璃标签
[EN] The 23 cases are data: [`Example-Shared/catalog/cyl_webview_checks.json`](Example-Shared/catalog/cyl_webview_checks.json) (with `foldRows`), run by the shared page [`Example-Shared/web/checks.html`](Example-Shared/web/checks.html) (one status line at the bottom). The list is a CollectionViewClassifyMenu tag list: Liquid Glass tags, each group folded to 3 rows with the tail control, a green check is PASS, a red cross is FAIL, the title shows the summary, a long press shows the compared values and then why. Served by the app itself, no network. Steps and scoring: [docs/iOS17-Device-Checks.md](docs/iOS17-Device-Checks.md). [CN] 23 个用例是数据（共享 JSON，含 `foldRows`），由共享页面运行（底部一行状态）；列表是 CollectionViewClassifyMenu 液态玻璃标签列表，每组折叠为 3 行并带尾部控件，绿色对勾为 PASS、红色叉号为 FAIL，标题显示汇总，长按先显示比较的值再显示原因。

Direct / 直连：

![iOS 17 checks, direct: folded list, group A expanded, long press, iOS 26.5, iPhone 17 Pro simulator, Xcode 27.2, 48e44c4, 2026-12-16](https://raw.githubusercontent.com/ChenYilong/ChenYilong/master/CYLWebViewController/docs/assets/2026-12-16_iOS-26.5_iPhone17Pro-sim_Xcode27.2_48e44c4_stitched-checks-direct.png)

Through the HTTPDNS proxy (host `cyl-check.invalid` mapped to 127.0.0.1 by `CYLWebHostMapping`) / 经 HTTPDNS 代理：

![iOS 17 checks through the HTTPDNS proxy, 23 PASS, iOS 26.5, iPhone 17 Pro simulator, Xcode 27.2, 48e44c4, 2026-12-16](https://raw.githubusercontent.com/ChenYilong/ChenYilong/master/CYLWebViewController/docs/assets/2026-12-16_iOS-26.5_iPhone17Pro-sim_Xcode27.2_48e44c4_stitched-checks-proxy.png)

The JSON controls the list: one expectation of A1 edited in the JSON, nothing else; exactly A1 turns into a cross (the JSON was restored afterwards) / JSON 控制列表：只改 JSON 里 A1 的一个期望值，恰好 A1 变叉号（之后已还原）：

![A1 fails after one expectation was edited in the JSON, iOS 26.5, iPhone 17 Pro simulator, Xcode 27.2, 48e44c4, 2026-12-16 (edited JSON)](https://raw.githubusercontent.com/ChenYilong/ChenYilong/master/CYLWebViewController/docs/assets/2026-12-16_iOS-26.5_iPhone17Pro-sim_Xcode27.2_48e44c4_stitched-json-edited-A1-fails.png)

### 测试面板 / Test panel
[EN] The browser page of the demo ("Browser with tab bar") has a **Test** button at the top right: switches for the library's features and GitHub login scenarios that show each check as passed or failed ([docs/Example-Test-Panel.md](docs/Example-Test-Panel.md)). Run the demo on iOS 26: built with the iOS 27 SDK it does not yet start on iOS 27. [CN] 示例的浏览器页（“Browser with tab bar”）右上角有 **Test** 按钮：库功能开关与 GitHub 登录场景，逐项显示通过或失败。请在 iOS 26 上运行示例：用 iOS 27 SDK 构建时暂不能在 iOS 27 上启动。

### 概览与离线包 / Demo home and offline package
[EN] `cyl-offline://shop.example.com/` is answered from files by `CYLOfflinePackage`: 4 PASS. [CN] `cyl-offline://shop.example.com/` 由 `CYLOfflinePackage` 用文件应答：4 PASS。

![Demo home and the offline package, 4 PASS, iOS 26.5, iPhone 17 Pro simulator, Xcode 27.2, 48e44c4, 2026-12-16](https://raw.githubusercontent.com/ChenYilong/ChenYilong/master/CYLWebViewController/docs/assets/2026-12-16_iOS-26.5_iPhone17Pro-sim_Xcode27.2_48e44c4_stitched-home-offline.png)

## 用法 / Usage

[CN] 从复用池取出缓存的 WKWebView，并开启 ajax hook。  
[EN] Take a cached WKWebView from the pool and turn the Ajax hook on.

```swift
import CYLWebViewController
import WebKit

// [EN] Once at launch: cache one web view. [CN] 启动时执行一次：预先缓存一个 WebView。
func prepareWebView() {
    CYLWebView.cylConfigCustomUA(withType: .append, uaString: "MyApp/1.0.0")
    CYLWebViewPool.sharedInstance().makeWebViewConfiguration { configuration in
        // [EN] Must be set before the web view exists. [CN] 必须前置配置，否则不生效。
        configuration.allowsInlineMediaPlayback = true
    }
    CYLWebViewPool.sharedInstance().enqueueWebView(with: CYLWebView.self)
}

final class WebViewController: UIViewController, WKNavigationDelegate {
    private var webView: CYLWebView?
    private var engine: CYLJSBridgeEngine?

    deinit {
        // [EN] Give the web view back to the pool. [CN] 把 WebView 放回复用池。
        if let webView {
            CYLWebViewPool.sharedInstance().enqueueWebView(webView)
        }
    }

    func setUpWebView() {
        guard let webView = CYLWebViewPool.sharedInstance().dequeueWebView(with: CYLWebView.self, webViewHolder: self) as? CYLWebView else { return }
        webView.navigationDelegate = self
        // [EN] The web view holds the engine weakly: keep it in a property. [CN] WebView 弱引用引擎：请用属性持有它。
        let engine = CYLJSBridgeEngine.bridge(for: webView)
        engine.config.enableAjaxHook = true
        engine.bridgeReadyCallback = { engine in
            engine.dispatchEvent("customEvent", data: ["action": "testAction", "data": true])
        }

        let context = ModuleContext()
        context.viewController = self
        engine.moduleRegister.registerModuleClass(ModuleA.self)
        engine.moduleRegister.registerModuleClass(ModuleB.self, withContext: context)

        self.webView = webView
        self.engine = engine
    }
}
```

[CN] 模块定义。JavaScript 通过 selector `<方法名>:params:responseCallback:` 查找方法，因此每个可调用方法都必须带上这个 `@objc` 名称。  
[EN] A module. JavaScript finds a method by the selector `<method>:params:responseCallback:`, so every callable method needs exactly that `@objc` name.

```swift
@objc(ModuleB)
final class ModuleB: NSObject, CYLJSBridgeModule {
    private weak var context: ModuleContext?

    static func moduleName() -> String { "b" }

    // [EN] One instance per engine. [CN] 每个引擎一个实例。
    static func isSingleton() -> Bool { true }

    @objc(initWithEngine:context:)
    init(engine: CYLJSBridgeEngine, context: Any?) {
        self.context = context as? ModuleContext
        super.init()
    }

    @objc(callToGetVCTitle:params:responseCallback:)
    func callToGetVCTitle(_ engine: CYLJSBridgeEngine, params: [String: Any]?, responseCallback: (([String: Any]?) -> Void)?) {
        responseCallback?(["title": context?.viewController?.navigationItem.title ?? ""])
    }
}
```

[CN] 完整示例见 `CYLWebViewControllerDemo/`（Swift，使用本地 Swift Package）。  
[EN] The full example is in `CYLWebViewControllerDemo/` (Swift, uses the local Swift package).

[CN] 示例 App 的启动参数：`-CYLDemoOpenURL <url>` 直接用带 hook 的页面打开该地址，`-CYLDemoOpenBrowser <url>` 用带工具栏的浏览器页面打开。  
[EN] Launch arguments of the demo app: `-CYLDemoOpenURL <url>` opens the address in the page with the hook on, `-CYLDemoOpenBrowser <url>` opens it in the browser screen with the toolbar.

JS 侧调用方式

```javascript
// 异步调用
window.CYLJSBridge.call('b', 'callToGetVCTitle', {}, function(res) {
    console.log('receive vc title：', res.title);
});

// 同步调用
var res = window.CYLJSBridge.syncCall('b', 'callToGetVCTitle', {});
console.log('receive vc title：', res.title);
```



## 安装 / Installation

[CN] 首选方式是上方的 [Skill 集成](#-首选集成方式用-skill-让编码助手集成--recommended-integrate-with-the-skill)；以下为手动安装。  
[EN] The recommended way is the [skill](#-首选集成方式用-skill-让编码助手集成--recommended-integrate-with-the-skill) above; below is the manual install.

[CN] 仅支持 Swift Package Manager（iOS 17+；`Package.swift` 使用 tools 6.1，即 Xcode 16.3 或更高版本，因为依赖 CYLTabBarController 时用到 `traits`；源码仍为 Swift 5 语言模式）。CocoaPods 已移除。  
[EN] Swift Package Manager only (iOS 17+; `Package.swift` uses tools 6.1, so Xcode 16.3 or later, for the `traits` of the CYLTabBarController dependency; the sources stay in Swift 5 language mode). CocoaPods support was removed.

- Xcode: File > Add Package Dependencies… > `https://github.com/ChenYilong/CYLWebViewController.git`
- `Package.swift`:

  ```swift
  dependencies: [
      .package(url: "https://github.com/ChenYilong/CYLWebViewController.git", branch: "master"),
  ],
  targets: [
      .target(name: "MyApp", dependencies: ["CYLWebViewController"]),
  ]
  ```

[CN] **iOS 只剩一种 Ajax hook**（原 `AjaxHook` 子库，由原生代码发送请求）。**NSURLProtocol 方案（原 `AjaxProtocolHook` 子库）及其私有 API `browsingContextController` 注册已完全移除**，`CYLJSBridgeEngine.ajaxHookMode` 不再存在。网页自己的网络请求（含 HTTPDNS）改用 iOS 17 的官方方案：`WKWebsiteDataStore.proxyConfigurations` + 本地代理（我们的 [CYLCURLNetworking](https://github.com/ChenYilong/CYLCURLNetworking) 的 `CYLLocalProxy`），见下方 `CYLWebHostMapping`；调研见 [docs/HTTPDNS-Network-Research.md](docs/HTTPDNS-Network-Research.md)。**这是破坏性变更：最低系统由 iOS 15 升到 iOS 17；用 NSURLProtocol 做离线包的 App 需改用别的方式（https 的 CONNECT 隧道无法由本地文件应答）。**  
[EN] **iOS has one Ajax hook left** (the former `AjaxHook` subspec: native code sends the request). **The NSURLProtocol road (the former `AjaxProtocolHook` subspec) and its private `browsingContextController` registration are removed completely**; `CYLJSBridgeEngine.ajaxHookMode` is gone. The web view's own network traffic (HTTPDNS included) uses the official iOS 17 road: `WKWebsiteDataStore.proxyConfigurations` plus a local proxy (`CYLLocalProxy` of our [CYLCURLNetworking](https://github.com/ChenYilong/CYLCURLNetworking)), see `CYLWebHostMapping` below; research: [docs/HTTPDNS-Network-Research.md](docs/HTTPDNS-Network-Research.md). **Breaking: the minimum system is iOS 17 now (was iOS 15); an app that served offline packages through NSURLProtocol needs another way (a CONNECT tunnel for https cannot be answered from local files).**

```swift
// [EN] HTTPDNS for the pages (one call feeds the proxy and, when installed, Cronet) [CN] 网页的 HTTPDNS（一次调用同时供给代理与已安装的 Cronet）
// [EN] Call it before the first page of the host loads (see the note below) [CN] 请在该域名第一个页面加载之前调用（见下方说明）
CYLWebHostMapping.setHostMappings(["api.example.com": "203.0.113.10"]) { active in }
// [EN] Optional product `CYLWebViewControllerCronet`: the requests the Ajax hook takes over go through Cronet [CN] 可选产品：Ajax hook 接管的请求经 Cronet 发出
CYLJSBridgeCronet.install(hostMappings: ["api.example.com": "203.0.113.10"])
// [EN] Or optional product `CYLWebViewControllerNetworkEngine`: the same requests go through CYLNetworkEngine (libcurl by default; opt-in, off by default;
//      exclusive with the Cronet line above) [CN] 或可选产品 `CYLWebViewControllerNetworkEngine`：同样的请求经 CYLNetworkEngine（默认 libcurl；需主动开启，默认关闭；与上一行 Cronet 互斥）
try CYLJSBridgeNetworkEngine.install(hostMappings: ["api.example.com": "203.0.113.10"])
```

[CN] 请在该域名的第一个页面加载之前调用 `CYLWebHostMapping.setHostMappings`。此前直连加载过的域名，可能经 WebKit 仍打开着的连接继续访问而不使用映射（iOS 26.5 模拟器实测：3 次中 3 次，代理没有收到该域名的 CONNECT）。iOS 17.5（模拟器）上 WebKit 让 `https://` 走代理，明文 `http://` 不走，因此映射的 `http://` 域名在该系统上不生效（`wss://` 未测）；该系统上本库被 hook 的请求发往此类域名同样以 -1003 结束（改用 libcurl 或 Cronet 引擎）；iOS 26.5 上 `http://` 也生效；其他 17.x 与 18.x 版本未测。  
[EN] Call `CYLWebHostMapping.setHostMappings` before the first page of that host loads. A host that was loaded directly before can go on without the mapping, over a connection WebKit already has open (measured on the iOS 26.5 simulator: 3 of 3 runs, the proxy got no CONNECT for the host). On iOS 17.5 (simulator) WebKit sends `https://` through the proxy and plain `http://` not, so a mapped `http://` host is not mapped there (`wss://` is not measured); the library's hooked requests to such a host end with -1003 there too (use the libcurl or Cronet engine for them); on iOS 26.5 `http://` works too; other 17.x and 18.x versions are not measured.

[CN] `CYLWebHostMapping.setHostAddresses` 每个域名可给多个地址：网页的代理按顺序尝试，不应答的地址占用 10 秒（`CYLLocalProxy.shared.connectTimeout` 默认值）后才试下一个；Cronet 与 libcurl 引擎只用第一个地址。某域名映射的地址全部失败时如何处理由 `CYLWebHostMapping.fallbackToSystemDns`（默认 true）决定；没有映射、或列表中没有有效 IP 字面量的域名总是使用系统 DNS。它就是 `CYLLocalProxy.shared` 的值，没有自己的副本。  
[EN] `CYLWebHostMapping.setHostAddresses` takes several addresses per host: the proxy of the web pages tries them in order, and a silent one takes 10 s (`CYLLocalProxy.shared.connectTimeout`, the default) before the next; Cronet and the libcurl engine use the first address only. `CYLWebHostMapping.fallbackToSystemDns` (default true) decides what happens when every mapped address of a host fails; a host without a mapping, or without a valid IP literal in its list, always goes to the system DNS. It is the value of `CYLLocalProxy.shared`, not a copy of its own.

[EN] `CYLJSBridgeNetworkEngine` (Swift only) sends the hooked requests with a `URLSession` that the engine of [CYLCURLNetworking](https://github.com/ChenYilong/CYLCURLNetworking) installed itself into: HTTPDNS answers, the page gets the real response headers and the streamed body, the local-proxy road and the default path stay as they are until you call it. The package requires CYLCURLNetworking 1.101.2 or a later 1.101 patch. With the `Cronet` trait of CYLCURLNetworking the engine cannot install into a session and `install` throws; use `CYLJSBridgeCronet`. Notes: [docs/Dual-Platform-Network.md](docs/Dual-Platform-Network.md).
[CN] `CYLJSBridgeNetworkEngine`（仅 Swift）用 [CYLCURLNetworking](https://github.com/ChenYilong/CYLCURLNetworking) 的引擎自行装入的 `URLSession` 发送被 hook 的请求：支持 HTTPDNS 答案，页面拿到真实响应头与流式响应体；不调用时本地代理路径与默认路径保持不变。包依赖 CYLCURLNetworking 1.101.2 或更高的 1.101 补丁版本。使用 CYLCURLNetworking 的 `Cronet` trait 时引擎无法装入 session，`install` 会抛错；请改用 `CYLJSBridgeCronet`。说明：[docs/Dual-Platform-Network.md](docs/Dual-Platform-Network.md)。

### 离线包 / Offline packages（iOS 17+）

[CN] 本地代理对 https 走 CONNECT 隧道，无法用本地文件应答；WebKit 也不允许不用私有 API 给 http/https 注册 `WKURLSchemeHandler`。因此离线包使用**自己的 scheme**：`cyl-offline://host/path` 从目录 `directory/host/path` 取文件（或由 `resolver` 提供），包里没有的内容默认改走 `https://host/path`。后果：页面的 origin 是 `cyl-offline://host`，不是 https（cookie、CORS、localStorage 与 https 页面分开）；页面应使用该 scheme 或相对 URL。
[EN] The local proxy tunnels https through CONNECT and cannot answer it from files, and WebKit refuses a `WKURLSchemeHandler` for http/https without a private API. So an offline package has **its own scheme**: `cyl-offline://host/path` is read from `directory/host/path` (or from `resolver`); what the package lacks is loaded from `https://host/path` by default. Consequence: the page's origin is `cyl-offline://host`, not https (cookies, CORS and localStorage are separate from the https page); pages should use that scheme or relative URLs.

```swift
CYLOfflinePackage.registered = [CYLOfflinePackage(scheme: "cyl-offline", directory: packageFolder)]
// [EN] Every web view the library makes (browser, pool, preloader) registers it [CN] 本库创建的每个 WebView（浏览器、复用池、预加载）都会注册
```

[CN] Ajax hook 由原生代码发送请求，遵循浏览器的源规则（`withCredentials`、CORS、预检，见 [docs/AjaxHook.md](docs/AjaxHook.md)），但仍只能用于 App 完全信任的页面；限制见 [FAQ](docs/FAQ.md)。本包可以使用 WebKit 私有 API，每一处都有默认关闭的开关（`enableAjaxHook`、`WKWebView.cylAllowsPrivateWebKitAPI`，见 FAQ 的审核一节）。  
[EN] With the Ajax hook native code sends the request and follows the browser's origin rules (`withCredentials`, CORS, preflight; see [docs/AjaxHook.md](docs/AjaxHook.md)); still use it only for pages the app fully trusts; limits in the [FAQ](docs/FAQ.md). The package can use private WebKit API; each use has a switch that is off by default (`enableAjaxHook`, `WKWebView.cylAllowsPrivateWebKitAPI`; see the App Store section of the FAQ).

[CN] Ajax hook 的 hook 引擎是 ajax-hook 3.1.0（`cyl-ajax-hook` 文件夹，已合并进 `TS/src/hook/CYLJSBridgeAjaxHook.ts`）：页面能收到 `error`、`timeout`、`abort`、`loadend`，`xhr.timeout` 生效。场景表见 [docs/AjaxHook.md](docs/AjaxHook.md)。  
[EN] The hook engine of the Ajax hook is ajax-hook 3.1.0 (the folder `cyl-ajax-hook`, merged into `TS/src/hook/CYLJSBridgeAjaxHook.ts`): a page gets `error`, `timeout`, `abort` and `loadend`, and `xhr.timeout` is honoured. Case table: [docs/AjaxHook.md](docs/AjaxHook.md).

[CN] 不适合 hook 的页面还可以这样排除：页面自己调用 `window.CYLJSBridgeConfig.enableAjaxHook(0)`；App 设置页面黑名单 / 白名单（可用服务端下发的名单）。上报、预加载与离屏预渲染见下方代码与 [FAQ](docs/FAQ.md)。  
[EN] More ways to leave a page out of the hook: the page calls `window.CYLJSBridgeConfig.enableAjaxHook(0)` itself; the app sets a black list / white list of pages (for example from a list its server sends). Reporting, preloading and off-screen prerendering: the code below and the [FAQ](docs/FAQ.md).

```swift
CYLJSBridgeConfig.ajaxHookExcludedPageRules = ["https://pay.example.com"]       // [EN] black list [CN] 黑名单
CYLJSBridgeConfig.ajaxHookIncludedPageRules = ["https://*.example.com"]         // [EN] white list, default ["*"] [CN] 白名单，默认 ["*"]
CYLJSBridgeConfig.cookieHookExcludedPageRules = ["https://ads.example.net"]     // [EN] no cookie hook, no cookie copy [CN] 不 hook cookie，也不复制其 cookie
CYLJSBridgeConfig.ajaxHookEventHandler = { event, info in /* [EN] report [CN] 上报 */ }
CYLJSBridgeConfig.sessionConfigurationHandler = { configuration in /* [EN] adjust the shared session before the first request (Cronet: `CYLJSBridgeCronet.install`; libcurl: `CYLJSBridgeNetworkEngine.install`) [CN] 在第一个请求之前调整共享 session（Cronet：`CYLJSBridgeCronet.install`；libcurl：`CYLJSBridgeNetworkEngine.install`） */ }
CYLWebViewPreloader.shared.preload([preloaderPageURL]) { loaded in }           // [EN] fill the HTTP cache [CN] 填充 HTTP 缓存
CYLWebViewPreloader.shared.prerender(URLRequest(url: pageURL), webViewClass: CYLWebView.self) { webView in
    CYLJSBridgeEngine.bridge(for: webView).config.enableAjaxHook = true
}
let webView = CYLWebViewPreloader.shared.takePrerenderedWebView(for: pageURL, holder: self)
// WKWebView.cylAllowsPrivateWebKitAPI = true   // [EN] reuse web views that have shown a page (private WebKit API) [CN] 复用展示过页面的 WebView（WebKit 私有 API）
```

[CN] Android：渲染进程退出后，`CYLWebViewContainer` 会新建 WebView 并重新加载原页面（`renderProcessRebuildCount`，可重写 `onWebViewRenderProcessGone`）；`CYLWebViewPool` 不再发放这类 WebView。  
[EN] Android: after the render process is gone, `CYLWebViewContainer` makes a new web view and loads the page again (`renderProcessRebuildCount`; override `onWebViewRenderProcessGone`); `CYLWebViewPool` no longer hands such a web view out.

[CN] Android：使用复用池的容器（`usesWebViewPool`，Flutter `useWebViewPool`，React Native `CYLWebViewHost.usesWebViewPool`）会自行补充复用池，无需调用 `CYLWebViewPool.prepare`（`CYLWebViewPool.refillsWhenIdle`）。  
[EN] Android: a pooled container (`usesWebViewPool`, Flutter `useWebViewPool`, React Native `CYLWebViewHost.usesWebViewPool`) refills the pool by itself; no `CYLWebViewPool.prepare` call is needed (`CYLWebViewPool.refillsWhenIdle`).

[CN] Android：`CYLWebBrowser` 对应 iOS 的 `CYLWebBrowserViewController`：地址栏、页面（`CYLWebViewContainer`）与单独使用的 CYLTabBarController `CYLTabBar`；后退、前进、新建页面、页面列表各有自己的点击动作（`CYLTabBarItem.cyl_tapBlock`），后退、前进随 `canGoBack` / `canGoForward` 启用；`navigationStyle`（`TabBar` 或 `SearchBar`，后者栏首的 ✕ 离开浏览器，`closeHandler`）；输入时以液态玻璃标签列出提交过的地址（`suggestionView`、`suggestionCache`）。见 [docs/TabBar-Navigation.md](docs/TabBar-Navigation.md)、[docs/BackForward-Control-Explained.md](docs/BackForward-Control-Explained.md)。  
[EN] Android: `CYLWebBrowser` is the twin of iOS `CYLWebBrowserViewController`: an address field, the pages (`CYLWebViewContainer`) and CYLTabBarController's `CYLTabBar` used on its own; Back, Forward, New page and the page list each have their own click action (`CYLTabBarItem.cyl_tapBlock`), and Back and Forward follow `canGoBack` / `canGoForward`; `navigationStyle` is `TabBar` or `SearchBar` (a cross at the start of the bar leaves the browser, `closeHandler`); the addresses submitted are listed as Liquid Glass tags while typing (`suggestionView`, `suggestionCache`). See [docs/TabBar-Navigation.md](docs/TabBar-Navigation.md) and [docs/BackForward-Control-Explained.md](docs/BackForward-Control-Explained.md).
[CN] 基于 ES6 `Proxy` 的 hook（ajax-proxy）已与该引擎对比，结论是不集成：调研见 [docs/AjaxHook-Proxy-Research.md](docs/AjaxHook-Proxy-Research.md)。  
[EN] An ES6 `Proxy` based hook (ajax-proxy) was compared with this engine and is not integrated: research in [docs/AjaxHook-Proxy-Research.md](docs/AjaxHook-Proxy-Research.md).
  
[CN] 已移除 NSURLProtocol 方案，改用 iOS 17 代理 API（WKURLSchemeHandler、HTTPDNS、Chromium 网络库的调研）见 [docs/HTTPDNS-Network-Research.md](docs/HTTPDNS-Network-Research.md)。  
[EN] The NSURLProtocol road is removed for the iOS 17 proxy API (research on WKURLSchemeHandler, HTTPDNS, Chromium as network library): [docs/HTTPDNS-Network-Research.md](docs/HTTPDNS-Network-Research.md).

[CN] 可选启用的 Android WebView HTTPDNS（CYLCURLNetworking 的 CYLLocalProxy；`setHostMappings` 每个域名一个 IP，`setHostAddresses` 多个有序 IP 并在失败时切换）见 [docs/HTTPDNS-Android.md](docs/HTTPDNS-Android.md)。  
[EN] Opt-in HTTPDNS for Android WebView pages (CYLCURLNetworking's CYLLocalProxy; `setHostMappings` takes one IP per host, `setHostAddresses` an ordered list with failover): [docs/HTTPDNS-Android.md](docs/HTTPDNS-Android.md).

[CN] Objective-C 工程仍可使用：`@import CYLWebViewController;`，类名与 selector 保持不变（`CYLJSBridgeEngine`、`bridgeForWebView:` …）。旧头文件中的 selector 已与生成的 `CYLWebViewController-Swift.h` 逐一比对；例外见 `docs/CYLWebViewController-Port.md`。本仓库没有编译 Objective-C 调用方。  
[EN] Objective-C projects can still use it: `@import CYLWebViewController;`; class names and selectors are unchanged (`CYLJSBridgeEngine`, `bridgeForWebView:` …). The selectors of the old headers were compared with the generated `CYLWebViewController-Swift.h`; the exceptions are listed in `docs/CYLWebViewController-Port.md`. No Objective-C caller is compiled in this repository.

## Ajax Hook 方案

[CN] 一次调用启用（首次加载前）：`CYLJSBridgeEngine.injectAjaxHook(into: webView)`，页面规则仍生效。  
[EN] One call turns it on (before the first load): `CYLJSBridgeEngine.injectAjaxHook(into: webView)`; the page rules still apply.

[CN] iOS 只有下面这一种 hook（NSURLProtocol 方案已移除，见上文）；Android、React Native、Flutter、HarmonyOS 的桥接脚本不受影响。  
[EN] iOS has the one hook below (the NSURLProtocol road is removed, see above); the bridge script of Android, React Native, Flutter and HarmonyOS is not affected.

### Ajax Hook 全部 API
这个方案对应的是这里的 `CYLWebViewController/AjaxHook`。

原理介绍：此种方案，是使用 hook 的 XMLHttpRequest 对象来代理真实的 XMLHttpRequest 去发送请求，相当于是需要 hook ajax 中的所有方法，在 hook 的 open 方法里，调用 JSBridge 让 Native 去创建一个 NSMutableRequest 对象，然后在 hook 的 send 方法，把要发送的 body 通过 JSBridge 发送到 Native 侧，并把 body 设置给刚才创建的 NSMutableRequest 对象，并在 Native 侧完成请求后，通过 JS 执行函数，把请求结果通知给 JS 侧，JS 侧找到 hook 的 XMLHttpRequest 对象，最后调用 onreadystatechange 函数，让 H5 知道有请求结果了。

优点：

- 没有使用私有 API。


缺点：

- 需要 hook XMLHttpRequest 的所有方法。
- 请求结果是通过 JSBridge 来进行传输的，性能上肯定没有原生的性能好。
- 不能支持 ajax 获取二进制的数据。要想支持的话，还需要额外的序列化工作。


## 更新历史
### 2020.11.24 (1.3.5)
- 模块化管理 TS，方便代码阅读和维护
- 移除 await 关键字，优化表单转 base64 的 js 代码

### 2020.11.21 (1.3.4)
- 支持 JSBridge 同步调用
- 支持 ajax 同步请求
- 支持通过 document.cookie 同步从 NSHTTPCookieStorage 读取最新的 Cookie

### 2020.10.21 (1.2.1)
- 正式版本，分别提供了 ajax hook 和 ajax urlprotocol hook 两种方案，可以根据具体需求自由选择。

### 2020.7.14 (1.1.5-beta9)
- 可以根据需求选择是 ajax hook 还是 ajax urlprotocol hook

### 2020.6.23 (1.1.5-beta2)

- 使用新的 hook 方式，提升 hook 兼容性 
- 支持 iframe 和 form 标签

### 2020.6.18 (1.1.0)
- 支持 fetch hook

### 2020.5.18
- 支持通过 off 方法取消事件监听

### 2020.3.3
- 回收 webView 到复用池时，清除 sessionStorage
- 支持 on 事件广播，让 H5 可以在多个地方注册事件监听

### 2019.10.23
- 提供统一配置 configuration 方法，有些属性必须前置配置，否则会不生效

### 2019.10.22
- 增加模块注册支持首次初始化

### 2019.9.29
- 仅保留 Native 侧控制 ajax hook，主要是避免 ajax hook 时机不对时，会造成首次 hook 失败
- 支持表单数据，支持图片上传
- 支持 ajax 请求外部代理


## 参考

- [Ajax-hook](https://github.com/wendux/Ajax-hook)

- [Fetch](https://github.com/github/fetch)

- [HybridPageKit](https://github.com/dequan1331/HybridPageKit)

- [kerkee_ios](https://github.com/kercer/kerkee_ios)

## The 2015 demo / 2015 年的示例

[CN] 类似 Safari 的浏览器页面：滑动时隐藏底部工具栏，支持下拉刷新。它现在是示例 App 中的 `CYLBrowserViewController`（Swift，`WKWebView`，Auto Layout）。  
[EN] A Safari-like browser screen: the bottom toolbar hides while scrolling, with pull to refresh. It is now `CYLBrowserViewController` in the demo app (Swift, `WKWebView`, Auto Layout).

```swift
let browser = CYLBrowserViewController()
browser.url = URL(string: "https://github.com/ChenYilong")
// [EN] Hide the toolbar all the time. [CN] 始终隐藏工具栏。
// browser.toolbar.isHidden = true
navigationController?.pushViewController(browser, animated: true)
```


Check out [my weibo](http://weibo.com/luohanchenyilong/) for more info.

Check out [my twitter](https://twitter.com/stevechen1010) for more info.

