---
name: cyl-integrate-webview
description: Integrate CYLWebViewController (a WKWebView JSBridge with Ajax / Fetch / form body hooks, Cookie sync and a web view pool; a Swift port of the upstream project) into an iOS app that may also use CYLTabBarController, CollectionViewClassifyMenu, CYLSearchViewController or CYLTableViewPlaceHolder. Use when adding the library through SwiftPM, writing a JSBridge module, turning the Ajax hook on, narrowing the allowed origins, migrating pages from the upstream project, or composing a browser tab, a search field, a tag list and a loading HUD around the web view.
---

# 集成 CYLWebViewController（第三方）/ Integrating CYLWebViewController (third parties)

| 中文 | English |
| --- | --- |
| 这是给**使用本库的 App 或库**的 skill：把本文件交给你的编码助手（Claude Code、Codex、Cursor 等），它会按下面的步骤集成。本库自己的开发规则在 `AGENTS.md`，与你无关。内容来自本仓库的 `Package.swift`、`Sources/`、`README.md`、`docs/FAQ.md`、`docs/Examples.md`，以及四个兄弟仓库的 `Package.swift`、源码与 README（2026-12-12 读取）。代码片段写于 Linux；2026-12-25 用 Xcode 27.2（27B52）对本库提交 `8e10dfe` 编译过第 3 节与 4.1 至 4.4 的 Swift 代码块（通用 iOS 模拟器目标，Swift 5 语言模式），只编译、没有运行；第 2 节与第 4 节的 `dependencies:` 片段只做过依赖解析，表格里的行内代码没有编译。用编码助手执行本 skill 尚未试过。集成后请自己编译一次。 | This skill is for **an app or library that uses this library**: hand this file to your coding assistant (Claude Code, Codex, Cursor and others) and it integrates by the steps below. The library's own development rules live in `AGENTS.md` and do not concern you. It is drawn from this repository's `Package.swift`, `Sources/`, `README.md`, `docs/FAQ.md` and `docs/Examples.md`, and from the `Package.swift`, sources and READMEs of the four sibling repositories (read 2026-12-12). The snippets were written on Linux; the Swift blocks of section 3 and sections 4.1 to 4.4 were compiled on 2026-12-25 with Xcode 27.2 (27B52) against commit `8e10dfe` of this library (generic iOS Simulator destination, Swift 5 language mode), built and not run; the `dependencies:` fragments of sections 2 and 4 were only resolved, and inline code in the tables was not compiled. Using this skill with a coding assistant is untested. Build once after integrating. |

## 1. 先判断 / Decide first

| 中文 | English |
| --- | --- |
| 最低 iOS 17，只支持 **Swift Package Manager**（CocoaPods 已移除）。本包的 `swift-tools-version` 是 6.1；依赖：CYLSearch、CYLTabBarController-Swift、CYLCURLNetworking（本地代理 `CYLLocalProxy`，1.101.2 起的 1.101 版本）。 | Minimum iOS 17, **Swift Package Manager** only (CocoaPods was removed). This package's `swift-tools-version` is 6.1; dependencies: CYLSearch, CYLTabBarController-Swift, CYLCURLNetworking (the local proxy `CYLLocalProxy`, 1.101 from 1.101.2). |
| 同时使用兄弟库（CYLTabBarController、CollectionViewClassifyMenu、CYLSearchViewController、CYLTableViewPlaceHolder）时，它们的 `Package.swift` 都是 tools 6.1（包 trait），所以整个 App 需要 **Xcode 16.3 / Swift 6.1 及以上**。 | With the sibling libraries (CYLTabBarController, CollectionViewClassifyMenu, CYLSearchViewController, CYLTableViewPlaceHolder) every `Package.swift` is tools 6.1 (package traits), so the whole app needs **Xcode 16.3 / Swift 6.1 or later**. |
| 核心是 Swift，Objective-C 也能调用：`@import CYLWebViewController;`，类名与 selector 保留 `CYL…` 的 Objective-C 名称（`CYLJSBridgeEngine`、`bridgeForWebView:` …）。本仓库没有编译 Objective-C 调用方。 | The core is Swift and Objective-C can call it: `@import CYLWebViewController;`; classes and selectors keep their `CYL…` Objective-C names (`CYLJSBridgeEngine`, `bridgeForWebView:` …). No Objective-C caller is compiled in this repository. |
| **私有 API**：iOS 17 改造之后不再使用 `WKBrowsingContextController`；WebView 复用池回收时调用返回列表的 `_removeAllItems`（先用 `responds(to:)` 检查，由 `WKWebView.cylAllowsPrivateWebKitAPI` 控制，默认关闭）。上架前读 [FAQ 的审核一节](https://github.com/ChenYilong/CYLWebViewController/blob/master/docs/FAQ.md#app-store-review--审核)，自行决定。 | **Private API**: `WKBrowsingContextController` is no longer used since the iOS 17 change; `_removeAllItems` on the back list when the web view pool takes a web view back (checked with `responds(to:)`, behind `WKWebView.cylAllowsPrivateWebKitAPI`, off by default). Read the [FAQ review section](https://github.com/ChenYilong/CYLWebViewController/blob/master/docs/FAQ.md#app-store-review--审核) before you ship. |

## 2. SwiftPM

| 中文 | English |
| --- | --- |
| **版本号暂不可用**：标签 `1.101.2` 按提交依赖 CYLSearchViewController 与 CYLCURLNetworking，SwiftPM 拒绝用 `from:` 引入（2026-12-17 实测）。请用 `branch: "master"`。 | **No usable version yet**: the tag `1.101.2` depends on CYLSearchViewController and CYLCURLNetworking by revision, so SwiftPM refuses `from:` (checked 2026-12-17). Use `branch: "master"`. |

```swift
// [CN] Package.swift，产品名 CYLWebViewController / [EN] Package.swift, product CYLWebViewController
dependencies: [
    // [CN] 可用的版本号发布前按分支引入 / [EN] By branch until a usable version is tagged
    .package(url: "https://github.com/ChenYilong/CYLWebViewController.git", branch: "master"),
],
targets: [
    .target(name: "YourApp", dependencies: [
        .product(name: "CYLWebViewController", package: "CYLWebViewController")
    ])
]
```

| 中文 | English |
| --- | --- |
| Xcode：File > Add Package Dependencies，填同一个地址，Dependency Rule 选 **Branch** 填 `master`（或 **Commit** 填一个提交），产品选 `CYLWebViewController`。 | Xcode: File > Add Package Dependencies, the same URL, Dependency Rule **Branch** `master` (or **Commit** with a commit), product `CYLWebViewController`. |
| **发布版本的库**不能依赖 `branch:` / `revision:` 的包（它的使用方会得到 SwiftPM 的 “depends on an unstable-version package” 错误）；本包自己仍按提交依赖 CYLSearchViewController，所以依赖本包的库同样会受影响，直到它有了版本号。App 不受此限制。 | **A library that publishes versions** cannot depend on a `branch:` / `revision:` package (its consumers get SwiftPM's "depends on an unstable-version package" error); it has to wait for a tagged release. An app is not affected. |
| 包里只有一个 JavaScript 文件被 iOS 加载：`CYLJSBridgeAJAXHook.js`（`Package.swift` 的 `resources`，通过 `Bundle.module`），App 不用复制。`CYLJSBridgeAJAXProtocolHook.js` 在 iOS 目标里被 `exclude`，只给其他平台使用（2026-12-16 在 `a8194f9` 核对）。 | Only one JavaScript file is loaded on iOS: `CYLJSBridgeAJAXHook.js` (`resources` in `Package.swift`, through `Bundle.module`); the app copies nothing. `CYLJSBridgeAJAXProtocolHook.js` is `exclude`d from the iOS target and is for the other platforms (checked 2026-12-16 at `a8194f9`). |
| 本包的 `LICENSE` 含 KK… 的版权声明（Copyright (c) 2019 Karosli，MIT），发布时保留。 | The package's `LICENSE` carries the upstream project's notice (Copyright (c) 2019 Karosli, MIT); keep it when you ship. |

## 3. 写法 / Code

```swift
import CYLWebViewController
import WebKit

// [CN] 启动时执行一次：预先缓存一个 WebView / [EN] Once at launch: cache one web view
func prepareWebViews() {
    CYLWebView.cylConfigCustomUA(withType: .append, uaString: "YourApp/1.0")
    CYLWebViewPool.sharedInstance().makeWebViewConfiguration { configuration in
        configuration.allowsInlineMediaPlayback = true   // [CN] 必须在 WebView 创建前设置 / [EN] before the web view exists
    }
    CYLWebViewPool.sharedInstance().enqueueWebView(with: CYLWebView.self)
}

class CYLAppWebViewController: UIViewController, WKNavigationDelegate {   // [CN] 不是 final：4.2 继承它 / [EN] not final: 4.2 subclasses it
    private(set) var webView: CYLWebView?
    private var engine: CYLJSBridgeEngine?   // [CN] WebView 弱引用引擎，必须用属性持有 / [EN] the web view holds it weakly: keep it

    deinit {
        if let webView { CYLWebViewPool.sharedInstance().enqueueWebView(webView) }   // [CN] 还给复用池 / [EN] back to the pool
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        guard let webView = CYLWebViewPool.sharedInstance()
            .dequeueWebView(with: CYLWebView.self, webViewHolder: self) as? CYLWebView else { return }
        webView.frame = view.bounds
        webView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        webView.navigationDelegate = self
        view.addSubview(webView)

        let engine = CYLJSBridgeEngine.bridge(for: webView)
        // [CN] 只允许自己的页面使用桥（默认 "*" 表示任何页面） / [EN] Only your own pages may use the bridge (the default "*" is any page)
        engine.allowedOriginRules = ["https://www.example.com", "https://*.example.com"]
        engine.config.enableAjaxHook = true
        engine.moduleRegister.registerModuleClass(CYLAppModule.self, withContext: self)
        engine.bridgeReadyCallback = { engine in
            engine.dispatchEvent("appReady", data: ["version": "1.0"])
        }
        self.webView = webView
        self.engine = engine
    }

    func load(_ address: String) {
        guard let url = URL(string: address) else { return }
        webView?.load(URLRequest(url: url))
    }
}

// [CN] 模块：JavaScript 用 selector `<方法名>:params:responseCallback:` 找方法，每个方法都要这个 @objc 名称
// [EN] A module: JavaScript finds a method by the selector `<method>:params:responseCallback:`; every method needs that @objc name
@objc(CYLAppModule)
final class CYLAppModule: NSObject, CYLJSBridgeModule {
    private weak var owner: UIViewController?
    static func moduleName() -> String { "app" }
    static func isSingleton() -> Bool { true }

    @objc(initWithEngine:context:)
    init(engine: CYLJSBridgeEngine, context: Any?) {
        owner = context as? UIViewController
        super.init()
    }

    @objc(title:params:responseCallback:)
    func title(_ engine: CYLJSBridgeEngine, params: [String: Any]?, responseCallback: (([String: Any]?) -> Void)?) {
        responseCallback?(["title": owner?.navigationItem.title ?? ""])
    }
}
```

```javascript
// [CN] 页面侧 / [EN] The page
// res.error: the module or method was not found / res.error：未找到模块或方法
window.CYLJSBridge.call('app', 'title', {}, function (res) { console.log(res.error || res.title); });
var res = window.CYLJSBridge.syncCall('app', 'title', {});   // [CN] 做不到时返回 null / [EN] null when it cannot be done
```

| 中文 | English |
| --- | --- |
| `allowedOriginRules`：`"https://host"`、`"https://host:8443"`、`"https://*.host"`（子域）、`"file://"`（某协议的所有 URL）、`"*"`（全部，默认）。规则之外的 frame 发来的消息被丢弃，同步调用得到 null。App 显示别人的页面时**一定要收窄**。IPv6 带方括号的规则目前匹配不到（见 PR 3 的评审）。 | `allowedOriginRules`: `"https://host"`, `"https://host:8443"`, `"https://*.host"` (subdomains), `"file://"` (every URL of a scheme), `"*"` (all, the default). Messages from a frame outside the rules are dropped and sync calls get null. An app that shows other people's pages **must narrow it**. A bracketed IPv6 rule does not match yet (see the review of PR 3). |
| Ajax hook 只有一种模式：请求由原生发出（`XMLHttpRequest`、`fetch`；`sendBeacon` 与表单由 WebKit 自己发送），遵循浏览器的源规则（见 docs/AjaxHook.md）。网页的 HTTPDNS 用 `CYLWebHostMapping.setHostMappings`（iOS 17 官方 `proxyConfigurations`）；离线包用 `CYLOfflinePackage`（`cyl-offline://` scheme）。 | There is one Ajax hook mode: the request is sent natively (`XMLHttpRequest`, `fetch`; `sendBeacon` and forms are sent by WebKit itself) and follows the browser's origin rules (docs/AjaxHook.md). HTTPDNS for pages: `CYLWebHostMapping.setHostMappings` (the official iOS 17 `proxyConfigurations`); offline packages: `CYLOfflinePackage` (the `cyl-offline://` scheme). |
| 请在该域名的第一个页面加载之前调用 `CYLWebHostMapping.setHostMappings`。此前直连加载过的域名，可能经 WebKit 仍打开着的连接继续访问而不使用映射（iOS 26.5 模拟器实测：3 次中 3 次，代理没有收到该域名的 CONNECT）。iOS 17.5（模拟器）上 WebKit 让 `https://` 走代理，明文 `http://` 不走，因此映射的 `http://` 域名在该系统上不生效（`wss://` 未测）；该系统上本库被 hook 的请求发往此类域名同样以 -1003 结束（改用 libcurl 或 Cronet 引擎）；iOS 26.5 上 `http://` 也生效；其他 17.x 与 18.x 版本未测。 | Call `CYLWebHostMapping.setHostMappings` before the first page of that host loads. A host that was loaded directly before can go on without the mapping, over a connection WebKit already has open (measured on the iOS 26.5 simulator: 3 of 3 runs, the proxy got no CONNECT for the host). On iOS 17.5 (simulator) WebKit sends `https://` through the proxy and plain `http://` not, so a mapped `http://` host is not mapped there (`wss://` is not measured); the library's hooked requests to such a host end with -1003 there too (use the libcurl or Cronet engine for them); on iOS 26.5 `http://` works too; other 17.x and 18.x versions are not measured. |
| 从上游项目迁移：类前缀 `KK` → `CYL`，分类方法 `kk_` → `cyl_`，页面 `window.KK…` → `window.CYLJSBridge`、事件 `KK…Ready` → `CYLJSBridgeReady`。旧名 `window.KK…` 与 `KK…Ready` **已删除，不再有别名**，为 KK… 写的页面必须改用 `CYLJSBridge` 与 `CYLJSBridgeReady`。对照表见 [CYLWebViewController-Port.md](https://github.com/ChenYilong/CYLWebViewController/blob/master/docs/CYLWebViewController-Port.md)。 | Migrating from KK…: class prefix `KK` → `CYL`, category methods `kk_` → `cyl_`, page `window.KK…` → `window.CYLJSBridge`, event `KK…Ready` → `CYLJSBridgeReady`. The old `window.KK…` and `KK…Ready` **were removed; there is no alias**, so pages written for KK… must switch to `CYLJSBridge` and `CYLJSBridgeReady`. Name map: [CYLWebViewController-Port.md](https://github.com/ChenYilong/CYLWebViewController/blob/master/docs/CYLWebViewController-Port.md). |

## 4. 与兄弟库一起用 / Using it with the sibling projects

| 中文 | English |
| --- | --- |
| 兄弟库（包括 CYLSearchViewController）都通过 **`-Swift` 镜像**接入（只含源码，比主仓库小得多）。**CYLSearchViewController 的镜像也要与本库写同一个 `revision:`**（2027-01-03 起，见 docs 任务 39）：本库的核心按提交依赖它，App 必须写同一个地址和同一个 `revision:`（以本库 `Package.swift` 为准）。写主仓库会与名为 CYLSearchViewController 的项目文件夹冲突（两者的 identity 都是 `cylsearchviewcontroller`）；主仓库与镜像并用会因两个同名目标而解析失败；写另一个提交会因两个不同的 revision 要求而解析失败。各兄弟库共用 `https://github.com/ChenYilong/CYLTabBarController-Swift.git`，版本要求各不相同（CollectionViewClassifyMenu 与 CYLSearchViewController 的源码仓库写 `from: "1.100.2"`，CYLTableViewPlaceHolder 的源码仓库写 `from: "1.100.6"`，而它的 `-Swift` 镜像当前写 `from: "1.100.1"`），SwiftPM 会选一个满足全部要求的版本。CYLSearchViewController 依赖 `CYLTableViewPlaceHolder-Swift`，所以 App 同时用占位图时也写这个镜像地址。下面的依赖块在 2026-12-25 用 Xcode 27.2 对 `master`（`7cd939b`）解析通过（当时 CYLSearch 仍为主仓库；现在它那一行应与本库 `Package.swift` 一致，尚未再次解析）。其他版本号是 2026-12-12 用 `git ls-remote --tags` 核对过的已有 tag（TabBar 镜像最新 `1.101.2`，分类菜单镜像 `1.0.5`，占位图镜像 `2.0.3`）。**不要同时引用主仓库和镜像**（两份同名包）。 | The siblings, CYLSearchViewController included, come in through their **`-Swift` mirrors** (sources only, far smaller than the main repositories). **CYLSearchViewController's mirror is also written with this library's `revision:`** (from 2027-01-03, Task 39): the core of this library depends on it by commit, so the app has to write the same URL and the same `revision:` (take it from this library's `Package.swift`). The main repository's URL clashes with a project folder named CYLSearchViewController (both identities are `cylsearchviewcontroller`); using the main repository and its mirror together fails to resolve (two targets with one name); another commit fails to resolve (two different revision requirements). The siblings share `https://github.com/ChenYilong/CYLTabBarController-Swift.git`; their requirements differ (the source repositories of CollectionViewClassifyMenu and CYLSearchViewController write `from: "1.100.2"`, CYLTableViewPlaceHolder's writes `from: "1.100.6"` while its `-Swift` mirror currently writes `from: "1.100.1"`), and SwiftPM picks one version that satisfies all of them. CYLSearchViewController depends on `CYLTableViewPlaceHolder-Swift`, so an app that also uses placeholders writes that mirror URL too. The block below resolved against `master` (`7cd939b`) with Xcode 27.2 on 2026-12-25, when CYLSearch was still the main repository; its CYLSearch line should now match this library's `Package.swift` (not resolved again). The other versions are existing tags checked with `git ls-remote --tags` on 2026-12-12 (tab bar mirror newest `1.101.2`, classify menu mirror `1.0.5`, placeholder mirror `2.0.3`). **Never reference both a main repository and its mirror** (two same-named packages). |

```swift
dependencies: [
    .package(url: "https://github.com/ChenYilong/CYLWebViewController.git", branch: "master"),
    .package(url: "https://github.com/ChenYilong/CYLTabBarController-Swift.git", from: "1.100.6"),
    .package(url: "https://github.com/ChenYilong/CollectionViewClassifyMenu-Swift.git", from: "1.0.5"),
    .package(url: "https://github.com/ChenYilong/CYLSearchViewController-Swift.git", revision: "5375d4627d0ee9f121f4c69a69c77b172e40f908"),
    .package(url: "https://github.com/ChenYilong/CYLTableViewPlaceHolder-Swift.git", from: "2.0.0"),
],
```

| 中文 | English |
| --- | --- |
| 本仓库示例的统一设计（[docs/Examples.md](https://github.com/ChenYilong/CYLWebViewController/blob/master/docs/Examples.md)）：CYLTabBarController 作根，Browser 页导航栏里是 CYLSearchBarView，Demos 页是 CollectionViewClassifyMenu 标签列表，加号按钮打开自检页。下面的片段按这个设计组合；iOS 示例 `CYLWebViewControllerDemo/` 已在仓库中（CI 的 Demo 任务会编译它，但不会运行它）；可复制的集成代码是它的 `WebViewController.swift` 与 `DemoModules.swift`。 | This repository's example design ([docs/Examples.md](https://github.com/ChenYilong/CYLWebViewController/blob/master/docs/Examples.md)): CYLTabBarController as the root, a CYLSearchBarView in the Browser page's navigation bar, a CollectionViewClassifyMenu tag list on the Demos page, a self-check page behind the plus button. The snippets below compose that design; the iOS example `CYLWebViewControllerDemo/` is in the repository (the CI Demo job builds it but never launches it); the integration code to copy is its `WebViewController.swift` and `DemoModules.swift`. |
| 现状（2026-12-16 在 `a8194f9` 核对）：核心**已经直接依赖 CYLSearchViewController**（`Package.swift` 的目标依赖），并带有现成的浏览器页 `CYLWebBrowserViewController`（`Browser/`）。下面 4.2 与 4.4 的片段仍然是自己接线的写法，不依赖该类；该类的使用方法本 skill 尚未验证。 | State (checked 2026-12-16 at `a8194f9`): the core **already depends on CYLSearchViewController** directly (a target dependency in `Package.swift`) and ships a ready-made browser page, `CYLWebBrowserViewController` (`Browser/`). The snippets in 4.2 and 4.4 below still wire things by hand and do not use that class; how to use the class is not verified in this skill yet. |
| **Swift 6 语言模式**（2026-12-25，Xcode 27.2）：片段需要三处补充：4.2 写 `@preconcurrency CYLSearchBarViewDelegate`；4.3 写 `@preconcurrency CYLMenuDataSource, @preconcurrency CYLMenuDelegate`。README 里设置 `CYLJSBridgeConfig` 静态属性的代码要写 `@preconcurrency import CYLWebViewController`。加上后可以编译，仍有关于主线程隔离的警告。Swift 5 模式下不需要这些。 | **Swift 6 language mode** (2026-12-25, Xcode 27.2): the snippets need three additions: `@preconcurrency CYLSearchBarViewDelegate` in 4.2, and `@preconcurrency CYLMenuDataSource, @preconcurrency CYLMenuDelegate` in 4.3. The README code that sets the static properties of `CYLJSBridgeConfig` needs `@preconcurrency import CYLWebViewController`. With these it compiles, and warnings about main actor isolation remain. Swift 5 mode needs none of this. |

### 4.1 CYLTabBarController：浏览器作为一个 Tab / A browser tab

```swift
import UIKit
import CYLTabBarController

// [CN] 先注册页面，再在主线程从配置文件创建 / [EN] Register pages first, then build from the file on the main thread
CYLTabBarPageRegistry.shared.register({ _, _ in
    UINavigationController(rootViewController: CYLAppBrowserViewController())
}, forPageIdentifier: "browser")
CYLTabBarPageRegistry.shared.register({ _, _ in
    UINavigationController(rootViewController: CYLAppDemosViewController())
}, forPageIdentifier: "demos")

do {
    window.rootViewController = try CYLTabBarController.tabBarController(withConfigurationFile: "cyl_tabbar_configuration.json")
} catch {
    print("tab bar configuration: \(error)")   // [CN] 缺页面 ID 的 Tab 会被跳过 / [EN] a tab whose page ID is missing is skipped
}
```

| 中文 | English |
| --- | --- |
| 配置文件可直接参考本仓库的 [`Example-Shared/Configurations/cyl_tabbar_configuration.json`](https://github.com/ChenYilong/CYLWebViewController/blob/master/Example-Shared/Configurations/cyl_tabbar_configuration.json)（四个 Tab + 加号按钮，加号按钮的 `CYLTabBarItemPageIdentifier` 生成它的子控制器）。把 WebView 页放进 `UINavigationController`，搜索栏才能嵌入导航栏。 | Start from this repository's [`Example-Shared/Configurations/cyl_tabbar_configuration.json`](https://github.com/ChenYilong/CYLWebViewController/blob/master/Example-Shared/Configurations/cyl_tabbar_configuration.json) (four tabs and a plus button, whose `CYLTabBarItemPageIdentifier` creates its child controller). Put the web view page in a `UINavigationController` so the search bar can sit in the navigation bar. |
| Tab 角标（例如未读的页面事件数）用 CYLTabBarController 自带的角标，事件来自 `engine.dispatchEvent` 或你的模块方法。 | A tab badge (unread page events, for example) uses CYLTabBarController's own badge, fed from `engine.dispatchEvent` or your module methods. |

### 4.2 CYLSearchViewController：地址栏 / The address field

```swift
import UIKit
import WebKit
import CYLSearchViewController

final class CYLAppBrowserViewController: CYLAppWebViewController, CYLSearchBarViewDelegate {
    private let addressBar = CYLSearchBarView()

    override func viewDidLoad() {
        super.viewDidLoad()
        addressBar.applyNavigationFieldStyle()          // [CN] 先套导航栏样式 / [EN] the navigation preset first
        addressBar.placeholder = "https://"
        addressBar.delegate = self
        addressBar.embedInNavigationBar(of: self)
    }

    // [CN] 键盘的搜索键或默认搜索按钮：加载地址 / [EN] The Search key or the default search button: load the address
    func searchBarViewSearchButtonClicked(_ searchBarView: CYLSearchBarView) {
        load(searchBarView.text ?? "")
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        addressBar.text = webView.url?.absoluteString   // [CN] 地址栏显示当前页面 / [EN] the field shows the current page
    }
}
```

| 中文 | English |
| --- | --- |
| 不要用 `UISearchBar` / `UISearchController` 做地址栏，兄弟库的规则是所有搜索框都用 `CYLSearchBarView`，并保留它默认的搜索按钮。 | Do not use `UISearchBar` / `UISearchController` for the address field: the siblings' rule is that every search field is a `CYLSearchBarView` that keeps its default search button. |
| `CYLAppWebViewController` 已是 `WKNavigationDelegate`；若父类也实现了 `webView(_:didFinish:)`（例如 4.4 的 HUD），子类这里要写 `override` 并调用 `super`（2026-12-25 编译过这种写法，未运行）。 | `CYLAppWebViewController` is already the `WKNavigationDelegate`; if the base class also implements `webView(_:didFinish:)` (the HUD of 4.4, for example), the subclass writes `override` and calls `super` here (this form was compiled on 2026-12-25, not run). |

### 4.3 CollectionViewClassifyMenu：页面目录标签 / A tag list of pages

```swift
import UIKit
import CollectionViewClassifyMenu

final class CYLAppDemosViewController: UIViewController, CYLMenuDataSource, CYLMenuDelegate {
    // [CN] 分区标题 + (标签, 地址) / [EN] Section titles and (tag, address) pairs
    private let sections: [(String, [(String, String)])] = [
        ("Bridge", [("Async call", "https://www.example.com/#call"), ("Sync call", "https://www.example.com/#sync")]),
        ("Ajax", [("XHR POST", "https://www.example.com/#xhr"), ("Form", "https://www.example.com/#form")]),
    ]
    private let tagList = CYLTagListView()

    override func viewDidLoad() {
        super.viewDidLoad()
        tagList.frame = view.bounds
        tagList.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        tagList.menuDataSource = self   // [CN] 弱引用：控制器持有数据 / [EN] weak: the controller keeps the data
        tagList.menuDelegate = self
        view.addSubview(tagList)
        tagList.reloadMenuData()
    }

    func numberOfSectionsInMenu() -> Int { sections.count }
    func menuNumberOfItems(inSection section: Int) -> Int { sections[section].1.count }
    func menuTitle(forSection section: Int) -> String { sections[section].0 }
    func menuTitleForItem(at indexPath: IndexPath) -> String { sections[indexPath.section].1[indexPath.item].0 }

    func menu(_ menu: Any, didSelectItemAt indexPath: IndexPath) {
        let page = CYLAppWebViewController()
        navigationController?.pushViewController(page, animated: true)
        page.loadViewIfNeeded()
        page.load(sections[indexPath.section].1[indexPath.item].1)
    }
}
```

| 中文 | English |
| --- | --- |
| 本仓库的目录数据在 [`Example-Shared/catalog/cyl_webview_catalog.json`](https://github.com/ChenYilong/CYLWebViewController/blob/master/Example-Shared/catalog/cyl_webview_catalog.json)，可以改为从文件读取。外观（Liquid Glass、折叠行数、长按副标题）见 CollectionViewClassifyMenu 的 README。 | This repository's catalog is [`Example-Shared/catalog/cyl_webview_catalog.json`](https://github.com/ChenYilong/CYLWebViewController/blob/master/Example-Shared/catalog/cyl_webview_catalog.json); you can read it from the file instead. The look (Liquid Glass, rows before folding, the long-press subtitle) is in CollectionViewClassifyMenu's README. |

### 4.4 CYLTableViewPlaceHolder：下拉刷新与加载提示 / Pull to refresh and the loading HUD

```swift
import CYLTableViewPlaceHolder

// [CN] 在 CYLAppWebViewController.viewDidLoad 里 WebView 加入视图之后 / [EN] In CYLAppWebViewController.viewDidLoad after the web view is added
webView.scrollView.cylHeader = CYLRefreshNormalHeader { [weak webView] in webView?.reload() }

// [CN] WKNavigationDelegate / [EN] WKNavigationDelegate
func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
    CYLPlaceholderHUD.show(status: nil)
}
func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
    CYLPlaceholderHUD.dismiss()
    webView.scrollView.cylHeader?.endRefreshing()
}
func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
    CYLPlaceholderHUD.showError(status: error.localizedDescription)
    webView.scrollView.cylHeader?.endRefreshing()
}
```

| 中文 | English |
| --- | --- |
| 下拉刷新挂在 `webView.scrollView` 上，与 CYLTableViewPlaceHolder 示例 `CYLRefreshWKWebViewController` 相同。**`cylPlaceholderViewBlock` 只用于 `UITableView` / `UICollectionView` 的空列表**，不要用在 WebView 上；页面加载失败时用 HUD 的错误提示，或自己把一个 `CYLPlaceholderView` 加在 WebView 上面（未验证）。 | The refresh header sits on `webView.scrollView`, as in CYLTableViewPlaceHolder's example `CYLRefreshWKWebViewController`. **`cylPlaceholderViewBlock` is for empty `UITableView` / `UICollectionView` lists only**; do not use it on a web view. For a failed load use the HUD's error, or add a `CYLPlaceholderView` over the web view yourself (unverified). |
| `CYLRefreshNormalHeader { … }` 是 `CYLRefreshHeader.init(refreshingBlock:)` 的尾随闭包写法，`endRefreshing()` 是 `CYLRefreshComponent` 的公开方法（都已在 CYLTableViewPlaceHolder 源码中核对）。4.2 与 4.4 都实现了 `webView(_:didFinish:)`：放在同一个类里合并成一个方法；若放在父类里，子类要写 `override` 并调用 `super`。 | `CYLRefreshNormalHeader { … }` is the trailing-closure form of `CYLRefreshHeader.init(refreshingBlock:)`, and `endRefreshing()` is a public method of `CYLRefreshComponent` (both checked in CYLTableViewPlaceHolder's sources). Sections 4.2 and 4.4 both implement `webView(_:didFinish:)`: merge them into one method in one class; if the base class has it, the subclass writes `override` and calls `super`. |

### 4.5 其他平台 / Other platforms

| 中文 | English |
| --- | --- |
| Android（Kotlin，`Example-Android/cylwebview`）、HarmonyOS、Flutter、React Native、微信小程序有同一套页面 API（`window.CYLJSBridge`）：见 [docs/CrossPlatform.md](https://github.com/ChenYilong/CYLWebViewController/blob/master/docs/CrossPlatform.md)（这些代码都已在 `master` 上；Flutter 与 React Native 目前只支持 Android，见第 6 节）。 | Android (Kotlin, `Example-Android/cylwebview`), HarmonyOS, Flutter, React Native and the WeChat Mini Program share the same page API (`window.CYLJSBridge`): see [docs/CrossPlatform.md](https://github.com/ChenYilong/CYLWebViewController/blob/master/docs/CrossPlatform.md) (all of this code is on `master`; Flutter and React Native work on Android only, see section 6). |

## 5. 检查清单 / Checklist

| 中文 | English |
| --- | --- |
| 1. 在 Mac 上用 Xcode 16.3 以上编译（本 skill 的片段只用 Xcode 27.2 编译过）；依赖图里每个兄弟库只有一份。 | 1. Build on a Mac with Xcode 16.3 or later (the snippets here were compiled with Xcode 27.2 only); the package graph has one copy of each sibling. |
| 2. 页面里 `window.CYLJSBridge` 存在，`CYLJSBridgeReady` 事件触发，`bridgeReadyCallback` 被调用。 | 2. `window.CYLJSBridge` exists on the page, the `CYLJSBridgeReady` event fires, and `bridgeReadyCallback` runs. |
| 3. `call` 收到回调；`syncCall` 一个不存在的方法返回 null。 | 3. `call` gets its callback; `syncCall` of a method that does not exist returns null. |
| 4. 不在 `allowedOriginRules` 里的页面（或 iframe）调用不到模块（控制台有 `CYLJSBridge Warning`）。 | 4. A page (or iframe) outside `allowedOriginRules` cannot reach a module (the console shows `CYLJSBridge Warning`). |
| 5. 开启 `enableAjaxHook` 后，带 body 的 XHR / fetch / sendBeacon 在你的服务器里收到完整 body（表单由 WebKit 自己发送，body 同样完整）。 | 5. With `enableAjaxHook` on, XHR / fetch / sendBeacon bodies arrive whole at your server (forms are sent by WebKit itself and arrive whole too). |
| 6. 离开页面后 WebView 回到复用池（`deinit` 里 `enqueueWebView`），下次打开不显示上个页面。**注意：**默认（`WKWebView.cylAllowsPrivateWebKitAPI = false`）下，展示过页面的 WebView 不会被再次发放，复用池只保留提前创建的 WebView（第 6 节）。 | 6. Leaving the page returns the web view to the pool (`enqueueWebView` in `deinit`), and the next page does not show the previous one. **Note:** with the default `WKWebView.cylAllowsPrivateWebKitAPI = false` a web view that has shown a page is not handed out again; the pool only keeps web views made ahead (section 6). |
| 7. 上架前决定私有 API（第 1 节）。 | 7. Decide on the private API before shipping (section 1). |
| 8. 出问题先查 [docs/Issues.md](https://github.com/ChenYilong/CYLWebViewController/blob/master/docs/Issues.md) 和 [docs/FAQ.md](https://github.com/ChenYilong/CYLWebViewController/blob/master/docs/FAQ.md)，再提 issue。 | 8. When something fails, read [docs/Issues.md](https://github.com/ChenYilong/CYLWebViewController/blob/master/docs/Issues.md) and [docs/FAQ.md](https://github.com/ChenYilong/CYLWebViewController/blob/master/docs/FAQ.md) first, then open an issue. |

## 6. 已核对的事实 / Verified facts (2026-12-16, commit `a8194f9`, read from the code; nothing was run)

| 中文 | English |
| --- | --- |
| 默认值：`enableAjaxHook` 默认关闭（`CYLJSBridgeConfig.swift`）；`allowedOriginRules` 默认 `["*"]`（`CYLJSBridgeEngine.swift:62`）。 | Defaults: `enableAjaxHook` is off (`CYLJSBridgeConfig.swift`); `allowedOriginRules` is `["*"]` (`CYLJSBridgeEngine.swift:62`). |
| `CYLJSBridgeEngine.bridge(for:)` 对同一个 WebView 再次调用返回同一个引擎。WebView 回到复用池时 `cylEngine = nil` 并删除全部 user script（`componentViewWillEnterPool`），所以**每次从池里取出后都要再调用一次 `bridge(for:)`**。 | A second `CYLJSBridgeEngine.bridge(for:)` on the same web view returns the same engine. When a web view enters the pool, `cylEngine` becomes nil and all user scripts are removed (`componentViewWillEnterPool`), so **call `bridge(for:)` again after every dequeue**. |
| 复用池：`WKWebView.cylAllowsPrivateWebKitAPI` 默认 false；为 false 时展示过页面的 WebView 不再被发放（`cylCanBeReused`），`cylConfigCustomUA` 改用 JavaScript 读取 user agent。要真正复用已展示过页面的 WebView，需要自己决定打开私有 API（第 1 节）。 | Pool: `WKWebView.cylAllowsPrivateWebKitAPI` is false by default; while false a web view that has shown a page is not handed out again (`cylCanBeReused`), and `cylConfigCustomUA` reads the user agent with JavaScript. To really reuse a web view that has shown a page you decide to allow the private API (section 1). |
| 被 hook 的请求按顺序选用：`CYLJSBridgeConfig.ajaxDelegateManager`，然后 `ajaxTransport`（Cronet，仅 Swift），最后库内共享的 URLSession（`CYLJSBridgeXMLHttpRequest.swift` 的 `start`）。 | A hooked request uses the first of these that is set: `CYLJSBridgeConfig.ajaxDelegateManager`, then `ajaxTransport` (Cronet, Swift only), then the library's shared URLSession (`start` in `CYLJSBridgeXMLHttpRequest.swift`). |
| 用普通 `WKWebView`（不是 `CYLWebView`）时，把 JS 的 prompt 转给 `webView.cylHandleSyncCall(withPrompt:defaultText:initiatedBy:completionHandler:)`，才有同步调用（`WKWebView+CYLJSBridgeEngine.swift:83`）；每次主框架导航调用 `engine.config.applyPageRules(forPageURL:)`，并在 `webView(_:didCommit:)` 中调用 `engine.config.pageCommitted(forPageURL:)`。 | With a plain `WKWebView` (not `CYLWebView`), forward the JS prompt to `webView.cylHandleSyncCall(withPrompt:defaultText:initiatedBy:completionHandler:)` to get sync calls (`WKWebView+CYLJSBridgeEngine.swift:83`); call `engine.config.applyPageRules(forPageURL:)` on every main-frame navigation, and `engine.config.pageCommitted(forPageURL:)` from `webView(_:didCommit:)`. |
| 其他入口：`CYLWebHostMapping.setHostMappings`（网页 HTTPDNS）、`CYLOfflinePackage`（`WKURLSchemeHandler`）、可选产品 `CYLWebViewControllerCronet`（带入约 20 MB 的 Cronet 二进制）。 | Other entry points: `CYLWebHostMapping.setHostMappings` (HTTPDNS for pages), `CYLOfflinePackage` (a `WKURLSchemeHandler`), and the optional product `CYLWebViewControllerCronet` (adds about 20 MB of Cronet binary). |
| Flutter 与 React Native 目前**只支持 Android**：Flutter 的 iOS 插件类什么都不注册，React Native 的 `CYLWebView` 在 iOS 上抛错（读自代码，未运行）。两者都通过相对路径编译 `Example-Android/cylwebview`，没有发布到包仓库。 | Flutter and React Native work on **Android only** today: the Flutter iOS plugin class registers nothing, and the React Native `CYLWebView` throws on iOS (read from the code, not run). Both compile `Example-Android/cylwebview` by relative path and are not published to a package registry. |
