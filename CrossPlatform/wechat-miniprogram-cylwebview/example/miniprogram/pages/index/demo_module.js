/*
 * [EN] The module the shared demo page (Example-Shared/web/index.html) talks to; the same four methods as the
 *      Android example. engine is the CYLJSBridgeEngine of the cyl-web-view; onReport (optional) gets the self-check results.
 * [CN] 共用演示页面（Example-Shared/web/index.html）所调用的模块；与 Android 示例相同的四个方法。engine 是 cyl-web-view 的 CYLJSBridgeEngine；onReport（可选）接收自检结果。
 */
function cylDemoModule(engine, deviceInfo, log, onReport) {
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
        // [EN] The example shows it as a tag list on the Self-check page. [CN] 示例在 Self-check 页面把它显示为标签列表。
        if (onReport && params) onReport(params)
      },
    },
  }
}

module.exports = { cylDemoModule }
