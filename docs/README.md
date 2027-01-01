# CYLWebViewController documents / 文档索引

| Document | [EN] | [CN] |
|:---|:---|:---|
| [CYLWebViewController-Port.md](CYLWebViewController-Port.md) | Port of the upstream project: task log, decisions, rename map | 上游项目移植：任务记录、决策、改名对照表 |
| [CI.md](CI.md) | CI workflows, what each job checks, what was verified | CI 工作流、各任务的检查内容与验证情况 |
| [instructions.md](instructions.md) | Rules for this folder | 本文件夹规则 |
| [instructions/](instructions/) | Agent rules by tag (index: `AGENTS.md`) | 按标签划分的 Agent 规则（索引：`AGENTS.md`） |
| [Issues.md](Issues.md) | Upstream issues and pull requests: status, fix, test | 上游 issue 与 PR：状态、修复、测试 |
| [FAQ.md](FAQ.md) | Answers to upstream questions | 上游问题解答 |
| [Enhancements.md](Enhancements.md) | Items from the owner's WKWebView notes: status and what was done | 负责人 WKWebView 笔记中的条目：状态与处理 |
| [Dual-Platform-Network.md](Dual-Platform-Network.md) | Native and web IP direct connection: engines, the three web modes, status | 原生与网页双端 IP 直连：网络引擎、网页端三种用法、状态 |
| [Lifecycle.md](Lifecycle.md) | Page load lifecycle: visuals from cylplaceholder through CYLSearch, lifecycles through CYLDealloc, status | 网页加载生命周期：经 CYLSearch 使用 cylplaceholder 的视觉展示、经 CYLDealloc 管理生命周期、状态 |
| [AjaxHook.md](AjaxHook.md) | The Ajax hook engine: cyl-ajax-hook (ajax-hook 3.1.0) merged, case table, what it means per platform | Ajax hook 引擎：合并 cyl-ajax-hook（ajax-hook 3.1.0）、场景表、对各平台的影响 |
| [AjaxHook-Proxy-Research.md](AjaxHook-Proxy-Research.md) | Research: the ES6 Proxy Ajax hook ajax-proxy compared with our engine; verdict: not integrated, one idea to try in the engine | 调研：基于 ES6 Proxy 的 ajax-proxy 与本项目引擎对比；结论：不集成，有一个思路可在引擎内试验 |
| [HTTPDNS-Network-Research.md](HTTPDNS-Network-Research.md) | Research: replacing the NSURLProtocol road (WKURLSchemeHandler, iOS 17 proxy API, HTTPDNS, Chromium as network library); score 82, TODO open | 调研：替换 NSURLProtocol 方案（WKURLSchemeHandler、iOS 17 代理 API、HTTPDNS、Chromium 网络库）；82 分，有待办 |
| [HTTPDNS-Android.md](HTTPDNS-Android.md) | Opt-in HTTPDNS for WebView pages with CYLCURLNetworking's CYLLocalProxy (Android; Flutter and React Native Android hosts; HarmonyOS and Mini Program status) | 可选启用的 WebView 页面 HTTPDNS（CYLCURLNetworking 的 CYLLocalProxy；Android、Flutter 与 React Native 的 Android 宿主；HarmonyOS 与小程序的情况） |
| [Examples.md](Examples.md) | One example design for every platform, dependency matrix, status | 所有平台的统一示例设计、依赖矩阵与状态 |
| [Example-Test-Panel.md](Example-Test-Panel.md) | Example redesign: top-right Test button, switches for every feature, GitHub login scenarios (task 31); Android Panel v2 with scenario cards, detail view and Compare ON vs OFF (task 34); other platforms' panels in their own PRs | 示例重新设计：右上角测试按钮、全部功能开关、GitHub 登录场景（任务 31）；Android 面板 v2：场景卡片、详情页、对比开 / 关（任务 34）；其他平台的面板在各自的 PR 中 |
| [Local-Server.md](Local-Server.md) | The small web server on the phone (`CYLLocalServer`, Android): what it is, why not NanoHTTPD / GCDWebServer, pitfalls, per-platform state, the example scenarios (task 33) | 手机端小型 Web 服务（`CYLLocalServer`，Android）：是什么、为什么不用 NanoHTTPD / GCDWebServer、注意事项、各平台状态、示例场景（任务 33） |
| [HarmonyOS-Parity.md](HarmonyOS-Parity.md) | HarmonyOS Ajax hook (native requests), compiled and run on the emulator; evidence and limits (task 32, score 88) | 鸿蒙 Ajax hook（原生请求），已编译并在模拟器上运行；证据与限制（任务 32，88 分） |
| [Example-Showcase.md](Example-Showcase.md) | Example Showcase: nine demo sites that make each feature visible (JSBridge, Ajax hook, cookies, SSO, HTTPDNS, load states), compare ON / OFF, per-platform status (task 38, Android and iOS done) | 示例展示：九个让功能看得见的演示网站（JSBridge、Ajax 钩子、Cookie、单点登录、HTTPDNS、加载状态），开 / 关对比、各平台状态（任务 38，Android 与 iOS 已完成） |
| [HarmonyOS-Pool-HostMapping.md](HarmonyOS-Pool-HostMapping.md) | HarmonyOS web view pool (preload calls) and host mapping (local CONNECT proxy), compiled, host mapping run on the emulator; test gates (task 33, score 74) | 鸿蒙 WebView 池（预加载调用）与主机映射（本地 CONNECT 代理），已编译，主机映射已在模拟器运行；测试条件（任务 33，74 分） |
| [Example-DNS-Pollution.md](Example-DNS-Pollution.md) | DNS pollution test cases (with sources) and the Enhancements scenarios as on / off checks; score 70 | DNS 污染测试用例（含来源）与改写为“开 / 关”检查的 Enhancements 场景；70 分 |
| [TabBar-Navigation.md](TabBar-Navigation.md) | Tab bar navigation in the core (CYLTabBarController): task and status | 核心库的 TabBar 导航（CYLTabBarController）：任务与状态 |
| [Address-Field-Suggestions.md](Address-Field-Suggestions.md) | Suggestions under the address field, search engine, clipboard tag: task | 地址栏下的搜索备选、搜索引擎、剪切板标签：任务 |
| [Search-History-Tab.md](Search-History-Tab.md) | The example's search history tab: task | example 中的搜索记录页：任务 |
| [instructions/learn-codebase/README.md](instructions/learn-codebase/README.md) | Guide for the learn-codebase run: notes, skills, mirror, plugin; notes in `instructions/learn-codebase/notes/` | learn-codebase 运行指南：笔记、skills、镜像、插件；笔记在 `instructions/learn-codebase/notes/` |
| [Learn-Codebase-Skills-Mirror.md](Learn-Codebase-Skills-Mirror.md) | learn-codebase guide, skills mirror and Claude plugin: task log, decisions, owner items | learn-codebase 指南、skills 镜像与 Claude 插件：任务记录、决策、负责人事项 |
| [Lint.md](Lint.md) | Lint of every language, the new-code gate, SonarQube Cloud | 各语言静态检查、新代码门禁、SonarQube Cloud |
| [instructions/integrator-skills/cyl-integrate-webview/SKILL.md](instructions/integrator-skills/cyl-integrate-webview/SKILL.md) | The skill for third-party integrators (with the sibling projects) | 给第三方集成方的 skill（含与同系列项目组合） |
