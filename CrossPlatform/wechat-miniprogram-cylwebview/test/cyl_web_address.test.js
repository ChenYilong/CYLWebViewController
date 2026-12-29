'use strict'
/*
 * [EN] The address rules, the history and the address field component (with Component() and WeChat's instance methods
 *      replaced by stubs, and a stand-in for CYLSearch's cyl-search-bar). It shows the logic is right, not that WeChat
 *      or the real cyl-search-bar behaves as assumed.
 * [CN] 地址规则、历史与地址栏组件（用桩替换 Component() 与微信提供的实例方法，并用替身代替 CYLSearch 的 cyl-search-bar）。
 *      它只说明逻辑正确，不说明微信或真实的 cyl-search-bar 的行为与假设一致。
 */
const test = require('node:test')
const assert = require('node:assert')
const fs = require('fs')
const path = require('path')
const { cylAddressForInput, cylAddressOfPage, CYLWebAddressHistory, CYLWebAddressMemoryCache, cylEncodeHash } = require('../src/index')

test('a typed text becomes an address by the rule of CYLSearchViewController', () => {
  const table = [
    ['example.org', 'https://example.org'],
    ['  example.org/a?b=1#c  ', 'https://example.org/a?b=1#c'],
    ['localhost.example.org', 'https://localhost.example.org'],
    ['user@example.org:8443', 'https://user@example.org:8443'],
    ['//example.org/a', 'https://example.org/a'],
    ['1.2.3', 'https://1.2.3'],
    ['256.0.0.1', 'https://256.0.0.1'],
    ['localhost', 'http://localhost'],
    ['LocalHost:8765/index.html', 'http://LocalHost:8765/index.html'],
    ['app.localhost:3000', 'http://app.localhost:3000'],
    ['127.0.0.1/x', 'http://127.0.0.1/x'],
    // eslint-disable-next-line sonarjs/no-clear-text-protocols -- [EN] a test input URL, never requested. [CN] 测试输入的网址，不会发起请求。
    ['10.0.2.2:80', 'http://10.0.2.2:80'],
    // eslint-disable-next-line sonarjs/no-clear-text-protocols -- [EN] a test input URL, never requested. [CN] 测试输入的网址，不会发起请求。
    ['192.168.1.20:8080/a', 'http://192.168.1.20:8080/a'],
    // eslint-disable-next-line sonarjs/no-clear-text-protocols -- [EN] a test input URL, never requested. [CN] 测试输入的网址，不会发起请求。
    ['198.51.100.8', 'http://198.51.100.8'],
    ['[::1]:8765/x', 'http://[::1]:8765/x'],
    // eslint-disable-next-line sonarjs/no-clear-text-protocols -- [EN] a test input URL, never requested. [CN] 测试输入的网址，不会发起请求。
    ['[::1', 'http://[::1'],
    ['//localhost/x', 'http://localhost/x'],
    ['http://example.org', 'http://example.org'],
    ['HTTPS://Example.org/A', 'HTTPS://Example.org/A'],
    ['ftp://example.org', 'ftp://example.org'],
    ['about:blank', 'about:blank'],
    ['mailto:a@example.org', 'mailto:a@example.org'],
    ['', ''],
    ['   ', ''],
    [null, ''],
    [undefined, ''],
  ]
  for (const [typed, address] of table) assert.strictEqual(cylAddressForInput(typed), address, String(typed))
})

test('the address of a page reported by bindload has no bridge messages, and keeps its own fragment', () => {
  const messages = cylEncodeHash([{ seq: 1, sid: 's', message: { messageType: 'event', eventName: 'tick', data: {} } }])
  assert.strictEqual(cylAddressOfPage('https://example.com/a.html?x=1'), 'https://example.com/a.html?x=1')
  assert.strictEqual(cylAddressOfPage('https://example.com/a.html#' + messages), 'https://example.com/a.html')
  assert.strictEqual(cylAddressOfPage('https://example.com/a.html#section-2&' + messages), 'https://example.com/a.html#section-2')
  assert.strictEqual(cylAddressOfPage('https://example.com/a.html#section-2'), 'https://example.com/a.html#section-2')
  assert.strictEqual(cylAddressOfPage(''), '')
})

test('the history is newest first, has no duplicates and stores addresses, not what was typed', () => {
  const history = new CYLWebAddressHistory()
  assert.deepStrictEqual(history.addresses(), [])
  assert.strictEqual(history.add('example.org'), 'https://example.org')
  assert.strictEqual(history.add('localhost:8765'), 'http://localhost:8765')
  assert.strictEqual(history.add('https://example.org'), 'https://example.org')
  assert.deepStrictEqual(history.addresses(), ['https://example.org', 'http://localhost:8765'])
  assert.strictEqual(history.add('   '), '')
  assert.strictEqual(history.addresses().length, 2)
  history.remove('http://localhost:8765')
  assert.deepStrictEqual(history.addresses(), ['https://example.org'])
  history.clear()
  assert.deepStrictEqual(history.addresses(), [])
})

test('the memory cache keeps at most maximumCount addresses; addresses() is a copy', () => {
  const history = new CYLWebAddressHistory(new CYLWebAddressMemoryCache(3))
  ;['a', 'b', 'c', 'd'].forEach((name) => history.add(name + '.example'))
  assert.deepStrictEqual(history.addresses(), ['https://d.example', 'https://c.example', 'https://b.example'])
  history.addresses().push('x')
  assert.strictEqual(history.addresses().length, 3)
})

test('the history uses any cache with the four methods of CYLSearchSuggestionCache', () => {
  const calls = []
  const cache = {
    cachedQueries: () => ['https://kept.example'],
    addQuery: (query) => calls.push(['add', query]),
    removeQuery: (query) => calls.push(['remove', query]),
    removeAllQueries: () => calls.push(['clear']),
  }
  const history = new CYLWebAddressHistory(cache)
  assert.deepStrictEqual(history.addresses(), ['https://kept.example'])
  history.add('new.example')
  history.remove('https://kept.example')
  history.clear()
  assert.deepStrictEqual(calls, [['add', 'https://new.example'], ['remove', 'https://kept.example'], ['clear']])
})

function addressBar() {
  const file = path.join(__dirname, '..', 'src', 'cyl-web-address-bar', 'index.js')
  delete require.cache[require.resolve(file)]
  let options
  global.Component = (definition) => { options = definition }
  try {
    require(file)
  } finally {
    delete global.Component
  }
  const events = []
  const bar = { calls: [], hideKeyboard() { this.calls.push(['hideKeyboard']) }, setText(text, submit) { this.calls.push(['setText', text, submit]) } }
  const component = Object.assign({
    data: { address: 'https://shown.example/', placeholder: '' },
    selectComponent(selector) { return selector === '#bar' ? bar : null },
    triggerEvent(name, detail) { events.push([name, detail]) },
  }, options.methods)
  return { options, component, events, bar }
}

test('address bar: Go sends the text as an address, shows it and lowers the keyboard', () => {
  const t = addressBar()
  t.component.onSubmit({ detail: { text: ' localhost:8765/index.html ' } })
  assert.deepStrictEqual(t.events, [['go', { url: 'http://localhost:8765/index.html' }]])
  assert.deepStrictEqual(t.bar.calls, [['hideKeyboard'], ['setText', 'http://localhost:8765/index.html', false]])
})

test('address bar: an empty text sends nothing; Cancel puts the address back', () => {
  const t = addressBar()
  t.component.onSubmit({ detail: { text: '  ' } })
  t.component.onSubmit({})
  assert.deepStrictEqual(t.events, [])
  assert.deepStrictEqual(t.bar.calls, [])
  t.component.onCancel()
  assert.deepStrictEqual(t.bar.calls, [['setText', 'https://shown.example/', false]])
})

test('address bar: a tap on the field while it is a button sends fieldtap', () => {
  const t = addressBar()
  assert.strictEqual(t.options.properties.editable.value, true, 'a field by default')
  t.component.onFieldTap()
  assert.deepStrictEqual(t.events, [['fieldtap', undefined]])
})

test('address bar: the template is cyl-search-bar with the library\'s URL field preset, and binds what the code handles', () => {
  const folder = path.join(__dirname, '..', 'src', 'cyl-web-address-bar')
  const wxml = fs.readFileSync(path.join(folder, 'index.wxml'), 'utf8')
  const using = JSON.parse(fs.readFileSync(path.join(folder, 'index.json'), 'utf8')).usingComponents
  assert.strictEqual(using['cyl-search-bar'], 'cyl-search-view-controller-miniprogram/cyl-search-bar/index')
  assert.match(wxml, /<cyl-search-bar id="bar" value="\{\{address\}\}"/)
  // [EN] The URL behaviour is the library's preset (Go, select all on focus, Cancel while editing), not values set here.
  // [CN] URL 行为来自库的预设（“前往”、获得焦点时全选、编辑时显示取消），而不是在这里逐项设置。
  assert.match(wxml, /url-field-input="\{\{true\}\}"/)
  assert.doesNotMatch(wxml, /return-key-type|shows-cancel-button-when-editing/)
  assert.match(wxml, /editable="\{\{editable\}\}"/)
  assert.match(wxml, /bind:tapwhilenoteditable="onFieldTap"/)
  const t = addressBar()
  ;(wxml.match(/bind:[a-z]+="[A-Za-z]+"/g) || []).forEach((binding) => {
    const handler = binding.split('"')[1]
    assert.strictEqual(typeof t.options.methods[handler], 'function', binding)
  })
  assert.doesNotMatch(wxml, /<input|<textarea/, 'no text field of its own')
})

// [EN] cyl-search-bar has back and forward buttons (showsBackForwardButtons, canGoBack, canGoForward), but a mini program
//      cannot drive them: <web-view> has src, bind:message, bind:load and bind:error and nothing else (no way to ask
//      for its history or to step in it), and it fills its page, so the field is never on screen with it. Buttons that
//      can do nothing are not shown (docs/Examples.md, "Address field: back and forward buttons").
// [CN] cyl-search-bar 有后退与前进按钮（showsBackForwardButtons、canGoBack、canGoForward），但小程序无法驱动它们：
//      <web-view> 只有 src、bind:message、bind:load 与 bind:error（无法查询其历史，也无法在其中前进后退），且它铺满所在页面，
//      地址栏不会与它同时出现在屏幕上。因此不显示无法起作用的按钮（见 docs/Examples.md 的 “Address field: back and forward buttons”）。
test('address bar: no back and forward buttons, because a web-view gives the mini program no history to drive them', () => {
  const folder = path.join(__dirname, '..', 'src', 'cyl-web-address-bar')
  const wxml = fs.readFileSync(path.join(folder, 'index.wxml'), 'utf8')
  assert.doesNotMatch(wxml, /shows-back-forward-buttons|can-go-back|can-go-forward|backbuttonclicked|forwardbuttonclicked/)
})
