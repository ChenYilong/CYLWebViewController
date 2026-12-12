package com.cyl.webview

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

/** [EN] What `CYLWebViewPool` uses to clear a web view's modules. [CN] `CYLWebViewPool` 清理 WebView 模块所用的接口。 */
class CYLJSBridgeModuleRegisterTest {
    private class Named(override val moduleName: String) : CYLJSBridgeModule {
        override val methods: Map<String, CYLJSBridgeMethod> = emptyMap()
    }

    @Test fun modulesAddedAfterTheBuiltInOnesAreRemoved() {
        val register = CYLJSBridgeModuleRegister()
        register.registerModule(Named("ajax"))
        val builtIn = register.moduleNames()
        register.registerModule(Named("demo"))
        register.registerModule(Named("pay"))
        (register.moduleNames() - builtIn).forEach { register.unregisterModule(it) }
        assertEquals(setOf("ajax"), register.moduleNames())
        assertNull(register.getModule("demo"))
    }
}
