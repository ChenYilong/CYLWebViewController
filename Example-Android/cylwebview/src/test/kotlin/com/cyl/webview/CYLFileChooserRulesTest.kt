package com.cyl.webview

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class CYLFileChooserRulesTest {
    // [EN] The two lookups as `MimeTypeMap` answers them: one type per ending, and no ending for some types. [CN] 模拟 `MimeTypeMap` 的两个查询：每个扩展名一个类型，部分类型没有扩展名。
    private val endings = mapOf("pdf" to "application/pdf", "png" to "image/png", "jpg" to "image/jpeg",
        "csv" to "text/comma-separated-values", "mp3" to "audio/mpeg", "xml" to "text/xml", "bmp" to "image/x-ms-bmp", "txt" to "text/plain")
    private val extensions = mapOf("application/pdf" to "pdf", "image/png" to "png", "image/jpeg" to "jpg", "image/jpg" to "jpg",
        "text/comma-separated-values" to "csv", "audio/mp3" to "mp3", "audio/mpeg" to "mp3", "application/xml" to "xml", "text/xml" to "xml",
        "image/bmp" to "bmp", "text/plain" to "txt")
    private fun types(vararg accept: String) = cylAcceptedMimeTypes(accept.toList(), { endings[it] }, { extensions[it] })

    @Test
    fun anExactTypeAlsoNamesTheTypeTheSystemGivesItsFiles() {
        assertEquals(listOf("image/jpg", "image/jpeg"), types("image/jpg"))
        assertEquals(listOf("audio/mp3", "audio/mpeg"), types("audio/mp3"))
        assertEquals(listOf("application/xml", "text/xml"), types("application/xml"))
        assertEquals(listOf("image/bmp", "image/x-ms-bmp"), types("image/bmp"))
        // [EN] A type the system knows no ending for cannot be narrowed to. [CN] 系统没有对应扩展名的类型无法据以收窄。
        assertEquals(emptyList<String>(), types("text/csv"))
        assertEquals(emptyList<String>(), types("image/png", "text/csv"))
        assertEquals(listOf("audio/*", "image/png"), types("audio/*", "image/png"))
        assertEquals(listOf("text/comma-separated-values", "text/csv"), types(".csv"))
    }

    @Test
    fun onlyTheTwoOpenModesShowAChooser() {
        // [EN] `FileChooserParams.MODE_OPEN` 0, `MODE_OPEN_MULTIPLE` 1; folder 2 and save 3. [CN] 0 打开，1 多选；2 文件夹、3 保存。
        assertEquals(listOf(true, true, false, false, false), listOf(0, 1, 2, 3, 4).map { cylFileChooserOpens(it, 0, 1) })
    }

    @Test
    fun dataComesFirstAndNoAddressTwice() {
        assertEquals(listOf("d", "a", "b"), cylChosenAddresses("d", listOf("a", null, "d", "b", "a")))
        assertEquals(listOf("a"), cylChosenAddresses(null, listOf("a")))
        assertEquals(listOf("d"), cylChosenAddresses("d", emptyList()))
        assertEquals(emptyList<String>(), cylChosenAddresses<String>(null, emptyList()))
    }

    @Test
    fun aDestroyedOwnerIsPassedOverForTheNextOne() {
        val destroyed = setOf("activity")
        assertEquals("parent", cylFirstAlive(sequenceOf("activity", "parent", "top")) { it in destroyed })
        assertEquals(null, cylFirstAlive(sequenceOf("activity")) { it in destroyed })
    }

    @Test
    fun acceptTypesBecomeMimeTypes() {
        assertEquals(emptyList<String>(), types())
        assertEquals(emptyList<String>(), types(""))
        assertEquals(listOf("image/*"), types("image/*"))
        assertEquals(listOf("application/pdf", "image/png"), types(" .PDF , image/png", ".png"))
        assertEquals(listOf("text/plain"), types("text/plain; charset=utf-8"))
    }

    @Test
    fun anAcceptListThatCannotBeNarrowedAllowsEveryType() {
        assertEquals(emptyList<String>(), types(".pdf", ".unknownending"))
        assertEquals(emptyList<String>(), types("image/png,*/*"))
    }

    @Test
    fun aTokenThatIsNeitherTypeNorEndingIsIgnored() {
        assertEquals(listOf("image/png"), types("png", "image/png"))
    }

    private val own = setOf("com.example.app.fileprovider", "com.example.app.other")
    private fun allows(scheme: String?, authority: String?) = cylFileChooserAllows(scheme, authority, own)

    @Test
    fun onlyContentAddressesOfOtherAppsReachThePage() {
        assertTrue(allows("content", "com.android.providers.media.documents"))
        assertTrue(allows("content", "10@media"))
        assertFalse(allows("file", ""))
        assertFalse(allows("file", "media"))
        assertFalse(allows(null, "media"))
        assertFalse(allows("content", null))
        assertFalse(allows("content", ""))
        assertFalse(allows("content", "0@"))
        assertFalse(allows("content", "com.example.app.fileprovider"))
        assertFalse(allows("content", "0@com.example.app.fileprovider"))
        assertFalse(allows("content", "a@0@com.example.app.other"))
    }

    private val answers = mutableListOf<String?>()

    // [EN] The address is checked as the text that is opened later: where its authority ends is decided by that text.
    // [CN] 按之后实际打开的文本检查地址：authority 在哪里结束由该文本决定。
    @Test
    fun theTextOfAnAddressDecidesWhereItsAuthorityEnds() {
        for (end in listOf("/root/file", "?x=1", "#part")) {
            assertFalse(end, cylFileChooserAllowsText("content://com.example.app.fileprovider$end", own))
            assertFalse(end, cylFileChooserAllowsText("content://10@com.example.app.fileprovider$end", own))
            assertTrue(end, cylFileChooserAllowsText("content://com.other.files$end", own))
        }
        assertTrue(cylFileChooserAllowsText("content://com.other.files", own))
    }

    @Test
    fun aTextThatIsNoContentAddressOrHoldsANulIsRefused() {
        for (text in listOf("file:///data/x", "content:x", "content:/x", "content:///x", "", "content://com.other.files/a\u0000b",
            "content://com.other.files\u0000@com.example.app.fileprovider/x")) {
            assertFalse(text, cylFileChooserAllowsText(text, own))
        }
    }

    @Test
    fun aRequestIsAnsweredOnce() {
        var cleanups = 0
        val pending = CYLPendingAnswer<String>()
        val request = pending.begin { answers += it }
        request.whenDone { cleanups++ }
        request.answer("chosen")
        pending.cancel()
        request.answer("late")
        assertEquals(listOf<String?>("chosen"), answers)
        assertEquals(1, cleanups)
    }

    @Test
    fun aCancelledRequestIgnoresALaterResult() {
        val pending = CYLPendingAnswer<String>()
        val request = pending.begin { answers += it }
        pending.cancel()
        pending.cancel()
        request.answer("late")
        assertEquals(listOf<String?>(null), answers)
    }

    // [EN] The web view holds one callback only, and has the new one already: calling the old one would cancel the new request. [CN] WebView 只保存一个回调且已换成新的：调用旧回调会取消新请求。
    @Test
    fun aSecondRequestDropsTheFirstWithoutCallingIt() {
        var cleanups = 0
        val pending = CYLPendingAnswer<String>()
        val first = pending.begin { answers += "first $it" }
        first.whenDone { cleanups++ }
        val second = pending.begin { answers += "second $it" }
        assertEquals(1, cleanups)
        first.answer("late")
        second.answer("file")
        assertEquals(listOf<String?>("second file"), answers)
    }

    @Test
    fun anAnswerThatAnswersAgainFromItsCallbackIsStillOne() {
        val pending = CYLPendingAnswer<String>()
        lateinit var request: CYLAnswerOnce<String>
        request = pending.begin {
            answers += it
            if (answers.size < 3) request.answer("again")
        }
        request.answer("one")
        assertEquals(listOf<String?>("one"), answers)
    }

    @Test
    fun whatIsAddedAfterTheAnswerRunsAtOnce() {
        var cleanups = 0
        val request = CYLPendingAnswer<String>().begin { answers += it }
        request.answer(null)
        request.whenDone { cleanups++ }
        assertEquals(1, cleanups)
    }

    // [EN] The app's opener is asked first; when it opens nothing, the hosting package's. [CN] 先问 App 的选择器；它什么都没打开时再问宿主包的。
    @Test
    fun theAppsOwnOpenerIsAskedBeforeTheHostPackages() {
        fun asked(app: String?, host: String?, opens: Set<String>): Pair<Boolean, List<String>> {
            val order = mutableListOf<String>()
            val opened = cylOpenWithoutActivity(app, host) { order.add(it); it in opens }
            return opened to order
        }
        assertEquals(true to listOf("app"), asked("app", "host", setOf("app", "host")))
        assertEquals(true to listOf("app", "host"), asked("app", "host", setOf("host")))
        assertEquals(false to listOf("app", "host"), asked("app", "host", emptySet()))
        assertEquals(true to listOf("host"), asked(null, "host", setOf("host")))
        assertEquals(false to emptyList<String>(), asked(null, null, emptySet()))
    }

    // [EN] A name the package list does not give can still be a provider under this app's user id. [CN] 包清单没有给出的名称，仍可能是本应用用户 id 下的 provider。
    @Test
    fun aProviderUnderThisAppsUserIdIsRefused() {
        val uids = mapOf("second.name" to 10007, "com.other.files" to 10055)
        fun passes(authority: String?) = cylProvidedByAnotherApp(authority, { uids[it] }, 10007)
        assertFalse(passes("second.name"))
        assertFalse(passes("10@second.name"))
        assertTrue(passes("com.other.files"))
        assertTrue(passes("nobody.example"))
        assertFalse("a lookup that fails refuses", cylProvidedByAnotherApp("x", { throw SecurityException() }, 10007))
    }

    // [EN] An address whose provider refuses the question would end the process inside WebView. [CN] provider 拒绝查询的地址会使进程在 WebView 内部退出。
    @Test
    fun anAddressThatCannotBeAskedForItsNameIsDropped() {
        val asked = mutableListOf<String>()
        val kept = cylReadableAddresses(listOf("a", "denied", "b")) { asked.add(it); if (it == "denied") throw SecurityException() }
        assertEquals(listOf("a", "b"), kept)
        assertEquals(listOf("a", "denied", "b"), asked)
    }

    // [EN] A provider that never answers must not keep the page's input. [CN] 永不应答的 provider 不能一直占住页面的输入框。
    @Test
    fun aProviderThatNeverAnswersIsAnsweredWithNothing() {
        val hung = java.util.concurrent.CountDownLatch(1)
        val answers = java.util.concurrent.LinkedBlockingQueue<List<String>>()
        val cancelled = java.util.concurrent.atomic.AtomicBoolean()
        kotlin.concurrent.thread(isDaemon = true) {
            answers.add(cylAnswerWithin(50, emptyList(), { cancelled.set(true) }) { hung.await(); listOf("late") })
        }
        assertEquals(emptyList<String>(), answers.poll(5, java.util.concurrent.TimeUnit.SECONDS))
        assertTrue("the query is cancelled", cancelled.get())
        assertEquals(listOf("a"), cylAnswerWithin(5000, emptyList()) { listOf("a") })
        assertEquals(emptyList<String>(), cylAnswerWithin(5000, emptyList<String>()) { throw IllegalStateException("provider") })
        hung.countDown()
        val source = java.io.File("src/main/kotlin/com/cyl/webview/CYLFileChooser.kt").readText().replace("\r\n", "\n")
        assertTrue("cylAnswerWithin(CYL_FILE_CHOOSER_QUERY_MS, emptyList(), signal::cancel)" in source)
        assertTrue("null, null, null, signal)" in source)
    }
}
