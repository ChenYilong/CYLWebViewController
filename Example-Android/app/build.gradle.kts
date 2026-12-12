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

    // [EN] The demo page is shared by every platform. [CN] 演示页面由各平台共用。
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
    // [EN] The address field (CYLSearchBarView) and the check list (CYLTagListView): built from the pinned commits by the
    //      included build of settings.gradle.kts, which replaces these coordinates; the version is not read.
    // [CN] 地址栏（CYLSearchBarView）与检查列表（CYLTagListView）：由 settings.gradle.kts 的 included build 按固定提交构建，
    //      并替换这两个坐标；版本号不会被读取。
    implementation("io.github.chenyilong:cyl-search-view-controller:pinned")
    implementation("io.github.chenyilong:cyl-collection-view-classify-menu:pinned")
}
