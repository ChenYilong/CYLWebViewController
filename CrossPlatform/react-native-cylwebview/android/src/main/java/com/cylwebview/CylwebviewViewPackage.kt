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

  // [EN] The HTTPDNS switch, the host control and the local server are classic native modules (`NativeModules.CYLWebViewHttpDns`, `CYLWebViewHostControl`, `CYLLocalServer`). [CN] HTTPDNS 开关、宿主控制与本地服务器是经典原生模块。
  override fun getModule(name: String, reactContext: ReactApplicationContext): NativeModule? =
    when (name) {
      CYLWebViewHttpDnsModule.NAME -> CYLWebViewHttpDnsModule(reactContext)
      CYLWebViewHostControlModule.NAME -> CYLWebViewHostControlModule(reactContext)
      CYLLocalServerModule.NAME -> CYLLocalServerModule(reactContext)
      else -> null
    }

  override fun getReactModuleInfoProvider() = ReactModuleInfoProvider {
    mapOf(
      CYLWebViewHttpDnsModule.NAME to ReactModuleInfo(
        CYLWebViewHttpDnsModule.NAME, CYLWebViewHttpDnsModule::class.java.name, false, false, false, false
      ),
      CYLWebViewHostControlModule.NAME to ReactModuleInfo(
        CYLWebViewHostControlModule.NAME, CYLWebViewHostControlModule::class.java.name, false, false, false, false
      ),
      CYLLocalServerModule.NAME to ReactModuleInfo(
        CYLLocalServerModule.NAME, CYLLocalServerModule::class.java.name, false, false, false, false
      ),
    )
  }
}
