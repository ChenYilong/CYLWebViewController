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
    ]

    /// [EN] A browser page stack with `url` in its first page. [CN] 第一个页面加载 `url` 的浏览器页面栈。
    static func browser(_ style: CYLWebNavigationStyle?, url: String) -> CYLWebBrowserViewController {
        // [EN] No style: the default, back and forward on the tab bar. [CN] 不指定样式：默认，后退、前进在 TabBar 上。
        let browser = style.map(CYLWebBrowserViewController.init(navigationStyle:)) ?? CYLWebBrowserViewController()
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

        // [EN] The offline-package protocol sees every request the web view hands to URLProtocol.
        //      With the Ajax hook in `.ajaxHook` mode nobody registers the schemes, so the demo does it here.
        // [CN] 离线包协议可以看到 WebView 交给 URLProtocol 的每个请求。
        //      Ajax hook 处于 `.ajaxHook` 模式时没有人注册 scheme，因此示例在这里注册。
        if CYLJSBridgeEngine.ajaxHookMode == .ajaxHook {
            URLProtocol.cylRegisterScheme("http")
            URLProtocol.cylRegisterScheme("https")
        }
        URLProtocol.registerClass(HtmlURLProtocol.self)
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
