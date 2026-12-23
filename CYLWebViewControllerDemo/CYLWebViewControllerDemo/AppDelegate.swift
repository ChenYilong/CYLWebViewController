//
//  AppDelegate.swift
//  CYLWebViewControllerDemo
//
//  [EN] The app delegate only warms a web view up and names the scene delegate. The window is made in `SceneDelegate` (UIScene
//       lifecycle): since the iOS 27 runtime an app without it does not start (`Application failed to launch: UIScene`).
//  [CN] 应用代理只负责预热一个 WebView 并指定场景代理；窗口在 `SceneDelegate` 中创建（UIScene 生命周期）：iOS 27 运行时起，
//       没有它的 App 无法启动（`Application failed to launch: UIScene`）。
//

import UIKit

@main
final class AppDelegate: UIResponder, UIApplicationDelegate {
    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        // [EN] Warm one web view up before the first page opens. [CN] 在打开第一个页面前预热一个 WebView。
        WebViewController.prepareWebView()
        return true
    }

    func application(_ application: UIApplication, configurationForConnecting connectingSceneSession: UISceneSession, options: UIScene.ConnectionOptions) -> UISceneConfiguration {
        let configuration = UISceneConfiguration(name: "Default Configuration", sessionRole: connectingSceneSession.role)
        configuration.delegateClass = SceneDelegate.self
        return configuration
    }
}
