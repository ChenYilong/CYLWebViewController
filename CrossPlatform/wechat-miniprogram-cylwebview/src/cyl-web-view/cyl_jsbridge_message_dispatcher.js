/*
 * [EN] Routes messages between the page and the modules; the JavaScript twin of the Android class of the same name
 *      (Example-Android/cylwebview, CYLJSBridgeMessageDispatcher.kt), with the same behaviour. It uses no Mini Program
 *      API, so it is tested with node --test. The message formats are those of the iOS core: the page sends
 *      {module, method, data, callbackId}; native answers {messageType: "callback", callbackId, data} or sends
 *      {messageType: "event", eventName, data}.
 *      One difference from Android: a Mini Program cannot run script in the page, so the dispatcher hands the message
 *      object to sendToPage instead of a script; the engine puts it in the hash of the web-view's src.
 * [CN] 在页面与模块之间分发消息；与 Android 的同名类行为一致。不使用任何小程序 API，可用 node --test 测试。消息格式与 iOS 核心一致。
 *      与 Android 的一处不同：小程序无法在页面中执行脚本，因此分发器把消息对象交给 sendToPage，而不是一段脚本；
 *      引擎再把它放进 web-view 的 src 的 hash 中。
 */

function cylIsObject(value) {
  return value !== null && typeof value === 'object' && !Array.isArray(value)
}

function cylText(value) {
  return value === undefined || value === null ? '' : String(value)
}

/**
 * [EN] The data of an answer that reports a failure, the same on every platform that is not iOS:
 *      {error: "moduleNotFound" | "methodNotFound" | "failed", message} (docs/CrossPlatform.md, "Failures").
 * [CN] 报告失败的应答数据，非 iOS 各平台一致：{error: "moduleNotFound" | "methodNotFound" | "failed", message}。
 */
function cylJSBridgeError(error, message) {
  return { error, message }
}

function cylOwn(object, key) {
  return cylIsObject(object) && Object.prototype.hasOwnProperty.call(object, key) ? object[key] : undefined
}

class CYLJSBridgeMessageDispatcher {
  /**
   * @param moduleRegister CYLJSBridgeModuleRegister
   * @param mainExecutor [EN] mainExecutor(run): runs module methods that name no executor.
   *                     [CN] mainExecutor(run)：执行未指定 executor 的模块方法。
   * @param sendToPage [EN] sendToPage(message): delivers one message object to the page.
   *                   [CN] sendToPage(message)：把一条消息对象送往页面。
   */
  constructor(moduleRegister, mainExecutor, sendToPage) {
    this._moduleRegister = moduleRegister
    this._mainExecutor = mainExecutor
    this._sendToPage = sendToPage
    /**
     * [EN] Called with the first message of each page (the bridge of that page is ready): the first message at all,
     *      and the first one after every pageStarted().
     * [CN] 每个页面的第一条消息到达时调用（该页面的桥已就绪）：即最初的第一条消息，以及每次 pageStarted() 之后的第一条。
     */
    this.onFirstMessage = null
    this._receivedMessage = false
  }

  /** [EN] Another page is shown: its first message makes the bridge ready again. [CN] 已显示另一个页面：它的第一条消息会再次触发桥就绪。 */
  pageStarted() {
    this._receivedMessage = false
  }

  /** [EN] A message the page posted, as JSON text. [CN] 页面发来的消息（JSON 文本）。 */
  dispatchMessageFromJS(messageJson) {
    const message = this._parse(messageJson)
    if (!message) return
    if (!this._receivedMessage) {
      this._receivedMessage = true
      if (this.onFirstMessage) this.onFirstMessage()
    }
    const callbackId = cylText(message.callbackId)
    const callback = callbackId === '' ? null : (responseData) => {
      this._sendToPage({
        messageType: 'callback',
        callbackId,
        data: responseData === undefined ? null : responseData,
      })
    }
    this._invoke(cylText(message.module), cylText(message.method), message.data, callback, false)
  }

  /** [EN] A call from Mini Program code into a module. [CN] 小程序代码对模块的调用。 */
  dispatchCall(module, method, data, callback) {
    this._invoke(module, method, data, callback || null, false)
  }

  /** [EN] Sends an event to the page: window.CYLJSBridge.on(eventName, callback). [CN] 向页面发送事件。 */
  dispatchEvent(eventName, data) {
    this._sendToPage({ messageType: 'event', eventName, data: data === undefined ? null : data })
  }

  /**
   * [EN] A sync call, as on Android: the JSON text {module, method, data}; the method runs at once and must call its
   *      callback before it returns. Returns the JSON text of the answer, or null (no module, no answer, an empty
   *      answer). A web-view page cannot reach this: the Mini Program has no hook for window.prompt. It is here for
   *      Mini Program code and so that the dispatcher is the same on every platform.
   * [CN] 同步调用，与 Android 相同：参数为 JSON 文本 {module, method, data}；方法立即执行，且必须在返回前调用回调。
   *      返回应答的 JSON 文本；无模块、无应答或应答为空时返回 null。web-view 中的页面无法调用到这里：小程序没有
   *      window.prompt 的钩子。保留它是为了供小程序代码使用，并使各平台的分发器一致。
   */
  handleSyncCall(text) {
    const message = this._parse(text)
    if (!message) return null
    let result = null
    this._invoke(cylText(message.module), cylText(message.method), message.data, (data) => { result = data }, true)
    return cylIsObject(result) && Object.keys(result).length > 0 ? JSON.stringify(result) : null
  }

  _parse(text) {
    if (typeof text !== 'string') return null
    try {
      const message = JSON.parse(text)
      return cylIsObject(message) ? message : null
    } catch (e) {
      return null
    }
  }

  _invoke(moduleName, methodName, data, callback, sync) {
    // [EN] A sync call keeps the iOS behaviour: no answer, the caller gets null. [CN] 同步调用保持 iOS 的行为：不应答，调用方得到 null。
    const fail = (error, message) => { if (!sync && callback) callback(cylJSBridgeError(error, message)) }
    if (moduleName === '' || methodName === '') return fail('moduleNotFound', 'the message names no module or no method')
    let module = this._moduleRegister.getModule(moduleName)
    if (!module) return fail('moduleNotFound', moduleName)
    let method = methodName
    const mapped = cylOwn(module.methodInvokeMapper, methodName)
    const parts = typeof mapped === 'string' ? mapped.split('.') : []
    if (parts.length === 2) {
      module = this._moduleRegister.getModule(parts[0])
      if (!module) return fail('moduleNotFound', parts[0])
      method = parts[1]
    }
    const name = cylText(module.moduleName) + '.' + method
    // [EN] Own properties only: "constructor" or "toString" are unknown methods. [CN] 只查自有属性："constructor"、"toString" 属于未知方法。
    const target = cylOwn(module.methods, method)
    if (typeof target !== 'function') return fail('methodNotFound', name)
    const params = cylIsObject(data) ? data : null
    // [EN] A method that throws is answered as failed: the page must not wait for ever. [CN] 方法抛出异常时按失败应答：页面不能一直等待。
    const run = () => {
      try {
        target.call(module.methods, params, callback)
      } catch (error) {
        fail('failed', name + ': ' + String(error))
      }
    }
    if (sync) {
      run()
    } else {
      (module.methodInvokeExecutor || this._mainExecutor)(run)
    }
  }
}

module.exports = { CYLJSBridgeMessageDispatcher, cylJSBridgeError }
