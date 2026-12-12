'use strict'
/*
 * [EN] The component's own code, with Component() and the instance methods of WeChat replaced by stubs. It shows the
 *      logic is right, not that WeChat behaves as assumed.
 * [CN] 组件自身的代码，用桩替换 Component() 与微信提供的实例方法。它只说明逻辑正确，不说明微信的行为与假设一致。
 */
const test = require('node:test')
const assert = require('node:assert')
const path = require('path')
const { cylDecodeHash } = require('../src/cyl-web-view/cyl_jsbridge_hash')

function definition() {
  const file = path.join(__dirname, '..', 'src', 'cyl-web-view', 'index.js')
  delete require.cache[require.resolve(file)]
  let captured
  global.Component = (options) => { captured = options }
  try {
    require(file)
  } finally {
    delete global.Component
  }
  return captured
}

function instance() {
  const options = definition()
  const events = []
  const component = Object.assign({
    data: Object.assign({}, options.data),
    setData(data) { Object.assign(this.data, data) },
    triggerEvent(name, detail) { events.push([name, detail]) },
  }, options.methods)
  options.lifetimes.created.call(component)
  return { options, component, events }
}

const echo = { moduleName: 'demo', methods: { echo(params, cb) { if (cb) cb(params) } } }

test('src is shown unchanged until a message is sent to the page', () => {
  const t = instance()
  t.options.observers.src.call(t.component, 'https://example.com/a.html?x=1#top')
  assert.strictEqual(t.component.data.currentSrc, 'https://example.com/a.html?x=1#top')
})

test('a queued call is answered through the hash of src, and bridgeready fires once', () => {
  const t = instance()
  t.options.observers.modules.call(t.component, [echo])
  t.options.observers.src.call(t.component, 'https://example.com/a.html?x=1#top')
  t.component.onMessage({ detail: { data: [
    { cyljsbridge: '{"module":"cookie","method":"bridgeReady","data":{},"callbackId":null}' },
    { cyljsbridge: '{"module":"demo","method":"echo","data":{"n":1},"callbackId":"a"}' },
  ] } })
  const [url, hash] = t.component.data.currentSrc.split('#')
  assert.strictEqual(url, 'https://example.com/a.html?x=1')
  assert.deepStrictEqual(cylDecodeHash(hash).map((entry) => entry.message), [{ messageType: 'callback', callbackId: 'a', data: { n: 1 } }])
  t.component.onMessage({ detail: { data: [{ cyljsbridge: '{"module":"demo","method":"echo","callbackId":null}' }] } })
  assert.deepStrictEqual(t.events, [['bridgeready', undefined]])
})

test('messages of the page that are not bridge messages are passed on', () => {
  const t = instance()
  t.component.onMessage({ detail: { data: [{ foo: 1 }] } })
  assert.deepStrictEqual(t.events, [['message', { data: [{ foo: 1 }] }]])
})

test('dispatchEvent changes the hash; a module registered in code is found', () => {
  const t = instance()
  t.component.engine.moduleRegister.registerModule(echo)
  t.options.observers.src.call(t.component, 'https://example.com/a.html')
  t.component.dispatchEvent('tick', { n: 1 })
  assert.deepStrictEqual(cylDecodeHash(t.component.data.currentSrc.split('#')[1])[0].message, { messageType: 'event', eventName: 'tick', data: { n: 1 } })
  let answer
  t.component.engine.dispatchCall('demo', 'echo', { a: 1 }, (data) => { answer = data })
  assert.deepStrictEqual(answer, { a: 1 })
})

test('after the user follows a link, the hash goes on the shown page and old messages are forgotten', () => {
  const t = instance()
  t.options.observers.src.call(t.component, 'https://example.com/a.html')
  t.component.dispatchEvent('old', {})
  t.component.onLoad({ detail: { src: t.component.data.currentSrc } })
  assert.strictEqual(cylDecodeHash(t.component.engine.hash).length, 1, 'the same page: nothing forgotten')
  t.component.onLoad({ detail: { src: 'https://example.com/b.html' } })
  assert.strictEqual(t.component.engine.hash, '')
  t.component.dispatchEvent('new', {})
  const [url, hash] = t.component.data.currentSrc.split('#')
  assert.strictEqual(url, 'https://example.com/b.html')
  assert.deepStrictEqual(cylDecodeHash(hash).map((entry) => entry.message.eventName), ['new'])
  assert.deepStrictEqual(t.events.map((entry) => entry[0]), ['load', 'load'])
})

test('nothing is shown or sent before src is set, and nothing is sent after detach', () => {
  const t = instance()
  t.component.dispatchEvent('early', {})
  assert.strictEqual(t.component.data.currentSrc, '')
  t.options.observers.src.call(t.component, 'https://example.com/a.html')
  const shown = t.component.data.currentSrc
  t.options.lifetimes.detached.call(t.component)
  t.component.dispatchEvent('late', {})
  assert.strictEqual(t.component.data.currentSrc, shown)
})

test('the fragment of src is kept in front of the messages', () => {
  const t = instance()
  t.options.observers.src.call(t.component, 'https://example.com/a.html#section-2')
  assert.strictEqual(t.component.data.currentSrc, 'https://example.com/a.html#section-2')
  t.component.dispatchEvent('tick', {})
  const src = t.component.data.currentSrc
  assert.ok(src.startsWith('https://example.com/a.html#section-2&cyljsbridge='), src)
  assert.deepStrictEqual(cylDecodeHash(src.split('#')[1]).map((entry) => entry.message.eventName), ['tick'])
  // bindload reports the address with the messages in it: the same page, the same fragment.
  t.component.onLoad({ detail: { src } })
  t.component.dispatchEvent('tock', {})
  assert.ok(t.component.data.currentSrc.startsWith('https://example.com/a.html#section-2&cyljsbridge='))
  assert.strictEqual(cylDecodeHash(t.component.data.currentSrc.split('#')[1]).length, 2)
})

test('bridgeready fires once per page', () => {
  const t = instance()
  const ready = '{"module":"cookie","method":"bridgeReady","data":{},"callbackId":null}'
  t.options.observers.src.call(t.component, 'https://example.com/a.html')
  t.component.onMessage({ detail: { data: [{ cyljsbridge: ready }] } })
  t.component.onMessage({ detail: { data: [{ cyljsbridge: ready }] } })
  t.component.onLoad({ detail: { src: 'https://example.com/b.html' } })
  assert.strictEqual(t.component.engine.isBridgeReady, false)
  t.component.onMessage({ detail: { data: [{ cyljsbridge: ready }] } })
  assert.deepStrictEqual(t.events.map((entry) => entry[0]), ['bridgeready', 'load', 'bridgeready'])
})
