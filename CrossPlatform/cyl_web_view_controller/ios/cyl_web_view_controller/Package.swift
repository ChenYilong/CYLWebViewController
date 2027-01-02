// swift-tools-version: 6.1

import Foundation
import PackageDescription

// [EN] The plugin builds the CYLWebViewController core of the same checkout: Flutter reaches this package through a
//      symlink, so the link is resolved before the repository root is taken (works for a checkout and for a pub git
//      dependency, not for pub.dev: docs/CrossPlatform.md).
// [CN] 插件构建同一份检出中的 CYLWebViewController 核心：Flutter 经符号链接访问本包，因此先解析链接再取仓库根目录
//      （适用于本地检出与 pub git 依赖，不适用于 pub.dev：见 docs/CrossPlatform.md）。
let root = URL(fileURLWithPath: Context.packageDirectory).resolvingSymlinksInPath()
    .appendingPathComponent("../../../..").standardized.path

let package = Package(
    name: "cyl_web_view_controller",
    platforms: [
        .iOS(.v17),
    ],
    products: [
        .library(name: "cyl-web-view-controller", targets: ["cyl_web_view_controller"])
    ],
    dependencies: [
        .package(name: "FlutterFramework", path: "../FlutterFramework"),
        .package(name: "CYLWebViewController", path: root),
    ],
    targets: [
        .target(
            name: "cyl_web_view_controller",
            dependencies: [
                .product(name: "FlutterFramework", package: "FlutterFramework"),
                .product(name: "CYLWebViewController", package: "CYLWebViewController"),
                .product(name: "CYLLocalServerKit", package: "CYLWebViewController"),
            ]
        )
    ],
    swiftLanguageModes: [.v5]
)
