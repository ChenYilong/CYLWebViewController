// swift-tools-version:5.9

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
    targets: [
        .target(
            name: "CYLWebViewController",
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
    ]
)
