package com.cyl.webview

import androidx.test.ext.junit.runners.AndroidJUnit4
import java.util.concurrent.Executor
import org.json.JSONObject
import org.junit.Assert.assertEquals
import org.junit.Test
import org.junit.runner.RunWith

/**
 * [EN] A JSON `null` as the module or method name, with Android's own `org.json`, which reads it as the text "null".
 * [CN] 模块名或方法名为 JSON `null`：Android 自带的 `org.json` 会把它读成文本 "null"。
 */
@RunWith(AndroidJUnit4::class)
class CYLJSBridgeNullNameInstrumentedTest {
    @Test
    fun aNullNameIsNoName() {
        val scripts = mutableListOf<String>()
        val register = CYLJSBridgeModuleRegister()
        register.registerModule(object : CYLJSBridgeModule {
            override val moduleName = "m"
            override val methods = emptyMap<String, CYLJSBridgeMethod>()
        })
        val dispatcher = CYLJSBridgeMessageDispatcher(register, Executor { it.run() }) { scripts += it }
        for (call in listOf("""{"module":"m","method":null,"data":{},"callbackId":"1"}""", """{"module":null,"method":"x","callbackId":"2"}""")) {
            dispatcher.dispatchMessageFromJS(call)
        }
        assertEquals(scripts.toString(), 2, scripts.count { "moduleNotFound" in it })
        assertEquals(null, dispatcher.handleSyncCall(JSONObject().put("module", JSONObject.NULL).put("method", "x").toString()))
    }
}
