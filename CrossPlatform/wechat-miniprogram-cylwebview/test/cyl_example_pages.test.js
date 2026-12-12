'use strict'
/*
 * [EN] The example's three pages. First its plain JavaScript (the session, the report -> tags mapping) and static
 *      checks, which need nothing installed. Then, only when example/scripts/cyl_install_components.js has installed
 *      the libraries into example/miniprogram/miniprogram_npm (git-ignored; skipped otherwise): every component path and
 *      require resolves, and the pages run with Page() and wx replaced by stubs but with the libraries' real JavaScript
 *      (CYLDeallocBlockExecutor's withLifecycle, CYLSearch's suggestion cache, the placeholder catalog, the tag model).
 *      Nothing here runs in WeChat: no template is rendered, no component of the libraries is created.
 * [CN] 示例的三个页面。先是无需安装任何依赖的纯 JavaScript 部分（会话、report -> 标签的映射）与静态检查。
 *      然后，仅当 example/scripts/cyl_install_components.js 已把各库安装到 example/miniprogram/miniprogram_npm 时（该目录被 git 忽略；否则跳过）：
 *      检查所有组件路径与 require 均可解析，并以桩替换 Page() 与 wx、但使用各库真实的 JavaScript 运行页面。
 *      这里没有任何内容在微信中运行：不渲染模板，也不创建各库的组件。
 */
const test = require('node:test')
const assert = require('node:assert')
const fs = require('fs')
const path = require('path')
const Module = require('module')
const { CYLJSBridgeEngine } = require('../src/cyl-web-view/cyl_jsbridge_engine')

const root = path.join(__dirname, '..')
const miniprogram = path.join(root, 'example', 'miniprogram')
const npmRoot = path.join(miniprogram, 'miniprogram_npm')
const json = (file) => JSON.parse(fs.readFileSync(file, 'utf8'))
const LIBRARIES = ['cyl-search-view-controller-miniprogram', 'cyl-placeholder-miniprogram', 'cyl-tag-list-miniprogram', 'cyl-dealloc-block-executor-miniprogram']
const installed = LIBRARIES.concat('cyl-web-view-controller-miniprogram').every((name) => fs.existsSync(path.join(npmRoot, name)))
const skip = installed ? false : 'the libraries are not installed: run "node scripts/cyl_install_components.js" in example/'

// ---- [EN] Plain JavaScript. [CN] 纯 JavaScript 部分。

test('report -> tags: one tag per check, the state in the image and the subtitle, the pass count in the title', () => {
  const { cylReportTags, CYL_CHECK_PASSED_IMAGE, CYL_CHECK_FAILED_IMAGE } = require('../example/miniprogram/utils/cyl_demo_tags')
  const checks = cylReportTags({ globals: true, syncCall: false, call: true })
  assert.strictEqual(checks.title, 'Self-check: 2 of 3 passed')
  assert.deepStrictEqual(checks.tags, [
    { title: 'globals', subtitle: 'passed', image: CYL_CHECK_PASSED_IMAGE },
    { title: 'syncCall', subtitle: 'failed', image: CYL_CHECK_FAILED_IMAGE },
    { title: 'call', subtitle: 'passed', image: CYL_CHECK_PASSED_IMAGE },
  ])
  ;[CYL_CHECK_PASSED_IMAGE, CYL_CHECK_FAILED_IMAGE].forEach((image) => assert.ok(fs.existsSync(path.join(miniprogram, image)), image))
})

test('report -> tags: values that are not true or false are not checks; no check gives null', () => {
  const { cylReportTags } = require('../example/miniprogram/utils/cyl_demo_tags')
  assert.deepStrictEqual(cylReportTags({ rawPost: 'top', event: true }).tags.map((tag) => tag.title), ['event'])
  assert.strictEqual(cylReportTags({ rawPost: 'top' }), null)
  assert.strictEqual(cylReportTags(null), null)
  assert.strictEqual(cylReportTags(undefined), null)
})

test('history -> tags: one tag per address, in order', () => {
  const { cylHistoryTags } = require('../example/miniprogram/utils/cyl_demo_tags')
  assert.deepStrictEqual(cylHistoryTags(['https://b.example', 'https://a.example']), [
    { title: 'https://b.example' },
    { title: 'https://a.example' },
  ])
  assert.deepStrictEqual(cylHistoryTags(undefined), [])
})

test('a tag list configuration sets the two Liquid Glass keys and nothing else of the look (rule 18)', () => {
  const { cylTagListConfiguration } = require('../example/miniprogram/utils/cyl_demo_tags')
  assert.deepStrictEqual(cylTagListConfiguration('History', [{ title: 'https://a.example' }], { defaultVisibleRows: 3 }), {
    style: { backgroundStyle: 'liquidGlass', sectionBackgroundStyle: 'liquidGlass' },
    sections: [{ title: 'History', items: [{ title: 'https://a.example' }] }],
    defaultVisibleRows: 3,
  })
  // [EN] The fourth argument: keys of the section (the clear button). [CN] 第四个参数：分组的键（清空按钮）。
  assert.deepStrictEqual(cylTagListConfiguration('History', [], undefined, { showsClearButton: true }).sections, [{ title: 'History', items: [], showsClearButton: true }])
  // [EN] The page's template passes the configuration only: no look attribute on a tag list. [CN] 页面模板只传入配置：标签列表上没有外观属性。
  const wxml = fs.readFileSync(path.join(miniprogram, 'pages/address/index.wxml'), 'utf8')
  ;(wxml.match(/<cyl-tag-list[^>]*>/g) || []).forEach((tag) => {
    assert.deepStrictEqual((tag.match(/ [a-z:-]+=/g) || []).filter((name) => ![' wx:if=', ' configuration=', ' bind:tagtap=', ' bind:clearbuttontap='].includes(name)), [], tag)
  })
})

test('the session tells its listeners, and a removed listener hears nothing', () => {
  const { cylCreateDemoSession } = require('../example/miniprogram/utils/cyl_demo_session')
  const session = cylCreateDemoSession()
  const seen = []
  const stop = session.subscribe((state) => seen.push(Object.assign({}, state)))
  session.set({ address: 'https://a.example' })
  session.set({ report: { call: true } })
  assert.deepStrictEqual(seen, [{ address: 'https://a.example', report: null }, { address: 'https://a.example', report: { call: true } }])
  assert.strictEqual(session.listenerCount(), 1)
  stop()
  session.set({ report: null })
  assert.strictEqual(seen.length, 2)
  assert.strictEqual(session.listenerCount(), 0)
})

test('a report in a queue that arrives after the engine was reset (the teardown of the page) still reaches the module', () => {
  const { cylDemoModule } = require('../example/miniprogram/pages/index/demo_module')
  const engine = new CYLJSBridgeEngine()
  const reports = []
  engine.moduleRegister.registerModule(cylDemoModule(engine, () => ({}), () => {}, (report) => reports.push(report)))
  engine.reset()
  engine.handleWebViewMessages([{ cyljsbridge: '{"module":"demo","method":"report","data":{"call":true},"callbackId":null}' }])
  assert.deepStrictEqual(reports, [{ call: true }])
})

// ---- [EN] Static checks. [CN] 静态检查。

test('the libraries are pinned by a full commit in package.json, and the copies are git-ignored', () => {
  const manifest = json(path.join(root, 'package.json'))
  ;['cylSearchViewControllerCommit', 'cylTableViewPlaceHolderCommit', 'collectionViewClassifyMenuCommit', 'cylDeallocBlockExecutorCommit'].forEach((key) => {
    assert.match(String(manifest[key]), /^[0-9a-f]{40}$/, key)
  })
  const ignored = fs.readFileSync(path.join(root, 'example', '.gitignore'), 'utf8').split(/\r?\n/)
  assert.ok(ignored.includes('vendor/'))
  assert.ok(ignored.includes('miniprogram/miniprogram_npm/'))
  const script = fs.readFileSync(path.join(root, 'example', 'scripts', 'cyl_install_components.js'), 'utf8')
  LIBRARIES.forEach((name) => assert.ok(script.includes("'" + name + "'"), 'the install script installs ' + name))
})

test('the pages name only components of the package and of the installed libraries, and bind only handlers they have', () => {
  const known = LIBRARIES.concat(json(path.join(root, 'package.json')).name)
  json(path.join(miniprogram, 'app.json')).pages.forEach((page) => {
    const using = json(path.join(miniprogram, page + '.json')).usingComponents || {}
    Object.values(using).forEach((target) => assert.ok(known.includes(target.split('/')[0]), page + ': ' + target))
    const wxml = fs.readFileSync(path.join(miniprogram, page + '.wxml'), 'utf8')
    const source = fs.readFileSync(path.join(miniprogram, page + '.js'), 'utf8')
    ;(wxml.match(/<[a-z][a-z-]*/g) || []).map((tag) => tag.slice(1)).forEach((tag) => {
      assert.ok(tag === 'view' || using[tag], page + ': <' + tag + '> is declared in usingComponents')
    })
    ;(wxml.match(/bind:[a-z]+="[A-Za-z]+"/g) || []).forEach((binding) => {
      assert.match(source, new RegExp('\\n  ' + binding.split('"')[1] + '\\('), page + ': ' + binding)
    })
  })
  assert.strictEqual(json(path.join(miniprogram, 'app.json')).pages[0], 'pages/address/index', 'the address page is the first page')
  assert.doesNotMatch(fs.readFileSync(path.join(miniprogram, 'pages/index/index.wxml'), 'utf8'), /cyl-(search|tag|placeholder|refresh)/,
    'nothing but the web-view on its page')
})

// ---- [EN] With the libraries installed. [CN] 以下需要已安装各库。

// [EN] A component path: relative to the file, from the mini program root ("/"), or a package of miniprogram_npm.
// [CN] 组件路径：相对当前文件、相对小程序根目录（"/"），或 miniprogram_npm 中的包。
function componentFile(from, target) {
  const candidates = target.startsWith('/') ? [path.join(miniprogram, target)]
    : target.startsWith('.') ? [path.resolve(path.dirname(from), target)]
      : [path.resolve(path.dirname(from), target), path.join(npmRoot, target)]
  return candidates.find((candidate) => fs.existsSync(candidate + '.json')) || null
}

function scriptFile(from, request) {
  const base = request.startsWith('.') ? path.resolve(path.dirname(from), request) : request.startsWith('/') ? path.join(miniprogram, request) : path.join(npmRoot, request)
  return [base, base + '.js', path.join(base, 'index.js')].find((candidate) => fs.existsSync(candidate) && fs.statSync(candidate).isFile()) || null
}

test('installed: every component path and every require the pages reach resolves', { skip }, () => {
  const components = new Set()
  const scripts = new Set()
  const missing = []
  const visitScript = (file) => {
    if (scripts.has(file)) return
    scripts.add(file)
    const source = fs.readFileSync(file, 'utf8').replace(/\/\*[\s\S]*?\*\//g, '').replace(/^\s*\/\/.*$/gm, '')
    for (const match of source.matchAll(/\brequire\(\s*['"]([^'"]+)['"]\s*\)/g)) {
      const found = scriptFile(file, match[1])
      if (found) visitScript(found)
      else missing.push(path.relative(miniprogram, file) + ': require ' + match[1])
    }
  }
  const visitComponent = (base) => {
    if (components.has(base)) return
    components.add(base)
    ;['.js', '.wxml'].forEach((extension) => { if (!fs.existsSync(base + extension)) missing.push(path.relative(miniprogram, base) + extension) })
    if (fs.existsSync(base + '.js')) visitScript(base + '.js')
    const manifest = json(base + '.json')
    const targets = Object.values(manifest.usingComponents || {})
      .concat(Object.values(manifest.componentGenerics || {}).map((generic) => generic && generic.default).filter(Boolean))
    targets.forEach((target) => {
      const found = componentFile(base + '.json', target)
      if (found) visitComponent(found)
      else missing.push(path.relative(miniprogram, base) + '.json: ' + target)
    })
  }
  json(path.join(miniprogram, 'app.json')).pages.forEach((page) => visitComponent(path.join(miniprogram, page)))
  assert.deepStrictEqual(missing, [])
  const reached = (name) => Array.from(components).some((base) => base.startsWith(path.join(npmRoot, name) + path.sep))
  ;['cyl-web-view-controller-miniprogram', 'cyl-search-view-controller-miniprogram', 'cyl-placeholder-miniprogram', 'cyl-tag-list-miniprogram'].forEach((name) => {
    assert.ok(reached(name), 'a page reaches a component of ' + name)
  })
  assert.ok(Array.from(scripts).some((file) => file.startsWith(path.join(npmRoot, 'cyl-dealloc-block-executor-miniprogram') + path.sep)))
  console.log('resolved: ' + components.size + ' components (pages included), ' + scripts.size + ' scripts')
})

// [EN] Loads a page of the example with Page() and wx replaced, and the bare requires resolved in miniprogram_npm.
// [CN] 加载示例的一个页面：替换 Page() 与 wx，并把裸模块名解析到 miniprogram_npm。
function withMiniProgram(storage, run) {
  const calls = []
  const resolve = Module._resolveFilename
  Module._resolveFilename = function (request, ...rest) {
    if (!request.startsWith('.') && !path.isAbsolute(request) && !request.startsWith('node:') && !Module.builtinModules.includes(request)) {
      const found = scriptFile(__filename, request)
      if (found) return found
    }
    return resolve.call(this, request, ...rest)
  }
  global.wx = {
    getStorageSync: (key) => storage[key],
    setStorageSync: (key, value) => { storage[key] = value },
    navigateTo: (options) => calls.push(['navigateTo', options.url]),
    redirectTo: (options) => calls.push(['redirectTo', options.url]),
  }
  const load = (page, more) => {
    const file = path.join(miniprogram, page + '.js')
    delete require.cache[require.resolve(file)]
    let options
    global.Page = (definition) => { options = definition }
    require(file)
    return Object.assign({ data: JSON.parse(JSON.stringify(options.data)), setData(data) { Object.assign(this.data, data) } }, options, more)
  }
  try {
    return run(load, calls)
  } finally {
    Module._resolveFilename = resolve
    delete global.wx
    delete global.Page
  }
}

test('installed: the address page opens an address, keeps the history, shows a late report, and its unload releases the listener', { skip }, () => {
  const storage = {}
  withMiniProgram(storage, (load, calls) => {
    const { cylDemoSession } = require('../example/miniprogram/utils/cyl_demo_session')
    cylDemoSession.set({ address: '', report: null })
    const before = cylDemoSession.listenerCount()
    const page = load('pages/address/index')
    page.onLoad()
    page.onShow()
    assert.strictEqual(cylDemoSession.listenerCount(), before + 1)
    assert.strictEqual(page.data.historyList, null)
    page.onGo({ detail: { url: 'https://example.com/cylwebview/index.html' } })
    page.onHistoryTap({ detail: { section: 0, item: 0, title: 'http://localhost:8765/index.html' } })
    assert.deepStrictEqual(calls, [
      ['navigateTo', '/pages/index/index?url=' + encodeURIComponent('https://example.com/cylwebview/index.html')],
      ['navigateTo', '/pages/index/index?url=' + encodeURIComponent('http://localhost:8765/index.html')],
    ])
    assert.deepStrictEqual(page.data.historyList.sections[0].items.map((tag) => tag.title), ['http://localhost:8765/index.html', 'https://example.com/cylwebview/index.html'])
    assert.strictEqual(page.data.address, 'http://localhost:8765/index.html')
    // [EN] The page of the web-view reports the page it shows, then the self-check results, without onShow in between.
    // [CN] web-view 所在页面先报告所显示的页面，再报告自检结果，其间没有 onShow。
    cylDemoSession.set({ address: 'http://localhost:8765/frame.html' })
    cylDemoSession.set({ report: { globals: true, syncCall: false } })
    assert.strictEqual(page.data.address, 'http://localhost:8765/frame.html')
    assert.strictEqual(page.data.checkList.sections[0].title, 'Self-check: 1 of 2 passed')
    assert.deepStrictEqual(page.data.checkList.sections[0].items.map((tag) => tag.title + ':' + tag.subtitle), ['globals:passed', 'syncCall:failed'])
    // [EN] What the library's own model reads from the two configurations: the glass keys, the items, the long press, the fold.
    // [CN] 库自身的模型从两个配置中读到的内容：玻璃键、条目、长按、折叠。
    const model = require(path.join(npmRoot, 'cyl-tag-list-miniprogram', 'cyl-tag-list', 'model.js'))
    const checks = model.normalize(page.data.checkList)
    assert.strictEqual(checks.style.backgroundStyle, 'liquidGlass')
    assert.strictEqual(checks.style.sectionBackgroundStyle, 'liquidGlass')
    assert.deepStrictEqual(checks.sections[0].items.map((item) => [item.title, item.subtitle, item.image]),
      page.data.checkList.sections[0].items.map((tag) => [tag.title, tag.subtitle, tag.image]))
    assert.strictEqual(model.longPressDecision(checks.longPressActions, true), 'callout')
    const history = model.normalize(page.data.historyList)
    assert.strictEqual(history.defaultVisibleRows, 3)
    assert.strictEqual(history.foldControl.position, 'tail')
    // [EN] The clear button is the History section's only: the library reads the section key, and such a section shows a header.
    // [CN] 清空按钮只属于 History 分组：库读取该分组键，带按钮的分组显示标题栏。
    assert.strictEqual(history.sections[0].showsClearButton, true)
    assert.strictEqual(model.sectionShowsHeader(history, history.sections[0]), true)
    assert.strictEqual(checks.sections[0].showsClearButton, false)
    // [EN] The history is in CYLSearch's suggestion cache: a new page instance reads it from storage. [CN] 历史保存在 CYLSearch 的建议缓存中：新的页面实例从 storage 读到它。
    const again = load('pages/address/index')
    again.onLoad()
    assert.deepStrictEqual(again.data.historyList.sections[0].items.map((tag) => tag.title), ['http://localhost:8765/index.html', 'https://example.com/cylwebview/index.html'])
    // [EN] The event of the section's clear button empties the history, in storage too. [CN] 分组清空按钮的事件会清空历史，storage 中的也一并清空。
    again.onClearHistory({ detail: { section: 0, sectionTitle: 'History' } })
    assert.strictEqual(again.data.historyList, null)
    const cleared = load('pages/address/index')
    cleared.onLoad()
    assert.strictEqual(cleared.data.historyList, null)
    cleared.onUnload()
    again.onUnload()
    page.onUnload()
    assert.strictEqual(cylDemoSession.listenerCount(), before, 'CYLDeallocBlockExecutor ran the teardown blocks')
    assert.strictEqual(page.cylController.isDetached, true)
    cylDemoSession.set({ report: null })
    assert.strictEqual(page.data.checkList.sections[0].items.length, 2, 'an unloaded page is not updated')
  })
})

test('installed: the page of the web-view reports the address, hands the report over, replaces itself on an error, and its unload resets the engine', { skip }, () => {
  withMiniProgram({}, (load, calls) => {
    const { cylDemoSession } = require('../example/miniprogram/utils/cyl_demo_session')
    cylDemoSession.set({ address: '', report: null })
    const engine = new CYLJSBridgeEngine()
    const page = load('pages/index/index', { selectComponent: (selector) => (selector === '#web' ? { engine } : null) })
    page.onLoad({ url: encodeURIComponent('https://example.com/a.html?x=1#top') })
    assert.strictEqual(page.data.url, 'https://example.com/a.html?x=1#top')
    engine.dispatchEvent('tick', {})
    page.onPageLoad({ detail: { src: 'https://example.com/b.html#top&' + engine.hash } })
    assert.strictEqual(cylDemoSession.state.address, 'https://example.com/b.html#top')
    assert.notStrictEqual(engine.hash, '')
    page.onUnload()
    assert.strictEqual(engine.hash, '', 'the teardown block reset the engine')
    engine.handleWebViewMessages([{ cyljsbridge: '{"module":"demo","method":"report","data":{"call":true},"callbackId":null}' }])
    assert.deepStrictEqual(cylDemoSession.state.report, { call: true }, 'a queue handed over after the unload still delivers the report')

    const failing = load('pages/index/index', { selectComponent: () => ({ engine: new CYLJSBridgeEngine() }) })
    failing.onLoad({ url: encodeURIComponent('https://example.com/missing.html') })
    failing.onPageError({ detail: {} })
    failing.onPageError({ detail: { url: 'https://example.com/other.html' } })
    assert.deepStrictEqual(calls, [
      ['redirectTo', '/pages/error/index?url=' + encodeURIComponent('https://example.com/missing.html')],
      ['redirectTo', '/pages/error/index?url=' + encodeURIComponent('https://example.com/other.html')],
    ])
    cylDemoSession.set({ address: '', report: null })
  })
})

test('installed: the error page shows the placeholder library\'s components with the address, and Retry opens the page again', { skip }, () => {
  withMiniProgram({}, (load, calls) => {
    const page = load('pages/error/index')
    page.onLoad({ url: encodeURIComponent('https://example.com/missing.html') })
    assert.deepStrictEqual(page.data.components.map((component) => component.type), ['icon', 'hint', 'button'])
    assert.strictEqual(page.data.components[1].text, 'https://example.com/missing.html')
    const { CYLPlaceholderAction } = require(path.join(npmRoot, 'cyl-placeholder-miniprogram', 'cyl-placeholder', 'cyl_placeholder.js'))
    assert.strictEqual(page.data.components[2].action, CYLPlaceholderAction.Retry)
    page.onAction({ detail: { action: CYLPlaceholderAction.ContactSupport } })
    assert.deepStrictEqual(calls, [])
    page.onAction({ detail: { action: CYLPlaceholderAction.Retry, scenario: '', index: 2 } })
    page.onRetry()
    const target = '/pages/index/index?url=' + encodeURIComponent('https://example.com/missing.html')
    assert.deepStrictEqual(calls, [['redirectTo', target], ['redirectTo', target]])
  })
})
