plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

val cylRepository = file("$projectDir/../../../../..")

// [EN] The tab images the shared tab bar configuration names (tab_browser, …, tab_selfcheck). The tab bar looks a name up
//      as a drawable of the app, so the PNGs of Example-Shared/images (README.md there) are copied into a generated
//      resource folder before every build: name.png, name@2x.png and name@3x.png become drawable-mdpi, drawable-xhdpi and
//      drawable-xxhdpi. No copy is kept in the repository, and the shared configuration needs no `flutter-asset:` prefix.
// [CN] 共用 TabBar 配置引用的 Tab 图片（tab_browser……tab_selfcheck）。TabBar 按名称查找 App 的 drawable，因此每次构建之前把
//      Example-Shared/images（见该目录的 README.md）的 PNG 复制到生成的资源目录：name.png、name@2x.png、name@3x.png 分别放入
//      drawable-mdpi、drawable-xhdpi、drawable-xxhdpi。仓库中不保留副本，共用配置也无需 `flutter-asset:` 前缀。
val cylSharedTabImagesDirectory = layout.buildDirectory.dir("generated/cylSharedTabImages/res").get().asFile
val cylCopySharedTabImages = tasks.register<Sync>("cylCopySharedTabImages") {
    val images = "$cylRepository/Example-Shared/images"
    from(images) { include("tab_*.png"); exclude("*@*.png"); into("drawable-mdpi") }
    from(images) { include("tab_*@2x.png"); rename { it.replace("@2x", "") }; into("drawable-xhdpi") }
    from(images) { include("tab_*@3x.png"); rename { it.replace("@3x", "") }; into("drawable-xxhdpi") }
    into(cylSharedTabImagesDirectory)
}
tasks.named("preBuild") { dependsOn(cylCopySharedTabImages) }

android {
    namespace = "com.cyl.webview.flutter_cylwebview_example"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    // [EN] The demo page is shared by every platform (as in Example-Android/app): file:///android_asset/web/index.html.
    // [CN] 演示页面由各平台共用（与 Example-Android/app 相同）：file:///android_asset/web/index.html。
    sourceSets {
        getByName("main") {
            assets.srcDir("$cylRepository/Example-Shared")
            res.srcDir(cylSharedTabImagesDirectory)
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
