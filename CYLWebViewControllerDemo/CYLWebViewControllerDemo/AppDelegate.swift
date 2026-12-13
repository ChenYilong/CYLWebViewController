//
//  AppDelegate.swift
//  CYLWebViewControllerDemo
//

import UIKit

@main
final class AppDelegate: UIResponder, UIApplicationDelegate {
    var window: UIWindow?

    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        // [EN] Warm one web view up before the first page opens. [CN] 在打开第一个页面前预热一个 WebView。
        WebViewController.prepareWebView()

        let window = UIWindow(frame: UIScreen.main.bounds)
        let navigationController = UINavigationController(rootViewController: HomeViewController())
        window.rootViewController = navigationController
        // [EN] `-CYLDemoOpenURL <url>` as a launch argument opens that page at once (used by automated checks).
        // [CN] 启动参数 `-CYLDemoOpenURL <url>` 会直接打开该页面（用于自动化检查）。
        if let url = UserDefaults.standard.string(forKey: "CYLDemoOpenURL") {
            navigationController.pushViewController(WebViewController(url: url), animated: false)
        }
        // [EN] `-CYLDemoOpenBrowser <url>` opens the browser screen with the toolbar in the same way.
        // [CN] 启动参数 `-CYLDemoOpenBrowser <url>` 以同样方式打开带工具栏的浏览器页面。
        if let url = UserDefaults.standard.string(forKey: "CYLDemoOpenBrowser") {
            let browser = CYLBrowserViewController()
            browser.url = URL(string: url)
            navigationController.pushViewController(browser, animated: false)
        }
        // [EN] `-CYLDemoOpenTabBar <url>` and `-CYLDemoOpenSearchBar <url>` open the two browser styles.
        // [CN] `-CYLDemoOpenTabBar <url>` 与 `-CYLDemoOpenSearchBar <url>` 打开两种样式的浏览器。
        if let url = UserDefaults.standard.string(forKey: "CYLDemoOpenTabBar") {
            navigationController.pushViewController(HomeViewController.browser(.tabBar, url: url), animated: false)
        }
        if let url = UserDefaults.standard.string(forKey: "CYLDemoOpenSearchBar") {
            navigationController.pushViewController(HomeViewController.browser(.searchBar, url: url), animated: false)
        }
        window.makeKeyAndVisible()
        self.window = window
        return true
    }
}
