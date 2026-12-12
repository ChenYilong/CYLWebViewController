/*
 * [EN] The classes of the package, for Mini Program code that needs them without the component:
 *      require('cyl-web-view-controller-miniprogram').
 * [CN] 本包的类，供不经组件而直接使用的小程序代码引用：require('cyl-web-view-controller-miniprogram')。
 */
const { CYLJSBridgeModuleRegister } = require('./cyl-web-view/cyl_jsbridge_module')
const { CYLJSBridgeMessageDispatcher } = require('./cyl-web-view/cyl_jsbridge_message_dispatcher')
const { CYLJSBridgeEngine } = require('./cyl-web-view/cyl_jsbridge_engine')
const { cylEncodeHash, cylDecodeHash, cylStripHash } = require('./cyl-web-view/cyl_jsbridge_hash')
const { cylAddressForInput, cylAddressOfPage } = require('./core/cyl_web_address')
const { CYLWebAddressHistory, CYLWebAddressMemoryCache } = require('./core/cyl_web_address_history')

module.exports = {
  CYLJSBridgeModuleRegister,
  CYLJSBridgeMessageDispatcher,
  CYLJSBridgeEngine,
  cylEncodeHash,
  cylDecodeHash,
  cylStripHash,
  cylAddressForInput,
  cylAddressOfPage,
  CYLWebAddressHistory,
  CYLWebAddressMemoryCache,
}
