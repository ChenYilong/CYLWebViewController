package com.cylwebview

import com.facebook.react.bridge.ReadableArray
import com.facebook.react.bridge.ReadableMap
import com.facebook.react.module.annotations.ReactModule
import com.facebook.react.uimanager.SimpleViewManager
import com.facebook.react.uimanager.ThemedReactContext
import com.facebook.react.uimanager.ViewManagerDelegate
import com.facebook.react.uimanager.annotations.ReactProp
import com.facebook.react.viewmanagers.CylwebviewViewManagerDelegate
import com.facebook.react.viewmanagers.CylwebviewViewManagerInterface

@ReactModule(name = CylwebviewViewManager.NAME)
class CylwebviewViewManager : SimpleViewManager<CylwebviewView>(), CylwebviewViewManagerInterface<CylwebviewView> {
  private val delegate: ViewManagerDelegate<CylwebviewView> = CylwebviewViewManagerDelegate(this)

  override fun getDelegate(): ViewManagerDelegate<CylwebviewView> = delegate

  override fun getName(): String = NAME

  public override fun createViewInstance(context: ThemedReactContext): CylwebviewView = CylwebviewView(context)

  @ReactProp(name = "source")
  override fun setSource(view: CylwebviewView?, value: ReadableMap?) {
    view?.applySource(value)
  }

  @ReactProp(name = "moduleMethods")
  override fun setModuleMethods(view: CylwebviewView?, value: ReadableArray?) {
    view?.applyModuleMethods((0 until (value?.size() ?: 0)).map { value?.getString(it).orEmpty() })
  }

  @ReactProp(name = "ajaxSameSiteHosts")
  override fun setAjaxSameSiteHosts(view: CylwebviewView?, value: ReadableArray?) {
    view?.applyAjaxSameSiteHosts((0 until (value?.size() ?: 0)).mapNotNull { value?.getString(it) }.toSet())
  }

  @ReactProp(name = "ajaxMaxResponseBytes", defaultDouble = 0.0)
  override fun setAjaxMaxResponseBytes(view: CylwebviewView?, value: Double) {
    view?.applyAjaxMaxResponseBytes(value.toLong())
  }

  @ReactProp(name = "addressBarVisible", defaultBoolean = true)
  override fun setAddressBarVisible(view: CylwebviewView?, value: Boolean) {
    view?.applyAddressBarVisible(value)
  }

  @ReactProp(name = "refreshEnabled", defaultBoolean = true)
  override fun setRefreshEnabled(view: CylwebviewView?, value: Boolean) {
    view?.applyRefreshEnabled(value)
  }

  @ReactProp(name = "keepsServerErrorPage", defaultBoolean = false)
  override fun setKeepsServerErrorPage(view: CylwebviewView?, value: Boolean) {
    view?.keepsServerErrorPage = value
  }

  @ReactProp(name = "addressBarEditable", defaultBoolean = true)
  override fun setAddressBarEditable(view: CylwebviewView?, value: Boolean) {
    view?.addressBarEditable = value
  }

  // [EN] The page loads after all props of the update are applied. [CN] 页面在本次更新的全部属性应用之后加载。
  override fun onAfterUpdateTransaction(view: CylwebviewView) {
    super.onAfterUpdateTransaction(view)
    view.loadSourceIfChanged()
  }

  override fun loadUrl(view: CylwebviewView?, url: String?) {
    if (url != null) view?.loadUrl(url)
  }

  override fun loadAddress(view: CylwebviewView?, text: String?) {
    if (text != null) view?.loadAddress(text)
  }

  override fun goBack(view: CylwebviewView?) {
    view?.goBack()
  }

  override fun reload(view: CylwebviewView?) {
    view?.reload()
  }

  override fun stopLoading(view: CylwebviewView?) {
    view?.stopLoading()
  }

  override fun dispatchEvent(view: CylwebviewView?, eventName: String?, data: String?) {
    if (eventName != null) view?.dispatchEventToPage(eventName, data)
  }

  override fun respond(view: CylwebviewView?, callbackId: String?, data: String?) {
    if (callbackId != null) view?.respond(callbackId, data)
  }

  override fun onDropViewInstance(view: CylwebviewView) {
    super.onDropViewInstance(view)
    view.drop()
  }

  override fun getExportedCustomDirectEventTypeConstants(): MutableMap<String, Any> = mutableMapOf(
    "topBridgeMessage" to mapOf("registrationName" to "onBridgeMessage"),
    "topBridgeReady" to mapOf("registrationName" to "onBridgeReady"),
    "topAddressChange" to mapOf("registrationName" to "onAddressChange"),
    "topHistoryChange" to mapOf("registrationName" to "onHistoryChange"),
    "topAddressBarPress" to mapOf("registrationName" to "onAddressBarPress"),
    "topLoadStateChange" to mapOf("registrationName" to "onLoadStateChange"),
  )

  companion object {
    const val NAME = "CylwebviewView"
  }
}
