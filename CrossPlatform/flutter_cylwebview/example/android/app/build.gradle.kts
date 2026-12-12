plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

val cylRepository = file("$projectDir/../../../../..")

android {
    namespace = "com.cyl.webview.flutter_cylwebview_example"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    // [EN] The demo page is shared by every platform (as in Example-Android/app): file:///android_asset/web/index.html.
    // [CN] 演示页面由各平台共用（与 Example-Android/app 相同）：file:///android_asset/web/index.html。
    sourceSets {
        getByName("main") {
            assets.srcDir("$cylRepository/Example-Shared")
        }
    }

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "com.cyl.webview.flutter_cylwebview_example"
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    buildTypes {
        release {
            // Signing with the debug keys for now, so `flutter run --release` works.
            signingConfig = signingConfigs.getByName("debug")
        }
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

flutter {
    source = "../.."
}
