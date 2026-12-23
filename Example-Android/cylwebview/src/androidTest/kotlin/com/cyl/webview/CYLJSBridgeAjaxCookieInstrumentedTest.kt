package com.cyl.webview

import android.webkit.CookieManager
import androidx.test.ext.junit.runners.AndroidJUnit4
import androidx.test.platform.app.InstrumentationRegistry
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test
import org.junit.runner.RunWith

/** [EN] What the `ajax` module reads from the real cookie store. [CN] `ajax` 模块从真实 Cookie 存储读到的内容。 */
@RunWith(AndroidJUnit4::class)
class CYLJSBridgeAjaxCookieInstrumentedTest {
    private val store = CYLJSBridgeWebKitCookieStore()

    private fun cookies(url: String, vararg values: String) = InstrumentationRegistry.getInstrumentation().runOnMainSync {
        CookieManager.getInstance().removeAllCookies(null)
        values.forEach { CookieManager.getInstance().setCookie(url, it) }
    }

    private fun names(header: String?) = header?.split("; ")?.map { it.substringBefore('=') }?.sorted()

    @Test
    fun anotherSiteGetsNoSameSiteCookie() {
        cookies("https://api.bank.test/", "s=1; SameSite=Strict; Secure", "l=1; SameSite=Lax", "u=1", "n=1; SameSite=None; Secure",
            "d=1; Domain=bank.test; SameSite=Strict")
        assertEquals(listOf("n", "u"), names(store.crossSiteCookieHeader("https://api.bank.test/", "evil.test")))
        assertEquals(listOf("n", "u"), names(store.crossSiteCookieHeader("https://api.bank.test/", "")))
        assertEquals(listOf("d", "n", "u"), names(store.crossSiteCookieHeader("https://api.bank.test/", "app.bank.test")))
    }

    @Test
    fun aCraftedHostDoesNotReadTheCookiesOfAnother() {
        cookies("https://bank.test/", "secret=1")
        val address = CYLJSBridgeXMLHttpRequest.canonicalUrl("https://bank.test\uD835\uDC1A.evil.test/steal")!!
        assertEquals("https://bank.testa.evil.test/steal", address)
        assertNull(store.cookieHeader(address))
    }
}
