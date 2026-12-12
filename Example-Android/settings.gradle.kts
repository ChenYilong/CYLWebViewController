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

// [EN] The demo (never the library) uses CYLSearchViewController's address field and CollectionViewClassifyMenu's tag list
//      (docs/instructions/examples.md, rules 5, 10 and 14). Their Android libraries are built from source at the commits in
//      gradle.properties. pinnedCheckout is the function of CYLSearchViewController's android/merged/settings.gradle.kts
//      (commit 76024bdb), unchanged: `-Pcyl.search.dir=<checkout>` or CYL_SEARCH_DIR uses a local checkout instead.
// [CN] 演示应用（而非库）使用 CYLSearchViewController 的地址栏与 CollectionViewClassifyMenu 的标签列表
//      （docs/instructions/examples.md 规则 5、10、14）。它们的 Android 库按 gradle.properties 中的提交从源码构建。
//      pinnedCheckout 原样取自 CYLSearchViewController 的 android/merged/settings.gradle.kts（提交 76024bdb）；
//      `-Pcyl.search.dir=<检出目录>` 或 CYL_SEARCH_DIR 可改用本地检出。
fun pinnedCheckout(name: String, url: String, commitProperty: String, dirProperty: String, environment: String,
    vararg folders: String): File {
    val commit = providers.gradleProperty(commitProperty).get()
    (providers.gradleProperty(dirProperty).orNull ?: System.getenv(environment))?.let { return File(it) }
    val dir = File(settingsDir, ".cyl-deps/$name")
    fun git(vararg args: String) {
        repeat(2) { attempt ->
            val process = ProcessBuilder(listOf("git", "-c", "core.longpaths=true", "-c", "http.version=HTTP/1.1") + args).directory(dir.parentFile).inheritIO().start()
            if (process.waitFor(10, java.util.concurrent.TimeUnit.MINUTES)) {
                check(process.exitValue() == 0) { "git ${args.joinToString(" ")} failed" }
                return
            }
            process.destroyForcibly()
            File(dir, ".git/index.lock").delete()
            check(attempt == 0) { "git ${args.joinToString(" ")} timed out twice" }
        }
    }
    dir.parentFile.mkdirs()
    if (!File(dir, ".git").exists()) {
        dir.mkdirs()
        git("-C", dir.name, "init", "-q")
        git("-C", dir.name, "remote", "add", "origin", url)
    }
    git("-C", dir.name, "config", "http.version", "HTTP/1.1")
    val head = ProcessBuilder("git", "rev-parse", "HEAD").directory(dir).start().inputStream.bufferedReader().readText().trim()
    if (head != commit) {
        git("-C", dir.name, "sparse-checkout", "set", *folders)
        git("-C", dir.name, "fetch", "--depth", "1", "--filter=blob:none", "origin", commit)
        git("-C", dir.name, "checkout", "--force", "FETCH_HEAD")
    }
    return dir
}

val cylSearchDir = pinnedCheckout("CYLSearchViewController", "https://github.com/ChenYilong/CYLSearchViewController.git",
    "cyl.search.commit", "cyl.search.dir", "CYL_SEARCH_DIR", "android")

// [EN] CYLSearchViewController's Android project is an included build, as in its own Flutter and React Native examples: its
//      module `cylsearch` reads files of its own root project (the podspec), so it cannot be a module of this build. Its
//      settings file checks out CYLTabBarController, CollectionViewClassifyMenu and CYLTableViewPlaceHolder with the same
//      pinnedCheckout; the commits it reads are given here, from this project's gradle.properties, as project properties.
// [CN] CYLSearchViewController 的 Android 工程以 included build 方式引入（与它自己的 Flutter、React Native 示例相同）：
//      其 `cylsearch` 模块会读取自身根工程的文件（podspec），因此不能作为本工程的模块。它的 settings 文件用同一个
//      pinnedCheckout 检出 CYLTabBarController、CollectionViewClassifyMenu 与 CYLTableViewPlaceHolder；
//      所用提交由本工程的 gradle.properties 以工程属性的方式传入。
gradle.startParameter.projectProperties = gradle.startParameter.projectProperties +
    listOf("cyl.tabbar.commit", "cyl.classifymenu.commit", "cyl.placeholder.commit").associateWith { providers.gradleProperty(it).get() }
includeBuild(File(cylSearchDir, "android/merged")) {
    dependencySubstitution {
        substitute(module("io.github.chenyilong:cyl-search-view-controller")).using(project(":cylsearch"))
        substitute(module("io.github.chenyilong:cyl-collection-view-classify-menu")).using(project(":classifymenu"))
        // [EN] CollectionViewClassifyMenu and CYLTableViewPlaceHolder name CYLTabBarController's modules by these coordinates.
        // [CN] CollectionViewClassifyMenu 与 CYLTableViewPlaceHolder 通过这两个坐标引用 CYLTabBarController 的模块。
        substitute(module("io.github.chenyilong:cyl-animated-item")).using(project(":cylanimateditem"))
        substitute(module("io.github.chenyilong:cyl-badge")).using(project(":cylbadge"))
    }
}
