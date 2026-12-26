package com.cyl.webview

import android.app.Activity
import android.content.Context
import android.content.ContextWrapper
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Bundle
import android.webkit.ValueCallback
import android.webkit.WebChromeClient
import android.widget.FrameLayout
import androidx.activity.result.ActivityResultRegistry
import androidx.activity.result.ActivityResultRegistryOwner
import androidx.activity.result.contract.ActivityResultContract
import androidx.core.app.ActivityOptionsCompat
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.LifecycleOwner
import androidx.lifecycle.LifecycleRegistry
import androidx.test.ext.junit.runners.AndroidJUnit4
import androidx.test.platform.app.InstrumentationRegistry
import com.cyl.webview.CYLWebViewTestSupport.onMain
import com.cyl.webview.CYLWebViewTestSupport.waitUntil
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith

/**
 * [EN] The file chooser with a registry of its own: which activity opens it, the modes that open none, and what stays
 *      registered afterwards. No real picker is shown.
 * [CN] 用自带 registry 测试文件选择器：由哪个 Activity 打开、哪些模式不打开、之后残留什么注册。不显示真实的选择器。
 */
@RunWith(AndroidJUnit4::class)
class CYLFileChooserInstrumentedTest {
    private val app: Context = InstrumentationRegistry.getInstrumentation().targetContext

    /** [EN] A stand-in for an activity: a context with a lifecycle and a result registry. [CN] Activity 的替身：带生命周期与结果 registry 的 context。 */
    private class Owner(base: Context) : ContextWrapper(base), ActivityResultRegistryOwner, LifecycleOwner {
        val launched = mutableListOf<Int>()
        val states = LifecycleRegistry.createUnsafe(this).apply { currentState = Lifecycle.State.CREATED }
        override val lifecycle: Lifecycle get() = states
        override val activityResultRegistry: ActivityResultRegistry = object : ActivityResultRegistry() {
            override fun <I, O> onLaunch(requestCode: Int, contract: ActivityResultContract<I, O>, input: I, options: ActivityOptionsCompat?) {
                launched.add(requestCode)
            }
        }
    }

    private class Params(private val chosenMode: Int) : WebChromeClient.FileChooserParams() {
        override fun getMode() = chosenMode
        override fun getAcceptTypes() = emptyArray<String>()
        override fun isCaptureEnabled() = false
        override fun getTitle(): CharSequence? = null
        override fun getFilenameHint(): String? = null
        override fun createIntent() = Intent()
    }

    private fun open(webView: CYLWebView, mode: Int, answers: MutableList<Array<Uri>?>) =
        CYLFileChooser.open(webView, ValueCallback { answers.add(it) }, Params(mode))

    @Test
    fun aDestroyedActivityIsPassedOverForTheLiveParent() = onMain {
        val gone = Owner(app)
        gone.states.currentState = Lifecycle.State.DESTROYED
        val live = Owner(app)
        val webView = CYLWebView(gone)
        FrameLayout(live).addView(webView)
        val answers = mutableListOf<Array<Uri>?>()
        open(webView, WebChromeClient.FileChooserParams.MODE_OPEN, answers)
        assertEquals(1, live.launched.size)
        assertEquals(0, gone.launched.size)
        assertTrue(answers.isEmpty())
        webView.destroy()
    }

    @Test
    fun theSaveModeAnswersNothingAndOpensNoChooser() = onMain {
        val live = Owner(app)
        val webView = CYLWebView(live)
        val answers = mutableListOf<Array<Uri>?>()
        open(webView, 3, answers)
        assertEquals(0, live.launched.size)
        assertEquals(listOf<Array<Uri>?>(null), answers)
        webView.destroy()
    }

    // [EN] The step that turns the received Uri into what the page gets. [CN] 把收到的 Uri 变成页面所得内容的那一步。
    @Test
    fun anAddressOfThisAppsProviderDoesNotReachThePage() {
        val own = app.packageManager.getPackageInfo(app.packageName, PackageManager.GET_PROVIDERS).providers!!.first().authority.substringBefore(';')
        fun chosen(address: Uri): Array<Uri>? {
            val live = onMain { Owner(app) }
            val webView = onMain { CYLWebView(live) }
            val answers = java.util.concurrent.CopyOnWriteArrayList<Array<Uri>?>()
            onMain {
                open(webView, WebChromeClient.FileChooserParams.MODE_OPEN, answers)
                live.activityResultRegistry.dispatchResult(live.launched.last(), Activity.RESULT_OK, Intent().setData(address))
            }
            assertTrue(waitUntil { answers.size == 1 })
            onMain { webView.destroy() }
            return answers.single()
        }
        assertEquals(null, chosen(Uri.Builder().scheme("content").encodedAuthority("$own/root/file?").build()))
        assertEquals(listOf("content://nobody.example/x"), chosen(Uri.parse("content://nobody.example/x"))?.map { it.toString() })
    }

    @Test
    fun fiftyPicksLeaveNoKeyBehind() {
        val live = onMain { Owner(app) }
        val webView = onMain { CYLWebView(live) }
        val answers = mutableListOf<Array<Uri>?>()
        onMain {
            repeat(50) {
                open(webView, WebChromeClient.FileChooserParams.MODE_OPEN, answers)
                live.activityResultRegistry.dispatchResult(live.launched.last(), 0, null)
            }
        }
        assertEquals(50, answers.size)
        // [EN] The unregister is posted after each result. [CN] 注销在每个结果之后延后执行。
        fun keys(): Int = onMain {
            val state = Bundle()
            live.activityResultRegistry.onSaveInstanceState(state)
            state.getStringArrayList("KEY_COMPONENT_ACTIVITY_REGISTERED_KEYS")?.size ?: 0
        }
        assertTrue("${keys()} keys are left", waitUntil { keys() == 0 })
        onMain { webView.destroy() }
    }
}
