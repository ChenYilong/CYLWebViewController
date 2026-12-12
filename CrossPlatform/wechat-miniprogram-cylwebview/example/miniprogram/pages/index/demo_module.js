/*
 * [EN] The module the shared demo page (Example-Shared/web/index.html) talks to; the same four methods as the
 *      Android example. engine is the CYLJSBridgeEngine of the cyl-web-view.
 * [CN] 共用演示页面（Example-Shared/web/index.html）所调用的模块；与 Android 示例相同的四个方法。engine 是 cyl-web-view 的 CYLJSBridgeEngine。
 */
function cylDemoModule(engine, deviceInfo, log) {
  return {
    moduleName: 'demo',
    methods: {
      echo(params, responseCallback) {
        if (responseCallback) responseCallback(params)
      },
      // [EN] Answered before it returns, as on the other platforms. [CN] 与其他平台相同，在返回前应答。
      deviceInfo(params, responseCallback) {
        if (responseCallback) responseCallback(Object.assign({ platform: 'wechat-miniprogram' }, deviceInfo()))
      },
      sendEvent(params) {
        engine.dispatchEvent((params && params.name) || 'demoEvent', { from: 'native' })
      },
      // [EN] The page's self-check; read it in the console of DevTools. [CN] 页面自检结果；在开发者工具的 console 中查看。
      report(params) {
        log('CYLWebViewDemo report ' + JSON.stringify(params))
      },
    },
  }
}

module.exports = { cylDemoModule }
