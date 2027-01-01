// swift-tools-version: 6.1

import Foundation
import PackageDescription

// [EN] The package and product are named as the podspec: React Native's autolinking asks for that name. [CN] 包与产品名同 podspec：React Native 自动链接按该名称查找。
// [EN] React Native's SwiftPM autolinking references this package through `build/generated/autolinking/libs/<name>`, and relative
//      paths are resolved from there. The library core is taken from the same checkout: the package must be installed as a link
//      into the repository (`npm install <path>`), not as a copy from the npm registry.
// [CN] React Native 的 SwiftPM 自动链接经 `build/generated/autolinking/libs/<name>` 引用本包，相对路径从那里解析。库核心取自同一份检出：
//      本包必须以链接方式安装到仓库（`npm install <路径>`），不能是从 npm 仓库安装的副本。
let root = URL(fileURLWithPath: Context.packageDirectory).resolvingSymlinksInPath().appendingPathComponent("../../..").standardized.path

// [EN] `build/` of the app, from the folder the autolinker references this package in. [CN] 从自动链接器引用本包的目录看 App 的 `build/`。
let build = "../../../.."

let react: [Target.Dependency] = ["ReactHeaders", "ReactNativeHeaders", "ReactNativeDependenciesHeaders"]
    .map { .product(name: $0, package: "ReactNative") } + [.product(name: "ReactAppHeaders", package: "React-GeneratedCode")]

let package = Package(
    name: "Cylwebview",
    platforms: [.iOS(.v17)],
    products: [
        .library(name: "Cylwebview", targets: ["CYLWebViewReactNativeComponent", "CYLWebViewReactNative"])
    ],
    dependencies: [
        .package(name: "ReactNative", path: "\(build)/xcframeworks"),
        .package(name: "React-GeneratedCode", path: "\(build)/generated/ios"),
        .package(name: "CYLWebViewController", path: root),
    ],
    targets: [
        // [EN] The only Objective-C: React Native's view class must be Objective-C++. It forwards to Swift. [CN] 仅有的 Objective-C：React Native 的视图类必须是 Objective-C++。它只做转发。
        .target(
            name: "CYLWebViewReactNativeComponent",
            dependencies: react,
            path: "Objc",
            publicHeadersPath: "include",
            // [EN] The same DEBUG / NDEBUG as the prebuilt React: its C++ layout depends on it. [CN] 与预编译 React 相同的 DEBUG / NDEBUG：其 C++ 内存布局依赖它。
            cxxSettings: [.define("DEBUG", .when(configuration: .debug)), .define("NDEBUG", .when(configuration: .release))]
        ),
        .target(
            name: "CYLWebViewReactNative",
            dependencies: react + [
                "CYLWebViewReactNativeComponent",
                .product(name: "CYLWebViewController", package: "CYLWebViewController"),
                .product(name: "CYLLocalServerKit", package: "CYLWebViewController"),
            ],
            path: "Swift"
        ),
    ],
    swiftLanguageModes: [.v5],
    cxxLanguageStandard: .cxx20
)
