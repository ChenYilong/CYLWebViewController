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
        // [EN] CYLDeallocBlockExecutor, a dependency of CYLTabBarController's modules (which the address field's library uses), is only on JitPack.
        // [CN] CYLDeallocBlockExecutor 是 CYLTabBarController 各模块的依赖（地址栏所在的库用到它们），只发布在 JitPack。
        maven("https://jitpack.io") { content { includeGroup("com.github.ChenYilong"); includeGroup("com.github.ChenYilong.CYLDeallocBlockExecutor") } }
    }
}
rootProject.name = "CYLWebViewControllerAndroid"
include(":cylwebview", ":app")

// [EN] CYLSearchViewController and the libraries under it, built from source at pinned commits: see the file.
// [CN] CYLSearchViewController 及其下的各库，按固定提交从源码构建：见该文件。
apply(from = "cyl-search.settings.gradle.kts")
