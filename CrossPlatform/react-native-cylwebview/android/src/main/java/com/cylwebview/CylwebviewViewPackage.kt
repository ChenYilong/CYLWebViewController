package com.cylwebview

import com.facebook.react.BaseReactPackage
import com.facebook.react.bridge.NativeModule
import com.facebook.react.bridge.ReactApplicationContext
import com.facebook.react.module.model.ReactModuleInfo
import com.facebook.react.module.model.ReactModuleInfoProvider
import com.facebook.react.uimanager.ViewManager

class CylwebviewViewPackage : BaseReactPackage() {
  override fun createViewManagers(reactContext: ReactApplicationContext): List<ViewManager<*, *>> {
    return listOf(CylwebviewViewManager())
  }

  // [EN] The HTTPDNS switch and the host control are classic native modules (`NativeModules.CYLWebViewHttpDns`, `CYLWebViewHostControl`). [CN] HTTPDNS 开关与宿主控制是经典原生模块。
  override fun getModule(name: String, reactContext: ReactApplicationContext): NativeModule? =
    when (name) {
      CYLWebViewHttpDnsModule.NAME -> CYLWebViewHttpDnsModule(reactContext)
      CYLWebViewHostControlModule.NAME -> CYLWebViewHostControlModule(reactContext)
      else -> null
    }

  override fun getReactModuleInfoProvider() = ReactModuleInfoProvider {
    mapOf(
      CYLWebViewHttpDnsModule.NAME to ReactModuleInfo(
        CYLWebViewHttpDnsModule.NAME, CYLWebViewHttpDnsModule::class.java.name, false, false, false, false
      ),
      CYLWebViewHostControlModule.NAME to ReactModuleInfo(
        CYLWebViewHostControlModule.NAME, CYLWebViewHostControlModule::class.java.name, false, false, false, false
      )
    )
  }
}
