// swift-tools-version:6.1

import PackageDescription

// [EN] CYLWebViewController: a WKWebView JSBridge with Ajax / Fetch / form body hooks, Cookie sync and a web view pool.
//      A Swift port of KKJSBridge 1.3.9 (karosLi, MIT); see LICENSE.
// [CN] CYLWebViewController：WKWebView JSBridge，带 Ajax / Fetch / 表单 body hook、Cookie 同步与 WebView 复用池。
//      由 KKJSBridge 1.3.9（karosLi，MIT）移植为 Swift；见 LICENSE。
let package = Package(
    name: "CYLWebViewController",
    platforms: [
        .iOS(.v15),
    ],
    products: [
        .library(name: "CYLWebViewController", targets: ["CYLWebViewController"]),
    ],
    dependencies: [
        // [EN] The flat tab bar of the browser (`traits: []`: no Lottie) and the address field. CYLSearch is pinned by commit:
        //      `9a29cc80` of its pull request 64 (unmerged; the address bar moves into the navigation bar by default), after
        //      the merge commit `09d276dc` of its pull request 63. Move to the merge commit of pull request 64 once it merges;
        //      a versioned release of this package needs a CYLSearch tag.
        // [CN] 浏览器的扁平 TabBar（`traits: []`：不带 Lottie）与地址栏。CYLSearch 按提交固定：其 pull request 64 的 `9a29cc80`
        //      （尚未合并；地址栏默认移入导航栏），此前为 pull request 63 的合并提交 `09d276dc`。pull request 64 合并后改用其合并
        //      提交；本包发布带版本号的版本前需要 CYLSearch 打 tag。
        .package(url: "https://github.com/ChenYilong/CYLTabBarController-Swift.git", from: "1.101.2", traits: []),
        .package(url: "https://github.com/ChenYilong/CYLSearchViewController.git", revision: "9a29cc802e23cfc433770e999f7cedb335cedee3"),
    ],
    targets: [
        .target(
            name: "CYLWebViewController",
            dependencies: [
                .product(name: "CYLTabBarController", package: "CYLTabBarController-Swift"),
                .product(name: "CYLSearchViewController", package: "CYLSearchViewController"),
            ],
            path: "Sources/CYLWebViewController",
            // [EN] The two JavaScript files built from `TS/src` (`npm run build` in `TS/`); loaded through `Bundle.module`.
            // [CN] 由 `TS/src` 构建的两个 JavaScript 文件（在 `TS/` 中运行 `npm run build`）；通过 `Bundle.module` 加载。
            resources: [.copy("Resources/CYLJSBridgeAJAXHook.js"), .copy("Resources/CYLJSBridgeAJAXProtocolHook.js")]
        ),
        .testTarget(
            name: "CYLWebViewControllerTests",
            dependencies: ["CYLWebViewController"],
            path: "Tests/CYLWebViewControllerTests"
        ),
        // [EN] One Objective-C test: an Objective-C caller of the Swift package (class names and selectors unchanged).
        // [CN] 一个 Objective-C 测试：以 Objective-C 调用该 Swift Package（类名与 selector 保持不变）。
        .testTarget(
            name: "CYLWebViewControllerObjCTests",
            dependencies: ["CYLWebViewController"],
            path: "Tests/CYLWebViewControllerObjCTests"
        ),
    ],
    // [EN] Tools 6.1 is needed for `traits`; the sources stay in Swift 5 mode. [CN] `traits` 需要 6.1；源码仍用 Swift 5 语言模式。
    swiftLanguageModes: [.v5]
)
