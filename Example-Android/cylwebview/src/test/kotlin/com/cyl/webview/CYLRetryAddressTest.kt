package com.cyl.webview

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

/** [EN] Review of PR 73 (android-4, android-5). [CN] PR 73 评审（android-4、android-5）。 */
class CYLRetryAddressTest {
    @Test
    fun retryLoadsTheFailedAddressWhenAnotherPageIsShown() {
        assertEquals("https://bad.test/", cylRetryAddress("https://bad.test/", "https://good.test/", "https://good.test/"))
    }

    @Test
    fun retryLoadsAnAddressWhenNoPageIsShown() {
        assertEquals("https://bad.test/", cylRetryAddress("https://bad.test/", null, null))
        assertEquals("https://kept.test/", cylRetryAddress(null, null, "https://kept.test/"))
    }

    @Test
    fun retryReloadsTheFailedPageItself() {
        assertNull(cylRetryAddress("https://a.test/", "https://a.test/", null))
        assertNull(cylRetryAddress(null, "https://a.test/", null))
    }
}
