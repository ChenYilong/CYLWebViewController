// [EN] CYLWebViewController for Android: the JSBridge engine of the iOS core (modules, callbacks, events, sync calls) on android.webkit.WebView.
// [CN] CYLWebViewController 的 Android 版：在 android.webkit.WebView 上实现 iOS 核心的 JSBridge 引擎（模块、回调、事件、同步调用）。
plugins {
    alias(libs.plugins.android.library)
    alias(libs.plugins.kotlin.android)
}

android {
    namespace = "com.cyl.webview"
    compileSdk = 35

    defaultConfig {
        minSdk = 23
        // [EN] Rules for the app's R8 build (Ktor, see the file). [CN] 供 App 的 R8 构建使用的规则（Ktor，见文件）。
        consumerProguardFiles("consumer-rules.pro")
        // [EN] For the tests that need a real WebView (src/androidTest). [CN] 供需要真实 WebView 的测试（src/androidTest）使用。
        testInstrumentationRunner = "androidx.test.runner.AndroidJUnitRunner"
    }

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    kotlinOptions {
        jvmTarget = "17"
    }

    // [EN] The JVM tests look names up in their own hosts file only, so a test of the system DNS does not depend on the machine.
    // [CN] JVM 测试只从自带的 hosts 文件解析主机名，使测试系统 DNS 的用例不依赖所在机器。
    testOptions {
        unitTests.all {
            it.jvmArgs("-Djdk.net.hosts.file=${file("src/test/resources/hosts").absolutePath}")
        }
    }
}

dependencies {
    api(libs.androidx.webkit)
    // [EN] The one direct dependency of the core on the CYL libraries (docs/instructions/lifecycle.md, rule 6): CYLSearchViewController.
    //      The container (CYLWebViewContainer) uses its address field; CYLTableViewPlaceHolder (HUD, error page, CYLRefresh) and
    //      CYLDeallocBlockExecutor are reached through its `api` dependencies and are not named here. settings.gradle.kts builds it
    //      from the pinned commit and replaces this coordinate; the version is not read.
    // [CN] 核心对 CYL 各库唯一的直接依赖（docs/instructions/lifecycle.md 规则 6）：CYLSearchViewController。容器（CYLWebViewContainer）
    //      使用它的地址栏；CYLTableViewPlaceHolder（HUD、错误页、CYLRefresh）与 CYLDeallocBlockExecutor 经由它的 `api` 依赖得到，
    //      这里不单独声明。settings.gradle.kts 按固定提交从源码构建并替换该坐标；版本号不会被读取。
    api("io.github.chenyilong:cyl-search-view-controller:pinned")
    // [EN] CYLTabBarController: the flat tab bar of CYLWebBrowser, used on its own (`CYLTabBar.items`). The same substitution as above.
    // [CN] CYLTabBarController：CYLWebBrowser 的扁平 TabBar，单独使用（`CYLTabBar.items`）。替换方式同上。
    api("io.github.chenyilong:cyl-tab-bar-controller:pinned")
    implementation(libs.androidx.appcompat)
    // [EN] CYLLocalProxy: the opt-in HTTPDNS proxy of `CYLWebViewHttpDns` (docs/HTTPDNS-Android.md). Nothing runs unless the app enables it.
    // [CN] CYLLocalProxy：`CYLWebViewHttpDns` 可选启用的 HTTPDNS 代理（docs/HTTPDNS-Android.md）。App 不启用就不会运行。
    implementation(libs.cyllocalproxy)
    // [EN] The Ktor server with the CIO engine (pure Kotlin, no Netty) behind CYLLocalServer (docs/Local-Server.md, owner decision 2026-12-18).
    //      `implementation`: no Ktor type is in the public API, but the library reaches the app's APK. slf4j-nop silences slf4j's
    //      "no providers" warning (Ktor logs through slf4j; Android has no binding); an app that wants Ktor's logs can exclude it.
    // [CN] CYLLocalServer 背后的 Ktor server（CIO 引擎，纯 Kotlin，不用 Netty）（docs/Local-Server.md，负责人 2026-12-18 的决定）。
    //      `implementation`：公开 API 没有 Ktor 类型，但库会进入 App 的 APK。slf4j-nop 消除 slf4j 的“找不到 provider”警告
    //      （Ktor 通过 slf4j 打日志，Android 没有绑定）；想要 Ktor 日志的 App 可以排除它。
    implementation(libs.ktor.server.cio)
    implementation(libs.slf4j.nop)
    // [EN] Named because CYLLocalServer imports kotlinx.coroutines (withTimeout, Semaphore); it no longer rides on Ktor's transitive choice.
    // [CN] 显式声明，因为 CYLLocalServer 直接导入 kotlinx.coroutines（withTimeout、Semaphore）；不再依赖 Ktor 的传递选择。
    implementation(libs.kotlinx.coroutines.core)
    testImplementation(libs.junit)
    // [EN] android.jar only has stubs of org.json; the dispatcher tests need the real classes. [CN] android.jar 中的 org.json 只是桩；分发器测试需要真实实现。
    testImplementation(libs.json)
    androidTestImplementation(libs.androidx.test.runner)
    androidTestImplementation(libs.androidx.test.junit)
}
