// [EN] CYLWebViewController for Android: the library (cylwebview) and its demo (app). The layout follows CYLTabBarController's Example-Android.
// [CN] CYLWebViewController 的 Android 版：库（cylwebview）与演示（app）。目录结构与 CYLTabBarController 的 Example-Android 一致。
pluginManagement {
    repositories {
        google()
        maven("https://maven-central.storage-download.googleapis.com/maven2")
        mavenCentral()
        gradlePluginPortal()
    }
}
dependencyResolutionManagement {
    repositoriesMode.set(RepositoriesMode.FAIL_ON_PROJECT_REPOS)
    repositories {
        google()
        maven("https://maven-central.storage-download.googleapis.com/maven2")
        mavenCentral()
    }
}
rootProject.name = "CYLWebViewControllerAndroid"
include(":cylwebview", ":app")
