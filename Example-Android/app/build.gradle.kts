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
}
