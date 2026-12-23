package com.cyl.webview

import org.json.JSONObject
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import java.util.concurrent.Executor

class CYLJSBridgeMessageDispatcherTest {
    private val scripts = ArrayList<String>()
    private val mainRuns = ArrayList<String>()
    private val register = CYLJSBridgeModuleRegister()
    private val dispatcher = CYLJSBridgeMessageDispatcher(register, Executor { mainRuns.add("main"); it.run() }) { scripts.add(it) }

    private class Demo(private val executor: Executor? = null) : CYLJSBridgeModule {
        override val moduleName = "demo"
        override val methods = mapOf(
            "echo" to CYLJSBridgeMethod { params, callback -> callback?.invoke(params) },
            "silent" to CYLJSBridgeMethod { _, _ -> },
            "empty" to CYLJSBridgeMethod { _, callback -> callback?.invoke(JSONObject()) },
        )
        override val methodInvokeMapper = mapOf("oldName" to "other.newName")
        override val methodInvokeExecutor: Executor? get() = executor
    }

    private class Other : CYLJSBridgeModule {
        override val moduleName = "other"
        override val methods = mapOf("newName" to CYLJSBridgeMethod { _, callback -> callback?.invoke(JSONObject().put("from", "other")) })
    }

    /** The JSON text the page would get from `_handleMessageFromNative`. */
    private fun sent(index: Int = scripts.size - 1): JSONObject {
        val script = scripts[index]
        val prefix = "window.CYLJSBridge&&window.CYLJSBridge._handleMessageFromNative("
        assertTrue(script, script.startsWith(prefix) && script.endsWith(")"))
        val literal = script.substring(prefix.length, script.length - 1)
        return JSONObject(JSONObject("{\"v\":$literal}").getString("v"))
    }

    @Test
    fun aCallIsAnsweredWithItsCallbackId() {
        register.registerModule(Demo())
        dispatcher.dispatchMessageFromJS("""{"module":"demo","method":"echo","data":{"text":"it's \"quoted\"\n"},"callbackId":"cb_demo_echo_1_2"}""")
        val message = sent()
        assertEquals("callback", message.getString("messageType"))
        assertEquals("cb_demo_echo_1_2", message.getString("callbackId"))
        assertEquals("it's \"quoted\"\n", message.getJSONObject("data").getString("text"))
        assertEquals(listOf("main"), mainRuns)
    }

    // [EN] Old WebViews do not tell the calling frame: the answer names no origin and the script takes it as the top page's.
    // [CN] 旧 WebView 不报告调用 frame：应答不带源，脚本按顶层页面处理。
    @Test
    fun anAnswerForAnUnknownFrameNamesNoOrigin() {
        register.registerModule(Demo())
        dispatcher.dispatchMessageFromJS("""{"module":"demo","method":"echo","data":{},"callbackId":"a"}""")
        assertTrue(sent().toString(), !sent().has("frameOrigin"))
    }

    @Test
    fun aCallWithoutCallbackIdSendsNothingBack() {
        register.registerModule(Demo())
        dispatcher.dispatchMessageFromJS("""{"module":"demo","method":"echo","data":{},"callbackId":null}""")
        assertTrue(scripts.isEmpty())
        assertEquals(listOf("main"), mainRuns)
    }

    @Test
    fun anUnknownModuleOrMethodIsAnsweredWithAnError() {
        register.registerModule(Demo())
        dispatcher.dispatchMessageFromJS("""{"module":"none","method":"echo","callbackId":"a"}""")
        assertEquals("a", sent().getString("callbackId"))
        assertEquals("moduleNotFound", sent().getJSONObject("data").getString("error"))
        dispatcher.dispatchMessageFromJS("""{"module":"demo","method":"none","callbackId":"b"}""")
        assertEquals("methodNotFound", sent().getJSONObject("data").getString("error"))
        assertEquals("demo.none", sent().getJSONObject("data").getString("message"))
        // The mapper of Demo points at a module that is not registered.
        dispatcher.dispatchMessageFromJS("""{"module":"demo","method":"oldName","callbackId":"c"}""")
        assertEquals("moduleNotFound", sent().getJSONObject("data").getString("error"))
        assertEquals(3, scripts.size)
    }

    @Test
    fun withoutACallbackAnUnknownModuleAndBrokenJsonSendNothing() {
        dispatcher.dispatchMessageFromJS("""{"module":"none","method":"echo","callbackId":null}""")
        dispatcher.dispatchMessageFromJS("not json")
        assertTrue(scripts.isEmpty())
    }

    @Test
    fun aMethodThatThrowsIsAnsweredAsFailed() {
        register.registerModule(object : CYLJSBridgeModule {
            override val moduleName = "bad"
            override val methods = mapOf("boom" to CYLJSBridgeMethod { _, _ -> throw IllegalStateException("boom") })
        })
        dispatcher.dispatchMessageFromJS("""{"module":"bad","method":"boom","callbackId":"x"}""")
        assertEquals("failed", sent().getJSONObject("data").getString("error"))
        assertNull(dispatcher.handleSyncCall("""{"module":"bad","method":"boom","data":{}}"""))
    }

    @Test
    fun theFirstMessageOfEachPageMakesTheBridgeReady() {
        var ready = 0
        dispatcher.onFirstMessage = { ready++ }
        dispatcher.dispatchMessageFromJS("""{"module":"cookie","method":"bridgeReady","data":{},"callbackId":null}""")
        dispatcher.dispatchMessageFromJS("""{"module":"cookie","method":"bridgeReady","data":{},"callbackId":null}""")
        assertEquals(1, ready)
        dispatcher.pageStarted()
        assertEquals(1, ready)
        dispatcher.dispatchMessageFromJS("""{"module":"cookie","method":"bridgeReady","data":{},"callbackId":null}""")
        dispatcher.dispatchMessageFromJS("""{"module":"demo","method":"echo","data":{},"callbackId":null}""")
        assertEquals(2, ready)
    }

    @Test
    fun aMappedMethodRunsInTheOtherModule() {
        register.registerModule(Demo())
        register.registerModule(Other())
        dispatcher.dispatchMessageFromJS("""{"module":"demo","method":"oldName","callbackId":"x"}""")
        assertEquals("other", sent().getJSONObject("data").getString("from"))
    }

    @Test
    fun aModuleExecutorIsUsedInsteadOfTheMainOne() {
        val own = ArrayList<String>()
        register.registerModule(Demo(Executor { own.add("own"); it.run() }))
        dispatcher.dispatchMessageFromJS("""{"module":"demo","method":"echo","data":{},"callbackId":"x"}""")
        assertEquals(listOf("own"), own)
        assertTrue(mainRuns.isEmpty())
    }

    @Test
    fun anEventCarriesItsNameAndData() {
        dispatcher.dispatchEvent("tick", JSONObject().put("n", 1))
        val message = sent()
        assertEquals("event", message.getString("messageType"))
        assertEquals("tick", message.getString("eventName"))
        assertEquals(1, message.getJSONObject("data").getInt("n"))
        dispatcher.dispatchEvent("empty", null)
        assertTrue(sent().isNull("data"))
    }

    @Test
    fun aSyncCallReturnsTheAnswerOnTheCallingThread() {
        register.registerModule(Demo())
        assertEquals("""{"a":1}""", dispatcher.handleSyncCall("""{"module":"demo","method":"echo","data":{"a":1}}"""))
        assertTrue(mainRuns.isEmpty())
        assertTrue(scripts.isEmpty())
    }

    @Test
    fun aSyncCallWithoutAnAnswerReturnsNull() {
        register.registerModule(Demo())
        assertNull(dispatcher.handleSyncCall("""{"module":"demo","method":"silent","data":{}}"""))
        assertNull(dispatcher.handleSyncCall("""{"module":"demo","method":"empty","data":{}}"""))
        assertNull(dispatcher.handleSyncCall("""{"module":"none","method":"echo","data":{}}"""))
        assertNull(dispatcher.handleSyncCall("not json"))
        assertNull(dispatcher.handleSyncCall(null))
    }

    @Test
    fun aNativeCallGetsItsAnswerWithoutTouchingThePage() {
        register.registerModule(Demo())
        var answer: JSONObject? = null
        dispatcher.dispatchCall("demo", "echo", JSONObject().put("a", 2)) { answer = it }
        assertEquals(2, answer!!.getInt("a"))
        dispatcher.dispatchCall("none", "echo", null) { answer = it }
        assertEquals("moduleNotFound", answer!!.getString("error"))
        assertTrue(scripts.isEmpty())
    }

    @Test
    fun anAnswerGivenAfterThePageWasReleasedIsDropped() {
        var late: CYLJSBridgeResponseCallback? = null
        register.registerModule(object : CYLJSBridgeModule {
            override val moduleName = "slow"
            override val methods = mapOf("later" to CYLJSBridgeMethod { _, callback -> late = callback })
        })
        dispatcher.dispatchMessageFromJS("""{"module":"slow","method":"later","callbackId":"cb_1"}""")
        dispatcher.releasePageCallbacks()
        late!!.invoke(JSONObject().put("page", "old"))
        assertTrue(scripts.isEmpty())
        // The next page's call with the same callback id is answered.
        dispatcher.dispatchMessageFromJS("""{"module":"slow","method":"later","callbackId":"cb_1"}""")
        late!!.invoke(JSONObject().put("page", "new"))
        assertEquals(1, scripts.size)
        assertEquals("new", sent().getJSONObject("data").getString("page"))
    }
}
