---
name: cyl-integrate-webview
description: Integrate CYLWebViewController (a WKWebView JSBridge with Ajax / Fetch / form body hooks, Cookie sync and a web view pool; a Swift port of KKJSBridge) into an iOS app that may also use CYLTabBarController, CollectionViewClassifyMenu, CYLSearchViewController or CYLTableViewPlaceHolder. Use when adding the library through SwiftPM, writing a JSBridge module, turning the Ajax hook on, narrowing the allowed origins, migrating pages from KKJSBridge, or composing a browser tab, a search field, a tag list and a loading HUD around the web view.
---

# 集成 CYLWebViewController（第三方）/ Integrating CYLWebViewController (third parties)

| 中文 | English |
| --- | --- |
| 这是给**使用本库的 App 或库**的 skill：把本文件交给你的编码助手（Claude Code、Codex、Cursor 等），它会按下面的步骤集成。本库自己的开发规则在 `AGENTS.md`，与你无关。内容来自本仓库的 `Package.swift`、`Sources/`、`README.md`、`docs/FAQ.md`、`docs/Examples.md`，以及四个兄弟仓库的 `Package.swift`、源码与 README（2026-12-12 读取）。所有代码片段写于 Linux，**没有在 Mac 上编译**，集成后请自己编译一次。 | This skill is for **an app or library that uses this library**: hand this file to your coding assistant (Claude Code, Codex, Cursor and others) and it integrates by the steps below. The library's own development rules live in `AGENTS.md` and do not concern you. It is drawn from this repository's `Package.swift`, `Sources/`, `README.md`, `docs/FAQ.md` and `docs/Examples.md`, and from the `Package.swift`, sources and READMEs of the four sibling repositories (read 2026-12-12). Every snippet was written on Linux and is **not compiled on a Mac**; build once after integrating. |

## 1. 先判断 / Decide first

| 中文 | English |
| --- | --- |
| 最低 iOS 15，只支持 **Swift Package Manager**（CocoaPods 已移除）。本包的 `swift-tools-version` 是 5.9，**没有任何外部依赖**，所以不会和其他包冲突。 | Minimum iOS 15, **Swift Package Manager** only (CocoaPods was removed). This package's `swift-tools-version` is 5.9 and it has **no dependencies at all**, so it never clashes with other packages. |
| 同时使用兄弟库（CYLTabBarController、CollectionViewClassifyMenu、CYLSearchViewController、CYLTableViewPlaceHolder）时，它们的 `Package.swift` 都是 tools 6.1（包 trait），所以整个 App 需要 **Xcode 16.3 / Swift 6.1 及以上**。 | With the sibling libraries (CYLTabBarController, CollectionViewClassifyMenu, CYLSearchViewController, CYLTableViewPlaceHolder) every `Package.swift` is tools 6.1 (package traits), so the whole app needs **Xcode 16.3 / Swift 6.1 or later**. |
| 核心是 Swift，Objective-C 也能调用：`@import CYLWebViewController;`，类名与 selector 保留 `CYL…` 的 Objective-C 名称（`CYLJSBridgeEngine`、`bridgeForWebView:` …）。本仓库没有编译 Objective-C 调用方。 | The core is Swift and Objective-C can call it: `@import CYLWebViewController;`; classes and selectors keep their `CYL…` Objective-C names (`CYLJSBridgeEngine`, `bridgeForWebView:` …). No Objective-C caller is compiled in this repository. |
| **私有 API**：`.protocolHook` 模式且开启 `enableAjaxHook` 时使用 `WKBrowsingContextController`；WebView 复用池回收时调用返回列表的 `_removeAllItems`（先用 `responds(to:)` 检查）。复用池这一处（`componentViewWillLeavePool` 与 `webView(_:didCommit:)` 里的 `cylClearBackForwardList()`）目前**没有关闭开关**。上架前读 [FAQ 的审核一节](https://github.com/ChenYilong/CYLWebViewController/blob/master/docs/FAQ.md#app-store-review--审核)，自行决定。 | **Private API**: `WKBrowsingContextController` in `.protocolHook` mode with `enableAjaxHook` on; `_removeAllItems` on the back-forward list when the web view pool recycles a web view (checked with `responds(to:)` first). The pool's use (`cylClearBackForwardList()` in `componentViewWillLeavePool` and `webView(_:didCommit:)`) has **no switch to turn it off** yet. Before shipping read [the App Store section of the FAQ](https://github.com/ChenYilong/CYLWebViewController/blob/master/docs/FAQ.md#app-store-review--审核) and decide. |

## 2. SwiftPM

| 中文 | English |
| --- | --- |
| **还没有版本号**（2026-12-12 核对：`git ls-remote --tags` 为空）。Swift 包已在 `master` 上（`56f41c8`，PR 1 与 PR 3 合并后），所以 App 跟随 `branch: "master"`；要固定不变时用 `revision:` 填一个 `master` 的提交。有了 tag 后改用 `from:`。 | **There is no version yet** (checked 2026-12-12: `git ls-remote --tags` is empty). The Swift package is on `master` (`56f41c8`, after PR 1 and PR 3 merged), so an app follows `branch: "master"`; to freeze it, use `revision:` with a commit of `master`. Use `from:` once there is a tag. |

```swift
// [CN] Package.swift，产品名 CYLWebViewController / [EN] Package.swift, product CYLWebViewController
dependencies: [
    // [CN] 还没有 tag：跟随 master / [EN] No tag yet: follow master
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
| **发布版本的库**不能依赖 `branch:` / `revision:` 的包（它的使用方会得到 SwiftPM 的 “depends on an unstable-version package” 错误），要等本库发布 tag。App 不受此限制。 | **A library that publishes versions** cannot depend on a `branch:` / `revision:` package (its consumers get SwiftPM's "depends on an unstable-version package" error); it has to wait for a tagged release. An app is not affected. |
| JavaScript 两个文件（`CYLJSBridgeAJAXHook.js`、`CYLJSBridgeAJAXProtocolHook.js`）在包自己的资源包里，库通过 `Bundle.module` 加载，App 不用复制。 | The two JavaScript files (`CYLJSBridgeAJAXHook.js`, `CYLJSBridgeAJAXProtocolHook.js`) are in the package's own resource bundle, loaded through `Bundle.module`; the app copies nothing. |
| 本包的 `LICENSE` 含 KKJSBridge 的版权声明（Copyright (c) 2019 Karosli，MIT），发布时保留。 | The package's `LICENSE` carries KKJSBridge's notice (Copyright (c) 2019 Karosli, MIT); keep it when you ship. |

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
window.CYLJSBridge.call('app', 'title', {}, function (res) { console.log(res.title); });
var res = window.CYLJSBridge.syncCall('app', 'title', {});   // [CN] 做不到时返回 null / [EN] null when it cannot be done
```

| 中文 | English |
| --- | --- |
| `allowedOriginRules`：`"https://host"`、`"https://host:8443"`、`"https://*.host"`（子域）、`"file://"`（某协议的所有 URL）、`"*"`（全部，默认）。规则之外的 frame 发来的消息被丢弃，同步调用得到 null。App 显示别人的页面时**一定要收窄**。IPv6 带方括号的规则目前匹配不到（见 PR 3 的评审）。 | `allowedOriginRules`: `"https://host"`, `"https://host:8443"`, `"https://*.host"` (subdomains), `"file://"` (every URL of a scheme), `"*"` (all, the default). Messages from a frame outside the rules are dropped and sync calls get null. An app that shows other people's pages **must narrow it**. A bracketed IPv6 rule does not match yet (see the review of PR 3). |
| Ajax hook 两种模式是一个运行时开关，在创建第一个引擎之前设置：`CYLJSBridgeEngine.ajaxHookMode = .protocolHook`（默认，保留 body 给 `NSURLProtocol`）或 `.ajaxHook`（请求由原生发出，**不做同源 / CORS 检查**，只用于完全信任的页面）。 | The two Ajax hook modes are one runtime switch; set it before the first engine is created: `CYLJSBridgeEngine.ajaxHookMode = .protocolHook` (the default, keeps the body for `NSURLProtocol`) or `.ajaxHook` (the request is sent natively, **no same-origin / CORS check**: fully trusted pages only). |
| 从 KKJSBridge 迁移：类前缀 `KK` → `CYL`，分类方法 `kk_` → `cyl_`，页面 `window.KKJSBridge` → `window.CYLJSBridge`、事件 `KKJSBridgeReady` → `CYLJSBridgeReady`。旧名 `window.KKJSBridge` 与 `KKJSBridgeReady` 按本仓库的命名规则（`docs/instructions/code.md`）**一直作为别名保留**，为 KKJSBridge 写的页面不用修改；新页面请用 `CYLJSBridge`。对照表见 [CYLWebViewController-Port.md](https://github.com/ChenYilong/CYLWebViewController/blob/master/docs/CYLWebViewController-Port.md)。 | Migrating from KKJSBridge: class prefix `KK` → `CYL`, category methods `kk_` → `cyl_`, page `window.KKJSBridge` → `window.CYLJSBridge`, event `KKJSBridgeReady` → `CYLJSBridgeReady`. The old `window.KKJSBridge` and `KKJSBridgeReady` **stay as aliases** under this repository's naming rule (`docs/instructions/code.md`), so pages written for KKJSBridge need no change; new pages use `CYLJSBridge`. Name map: [CYLWebViewController-Port.md](https://github.com/ChenYilong/CYLWebViewController/blob/master/docs/CYLWebViewController-Port.md). |

## 4. 与兄弟库一起用 / Using it with the sibling projects

| 中文 | English |
| --- | --- |
| 兄弟库都通过 **`-Swift` 镜像**接入（只含源码，比主仓库小得多）。它们共用 `https://github.com/ChenYilong/CYLTabBarController-Swift.git`；版本要求各不相同（CollectionViewClassifyMenu 与 CYLSearchViewController 的源码仓库写 `from: "1.100.2"`，CYLTableViewPlaceHolder 的源码仓库写 `from: "1.100.6"`，而它的 `-Swift` 镜像当前写 `from: "1.100.1"`），SwiftPM 会选一个满足全部要求的版本。下面的版本号是 2026-12-12 用 `git ls-remote --tags` 核对过的已有 tag（TabBar 镜像最新 `1.101.2`，分类菜单镜像 `1.0.5`，搜索镜像 `0.1.4`，占位图镜像 `2.0.3`）。**不要同时引用主仓库和镜像**（两份同名包）。CYLSearchViewController 依赖 `CYLTableViewPlaceHolder-Swift`，所以 App 同时用占位图时也写这个镜像地址。 | The siblings come in through their **`-Swift` mirrors** (sources only, far smaller than the main repositories). They share `https://github.com/ChenYilong/CYLTabBarController-Swift.git`; their requirements differ (the source repositories of CollectionViewClassifyMenu and CYLSearchViewController write `from: "1.100.2"`, CYLTableViewPlaceHolder's writes `from: "1.100.6"` while its `-Swift` mirror currently writes `from: "1.100.1"`), and SwiftPM picks one version that satisfies all of them. The versions below are existing tags checked with `git ls-remote --tags` on 2026-12-12 (tab bar mirror newest `1.101.2`, classify menu mirror `1.0.5`, search mirror `0.1.4`, placeholder mirror `2.0.3`). **Never reference both a main repository and its mirror** (two same-named packages). CYLSearchViewController depends on `CYLTableViewPlaceHolder-Swift`, so an app that also uses placeholders writes that mirror URL too. |

```swift
dependencies: [
    .package(url: "https://github.com/ChenYilong/CYLWebViewController.git", branch: "master"),
    .package(url: "https://github.com/ChenYilong/CYLTabBarController-Swift.git", from: "1.100.6"),
    .package(url: "https://github.com/ChenYilong/CollectionViewClassifyMenu-Swift.git", from: "1.0.5"),
    .package(url: "https://github.com/ChenYilong/CYLSearchViewController-Swift.git", from: "0.1.0"),
    .package(url: "https://github.com/ChenYilong/CYLTableViewPlaceHolder-Swift.git", from: "2.0.0"),
],
```

| 中文 | English |
| --- | --- |
| 本仓库示例的统一设计（[docs/Examples.md](https://github.com/ChenYilong/CYLWebViewController/blob/master/docs/Examples.md)）：CYLTabBarController 作根，Browser 页导航栏里是 CYLSearchBarView，Demos 页是 CollectionViewClassifyMenu 标签列表，加号按钮打开自检页。下面的片段按这个设计组合；iOS 示例本身还是 TODO（需要 Mac）。 | This repository's example design ([docs/Examples.md](https://github.com/ChenYilong/CYLWebViewController/blob/master/docs/Examples.md)): CYLTabBarController as the root, a CYLSearchBarView in the Browser page's navigation bar, a CollectionViewClassifyMenu tag list on the Demos page, a self-check page behind the plus button. The snippets below compose that design; the iOS example itself is still TODO (it needs a Mac). |
| 计划中的变化（本仓库的 `lifecycle` 规则，2026-12-12）：核心将**直接依赖 CYLSearch**，由 CYLSearch 统一协调地址栏（`CYLSearchBarView`）、加载进度（CYLTableViewPlaceHolder 的 HUD）、加载失败页与下拉刷新（CYLRefresh），页面与 HTML / JS 的生命周期交给 CYLDeallocBlockExecutor。**目前还没有实现**：`Package.swift` 仍然没有依赖，所以 4.2 与 4.4 需要你自己接线；那部分落地后，这两节会改为只调用 CYLSearch。 | A planned change (this repository's `lifecycle` rule, 2026-12-12): the core will **depend directly on CYLSearch**, which coordinates the address field (`CYLSearchBarView`), the loading progress (CYLTableViewPlaceHolder's HUD), the failed-load page and pull to refresh (CYLRefresh), with the page and HTML / JavaScript lifecycle managed by CYLDeallocBlockExecutor. **Not implemented yet**: `Package.swift` still has no dependency, so you wire 4.2 and 4.4 yourself; once that lands, those two sections become calls into CYLSearch. |

### 4.1 CYLTabBarController：浏览器作为一个 Tab / A browser tab

```swift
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
| `CYLAppWebViewController` 已是 `WKNavigationDelegate`；若父类也实现了 `webView(_:didFinish:)`（例如 4.4 的 HUD），子类这里要写 `override` 并调用 `super`（未编译验证）。 | `CYLAppWebViewController` is already the `WKNavigationDelegate`; if the base class also implements `webView(_:didFinish:)` (the HUD of 4.4, for example), the subclass writes `override` and calls `super` here (not compiled). |

### 4.3 CollectionViewClassifyMenu：页面目录标签 / A tag list of pages

```swift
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
| Android（Kotlin，`Example-Android/cylwebview`）、HarmonyOS、Flutter、React Native、微信小程序有同一套页面 API（`window.CYLJSBridge`）：见 [docs/CrossPlatform.md](https://github.com/ChenYilong/CYLWebViewController/blob/master/docs/CrossPlatform.md)（与 Android、跨平台代码一样，还在未合并的 PR 分支上）。 | Android (Kotlin, `Example-Android/cylwebview`), HarmonyOS, Flutter, React Native and the WeChat Mini Program share the same page API (`window.CYLJSBridge`): see [docs/CrossPlatform.md](https://github.com/ChenYilong/CYLWebViewController/blob/master/docs/CrossPlatform.md) (like the Android and cross-platform code, on a pull request branch that is not merged yet). |

## 5. 检查清单 / Checklist

| 中文 | English |
| --- | --- |
| 1. 在 Mac 上用 Xcode 16.3 以上编译（本 skill 的片段**未编译**）；依赖图里每个兄弟库只有一份。 | 1. Build on a Mac with Xcode 16.3 or later (the snippets here are **not compiled**); the package graph has one copy of each sibling. |
| 2. 页面里 `window.CYLJSBridge` 存在，`CYLJSBridgeReady` 事件触发，`bridgeReadyCallback` 被调用。 | 2. `window.CYLJSBridge` exists on the page, the `CYLJSBridgeReady` event fires, and `bridgeReadyCallback` runs. |
| 3. `call` 收到回调；`syncCall` 一个不存在的方法返回 null。 | 3. `call` gets its callback; `syncCall` of a method that does not exist returns null. |
| 4. 不在 `allowedOriginRules` 里的页面（或 iframe）调用不到模块（控制台有 `CYLJSBridge Warning`）。 | 4. A page (or iframe) outside `allowedOriginRules` cannot reach a module (the console shows `CYLJSBridge Warning`). |
| 5. 开启 `enableAjaxHook` 后，带 body 的 XHR / fetch / 表单 POST 在你的 `NSURLProtocol` 或服务器里收到完整 body。 | 5. With `enableAjaxHook` on, XHR / fetch / form POST bodies arrive whole at your `NSURLProtocol` or server. |
| 6. 离开页面后 WebView 回到复用池（`deinit` 里 `enqueueWebView`），下次打开不显示上个页面。 | 6. Leaving the page returns the web view to the pool (`enqueueWebView` in `deinit`), and the next page does not show the previous one. |
| 7. 上架前决定私有 API（第 1 节）。 | 7. Decide on the private API before shipping (section 1). |
| 8. 出问题先查 [docs/Issues.md](https://github.com/ChenYilong/CYLWebViewController/blob/master/docs/Issues.md) 和 [docs/FAQ.md](https://github.com/ChenYilong/CYLWebViewController/blob/master/docs/FAQ.md)，再提 issue。 | 8. When something fails, read [docs/Issues.md](https://github.com/ChenYilong/CYLWebViewController/blob/master/docs/Issues.md) and [docs/FAQ.md](https://github.com/ChenYilong/CYLWebViewController/blob/master/docs/FAQ.md) first, then open an issue. |
