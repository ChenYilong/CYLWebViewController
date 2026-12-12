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
        window.makeKeyAndVisible()
        self.window = window
        return true
    }
}
