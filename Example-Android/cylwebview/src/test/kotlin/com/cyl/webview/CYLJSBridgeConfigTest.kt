package com.cyl.webview

import org.junit.Assert.assertEquals
import org.junit.Assert.assertSame
import org.junit.Test

class CYLJSBridgeConfigTest {
    // [EN] Review of PR 73 (rn-2): switching the hook must not open the bridge to every origin. [CN] PR 73 评审（rn-2）：切换 hook 不得把桥开放给所有来源。
    @Test
    fun switchingTheAjaxHookKeepsTheOtherSettings() {
        val factory = CYLJSBridgeAjaxConnectionFactory { null }
        val config = CYLJSBridgeConfig(setOf("https://a.test"), true, false, factory)
        for (on in listOf(true, false)) {
            val changed = config.withAjaxHook(on)
            assertEquals(on, changed.enableAjaxHook)
            assertEquals(setOf("https://a.test"), changed.allowedOriginRules)
            assertEquals(true, changed.requiresOriginScoping)
            assertSame(factory, changed.ajaxConnectionFactory)
        }
    }
}
