group = "com.cyl.webview.flutter_cylwebview"
version = "1.101.2"

// [EN] No buildscript: the plugin uses the app's Android Gradle plugin. A pinned AGP classpath here loads a second AGP next
//      to the app's, which fails in a composite build (CYLSearchViewController's flutter_cylsearch, android/build.gradle.kts);
//      the app includes CYLSearchViewController's Android build (example/android/settings.gradle.kts).
// [CN] 不写 buildscript：插件使用 App 的 Android Gradle 插件。在这里固定 AGP classpath 会在 App 的 AGP 之外再加载一个，
//      在 composite build 中会失败（见 CYLSearchViewController 的 flutter_cylsearch，android/build.gradle.kts）；
//      App 引入了 CYLSearchViewController 的 Android 构建（example/android/settings.gradle.kts）。
allprojects {
    repositories {
        google()
        mavenCentral()
    }
}

// [EN] CYLDeallocBlockExecutor, a dependency of the libraries under CYLSearchViewController, is only on JitPack.
//      rootProject.allprojects: the app project resolves the runtime classpath (as in flutter_cylsearch).
// [CN] CYLDeallocBlockExecutor 是 CYLSearchViewController 之下各库的依赖，只发布在 JitPack。
//      使用 rootProject.allprojects：运行时 classpath 由 App 工程解析（与 flutter_cylsearch 相同）。
rootProject.allprojects {
    repositories {
        maven("https://jitpack.io") { content { includeGroupByRegex("com\\.github\\.ChenYilong(\\..+)?") } }
        // [EN] CYLLocalProxy (CYLCURLNetworking) for the core's opt-in `CYLWebViewHttpDns`: a static Maven repository, pinned by commit. Only that module is asked from it.
        // [CN] 核心可选启用的 `CYLWebViewHttpDns` 所用的 CYLLocalProxy（CYLCURLNetworking）：静态 Maven 仓库，按提交固定。只有该模块向它请求。
        maven("https://raw.githubusercontent.com/ChenYilong/CYLCURLNetworking/dc46c8d1532a8065394e45f496620eb0998ece30/Binaries/android/maven") { content { includeModule("io.github.chenyilong", "cyl-curl-networking-local-proxy") } }
    }
}

plugins {
    id("com.android.library")
}

// [EN] The plugin compiles the sources of the Android library of this repository (Example-Android/cylwebview), as
//      CYLTabBarController's Flutter plugin does with its library, so a change there shows up in the Flutter example
//      without publishing. The library is not published to Maven yet, so outside the repository the build stops here;
//      `-PcylAndroidRoot=<path of Example-Android>` points at a checkout elsewhere.
//      TODO: depend on the published library once it is on Maven Central.
// [CN] 插件直接编译本仓库 Android 库（Example-Android/cylwebview）的源码，与 CYLTabBarController 的 Flutter 插件做法相同，
//      库的改动无需发布即可在 Flutter 示例中生效。该库尚未发布到 Maven，所以在仓库之外构建会在此处停止；
//      可用 `-PcylAndroidRoot=<Example-Android 的路径>` 指向其他位置的检出。TODO：库发布到 Maven Central 后改为依赖已发布的库。
val cylAndroidRoot = file(findProperty("cylAndroidRoot") ?: "$projectDir/../../../Example-Android")
val cylWebViewMain = File(cylAndroidRoot, "cylwebview/src/main")
require(File(cylWebViewMain, "kotlin").exists()) {
    "cyl_web_view_controller: the Android library sources were not found at $cylWebViewMain. " +
        "The library is not published yet: use the plugin from the CYLWebViewController repository or set -PcylAndroidRoot."
}

android {
    // [EN] The library sources use com.cyl.webview.R. [CN] 库源码使用 com.cyl.webview.R。
    namespace = "com.cyl.webview"

    compileSdk = 36

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    sourceSets {
        getByName("main") {
            java.srcDirs("src/main/kotlin", "$cylWebViewMain/kotlin")
            res.srcDirs("$cylWebViewMain/res")
            // [EN] The bridge script (cylwebview/CYLJSBridge.js, written by scripts/sync-bridge-js.js). [CN] 桥接脚本（由 scripts/sync-bridge-js.js 生成）。
            assets.srcDirs("$cylWebViewMain/assets")
        }
    }

    defaultConfig {
        minSdk = 24
        // [EN] The plugin compiles the core's sources, so it hands the core's R8 rules to the app. [CN] 插件编译核心源码，因此把核心的 R8 规则交给 App。
        consumerProguardFiles("$cylAndroidRoot/cylwebview/consumer-rules.pro")
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

dependencies {
    // [EN] As in Example-Android/cylwebview (versions of Example-Android/gradle/libs.versions.toml). [CN] 与 Example-Android/cylwebview 相同。
    api("androidx.webkit:webkit:1.12.1")
    // [EN] The core's one dependency on the CYL libraries (docs/instructions/lifecycle.md, rule 6; examples.md, rule 13), as in
    //      Example-Android/cylwebview: CYLSearchViewController, and through it CYLTableViewPlaceHolder and CYLDeallocBlockExecutor.
    //      The app's settings file builds it from the pinned commit and replaces this coordinate (example/android/settings.gradle.kts
    //      applies Example-Android/cyl-search.settings.gradle.kts); the version is not read.
    // [CN] 核心对 CYL 各库唯一的依赖（docs/instructions/lifecycle.md 规则 6；examples.md 规则 13），与 Example-Android/cylwebview 相同：
    //      CYLSearchViewController，并经由它得到 CYLTableViewPlaceHolder 与 CYLDeallocBlockExecutor。App 的 settings 文件按固定提交
    //      从源码构建并替换该坐标（example/android/settings.gradle.kts 应用 Example-Android/cyl-search.settings.gradle.kts）；版本号不会被读取。
    api("io.github.chenyilong:cyl-search-view-controller:pinned")
    // [EN] Also needed by the core's sources compiled here: its `CYLWebBrowser` uses `CYLTabBar` and `CYLTabBarItem` (as in
    //      Example-Android/cylwebview, which declares the same coordinate). The app's settings substitute it with the pinned
    //      `:cyltabbar` project (Example-Android/cyl-search.settings.gradle.kts); the version is not read.
    // [CN] 这里直接编译的核心源码同样需要它：核心的 `CYLWebBrowser` 使用 `CYLTabBar` 与 `CYLTabBarItem`（与 Example-Android/cylwebview
    //      声明的坐标相同）。App 的 settings 会把它替换为固定提交的 `:cyltabbar` 工程（Example-Android/cyl-search.settings.gradle.kts）；版本号不会被读取。
    api("io.github.chenyilong:cyl-tab-bar-controller:pinned")
    implementation("androidx.appcompat:appcompat:1.7.0")
    // [EN] CYLLocalProxy (CYLCURLNetworking) for the core's opt-in `CYLWebViewHttpDns`: a static Maven repository, pinned by commit.
    // [CN] 核心可选启用的 `CYLWebViewHttpDns` 所用的 CYLLocalProxy（CYLCURLNetworking）：静态 Maven 仓库，按提交固定。
    implementation("io.github.chenyilong:cyl-curl-networking-local-proxy:1.101.2")
    // [EN] For the core's `CYLLocalServer`, compiled here: versions of Example-Android/gradle/libs.versions.toml. [CN] 这里一并编译的核心 `CYLLocalServer` 所需，版本同 libs.versions.toml。
    implementation("io.ktor:ktor-server-cio:3.3.5")
    implementation("org.slf4j:slf4j-nop:2.0.17")
    implementation("org.jetbrains.kotlinx:kotlinx-coroutines-core:1.10.2")
    testImplementation("junit:junit:4.13.2")
}
