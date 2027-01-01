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
        //      FIX: exclusive content: the `com.github.ChenYilong…` groups are asked from JitPack only. Before, Gradle asked the
        //      repositories above first, and a 429 (Too Many Requests) from Maven Central for a file it never had failed the build.
        // [CN] CYLDeallocBlockExecutor 是 CYLTabBarController 各模块的依赖（地址栏所在的库用到它们），只发布在 JitPack。
        //      FIX：独占内容：`com.github.ChenYilong…` 各 group 只向 JitPack 请求。此前 Gradle 先请求上面的仓库，
        //      Maven Central 对它从未有过的文件返回 429（Too Many Requests）时构建直接失败。
        exclusiveContent {
            forRepository { maven("https://jitpack.io") }
            filter { includeGroupByRegex("com\\.github\\.ChenYilong(\\..+)?") }
        }
        // [EN] CYLLocalProxy (CYLCURLNetworking), the opt-in HTTPDNS proxy of CYLWebViewHttpDns: a static Maven repository inside the GitHub repository,
        //      pinned by commit (not by branch). Only the module `io.github.chenyilong:cyl-curl-networking-local-proxy` is asked from it.
        // [CN] CYLLocalProxy（CYLCURLNetworking），CYLWebViewHttpDns 可选启用的 HTTPDNS 代理：GitHub 仓库内的静态 Maven 仓库，
        //      按提交固定（不按分支）。只有模块 `io.github.chenyilong:cyl-curl-networking-local-proxy` 向它请求。
        exclusiveContent {
            forRepository { maven("https://raw.githubusercontent.com/ChenYilong/CYLCURLNetworking/dc46c8d1532a8065394e45f496620eb0998ece30/Binaries/android/maven") }
            filter { includeModule("io.github.chenyilong", "cyl-curl-networking-local-proxy") }
        }
    }
}
rootProject.name = "CYLWebViewControllerAndroid"
include(":cylwebview", ":app")

// [EN] CYLSearchViewController and the libraries under it, built from source at pinned commits: see the file.
// [CN] CYLSearchViewController 及其下的各库，按固定提交从源码构建：见该文件。
apply(from = "cyl-search.settings.gradle.kts")
