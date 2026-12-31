package com.cyl.webview.flutter_cylwebview

import io.flutter.embedding.engine.plugins.activity.ActivityPluginBinding
import io.flutter.plugin.common.PluginRegistry
import java.lang.reflect.Proxy
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

// [EN] The plugin's file chooser for an activity without a registry: one open request, answered once.
// [CN] 插件为没有 registry 的 Activity 提供的文件选择器：同时只有一个请求，只应答一次。
class CYLFlutterFileChooserTest {
    private val answers = ArrayList<String>()

    @Test
    fun theResultOfTheOpenRequestAnswersItOnce() {
        val waiter = CYLFlutterResultWaiter("nothing")
        val code = waiter.begin { answers.add(it) }
        assertTrue(waiter.deliver(code) { "file" })
        assertTrue(waiter.deliver(code) { "again" })
        waiter.end()
        assertEquals(listOf("file"), answers)
        assertTrue(code in 0..0xFFFF)
    }

    @Test
    fun aSecondRequestEndsTheFirstAndALateResultOfItIsDropped() {
        val waiter = CYLFlutterResultWaiter("nothing")
        val first = waiter.begin { answers.add("first $it") }
        val second = waiter.begin { answers.add("second $it") }
        assertEquals(listOf("first nothing"), answers)
        assertTrue(waiter.deliver(first) { "old file" })
        assertTrue(waiter.deliver(second) { "new file" })
        assertEquals(listOf("first nothing", "second new file"), answers)
    }

    @Test
    fun anotherPluginsResultIsNotTaken() {
        val waiter = CYLFlutterResultWaiter("nothing")
        waiter.begin { answers.add(it) }
        assertFalse(waiter.deliver(2342) { throw AssertionError("not ours") })
        assertEquals(emptyList<String>(), answers)
    }

    @Test
    fun aDetachFromTheActivityEndsTheOpenRequestWithNothing() {
        val listeners = ArrayList<Any?>()
        val binding = Proxy.newProxyInstance(javaClass.classLoader, arrayOf(ActivityPluginBinding::class.java)) { _, method, args ->
            if (method.name == "addActivityResultListener") listeners.add(args[0])
            if (method.name == "removeActivityResultListener") listeners.remove(args[0])
            null
        } as ActivityPluginBinding
        val chooser = CYLFlutterFileChooser()
        chooser.attach(binding)
        assertEquals(listOf<Any?>(chooser as PluginRegistry.ActivityResultListener), listeners)
        chooser.results.begin { answers.add("answered ${it.size}") }
        chooser.detach()
        assertEquals(listOf("answered 0"), answers)
        assertEquals(emptyList<Any?>(), listeners)
    }
}
