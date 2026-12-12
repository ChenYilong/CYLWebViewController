'use strict'
/*
 * [EN] The tests of the Android dispatcher (CYLJSBridgeMessageDispatcherTest.kt), by name, for the JavaScript one.
 * [CN] Android 分发器的测试（CYLJSBridgeMessageDispatcherTest.kt）按名称移植到 JavaScript 分发器。
 */
const test = require('node:test')
const assert = require('node:assert')
const { CYLJSBridgeModuleRegister } = require('../src/cyl-web-view/cyl_jsbridge_module')
const { CYLJSBridgeMessageDispatcher } = require('../src/cyl-web-view/cyl_jsbridge_message_dispatcher')

function setup() {
  const sent = []
  const mainRuns = []
  const register = new CYLJSBridgeModuleRegister()
  const dispatcher = new CYLJSBridgeMessageDispatcher(register, (run) => { mainRuns.push('main'); run() }, (message) => sent.push(message))
  return { sent, mainRuns, register, dispatcher }
}

function demo(executor) {
  const module = {
    moduleName: 'demo',
    methods: {
      echo(params, callback) { if (callback) callback(params) },
      silent() {},
      empty(params, callback) { if (callback) callback({}) },
    },
    methodInvokeMapper: { oldName: 'other.newName' },
  }
  if (executor) module.methodInvokeExecutor = executor
  return module
}

const other = { moduleName: 'other', methods: { newName(params, callback) { if (callback) callback({ from: 'other' }) } } }

test('a call is answered with its callback id', () => {
  const t = setup()
  t.register.registerModule(demo())
  t.dispatcher.dispatchMessageFromJS(JSON.stringify({ module: 'demo', method: 'echo', data: { text: 'it\'s "quoted"\n' }, callbackId: 'cb_demo_echo_1_2' }))
  assert.deepStrictEqual(t.sent, [{ messageType: 'callback', callbackId: 'cb_demo_echo_1_2', data: { text: 'it\'s "quoted"\n' } }])
  assert.deepStrictEqual(t.mainRuns, ['main'])
})

test('a call without callback id sends nothing back', () => {
  const t = setup()
  t.register.registerModule(demo())
  t.dispatcher.dispatchMessageFromJS('{"module":"demo","method":"echo","data":{},"callbackId":null}')
  t.dispatcher.dispatchMessageFromJS('{"module":"demo","method":"echo","data":{},"callbackId":""}')
  t.dispatcher.dispatchMessageFromJS('{"module":"demo","method":"echo","data":{}}')
  assert.deepStrictEqual(t.sent, [])
  assert.deepStrictEqual(t.mainRuns, ['main', 'main', 'main'])
})

test('broken JSON is ignored; an unknown module or method is answered with an error', () => {
  const t = setup()
  let ready = 0
  t.dispatcher.onFirstMessage = () => { ready++ }
  t.register.registerModule(demo())
  t.dispatcher.dispatchMessageFromJS('not json')
  t.dispatcher.dispatchMessageFromJS('[1]')
  t.dispatcher.dispatchMessageFromJS('"text"')
  t.dispatcher.dispatchMessageFromJS(undefined)
  assert.strictEqual(ready, 0, 'what is not a JSON object is not a first message')
  t.dispatcher.dispatchMessageFromJS('{"module":"none","method":"echo","callbackId":"a"}')
  t.dispatcher.dispatchMessageFromJS('{"module":"demo","method":"none","callbackId":"a"}')
  t.dispatcher.dispatchMessageFromJS('{"method":"echo","callbackId":"a"}')
  t.dispatcher.dispatchMessageFromJS('{"module":"demo","callbackId":"a"}')
  t.dispatcher.dispatchMessageFromJS('{"module":"none","method":"echo","callbackId":null}')
  assert.deepStrictEqual(t.sent.map((m) => [m.messageType, m.callbackId, m.data.error, m.data.message]), [
    ['callback', 'a', 'moduleNotFound', 'none'],
    ['callback', 'a', 'methodNotFound', 'demo.none'],
    ['callback', 'a', 'moduleNotFound', 'the message names no module or no method'],
    ['callback', 'a', 'moduleNotFound', 'the message names no module or no method'],
  ])
  assert.deepStrictEqual(t.mainRuns, [])
})

test('a method that throws is answered as failed', () => {
  const t = setup()
  t.register.registerModule({ moduleName: 'bad', methods: { boom() { throw new Error('boom') } } })
  t.dispatcher.dispatchMessageFromJS('{"module":"bad","method":"boom","callbackId":"x"}')
  assert.deepStrictEqual(t.sent[0].data, { error: 'failed', message: 'bad.boom: Error: boom' })
  assert.strictEqual(t.dispatcher.handleSyncCall('{"module":"bad","method":"boom","data":{}}'), null)
})

test('names inherited from Object are unknown modules and methods', () => {
  const t = setup()
  t.register.registerModule(demo())
  t.dispatcher.dispatchMessageFromJS('{"module":"demo","method":"constructor","callbackId":"a"}')
  t.dispatcher.dispatchMessageFromJS('{"module":"demo","method":"toString","callbackId":"a"}')
  t.dispatcher.dispatchMessageFromJS('{"module":"constructor","method":"echo","callbackId":"a"}')
  assert.deepStrictEqual(t.sent.map((m) => m.data.error), ['methodNotFound', 'methodNotFound', 'moduleNotFound'])
  assert.deepStrictEqual(t.mainRuns, [])
})

test('the first message of each page makes the bridge ready', () => {
  const t = setup()
  let ready = 0
  t.dispatcher.onFirstMessage = () => { ready++ }
  t.dispatcher.dispatchMessageFromJS('{"module":"cookie","method":"bridgeReady","data":{},"callbackId":null}')
  t.dispatcher.dispatchMessageFromJS('{"module":"cookie","method":"bridgeReady","data":{},"callbackId":null}')
  assert.strictEqual(ready, 1)
  t.dispatcher.pageStarted()
  t.dispatcher.dispatchMessageFromJS('{"module":"cookie","method":"bridgeReady","data":{},"callbackId":null}')
  t.dispatcher.dispatchMessageFromJS('{"module":"cookie","method":"bridgeReady","data":{},"callbackId":null}')
  assert.strictEqual(ready, 2)
})

test('a mapped method runs in the other module, one level only', () => {
  const t = setup()
  t.register.registerModule(demo())
  t.register.registerModule(other)
  t.dispatcher.dispatchMessageFromJS('{"module":"demo","method":"oldName","callbackId":"x"}')
  assert.deepStrictEqual(t.sent[0].data, { from: 'other' })
  // the mapper of the target module is not followed
  t.register.registerModule({ moduleName: 'other', methods: {}, methodInvokeMapper: { newName: 'demo.echo' } })
  t.dispatcher.dispatchMessageFromJS('{"module":"demo","method":"oldName","callbackId":"y"}')
  assert.deepStrictEqual(t.sent[1].data, { error: 'methodNotFound', message: 'other.newName' })
})

test('a mapped method whose module is missing is answered with an error', () => {
  const t = setup()
  t.register.registerModule(demo())
  t.dispatcher.dispatchMessageFromJS('{"module":"demo","method":"oldName","callbackId":"x"}')
  assert.deepStrictEqual(t.sent[0].data, { error: 'moduleNotFound', message: 'other' })
})

test('a module executor is used instead of the main one', () => {
  const t = setup()
  const own = []
  t.register.registerModule(demo((run) => { own.push('own'); run() }))
  t.dispatcher.dispatchMessageFromJS('{"module":"demo","method":"echo","data":{},"callbackId":"x"}')
  assert.deepStrictEqual(own, ['own'])
  assert.deepStrictEqual(t.mainRuns, [])
})

test('an event carries its name and data', () => {
  const t = setup()
  t.dispatcher.dispatchEvent('tick', { n: 1 })
  t.dispatcher.dispatchEvent('empty')
  assert.deepStrictEqual(t.sent, [
    { messageType: 'event', eventName: 'tick', data: { n: 1 } },
    { messageType: 'event', eventName: 'empty', data: null },
  ])
})

test('a sync call returns the answer at once', () => {
  const t = setup()
  t.register.registerModule(demo())
  assert.strictEqual(t.dispatcher.handleSyncCall('{"module":"demo","method":"echo","data":{"a":1}}'), '{"a":1}')
  assert.deepStrictEqual(t.mainRuns, [])
  assert.deepStrictEqual(t.sent, [])
})

test('a sync call without an answer returns null', () => {
  const t = setup()
  t.register.registerModule(demo())
  assert.strictEqual(t.dispatcher.handleSyncCall('{"module":"demo","method":"silent","data":{}}'), null)
  assert.strictEqual(t.dispatcher.handleSyncCall('{"module":"demo","method":"empty","data":{}}'), null)
  assert.strictEqual(t.dispatcher.handleSyncCall('{"module":"none","method":"echo","data":{}}'), null)
  assert.strictEqual(t.dispatcher.handleSyncCall('not json'), null)
  assert.strictEqual(t.dispatcher.handleSyncCall(null), null)
})

test('a native call gets its answer without touching the page', () => {
  const t = setup()
  t.register.registerModule(demo())
  let answer
  t.dispatcher.dispatchCall('demo', 'echo', { a: 2 }, (data) => { answer = data })
  assert.deepStrictEqual(answer, { a: 2 })
  assert.deepStrictEqual(t.sent, [])
})

test('data that is not an object reaches the method as null', () => {
  const t = setup()
  t.register.registerModule(demo())
  t.dispatcher.dispatchMessageFromJS('{"module":"demo","method":"echo","data":[1,2],"callbackId":"x"}')
  t.dispatcher.dispatchMessageFromJS('{"module":"demo","method":"echo","data":"text","callbackId":"y"}')
  assert.deepStrictEqual(t.sent.map((m) => m.data), [null, null])
})

test('registering a name again replaces the module', () => {
  const t = setup()
  t.register.registerModule(demo())
  t.register.registerModule({ moduleName: 'demo', methods: { echo(params, callback) { callback({ second: true }) } } })
  t.dispatcher.dispatchMessageFromJS('{"module":"demo","method":"echo","callbackId":"x"}')
  assert.deepStrictEqual(t.sent[0].data, { second: true })
})
