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

  // [EN] The HTTPDNS switch is a classic native module (`NativeModules.CYLWebViewHttpDns`). [CN] HTTPDNS 开关是经典原生模块。
  override fun getModule(name: String, reactContext: ReactApplicationContext): NativeModule? =
    if (name == CYLWebViewHttpDnsModule.NAME) CYLWebViewHttpDnsModule(reactContext) else null

  override fun getReactModuleInfoProvider() = ReactModuleInfoProvider {
    mapOf(
      CYLWebViewHttpDnsModule.NAME to ReactModuleInfo(
        CYLWebViewHttpDnsModule.NAME, CYLWebViewHttpDnsModule::class.java.name, false, false, false, false
      )
    )
  }
}
