group = "com.cyl.webview.flutter_cylwebview"
version = "0.1.0"

buildscript {
    val kotlinVersion = "2.4.0"
    repositories {
        google()
        mavenCentral()
    }

    dependencies {
        classpath("com.android.tools.build:gradle:9.1.1")
        classpath("org.jetbrains.kotlin:kotlin-gradle-plugin:$kotlinVersion")
    }
}

allprojects {
    repositories {
        google()
        mavenCentral()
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
    implementation("androidx.appcompat:appcompat:1.7.0")
}
