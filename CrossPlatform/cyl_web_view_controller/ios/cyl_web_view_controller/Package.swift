// swift-tools-version: 5.9

import PackageDescription

// [EN] TODO: the iOS side is written by the Mac session after the iOS rename (docs/CrossPlatform.md, decision 4); then
//      this package depends on the CYLWebViewController core. Not built yet.
// [CN] TODO：iOS 侧在 iOS 重命名完成后由 Mac 会话编写（docs/CrossPlatform.md 决策 4）；届时本包依赖 CYLWebViewController 核心。尚未构建。
let package = Package(
    name: "cyl_web_view_controller",
    platforms: [
        .iOS("13.0")
    ],
    products: [
        .library(name: "cyl-web-view-controller", targets: ["cyl_web_view_controller"])
    ],
    dependencies: [
        .package(name: "FlutterFramework", path: "../FlutterFramework"),
    ],
    targets: [
        .target(
            name: "cyl_web_view_controller",
            dependencies: [
                .product(name: "FlutterFramework", package: "FlutterFramework"),
            ],
            cSettings: [
                .headerSearchPath("include/cyl_web_view_controller")
            ]
        )
    ]
)
