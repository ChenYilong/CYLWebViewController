// swift-tools-version:6.1

import PackageDescription

// [EN] CYLWebViewController: a WKWebView JSBridge with Ajax / Fetch / form body hooks, Cookie sync and a web view pool.
//      Includes MIT licensed code; see LICENSE.
// [CN] CYLWebViewController：WKWebView JSBridge，带 Ajax / Fetch / 表单 body hook、Cookie 同步与 WebView 复用池。
//      包含 MIT 协议代码；见 LICENSE。
let package = Package(
    name: "CYLWebViewController",
    platforms: [
        .iOS(.v17),
    ],
    products: [
        .library(name: "CYLWebViewController", targets: ["CYLWebViewController"]),
        // [EN] Optional: Cronet (our CYLCURLNetworking) as the network stack of the requests the JavaScript bridge takes
        //      over (adds the Cronet binary, about 20 MB). [CN] 可选：把 Cronet（我们的 CYLCURLNetworking）作为 JavaScript 桥所接管
        //      请求的网络栈（会带入约 20 MB 的 Cronet 二进制）。
        .library(name: "CYLWebViewControllerCronet", targets: ["CYLWebViewControllerCronet"]),
        // [EN] Optional: `CYLNetworkEngine` (libcurl by default) as the network stack of those requests (adds the libcurl
        //      binary). [CN] 可选：把 `CYLNetworkEngine`（默认 libcurl）作为这些请求的网络栈（会带入 libcurl 二进制）。
        .library(name: "CYLWebViewControllerNetworkEngine", targets: ["CYLWebViewControllerNetworkEngine"]),
        // [EN] Optional and separate: a small HTTP server on the phone for test pages (docs/Local-Server.md). The library
        //      target does not depend on it; only the demo app and its tests do. [CN] 可选且独立：手机端的小型 HTTP 服务，
        //      用于测试页面（docs/Local-Server.md）。库 target 不依赖它；只有演示应用与其测试使用。
        .library(name: "CYLLocalServerKit", targets: ["CYLLocalServerKit"]),
    ],
    dependencies: [
        // [EN] The flat tab bar of the browser (`traits: []`: no Lottie) and the address field. CYLSearch from 0.1.5: the
        //      address bar is in the navigation bar by default since then.
        // [CN] 浏览器的扁平 TabBar（`traits: []`：不带 Lottie）与地址栏。CYLSearch 从 0.1.5 起：地址栏默认位于导航栏。
        .package(url: "https://github.com/ChenYilong/CYLTabBarController-Swift.git", from: "1.101.2", traits: []),
        // [EN] TODO: by version again once CYLSearch tags 0.1.6 (its pull requests 67, 68 and 69 are merged: 0f06d696).
        // [CN] TODO：CYLSearch 发布 0.1.6（其 PR 67、68、69 已合并：0f06d696）后改回按版本号。
        .package(url: "https://github.com/ChenYilong/CYLSearchViewController.git", revision: "0f06d696620c00bd4c2dc302531fe1dfe9a06d25"),
        // [EN] Owner, 2026-12-15 (amends lifecycle rule 6): our own network library, only its `CYLLocalProxy` product
        //      (HTTPDNS for the WebView; no Cronet binary). Was by version: 0.3.0.
        // [CN] 所有者 2026-12-15（修订 lifecycle 规则 6）：我们自己的网络库，仅用其 `CYLLocalProxy` 产品（WebView 的 HTTPDNS，
        //      不含 Cronet 二进制）。原为按版本号：0.3.0。
        //      Now by revision: 0.3.0 has no libcurl engine (`CYLNetworkEngine`, `CYLCurl`), which is on its `master`.
        // [CN] 现改为按 revision：0.3.0 不含 libcurl 引擎（`CYLNetworkEngine`、`CYLCurl`），它在其 `master`。
        // [EN] TODO: by version again (`.upToNextMinor(from:)`) once CYLCURLNetworking tags a version after 4135ac9; a package
        //      pinned by revision cannot be used with `from:` by an app (see CYLSearch above, docs/Merge-Followups.md).
        // [CN] TODO：CYLCURLNetworking 在 4135ac9 之后发布版本号后改回按版本号；按 revision 依赖的包无法被 App 用 `from:` 引用
        //      （见上方 CYLSearch、docs/Merge-Followups.md）。
        .package(url: "https://github.com/ChenYilong/CYLCURLNetworking.git", revision: "4135ac90ac1588adfa9f76ff8c928808e69ba032"),
    ],
    targets: [
        .target(
            name: "CYLWebViewController",
            dependencies: [
                .product(name: "CYLLocalProxy", package: "CYLCURLNetworking"),
                .product(name: "CYLTabBarController", package: "CYLTabBarController-Swift"),
                .product(name: "CYLSearchViewController", package: "CYLSearchViewController"),
            ],
            path: "Sources/CYLWebViewController",
            // [EN] The two JavaScript files built from `TS/src` (`npm run build` in `TS/`); loaded through `Bundle.module`.
            // [CN] 由 `TS/src` 构建的两个 JavaScript 文件（在 `TS/` 中运行 `npm run build`）；通过 `Bundle.module` 加载。
            // [EN] `CYLJSBridgeAJAXProtocolHook.js` is the bridge script of the other platforms (scripts/sync-bridge-js.js);
            //      iOS loads `CYLJSBridgeAJAXHook.js` only. [CN] `CYLJSBridgeAJAXProtocolHook.js` 是其他平台的桥接脚本
            //      （scripts/sync-bridge-js.js）；iOS 只加载 `CYLJSBridgeAJAXHook.js`。
            exclude: ["Resources/CYLJSBridgeAJAXProtocolHook.js"],
            resources: [.copy("Resources/CYLJSBridgeAJAXHook.js")]
        ),
        .target(
            name: "CYLWebViewControllerCronet",
            dependencies: [
                "CYLWebViewController",
                .product(name: "CYLCronet", package: "CYLCURLNetworking"),
            ],
            path: "Sources/CYLWebViewControllerCronet"
        ),
        .target(
            name: "CYLWebViewControllerNetworkEngine",
            dependencies: [
                "CYLWebViewController",
                .product(name: "CYLNetworkEngine", package: "CYLCURLNetworking"),
            ],
            path: "Sources/CYLWebViewControllerNetworkEngine"
        ),
        .target(
            name: "CYLLocalServerKit",
            path: "Sources/CYLLocalServerKit"
        ),
        .testTarget(
            name: "CYLLocalServerKitTests",
            dependencies: ["CYLLocalServerKit"],
            path: "Tests/CYLLocalServerKitTests"
        ),
        .testTarget(
            name: "CYLWebViewControllerTests",
            dependencies: ["CYLWebViewController", "CYLWebViewControllerCronet", "CYLWebViewControllerNetworkEngine"],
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
