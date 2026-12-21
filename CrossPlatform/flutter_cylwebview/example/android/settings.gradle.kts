pluginManagement {
    val flutterSdkPath =
        run {
            val properties = java.util.Properties()
            file("local.properties").inputStream().use { properties.load(it) }
            val flutterSdkPath = properties.getProperty("flutter.sdk")
            require(flutterSdkPath != null) { "flutter.sdk not set in local.properties" }
            flutterSdkPath
        }

    includeBuild("$flutterSdkPath/packages/flutter_tools/gradle")

    repositories {
        google()
        mavenCentral()
        gradlePluginPortal()
    }
}

plugins {
    id("dev.flutter.flutter-plugin-loader") version "1.0.0"
    // [EN] 9.2.1, as CYLSearchViewController's Android build that is included below (one AGP version per composite build); it needs Gradle 9.4.1.
    // [CN] 9.2.1，与下面引入的 CYLSearchViewController Android 构建一致（一个 composite build 只能有一个 AGP 版本）；它需要 Gradle 9.4.1。
    id("com.android.application") version "9.2.1" apply false
    id("org.jetbrains.kotlin.android") version "2.4.21" apply false
}

include(":app")

// [EN] The plugin compiles the Android core's sources, and the core depends on CYLSearchViewController (docs/instructions/examples.md,
//      rule 13): this builds it from the commits pinned in Example-Android/gradle.properties, as Example-Android does.
// [CN] 插件直接编译 Android 核心的源码，而核心依赖 CYLSearchViewController（docs/instructions/examples.md 规则 13）：
//      这里按 Example-Android/gradle.properties 中固定的提交从源码构建它，与 Example-Android 相同。
apply(from = "../../../../Example-Android/cyl-search.settings.gradle.kts")

rootProject.name = "cyl_web_view_controller_example"

// [EN] The app builds CYLTabBarController's Android sources once: as the included build's `:cyltabbar` (the file applied above substitutes
//      io.github.chenyilong:cyl-tab-bar-controller). The Flutter plugin cyl_tab_bar_controller would compile the same sources again as its
//      own module with the same namespace, and Gradle stops with "Namespace 'com.cyl.tabbar' is used in multiple modules". A
//      `cylAndroidRoot` without `cyltabbar/src/main/kotlin` makes that plugin use the published coordinate (its pub.dev mode), which
//      the included build resolves to `:cyltabbar`. Set for that project only: the cyl_web_view_controller plugin reads the same property.
// [CN] App 只构建一次 CYLTabBarController 的 Android 源码，即 included build 的 `:cyltabbar`（上面应用的文件替换
//      io.github.chenyilong:cyl-tab-bar-controller）。Flutter 插件 cyl_tab_bar_controller 会把同一份源码再作为自己的模块、用相同命名空间编译一次，
//      Gradle 报 "Namespace 'com.cyl.tabbar' is used in multiple modules"。让 `cylAndroidRoot` 指向没有 `cyltabbar/src/main/kotlin`
//      的目录，该插件就改用已发布的坐标（其 pub.dev 模式），由 included build 解析为 `:cyltabbar`。只对该工程设置：
//      cyl_web_view_controller 插件读取同名属性。
gradle.beforeProject {
    if (name == "cyl_tab_bar_controller") extra["cylAndroidRoot"] = "${rootDir}/no-local-sources"
}
