package com.cylwebview

import androidx.test.ext.junit.runners.AndroidJUnit4
import androidx.test.platform.app.InstrumentationRegistry
import com.facebook.react.bridge.BridgeReactContext
import com.facebook.react.uimanager.ThemedReactContext
import com.facebook.react.viewmanagers.CylwebviewViewManagerDelegate
import org.junit.Assert.assertEquals
import org.junit.Test
import org.junit.runner.RunWith

/**
 * [EN] The prop `keepsServerErrorPage`, set by its declared name through the generated delegate, reaches the container.
 * [CN] 属性 `keepsServerErrorPage` 以声明名经生成的 delegate 设置后到达容器。
 */
@RunWith(AndroidJUnit4::class)
class CylwebviewServerErrorPagePropTest {
  @Test
  @Suppress("DEPRECATION")
  fun thePropReachesTheContainerByItsName() {
    val instrumentation = InstrumentationRegistry.getInstrumentation()
    instrumentation.runOnMainSync {
      val app = instrumentation.targetContext
      val view = CylwebviewView(ThemedReactContext(BridgeReactContext(app), app, null, -1))
      val delegate = CylwebviewViewManagerDelegate(CylwebviewViewManager())
      assertEquals(false, view.keepsServerErrorPage)
      delegate.setProperty(view, "keepsServerErrorPage", true)
      assertEquals(true, view.keepsServerErrorPage)
      delegate.setProperty(view, "keepsServerErrorPage", null)
      assertEquals(false, view.keepsServerErrorPage)
      view.webView.destroy()
    }
  }
}
