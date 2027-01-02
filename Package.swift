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
        // [EN] CYLSearch by its `-Swift` mirror (identity `cylsearchviewcontroller-swift`): the main repository's URL gives
        //      `cylsearchviewcontroller`, which clashes with a project folder of that name (Task 39 in docs/CYLWebViewController-Port.md).
        //      The revision is the mirror commit of source 36c460b4: it holds 0f06d696 and eight later commits. TODO: by version
        //      again once the mirror tags a version that contains 0f06d696 (tag 0.1.5 is seven commits behind it).
        // [CN] CYLSearch 改用它的 `-Swift` 镜像（identity 为 `cylsearchviewcontroller-swift`）：主仓库地址的 identity 为
        //      `cylsearchviewcontroller`，与名为该名称的项目文件夹冲突（见 docs/CYLWebViewController-Port.md 的任务 39）。
        //      revision 是源提交 36c460b4 的镜像提交：含 0f06d696 及之后的八个提交。TODO：镜像发布包含 0f06d696 的版本号
        //      （标签 0.1.5 落后 7 个提交）后改回按版本号。
        .package(url: "https://github.com/ChenYilong/CYLSearchViewController-Swift.git", revision: "5375d4627d0ee9f121f4c69a69c77b172e40f908"),
        // [EN] Owner, 2026-12-15 (amends lifecycle rule 6): our own network library, only its `CYLLocalProxy` product
        //      (HTTPDNS for the WebView; no Cronet binary). Was by version: 0.3.0.
        // [CN] 所有者 2026-12-15（修订 lifecycle 规则 6）：我们自己的网络库，仅用其 `CYLLocalProxy` 产品（WebView 的 HTTPDNS，
        //      不含 Cronet 二进制）。原为按版本号：0.3.0。
        //      Now by version again: 1.101.2 has the libcurl engine (`CYLNetworkEngine`, `CYLCurl`) that 0.3.0 lacked.
        // [CN] 现重新按版本号：1.101.2 含 libcurl 引擎（`CYLNetworkEngine`、`CYLCurl`），0.3.0 没有。
        .package(url: "https://github.com/ChenYilong/CYLCURLNetworking.git", .upToNextMinor(from: "1.101.2")),
    ],
    targets: [
        .target(
            name: "CYLWebViewController",
            dependencies: [
                .product(name: "CYLLocalProxy", package: "CYLCURLNetworking"),
                .product(name: "CYLTabBarController", package: "CYLTabBarController-Swift"),
                .product(name: "CYLSearchViewController", package: "CYLSearchViewController-Swift"),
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
