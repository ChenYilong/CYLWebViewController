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
    }

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    kotlinOptions {
        jvmTarget = "17"
    }
}

dependencies {
    api(libs.androidx.webkit)
    implementation(libs.androidx.appcompat)
    testImplementation(libs.junit)
    // [EN] android.jar only has stubs of org.json; the dispatcher tests need the real classes. [CN] android.jar 中的 org.json 只是桩；分发器测试需要真实实现。
    testImplementation(libs.json)
}
