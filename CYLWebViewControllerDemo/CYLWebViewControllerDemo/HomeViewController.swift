//
//  HomeViewController.swift
//  CYLWebViewControllerDemo
//
//  [EN] The list of demo pages. [CN] 示例页面列表。
//

import CYLWebViewController
import UIKit

final class HomeViewController: UITableViewController {
    private struct Row {
        let title: String
        let detail: String
        let open: (UINavigationController) -> Void
    }

    /// [EN] How to run the local pages:
    ///      1. `cd CYLWebViewControllerDemo/Software/Server`
    ///      2. `node server.js`
    ///      3. run this app on the simulator of the same Mac.
    /// [CN] 运行本地页面的步骤：
    ///      1. `cd CYLWebViewControllerDemo/Software/Server`
    ///      2. `node server.js`
    ///      3. 在同一台 Mac 的模拟器上运行本 App。
    private let rows: [Row] = [
        Row(title: "JSBridge + Ajax hook", detail: "http://127.0.0.1:50000/index (node server.js)") { navigation in
            navigation.pushViewController(WebViewController(url: "http://127.0.0.1:50000/index"), animated: true)
        },
        Row(title: "iOS 17 checks: body, redirect, cookie", detail: "served by the app itself, no network; tap Run all") { navigation in
            navigation.pushViewController(DemoChecksViewController(url: DemoChecks.checksURL()), animated: true)
        },
        Row(title: "iOS 17 checks through the HTTPDNS proxy", detail: "same page, host cyl-check.invalid mapped to 127.0.0.1") { navigation in
            DemoChecks.mappedChecksURL { url in
                navigation.pushViewController(DemoChecksViewController(url: url), animated: true)
            }
        },
        Row(title: "Local server: test pages (CYLLocalServer)", detail: "app-hosted http://127.0.0.1:<port>/web/local/index.html; the Test panel has the same pages as cases") { navigation in
            HomeViewController.openLocalServer(from: navigation, mapping: [:])
        },
        Row(title: "Local server with host mapping", detail: "same page, api.cyl.test mapped to 127.0.0.1 (iOS 17 proxy): scenario G; the row above is H") { navigation in
            HomeViewController.openLocalServer(from: navigation, mapping: ["api.cyl.test": "127.0.0.1"])
        },
        Row(title: "Offline package", detail: "cyl-offline://shop.example.com/ (CYLOfflinePackage)") { navigation in
            navigation.pushViewController(WebViewController(url: "cyl-offline://shop.example.com/"), animated: true)
        },
        Row(title: "Third-party page", detail: "https://www.baidu.com") { navigation in
            navigation.pushViewController(WebViewController(url: "https://www.baidu.com"), animated: true)
        },
        Row(title: "Browser with toolbar", detail: "CYLBrowserViewController (the 2015 example)") { navigation in
            let browser = CYLBrowserViewController()
            browser.url = URL(string: "https://github.com/ChenYilong")
            navigation.pushViewController(browser, animated: true)
        },
        Row(title: "Browser with tab bar", detail: "CYLWebBrowserViewController(), the default") { navigation in
            navigation.pushViewController(HomeViewController.browser(nil, url: "https://github.com/ChenYilong"), animated: true)
        },
        Row(title: "Browser with search bar buttons", detail: "CYLWebBrowserViewController, .searchBar") { navigation in
            navigation.pushViewController(HomeViewController.browser(.searchBar, url: "https://github.com/ChenYilong"), animated: true)
        },
        // [EN] Keep new rows at the end: `-CYLDemoOpenRow N` counts rows. [CN] 新条目加在末尾：`-CYLDemoOpenRow N` 按行号计数。
        Row(title: "Web self-check page (shared)", detail: "Example-Shared/web/index.html, the page every platform runs; served by the app") { navigation in
            HomeViewController.openLocalServer(from: navigation, mapping: [:], path: "/web/index.html") { DemoReportViewController(url: $0) }
        },
    ]

    /// [EN] Starts the app's `CYLLocalServer` (lazily; it waits until the server listens) and opens `path` (the local test index by default); with a non-empty
    ///      `mapping` the host mapping is set first. The port is read after the start: it is never fixed.
    /// [CN] 启动 App 自己的 `CYLLocalServer`（惰性启动；会等到服务开始监听）并打开 `path` 页面（默认为本地测试首页）；`mapping` 非空时先设置主机映射。
    ///      端口在启动后读取：从不固定。
    static func openLocalServer(from navigation: UINavigationController, mapping: [String: String], path: String = "/web/local/index.html",
                                page: @escaping (String) -> UIViewController = { WebViewController(url: $0) }) {
        do {
            try CYLExampleLocalServer.shared.start()
        } catch {
            let alert = UIAlertController(title: "CYLLocalServer", message: "\(error)", preferredStyle: .alert)
            alert.addAction(UIAlertAction(title: "OK", style: .default))
            navigation.present(alert, animated: true)
            return
        }
        let url = CYLExampleLocalServer.shared.origin + CYLExampleLocalServer.shared.resolve(path + "?token={token}")
        func push() { navigation.pushViewController(page(url), animated: true) }
        if mapping.isEmpty {
            push()
        } else {
            Task { @MainActor in
                await CYLExampleTester.stopRun()
                // [EN] The demo's own delegate sends on a session without the proxy: a mapped name would end with -1003. [CN] 演示应用自己的 delegate 用不经代理的 session 发送：映射的域名会以 -1003 结束。
                CYLJSBridgeConfig.ajaxDelegateManager = nil
                CYLExampleTester.mapping = mapping
                CYLWebHostMapping.setHostMappings(mapping) { _ in push() }
            }
        }
    }

    /// [EN] A browser page stack with `url` in its first page. [CN] 第一个页面加载 `url` 的浏览器页面栈。
    static func browser(_ style: CYLWebNavigationStyle?, url: String) -> CYLWebBrowserViewController {
        // [EN] No style: the default, back and forward on the tab bar. [CN] 不指定样式：默认，后退、前进在 TabBar 上。
        let browser = style.map(CYLWebBrowserViewController.init(navigationStyle:)) ?? CYLWebBrowserViewController()
        // [EN] The Test button at the top right; before the first page, which it may configure. [CN] 右上角的 Test 按钮；须在第一个页面之前，页面可能由它配置。
        CYLExampleTester.install(in: browser)
        if let url = URL(string: url) {
            browser.openPage(url)
        }
        // [EN] After the page: a view loaded first would add a blank page. [CN] 放在打开页面之后：先加载视图会多出一个空白页。
        foldSuggestions(of: browser)
        // [EN] After the sample suggestions: they are not history. [CN] 放在预置备选之后：预置项不算搜索记录。
        browser.useDemoHistory()
        return browser
    }

    /// [EN] Folds the address field's suggestions to one row, with CollectionViewClassifyMenu's tail chevron as its
    ///      last tag, and fills an empty history so that there is something to unfold.
    /// [CN] 地址栏备选标签默认只显示一行，末尾是 CollectionViewClassifyMenu 的尾部箭头；历史为空时预置几条，便于展开。
    private static func foldSuggestions(of browser: CYLWebBrowserViewController) {
        // [EN] The suggestion cache is named when the view loads. [CN] 备选缓存在视图加载时命名。
        browser.loadViewIfNeeded()
        browser.suggestionView.suggestionsFoldedRowCount = 1
        guard let history = browser.suggestionView.suggestionCache, history.cachedQueries().isEmpty else { return }
        ["wikipedia.org", "apple.com", "swift.org", "github.com", "baidu.com", "x.com"].forEach { history.addQuery($0) }
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "CYLWebViewController"
        tableView.register(UITableViewCell.self, forCellReuseIdentifier: "cell")
    }

    private var openedRowFromLaunchArgument = false

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        // [EN] `-CYLDemoOpenRow N` opens row N once at launch (for scripted runs and screenshots).
        // [CN] `-CYLDemoOpenRow N` 在启动时打开第 N 行（用于脚本运行与截图）。
        guard !openedRowFromLaunchArgument, UserDefaults.standard.object(forKey: "CYLDemoOpenRow") != nil,
              let navigationController else { return }
        openedRowFromLaunchArgument = true
        let index = UserDefaults.standard.integer(forKey: "CYLDemoOpenRow")
        if rows.indices.contains(index) { rows[index].open(navigationController) }
    }

    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        rows.count
    }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "cell", for: indexPath)
        var content = cell.defaultContentConfiguration()
        content.text = rows[indexPath.row].title
        content.secondaryText = rows[indexPath.row].detail
        cell.contentConfiguration = content
        cell.accessoryType = .disclosureIndicator
        return cell
    }

    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        if let navigationController {
            rows[indexPath.row].open(navigationController)
        }
    }
}
