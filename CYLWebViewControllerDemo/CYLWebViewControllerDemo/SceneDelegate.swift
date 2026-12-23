//
//  SceneDelegate.swift
//  CYLWebViewControllerDemo
//
//  [EN] Makes the window of the scene and opens what the launch arguments ask for (`-CYLDemoOpenURL`, `-CYLDemoOpenBrowser`,
//       `-CYLDemoOpenTabBar`, `-CYLDemoOpenSearchBar`, `-CYLDemoBrowserAsRoot`; `-CYLDemoOpenRow` is read by `HomeViewController`).
//  [CN] 创建场景的窗口，并按启动参数打开页面（`-CYLDemoOpenURL`、`-CYLDemoOpenBrowser`、`-CYLDemoOpenTabBar`、
//       `-CYLDemoOpenSearchBar`、`-CYLDemoBrowserAsRoot`；`-CYLDemoOpenRow` 由 `HomeViewController` 读取）。
//

import UIKit

final class SceneDelegate: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?

    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options connectionOptions: UIScene.ConnectionOptions) {
        guard let windowScene = scene as? UIWindowScene else { return }
        let window = UIWindow(windowScene: windowScene)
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
        // [EN] `-CYLDemoBrowserAsRoot YES` makes the browser the first level of the stack: no back button.
        // [CN] `-CYLDemoBrowserAsRoot YES` 让浏览器成为栈的一级页面：不显示返回按钮。
        let asRoot = UserDefaults.standard.bool(forKey: "CYLDemoBrowserAsRoot")
        func open(_ browser: UIViewController) {
            if asRoot {
                navigationController.setViewControllers([browser], animated: false)
            } else {
                navigationController.pushViewController(browser, animated: false)
            }
        }
        if let url = UserDefaults.standard.string(forKey: "CYLDemoOpenTabBar") {
            open(HomeViewController.browser(.tabBar, url: url))
        }
        if let url = UserDefaults.standard.string(forKey: "CYLDemoOpenSearchBar") {
            open(HomeViewController.browser(.searchBar, url: url))
        }
        window.makeKeyAndVisible()
        self.window = window
    }
}
