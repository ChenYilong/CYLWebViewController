'use strict'
/*
 * [EN] The whole loop without WeChat: the real bridge script of the iOS core (the synced file of the Android package)
 *      and h5/CYLJSBridgeMiniProgram.js run in a fake page; wx.miniProgram.postMessage is a queue; the engine with the
 *      example's demo module takes the queue and its hash is given back to the page. What WeChat itself does (when
 *      bindmessage fires, that a hash-only change of src keeps the page) is assumed here, not tested.
 * [CN] 不经微信的完整回路：在模拟页面中运行 iOS 核心的真实桥接脚本（Android 包中的同步文件）与 h5/CYLJSBridgeMiniProgram.js；
 *      wx.miniProgram.postMessage 是一个队列；带示例 demo 模块的引擎处理队列，再把它的 hash 交还页面。
 *      微信自身的行为（bindmessage 何时触发、仅改 hash 不重载页面）在此是假设，未被测试。
 */
const test = require('node:test')
const assert = require('node:assert')
const fs = require('fs')
const path = require('path')
const vm = require('vm')
const { CYLJSBridgeEngine } = require('../src/cyl-web-view/cyl_jsbridge_engine')
const { cylDemoModule } = require('../example/miniprogram/pages/index/demo_module')

const root = path.join(__dirname, '..', '..', '..')
const bridgeScript = path.join(root, 'Example-Android/cylwebview/src/main/assets/cylwebview/CYLJSBridge.js')
const h5Script = path.join(__dirname, '..', 'h5', 'CYLJSBridgeMiniProgram.js')

function page() {
  const queue = []
  const dialogs = []
  const listeners = { window: {}, document: {} }
  function Doc() {}
  const cookies = []
  Object.defineProperty(Doc.prototype, 'cookie', { configurable: true, get() { return cookies.join('; ') }, set(v) { cookies.push(v) } })
  const document = new Doc()
  Object.assign(document, {
    createEvent() { return { initEvent(name) { this.type = name } } },
    dispatchEvent(e) { (listeners.document[e.type] || []).forEach((fn) => fn(e)) },
    addEventListener(name, fn) { (listeners.document[name] = listeners.document[name] || []).push(fn) },
    querySelectorAll() { return [] }, getElementsByTagName() { return [] },
    createElement() { return { setAttribute() {}, style: {} } },
  })
  const window = {
    document, Document: Doc, HTMLDocument: Doc, console,
    location: { href: 'https://example.com/a', origin: 'https://example.com', hash: '' },
    navigator: { userAgent: 'Mozilla/5.0 MicroMessenger/8.0 miniProgram' },
    addEventListener(name, fn) { (listeners.window[name] = listeners.window[name] || []).push(fn) },
    postMessage() {},
    setTimeout, clearTimeout, JSON, Promise, Date, Math,
    XMLHttpRequest: function () {}, FormData: function () {}, Blob: function () {}, File: function () {},
    FileReader: function () {}, Event: function () {}, HTMLFormElement: function () {}, HTMLIFrameElement: function () {},
    Element: function () {}, Node: function () {},
    prompt(key, text) { dialogs.push([key, text]); return null },
    wx: { miniProgram: { postMessage(message) { queue.push(message.data) } } },
  }
  window.window = window; window.self = window; window.top = window; window.parent = window
  const context = vm.createContext(window)
  vm.runInContext(fs.readFileSync(h5Script, 'utf8'), context, { filename: 'CYLJSBridgeMiniProgram.js' })
  vm.runInContext(fs.readFileSync(bridgeScript, 'utf8'), context, { filename: 'CYLJSBridge.js' })
  return {
    window, dialogs,
    takeQueue() { return queue.splice(0) },
    setHash(hash) { window.location.hash = '#' + hash; (listeners.window.hashchange || []).forEach((fn) => fn()) },
  }
}

test('the demo page flow: call, event and report go round; syncCall is null without a dialog', () => {
  const p = page()
  const logs = []
  const engine = new CYLJSBridgeEngine()
  let ready = 0
  engine.bridgeReadyCallback = () => { ready++ }
  engine.onHashChange = (hash) => p.setHash(hash)
  engine.moduleRegister.registerModule(cylDemoModule(engine, () => ({ model: 'test' }), (text) => logs.push(text)))

  // what Example-Shared/web/index.html does when it loads
  const bridge = p.window.CYLJSBridge
  assert.ok(bridge, 'window.CYLJSBridge')
  assert.strictEqual(p.window.CYLJSBridge, bridge)
  let echoed
  let eventData
  let info
  bridge.on('demoEvent', (data) => { eventData = data; bridge.call('demo', 'report', { call: true, event: true }) })
  bridge.call('demo', 'echo', { text: 'hello "bridge" \n 你好' }, (data) => { echoed = data })
  bridge.call('demo', 'deviceInfo', {}, (data) => { info = data })
  assert.strictEqual(bridge.syncCall('demo', 'deviceInfo', {}), null)
  assert.deepStrictEqual(p.dialogs, [], 'window.prompt of the web view was not called')
  bridge.call('demo', 'sendEvent', { name: 'demoEvent' })

  // nothing has reached the Mini Program yet: WeChat holds the queue until a share, a back or a destroy
  assert.strictEqual(ready, 0)
  assert.strictEqual(echoed, undefined)

  // the user shares: bindmessage gives the queue
  const first = p.takeQueue()
  assert.deepStrictEqual(JSON.parse(first[0].cyljsbridge), { module: 'cookie', method: 'bridgeReady', data: {}, callbackId: null })
  assert.deepStrictEqual(engine.handleWebViewMessages(first), [])
  assert.strictEqual(ready, 1)
  assert.deepStrictEqual(echoed, { text: 'hello "bridge" \n 你好' })
  assert.deepStrictEqual(info, { platform: 'wechat-miniprogram', model: 'test' })
  assert.deepStrictEqual(eventData, { from: 'native' })

  // the report the page sent on the event waits for the next delivery
  assert.deepStrictEqual(logs, [])
  engine.handleWebViewMessages(p.takeQueue())
  assert.deepStrictEqual(logs, ['CYLWebViewDemo report {"call":true,"event":true}'])
})

test('a callback runs once even when the hash is read again', () => {
  const p = page()
  const engine = new CYLJSBridgeEngine()
  engine.onHashChange = (hash) => p.setHash(hash)
  engine.moduleRegister.registerModule(cylDemoModule(engine, () => ({}), () => {}))
  let count = 0
  p.window.CYLJSBridge.call('demo', 'echo', {}, () => { count++ })
  engine.handleWebViewMessages(p.takeQueue())
  p.setHash(engine.hash)
  engine.dispatchEvent('other', {})
  assert.strictEqual(count, 1)
})
