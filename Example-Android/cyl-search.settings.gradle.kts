// [EN] The library (cylwebview) depends on CYLSearchViewController (docs/instructions/lifecycle.md, rule 6: the address field, and
//      through it CYLTableViewPlaceHolder and CYLDeallocBlockExecutor); the demo also uses CollectionViewClassifyMenu's tag list
//      (docs/instructions/examples.md, rules 5, 10 and 14). Their Android libraries are built from source at the commits in
//      gradle.properties. pinnedCheckout is the function of CYLSearchViewController's android/merged/settings.gradle.kts
//      (commit 76024bdb); only where the commit is read and where the checkout goes differ (below).
//      `-Pcyl.search.dir=<checkout>` or CYL_SEARCH_DIR uses a local checkout instead.
// [EN] This file is applied by Example-Android/settings.gradle.kts and by the Android projects of the Flutter and React
//      Native examples (CrossPlatform/*/example/android), whose plugins compile the library's sources and so need the
//      same dependency (docs/instructions/examples.md, rule 13). The commits are read from the gradle.properties next to
//      this file (a `-P` of the same name wins), and the checkouts go to .cyl-deps/ next to it, for all three builds.
// [CN] 库（cylwebview）依赖 CYLSearchViewController（docs/instructions/lifecycle.md 规则 6：地址栏，并经由它得到
//      CYLTableViewPlaceHolder 与 CYLDeallocBlockExecutor）；演示应用还使用 CollectionViewClassifyMenu 的标签列表
//      （docs/instructions/examples.md 规则 5、10、14）。它们的 Android 库按 gradle.properties 中的提交从源码构建。
//      pinnedCheckout 取自 CYLSearchViewController 的 android/merged/settings.gradle.kts（提交 76024bdb）；
//      只有读取提交与检出位置两处不同（见下）。`-Pcyl.search.dir=<检出目录>` 或 CYL_SEARCH_DIR 可改用本地检出。
// [CN] 本文件由 Example-Android/settings.gradle.kts 以及 Flutter、React Native 示例的 Android 工程
//      （CrossPlatform/*/example/android）应用：它们的插件直接编译库的源码，因此需要同样的依赖
//      （docs/instructions/examples.md 规则 13）。提交读取自本文件旁的 gradle.properties（同名 `-P` 优先），
//      三个构建的检出都放在本文件旁的 .cyl-deps/。
val cylAndroidRoot: File = buildscript.sourceFile!!.parentFile
val cylPinnedCommits = java.util.Properties().apply { File(cylAndroidRoot, "gradle.properties").inputStream().use { load(it) } }
fun cylCommit(property: String): String = providers.gradleProperty(property).orNull ?: cylPinnedCommits.getProperty(property)
fun pinnedCheckout(name: String, url: String, commitProperty: String, dirProperty: String, environment: String,
    vararg folders: String): File {
    val commit = cylCommit(commitProperty)
    (providers.gradleProperty(dirProperty).orNull ?: System.getenv(environment))?.let { return File(it) }
    val dir = File(cylAndroidRoot, ".cyl-deps/$name")
    fun git(vararg args: String) {
        // A failed or timed-out git call is tried again (a runner's network can drop a fetch for a moment); what git printed goes
        // into the failure, because the Gradle daemon does not show the output of a child process.
        val log = File.createTempFile("cyl-git", ".log")
        try {
            repeat(3) { attempt ->
                val process = ProcessBuilder(listOf("git", "-c", "core.longpaths=true", "-c", "http.version=HTTP/1.1") + args)
                    .directory(dir.parentFile).redirectErrorStream(true).redirectOutput(log).start()
                if (process.waitFor(10, java.util.concurrent.TimeUnit.MINUTES)) {
                    if (process.exitValue() == 0) return
                } else {
                    process.destroyForcibly()
                    File(dir, ".git/index.lock").delete()
                }
                check(attempt < 2) { "git ${args.joinToString(" ")} failed three times; last output:\n${log.readText()}" }
                Thread.sleep(5_000L * (attempt + 1))
            }
        } finally {
            log.delete()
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

// [EN] One version of CYLDeallocBlockExecutor on every classpath of this build. It is a JitPack artifact named by commit; the
//      libraries name different ones (CYLSearchViewController's version catalog a commit, CYLTabBarController's a release), and the
//      core needs the web page API of cyl.dealloc.commit (WebPageController). The rule covers the projects of the build that applies
//      this file (Example-Android, the Flutter example, the React Native example). The modules of the included build below are
//      compiled by that build with its own catalog: see docs/Lifecycle.md, log of 2026-12-13.
// [CN] 让本构建的每个 classpath 上只有一个版本的 CYLDeallocBlockExecutor。它是按提交命名的 JitPack 制品；各库写的版本不同
//      （CYLSearchViewController 的版本目录写提交，CYLTabBarController 的写正式版本），而核心需要 cyl.dealloc.commit 中的网页 API
//      （WebPageController）。该规则作用于应用本文件的构建中的各工程（Example-Android、Flutter 示例、React Native 示例）。
//      下面 included build 的模块由该构建按它自己的版本目录编译：见 docs/Lifecycle.md 2026-12-13 的记录。
val cylDeallocCommit: String = cylCommit("cyl.dealloc.commit")
gradle.beforeProject {
    configurations.configureEach {
        resolutionStrategy.eachDependency {
            if (requested.group == "com.github.ChenYilong.CYLDeallocBlockExecutor") useVersion(cylDeallocCommit)
        }
    }
}

val cylSearchDir = pinnedCheckout("CYLSearchViewController", "https://github.com/ChenYilong/CYLSearchViewController.git",
    "cyl.search.commit", "cyl.search.dir", "CYL_SEARCH_DIR", "android")

// [EN] CYLSearchViewController's Android project is an included build, as in its own Flutter and React Native examples: its
//      module `cylsearch` reads files of its own root project (the podspec), so it cannot be a module of this build. Its
//      settings file checks out CYLTabBarController, CollectionViewClassifyMenu and CYLTableViewPlaceHolder with the same
//      pinnedCheckout; the commits it reads are given here, from Example-Android/gradle.properties, as project properties.
// [CN] CYLSearchViewController 的 Android 工程以 included build 方式引入（与它自己的 Flutter、React Native 示例相同）：
//      其 `cylsearch` 模块会读取自身根工程的文件（podspec），因此不能作为本工程的模块。它的 settings 文件用同一个
//      pinnedCheckout 检出 CYLTabBarController、CollectionViewClassifyMenu 与 CYLTableViewPlaceHolder；
//      所用提交由 Example-Android/gradle.properties 以工程属性的方式传入。
gradle.startParameter.projectProperties = gradle.startParameter.projectProperties +
    listOf("cyl.tabbar.commit", "cyl.classifymenu.commit", "cyl.placeholder.commit").associateWith { cylCommit(it) }
includeBuild(File(cylSearchDir, "android/merged")) {
    dependencySubstitution {
        substitute(module("io.github.chenyilong:cyl-search-view-controller")).using(project(":cylsearch"))
        substitute(module("io.github.chenyilong:cyl-collection-view-classify-menu")).using(project(":classifymenu"))
        // [EN] The demo's root is CYLTabBarController (docs/instructions/examples.md, rules 1 and 3): its module of the same checkout.
        // [CN] 演示应用的根是 CYLTabBarController（docs/instructions/examples.md 规则 1、3）：使用同一检出中的模块。
        substitute(module("io.github.chenyilong:cyl-tab-bar-controller")).using(project(":cyltabbar"))
        // [EN] CollectionViewClassifyMenu and CYLTableViewPlaceHolder name CYLTabBarController's modules by these coordinates.
        // [CN] CollectionViewClassifyMenu 与 CYLTableViewPlaceHolder 通过这两个坐标引用 CYLTabBarController 的模块。
        substitute(module("io.github.chenyilong:cyl-animated-item")).using(project(":cylanimateditem"))
        substitute(module("io.github.chenyilong:cyl-badge")).using(project(":cylbadge"))
    }
}
