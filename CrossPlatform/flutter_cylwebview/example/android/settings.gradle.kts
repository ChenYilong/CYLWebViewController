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
