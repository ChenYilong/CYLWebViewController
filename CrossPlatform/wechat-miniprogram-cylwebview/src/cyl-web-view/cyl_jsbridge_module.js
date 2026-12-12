/*
 * [EN] A JSBridge module (CYLJSBridgeModule) is a plain object; the page calls
 *      window.CYLJSBridge.call(moduleName, method, data, callback):
 *
 *        {
 *          moduleName: 'demo',
 *          // method(params, responseCallback): params is the page's data object or null; responseCallback is null
 *          // when the page gave no callback, else a function that takes the answer (an object, or nothing).
 *          methods: { echo(params, responseCallback) { if (responseCallback) responseCallback(params) } },
 *          // optional: sends a method of this module to another one, one level only, as on iOS and Android.
 *          methodInvokeMapper: { oldName: 'otherModule.newName' },
 *          // optional: runs the methods, methodInvokeExecutor(run); absent is "at once" (Android: the main thread).
 *          methodInvokeExecutor: (run) => setTimeout(run, 0),
 *        }
 *
 * [CN] JSBridge 模块（CYLJSBridgeModule）是一个普通对象；页面通过 window.CYLJSBridge.call(moduleName, method, data, callback) 调用。
 *      methods 中的方法签名为 method(params, responseCallback)：params 为页面传来的对象或 null；页面未传回调时
 *      responseCallback 为 null。methodInvokeMapper（可选）把本模块的方法映射到其他模块，与 iOS、Android 相同，只映射一层。
 *      methodInvokeExecutor（可选）决定方法在何处执行；不提供则立即执行（Android 上为主线程）。
 */

/**
 * [EN] The modules of one engine, by name. Registering a name again replaces the module.
 * [CN] 一个引擎的全部模块，按名称索引。同名再次注册会替换。
 */
class CYLJSBridgeModuleRegister {
  constructor() {
    this._modules = new Map()
  }

  registerModule(module) {
    this._modules.set(module.moduleName, module)
  }

  /** [EN] The module, or null. [CN] 返回模块；没有则为 null。 */
  getModule(moduleName) {
    return this._modules.get(moduleName) || null
  }
}

module.exports = { CYLJSBridgeModuleRegister }
