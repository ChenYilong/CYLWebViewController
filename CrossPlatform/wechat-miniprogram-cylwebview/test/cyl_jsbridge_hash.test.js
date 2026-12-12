'use strict'
/*
 * [EN] The hash channel: the encoding (Mini Program side), the engine's outbox, and the page-side file run in a fake
 *      window, which decodes with its own code.
 * [CN] hash 通道：小程序端的编码、引擎的待送队列，以及在模拟 window 中运行的页面端文件（它用自己的代码解码）。
 */
const test = require('node:test')
const assert = require('node:assert')
const fs = require('fs')
const path = require('path')
const vm = require('vm')
const { cylEncodeHash, cylDecodeHash, cylStripHash, cylPageFragment, cylJoinFragment } = require('../src/cyl-web-view/cyl_jsbridge_hash')
const { CYLJSBridgeEngine, CYL_MAX_PENDING } = require('../src/cyl-web-view/cyl_jsbridge_engine')

const h5 = fs.readFileSync(path.join(__dirname, '..', 'h5', 'CYLJSBridgeMiniProgram.js'), 'utf8')

/** A page that loaded the h5 file; the bridge is a stub that records what it is given. */
function fakePage(options) {
  options = options || {}
  const listeners = { window: {}, document: {} }
  const posted = []
  const handled = []
  const prompts = []
  const replaced = []
  const store = options.storage || {}
  const window = {
    location: { hash: options.hash || '', href: 'https://example.com/page.html' + (options.hash || '') },
    history: {
      state: null,
      replaceState(state, title, url) {
        replaced.push(url)
        window.location.hash = url.charAt(0) === '#' ? url : ''
      },
    },
    sessionStorage: {
      getItem(key) { return Object.prototype.hasOwnProperty.call(store, key) ? store[key] : null },
      setItem(key, value) { store[key] = String(value) },
    },
    navigator: { userAgent: options.userAgent === undefined ? 'Mozilla/5.0 MicroMessenger/8.0 miniProgram' : options.userAgent },
    console: { log() {} },
    prompt(message, text) { prompts.push([message, text]); return 'typed' },
    addEventListener(name, fn) { listeners.window[name] = fn },
    document: { addEventListener(name, fn) { listeners.document[name] = fn } },
  }
  if (options.wx !== false) window.wx = { miniProgram: { postMessage(message) { posted.push(message) } } }
  if (options.native) window.CYLJSBridgeNative = options.native
  if (options.reactNative) window.ReactNativeWebView = options.reactNative
  const bridge = { _handleMessageFromNative(text) { handled.push(JSON.parse(text)) } }
  if (options.bridge !== false) window.CYLJSBridge = bridge
  vm.runInNewContext(h5, { window }, { filename: 'CYLJSBridgeMiniProgram.js' })
  return {
    window, posted, handled, prompts, bridge, listeners, replaced, store,
    setHash(hash, event) { window.location.hash = '#' + hash; listeners.window.hashchange(event) },
  }
}

const callback = { messageType: 'callback', callbackId: 'cb_demo_echo_1_2', data: { text: 'hello "bridge" \n 你好 #&=%' } }
const event = { messageType: 'event', eventName: 'demoEvent', data: { from: 'native' } }

test('encode and decode are inverse, and the hash is safe in a URL', () => {
  const entries = [{ seq: 1, message: callback }, { seq: 2, message: event }]
  const hash = cylEncodeHash(entries)
  assert.match(hash, /^cyljsbridge=[A-Za-z0-9%._~!*'()-]+$/)
  assert.deepStrictEqual(cylDecodeHash(hash), entries)
  assert.deepStrictEqual(cylDecodeHash('#' + hash), entries)
})

test('decode gives an empty list for other hashes', () => {
  assert.deepStrictEqual(cylDecodeHash(''), [])
  assert.deepStrictEqual(cylDecodeHash(undefined), [])
  assert.deepStrictEqual(cylDecodeHash('#/route/of/the/page'), [])
  assert.deepStrictEqual(cylDecodeHash('#cyljsbridge=%7Bnot json'), [])
  assert.deepStrictEqual(cylDecodeHash('#cyljsbridge=%E0%A4%A'), [])
  assert.deepStrictEqual(cylDecodeHash('#cyljsbridge=' + encodeURIComponent('{"seq":1}')), [])
  assert.deepStrictEqual(cylDecodeHash('#cyljsbridge=' + encodeURIComponent('[1,null,{"seq":"1","message":{}},{"seq":2}]')), [])
})

test('strip removes the hash only', () => {
  assert.strictEqual(cylStripHash('https://example.com/a.html?x=1#top'), 'https://example.com/a.html?x=1')
  assert.strictEqual(cylStripHash('https://example.com/a.html'), 'https://example.com/a.html')
  assert.strictEqual(cylStripHash(undefined), '')
})

test('engine: the same event sent twice gives two different hashes', () => {
  const engine = new CYLJSBridgeEngine()
  const hashes = []
  engine.onHashChange = (hash) => hashes.push(hash)
  assert.strictEqual(engine.hash, '')
  engine.dispatchEvent('tick', { n: 1 })
  engine.dispatchEvent('tick', { n: 1 })
  assert.strictEqual(hashes.length, 2)
  assert.notStrictEqual(hashes[0], hashes[1])
  assert.deepStrictEqual(cylDecodeHash(hashes[1]).map((entry) => entry.seq), [1, 2])
  assert.strictEqual(engine.hash, hashes[1])
})

test('engine: one batch of queued messages is one change of the hash, and other items are returned', () => {
  const engine = new CYLJSBridgeEngine()
  const hashes = []
  let ready = 0
  engine.onHashChange = (hash) => hashes.push(hash)
  engine.bridgeReadyCallback = (e) => { assert.strictEqual(e, engine); ready++ }
  engine.moduleRegister.registerModule({ moduleName: 'demo', methods: { echo(params, cb) { if (cb) cb(params) } } })
  const others = engine.handleWebViewMessages([
    { cyljsbridge: '{"module":"cookie","method":"bridgeReady","data":{},"callbackId":null}' },
    { cyljsbridge: '{"module":"demo","method":"echo","data":{"n":1},"callbackId":"a"}' },
    { own: 'message of the page' },
    { cyljsbridge: '{"module":"demo","method":"echo","data":{"n":2},"callbackId":"b"}' },
    'text',
  ])
  assert.deepStrictEqual(others, [{ own: 'message of the page' }, 'text'])
  assert.strictEqual(ready, 1)
  assert.strictEqual(engine.isBridgeReady, true)
  assert.strictEqual(hashes.length, 1)
  assert.deepStrictEqual(cylDecodeHash(hashes[0]).map((entry) => entry.message.callbackId), ['a', 'b'])
  assert.deepStrictEqual(engine.handleWebViewMessages(undefined), [])
  assert.strictEqual(hashes.length, 1, 'a batch without answers does not touch the hash')
})

test('engine: an answer given later is its own change of the hash', () => {
  const engine = new CYLJSBridgeEngine()
  const hashes = []
  let later
  engine.onHashChange = (hash) => hashes.push(hash)
  engine.moduleRegister.registerModule({ moduleName: 'demo', methods: { slow(params, cb) { later = cb } } })
  engine.handleWebViewMessages([{ cyljsbridge: '{"module":"demo","method":"slow","callbackId":"a"}' }])
  assert.strictEqual(hashes.length, 0)
  later({ done: true })
  assert.strictEqual(hashes.length, 1)
  assert.deepStrictEqual(cylDecodeHash(hashes[0])[0].message, { messageType: 'callback', callbackId: 'a', data: { done: true } })
})

test('engine: the hash keeps the last messages only, and reset forgets them', () => {
  const engine = new CYLJSBridgeEngine()
  for (let i = 0; i < CYL_MAX_PENDING + 3; i++) engine.dispatchEvent('tick', { i })
  const seqs = cylDecodeHash(engine.hash).map((entry) => entry.seq)
  assert.strictEqual(seqs.length, CYL_MAX_PENDING)
  assert.strictEqual(seqs[0], 4)
  assert.strictEqual(seqs[seqs.length - 1], CYL_MAX_PENDING + 3)
  engine.reset()
  assert.strictEqual(engine.hash, '')
  engine.dispatchEvent('tick', {})
  assert.deepStrictEqual(cylDecodeHash(engine.hash).map((entry) => entry.seq), [CYL_MAX_PENDING + 4], 'numbers keep growing')
})

test('page: CYLJSBridgeNative.postMessage goes to wx.miniProgram.postMessage', () => {
  const page = fakePage()
  page.window.CYLJSBridgeNative.postMessage('{"module":"demo","method":"echo","data":{},"callbackId":"a"}')
  // the object was made in the page's context, so it is compared as JSON
  assert.strictEqual(JSON.stringify(page.posted), JSON.stringify([{ data: { cyljsbridge: '{"module":"demo","method":"echo","data":{},"callbackId":"a"}' } }]))
})

test('page: without the JSSDK a message is dropped without an error', () => {
  const page = fakePage({ wx: false })
  page.window.CYLJSBridgeNative.postMessage('{}')
  assert.deepStrictEqual(page.posted, [])
})

test('page: an existing native transport is left alone, and so are prompt and the hash', () => {
  const native = { postMessage() {} }
  const page = fakePage({ native })
  assert.strictEqual(page.window.CYLJSBridgeNative, native)
  assert.strictEqual(page.window.prompt('CYLJSBridge', '{}'), 'typed')
  assert.deepStrictEqual(page.listeners.window, {})
})

test('page: in a React Native web view nothing is installed', () => {
  const page = fakePage({ reactNative: { postMessage() {} } })
  assert.strictEqual(page.window.CYLJSBridgeNative, undefined)
  assert.strictEqual(page.window.prompt('CYLJSBridge', '{}'), 'typed')
  assert.deepStrictEqual(page.listeners.window, {})
})

test('page: the sync call prompt is answered with an empty text inside a Mini Program only', () => {
  const page = fakePage()
  assert.strictEqual(page.window.prompt('CYLJSBridge', '{}'), '')
  assert.deepStrictEqual(page.prompts, [], 'no dialog')
  assert.strictEqual(page.window.prompt('Your name?', ''), 'typed')
  const browser = fakePage({ userAgent: 'Mozilla/5.0' })
  assert.strictEqual(browser.window.prompt('CYLJSBridge', '{}'), 'typed')
  browser.window.__wxjs_environment = 'miniprogram'
  assert.strictEqual(browser.window.prompt('CYLJSBridge', '{}'), '')
})

test('page: a hashchange delivers each message once, in order', () => {
  const page = fakePage()
  const engine = new CYLJSBridgeEngine()
  engine.onHashChange = (hash) => page.setHash(hash)
  engine.dispatchEvent('demoEvent', { from: 'native' })
  engine.dispatchEvent('demoEvent', { from: 'native' })
  assert.deepStrictEqual(page.handled, [event, event])
  page.listeners.window.hashchange()
  assert.strictEqual(page.handled.length, 2, 'the same hash again delivers nothing')
})

test('page: two updates merged into one still deliver both messages', () => {
  const page = fakePage()
  const engine = new CYLJSBridgeEngine()
  engine.dispatchEvent('first', {})
  engine.dispatchEvent('second', {})
  page.setHash(engine.hash)
  assert.deepStrictEqual(page.handled.map((message) => message.eventName), ['first', 'second'])
})

test('page: text with quotes, line breaks, Chinese and URL characters arrives unchanged', () => {
  const page = fakePage()
  page.setHash(cylEncodeHash([{ seq: 1, message: callback }]))
  assert.deepStrictEqual(page.handled, [callback])
})

test('page: a hash present at load waits for the bridge', () => {
  const page = fakePage({ bridge: false, hash: '#' + cylEncodeHash([{ seq: 1, message: event }]) })
  assert.deepStrictEqual(page.handled, [])
  page.window.CYLJSBridge = page.bridge
  page.listeners.document.CYLJSBridgeReady()
  assert.deepStrictEqual(page.handled, [event])
})

test('page: a hash present at load is delivered when the bridge is already there', () => {
  const page = fakePage({ hash: '#' + cylEncodeHash([{ seq: 3, message: event }]) })
  assert.deepStrictEqual(page.handled, [event])
})

test('page: other hashes and broken ones are ignored', () => {
  const page = fakePage()
  page.setHash('/route')
  page.setHash('cyljsbridge=%7Bbroken')
  page.setHash('cyljsbridge=' + encodeURIComponent('[null,{"seq":"x","message":{}},{"seq":1}]'))
  assert.deepStrictEqual(page.handled, [])
})

test('fragment helpers: the page fragment stays in front of the bridge part', () => {
  const bridge = cylEncodeHash([{ seq: 1, sid: 'e', message: event }])
  assert.strictEqual(cylJoinFragment('', bridge), bridge)
  assert.strictEqual(cylJoinFragment('section-2', bridge), 'section-2&' + bridge)
  assert.strictEqual(cylJoinFragment('section-2', ''), 'section-2')
  assert.strictEqual(cylPageFragment('https://example.com/a.html'), '')
  assert.strictEqual(cylPageFragment('https://example.com/a.html#section-2'), 'section-2')
  assert.strictEqual(cylPageFragment('https://example.com/a.html#' + bridge), '')
  assert.strictEqual(cylPageFragment('https://example.com/a.html#/route?a=1&b=2&' + bridge), '/route?a=1&b=2')
  assert.deepStrictEqual(cylDecodeHash('#/route?a=1&b=2&' + bridge).map((entry) => entry.seq), [1])
  assert.deepStrictEqual(cylDecodeHash('#section-2'), [])
})

test('page: the page fragment is put back after the messages are read, and a router does not see the change', () => {
  const page = fakePage()
  let stopped = 0
  page.setHash('section-2&' + cylEncodeHash([{ seq: 1, sid: 'e', message: event }]), { stopImmediatePropagation() { stopped++ } })
  assert.deepStrictEqual(page.handled, [event])
  assert.deepStrictEqual(page.replaced, ['#section-2'])
  assert.strictEqual(stopped, 1)
  page.setHash('other-anchor', { stopImmediatePropagation() { stopped++ } })
  assert.strictEqual(stopped, 1, 'a hash change of the page itself is left alone')
  const plain = fakePage()
  plain.setHash(cylEncodeHash([{ seq: 1, sid: 'e', message: event }]))
  assert.deepStrictEqual(plain.replaced, ['https://example.com/page.html'], 'no fragment of its own: the hash is removed')
})

test('page: a reload does not deliver the same messages again, and a new engine starts over', () => {
  const storage = {}
  const hash = '#' + cylEncodeHash([{ seq: 1, sid: 'e1', message: event }, { seq: 2, sid: 'e1', message: event }])
  const first = fakePage({ hash, storage })
  assert.strictEqual(first.handled.length, 2)
  const reloaded = fakePage({ hash, storage })
  assert.deepStrictEqual(reloaded.handled, [], 'the web-view loaded its src, hash included, again')
  reloaded.setHash(cylEncodeHash([{ seq: 2, sid: 'e1', message: event }, { seq: 3, sid: 'e1', message: event }]))
  assert.strictEqual(reloaded.handled.length, 1, 'only the new seq')
  const otherEngine = fakePage({ hash: '#' + cylEncodeHash([{ seq: 1, sid: 'e2', message: event }]), storage })
  assert.strictEqual(otherEngine.handled.length, 1, 'seq 1 of another engine is new')
})

test('page: without sessionStorage each message is still delivered once per load', () => {
  const page = fakePage()
  delete page.window.sessionStorage
  page.setHash(cylEncodeHash([{ seq: 1, sid: 'e', message: event }]))
  page.setHash(cylEncodeHash([{ seq: 1, sid: 'e', message: event }]))
  assert.strictEqual(page.handled.length, 1)
})

test('page: outside a Mini Program the hash is not read (a crafted link does nothing)', () => {
  const page = fakePage({ userAgent: 'Mozilla/5.0', native: undefined, hash: '#' + cylEncodeHash([{ seq: 1, sid: 'x', message: event }]) })
  assert.deepStrictEqual(page.handled, [])
  page.setHash(cylEncodeHash([{ seq: 2, sid: 'x', message: event }]))
  assert.deepStrictEqual(page.handled, [])
  assert.deepStrictEqual(page.replaced, [])
})
