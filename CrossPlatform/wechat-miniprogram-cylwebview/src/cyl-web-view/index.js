/*
 * [EN] cyl-web-view: a web-view with a JSBridge engine (iOS and Android: CYLWebView).
 *
 *        <cyl-web-view id="web" src="{{url}}" modules="{{modules}}" bind:bridgeready="onBridgeReady" />
 *
 *      Properties: src (the page; its own hash is replaced once the first message is sent to the page) and modules
 *      (a list of module objects, see cyl_jsbridge_module.js). Modules can also be registered in code, as on Android:
 *      this.selectComponent('#web').engine.moduleRegister.registerModule(module).
 *      Events: bridgeready (the first batch of the page's messages arrived), message (detail.data: what the page
 *      posted that is not a bridge message), load and error (those of the web-view).
 *      Method: dispatchEvent(eventName, data).
 *      The limits are in cyl_jsbridge_engine.js and in the README.
 * [CN] cyl-web-view：带 JSBridge 引擎的 web-view（iOS、Android：CYLWebView）。
 *      属性：src（页面地址；向页面发出第一条消息后，它自带的 hash 会被替换）、modules（模块对象列表，见 cyl_jsbridge_module.js）。
 *      也可以像 Android 一样用代码注册模块：this.selectComponent('#web').engine.moduleRegister.registerModule(module)。
 *      事件：bridgeready（页面的第一批消息已到达）、message（detail.data：页面发来的非桥消息）、load 与 error（web-view 原有事件）。
 *      方法：dispatchEvent(eventName, data)。限制见 cyl_jsbridge_engine.js 与 README。
 */
const { CYLJSBridgeEngine } = require('./cyl_jsbridge_engine')
const { cylStripHash } = require('./cyl_jsbridge_hash')

Component({
  properties: {
    src: { type: String, value: '' },
    modules: { type: Array, value: [] },
  },

  data: {
    currentSrc: '',
  },

  lifetimes: {
    created() {
      this.getEngine()
    },
    detached() {
      // [EN] The page is gone with the web-view: answers have nowhere to go. [CN] 页面随 web-view 一起销毁，应答已无处可送。
      this.getEngine().onHashChange = null
    },
  },

  observers: {
    src(src) {
      this._setPageUrl(src)
      const hash = this.getEngine().hash
      this.setData({ currentSrc: hash && this._pageUrl ? this._pageUrl + '#' + hash : src })
    },
    modules(modules) {
      (modules || []).forEach((module) => this.getEngine().moduleRegister.registerModule(module))
    },
  },

  methods: {
    /** [EN] The engine of this web-view, also this.engine. [CN] 本 web-view 的引擎，也可用 this.engine 访问。 */
    getEngine() {
      if (!this.engine) {
        this.engine = new CYLJSBridgeEngine()
        this.engine.bridgeReadyCallback = () => this.triggerEvent('bridgeready')
        // [EN] Only the hash changes, so the page is expected to stay loaded and to get a hashchange event.
        // [CN] 只改变 hash，预期页面不会重新加载，并收到 hashchange 事件。
        this.engine.onHashChange = (hash) => {
          if (this._pageUrl) this.setData({ currentSrc: this._pageUrl + '#' + hash })
        }
      }
      return this.engine
    },

    dispatchEvent(eventName, data) {
      this.getEngine().dispatchEvent(eventName, data)
    },

    onMessage(event) {
      const others = this.getEngine().handleWebViewMessages(event.detail && event.detail.data)
      if (others.length) this.triggerEvent('message', { data: others })
    },

    onLoad(event) {
      // [EN] The user may have followed a link: the hash must be added to the page that is shown, not to the first one.
      // [CN] 用户可能已点击链接跳转：hash 要加在当前显示的页面上，而不是最初的页面。
      if (event.detail && event.detail.src) this._setPageUrl(event.detail.src)
      this.triggerEvent('load', event.detail)
    },

    onError(event) {
      this.triggerEvent('error', event.detail)
    },

    _setPageUrl(url) {
      const pageUrl = cylStripHash(url)
      if (pageUrl === this._pageUrl) return
      this._pageUrl = pageUrl
      this.getEngine().reset()
    },
  },
})
