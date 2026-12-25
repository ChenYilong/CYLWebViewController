package com.cyl.webview

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class CYLFileChooserRulesTest {
    private val endings = mapOf("pdf" to "application/pdf", "png" to "image/png")
    private fun types(vararg accept: String) = cylAcceptedMimeTypes(accept.toList()) { endings[it] }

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

    @Test
    fun aSecondRequestAnswersTheFirstWithNothing() {
        val pending = CYLPendingAnswer<String>()
        val first = pending.begin { answers += "first $it" }
        val second = pending.begin { answers += "second $it" }
        first.answer("late")
        second.answer("file")
        assertEquals(listOf<String?>("first null", "second file"), answers)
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

    // [EN] An opener the app set wins over the one of a hosting package. [CN] App 设置的选择器优先于宿主包提供的选择器。
    @Test
    fun theAppsOwnOpenerWinsOverTheHostPackages() {
        assertEquals("app", cylOpenerWithoutActivity("app", "host"))
        assertEquals("host", cylOpenerWithoutActivity(null, "host"))
        assertEquals("app", cylOpenerWithoutActivity("app", null))
        assertEquals(null, cylOpenerWithoutActivity<String>(null, null))
    }
}
