plugins {
    alias(libs.plugins.android.application)
    alias(libs.plugins.kotlin.android)
}

android {
    namespace = "com.cyl.webview.example"
    compileSdk = 35

    defaultConfig {
        applicationId = "com.cyl.webview.example"
        minSdk = 23
        targetSdk = 35
        versionCode = 1
        versionName = "1.0"
    }

    // [EN] The demo page, the tab bar configuration and the catalog are shared by every platform. [CN] 演示页面、TabBar 配置与示例目录由各平台共用。
    sourceSets["main"].assets.srcDir("../../Example-Shared")

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    kotlinOptions {
        jvmTarget = "17"
    }
}

dependencies {
    implementation(project(":cylwebview"))
    implementation(libs.androidx.appcompat)
    // [EN] The tab bar (CYLTabBarController), the address field (CYLSearchBarView) and the tag lists (CYLTagListView): built from
    //      the pinned commits by the included build of settings.gradle.kts, which replaces these coordinates; the version is not read.
    // [CN] TabBar（CYLTabBarController）、地址栏（CYLSearchBarView）与标签列表（CYLTagListView）：由 settings.gradle.kts 的
    //      included build 按固定提交构建，并替换这些坐标；版本号不会被读取。
    implementation("io.github.chenyilong:cyl-tab-bar-controller:pinned")
    implementation("io.github.chenyilong:cyl-search-view-controller:pinned")
    implementation("io.github.chenyilong:cyl-collection-view-classify-menu:pinned")
    // [EN] JVM unit tests of the Test panel logic (src/test); android.jar only has stubs of org.json. [CN] 测试面板逻辑的 JVM 单元测试（src/test）；android.jar 中的 org.json 只是桩。
    testImplementation(libs.junit)
    testImplementation(libs.json)
}
