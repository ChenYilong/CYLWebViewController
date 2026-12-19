'use strict'
/*
 * [EN] The example's pages (five tab pages, the second-level address page, the page of the web-view, the error page) and its custom tab bar. First its plain JavaScript (the session, the report -> tags mapping) and static
 *      checks, which need nothing installed. Then, only when example/scripts/cyl_install_components.js has installed
 *      the libraries into example/miniprogram/miniprogram_npm (git-ignored; skipped otherwise): every component path and
 *      require resolves, and the pages run with Page() and wx replaced by stubs but with the libraries' real JavaScript
 *      (CYLDeallocBlockExecutor's withLifecycle, CYLSearch's suggestion cache, the placeholder catalog, the tag model).
 *      Nothing here runs in WeChat: no template is rendered. Two tests create CYLSearch's cyl-search and cyl-search-bar
 *      with Component() replaced, as that library's own tests do.
 * [CN] 示例的各个页面（五个 Tab 页面、二级地址页面、web-view 所在页面、错误页）及其自定义 TabBar。先是无需安装任何依赖的纯 JavaScript 部分（会话、report -> 标签的映射）与静态检查。
 *      然后，仅当 example/scripts/cyl_install_components.js 已把各库安装到 example/miniprogram/miniprogram_npm 时（该目录被 git 忽略；否则跳过）：
 *      检查所有组件路径与 require 均可解析，并以桩替换 Page() 与 wx、但使用各库真实的 JavaScript 运行页面。
 *      这里没有任何内容在微信中运行：不渲染模板。有两个测试以替换 Component() 的方式创建 CYLSearch 的 cyl-search 与 cyl-search-bar，
 *      与该库自身的测试相同。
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
const LIBRARIES = ['cyl-search-view-controller-miniprogram', 'cyl-placeholder-miniprogram', 'cyl-tag-list-miniprogram', 'cyl-dealloc-block-executor-miniprogram', 'cyl-tab-bar-controller-miniprogram']
// [EN] The data every platform shares, read from Example-Shared itself; the example loads the copy the install script writes (shared/cyl_shared.js, git-ignored).
// [CN] 各平台共用的数据，直接读取 Example-Shared；示例加载的是安装脚本写出的副本（shared/cyl_shared.js，被 git 忽略）。
const sharedRoot = path.join(root, '..', '..', 'Example-Shared')
const SHARED = {
  tabBar: json(path.join(sharedRoot, 'Configurations', 'cyl_tabbar_configuration.json')),
  catalog: json(path.join(sharedRoot, 'catalog', 'cyl_webview_catalog.json')),
  addresses: json(path.join(sharedRoot, 'catalog', 'cyl_webview_addresses.json')),
}
// [EN] The catalog's sections without `native` rows (native screens of a platform with a native browser; a Mini Program skips them).
// [CN] 目录中去掉 `native` 行后的分组（原生页面属于有原生浏览器的平台，小程序跳过它们）。
const WEB_SECTIONS = SHARED.catalog.sections.map((section) => ({ title: section.title, items: section.items.filter((item) => !item.native) })).filter((section) => section.items.length > 0)
const SCENARIOS = json(path.join(sharedRoot, 'catalog', 'cyl_webview_scenarios.json'))
const TAB_PAGES = ['pages/browser/index', 'pages/demos/index', 'pages/selfcheck/index', 'pages/events/index', 'pages/about/index']
const installed = LIBRARIES.concat('cyl-web-view-controller-miniprogram').every((name) => fs.existsSync(path.join(npmRoot, name)))
  && fs.existsSync(path.join(miniprogram, 'shared', 'cyl_shared.js'))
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
  let lists = 0
  json(path.join(miniprogram, 'app.json')).pages.forEach((page) => {
    const wxml = fs.readFileSync(path.join(miniprogram, page + '.wxml'), 'utf8')
    ;(wxml.match(/<cyl-tag-list[^>]*>/g) || []).forEach((tag) => {
      lists += 1
      assert.deepStrictEqual((tag.match(/ [a-z:-]+=/g) || []).filter((name) => ![' wx:if=', ' configuration=', ' bind:tagtap=', ' bind:clearbuttontap='].includes(name)), [], page + ': ' + tag)
    })
    // [EN] Rules 15 to 17: no input box, button or text of the platform in a page; no style sheet of the example. [CN] 规则 15 至 17：页面中没有平台的输入框、按钮或文本；示例没有样式表。
    assert.doesNotMatch(wxml, /<(input|textarea|button|text|scroll-view)\b/, page)
    assert.ok(!fs.existsSync(path.join(miniprogram, page + '.wxss')), page + '.wxss')
  })
  assert.strictEqual(lists, 6, 'plus the Test tag of the Browser tab and the Test panel; one tag list on each tab page but Browser: its recent and popular addresses are the launch view of the library\'s cyl-search on pages/address')
  // [EN] The tab bar gets the shared configuration, the folder of its images, and nothing of the look. [CN] TabBar 只接收共用配置及其图片目录，不设置任何外观。
  const bar = fs.readFileSync(path.join(miniprogram, 'custom-tab-bar/index.wxml'), 'utf8').match(/<cyl-tab-bar[^>]*>/)[0]
  assert.deepStrictEqual(bar.match(/ [a-z:-]+=/g), [' id=', ' configuration=', ' image-base-path=', ' bind:select='])
  assert.ok(!fs.existsSync(path.join(miniprogram, 'app.wxss')))
})

test('sections -> configuration: a section without items is left out, and no section gives null', () => {
  const { cylTagListSections } = require('../example/miniprogram/utils/cyl_demo_tags')
  assert.deepStrictEqual(cylTagListSections([{ title: 'Recent', items: [], showsClearButton: true }, { title: 'Popular', items: [{ title: 'https://a.example' }] }], { foldControl: 'tail' }), {
    style: { backgroundStyle: 'liquidGlass', sectionBackgroundStyle: 'liquidGlass' },
    sections: [{ title: 'Popular', items: [{ title: 'https://a.example' }] }],
    foldControl: 'tail',
  })
  assert.strictEqual(cylTagListSections([{ title: 'Recent', items: [] }]), null)
})

test('the shared catalog -> sections of tags with subtitle and page, and the search over its titles', () => {
  const { cylCatalogSections, cylCatalogMatches } = require('../example/miniprogram/utils/cyl_demo_tags')
  const sections = cylCatalogSections(SHARED.catalog)
  assert.deepStrictEqual(sections.map((section) => section.title), WEB_SECTIONS.map((section) => section.title))
  assert.deepStrictEqual(sections.map((section) => section.items.length), WEB_SECTIONS.map((section) => section.items.length))
  const first = WEB_SECTIONS[0].items[0]
  assert.deepStrictEqual(sections[0].items[0], { title: first.title, subtitle: first.subtitle, page: first.page })
  const count = WEB_SECTIONS.reduce((sum, section) => sum + section.items.length, 0)
  assert.strictEqual(cylCatalogMatches(SHARED.catalog, '').length, count)
  assert.strictEqual(cylCatalogMatches(SHARED.catalog, '  ').length, count)
  assert.deepStrictEqual(cylCatalogMatches(SHARED.catalog, 'CO').map((tag) => tag.title), ['Cookie'])
  assert.deepStrictEqual(cylCatalogMatches(SHARED.catalog, 'sync').map((tag) => tag.title), ['syncCall'])
  assert.deepStrictEqual(cylCatalogMatches(SHARED.catalog, 'cozzz'), [])
  assert.deepStrictEqual(cylCatalogSections(undefined), [])
})

test('a catalog row with native is skipped and a section left empty is dropped (no native browser in a Mini Program)', () => {
  const { cylCatalogSections, cylCatalogMatches } = require('../example/miniprogram/utils/cyl_demo_tags')
  assert.ok(SHARED.catalog.sections.some((section) => section.items.some((item) => item.native)), 'the shared catalog has native rows')
  const catalog = { sections: [
    { title: 'Calls', items: [{ title: 'call', page: 'web/index.html#call' }, { title: 'browser', native: 'browser.tabBar' }] },
    { title: 'Browser', items: [{ title: 'browser', native: 'browser.tabBar' }, { title: 'browser (search bar)', native: 'browser.searchBar' }] },
  ] }
  assert.deepStrictEqual(cylCatalogSections(catalog), [{ title: 'Calls', items: [{ title: 'call', subtitle: undefined, page: 'web/index.html#call' }] }])
  assert.deepStrictEqual(cylCatalogMatches(catalog, 'browser'), [])
  assert.ok(cylCatalogSections(SHARED.catalog).every((section) => section.items.every((item) => item.page)))
})

test('a page of Example-Shared -> the hosted copy with the entry\'s fragment; an address with a scheme stays', () => {
  const { CYL_DEMO_URL, cylSharedPageAddress } = require('../example/miniprogram/utils/cyl_demo_url')
  assert.strictEqual(cylSharedPageAddress('web/index.html'), CYL_DEMO_URL)
  assert.strictEqual(cylSharedPageAddress('web/index.html#syncCall'), CYL_DEMO_URL + '#syncCall')
  assert.strictEqual(cylSharedPageAddress('http://localhost:8765/tall.html'), 'http://localhost:8765/tall.html')
  SHARED.addresses.popular.concat(WEB_SECTIONS[0].items.map((item) => item.page)).forEach((entry) => assert.match(cylSharedPageAddress(entry), /^https?:\/\//, entry))
})

test('events -> tags: numbered, in order, the detail in the subtitle', () => {
  const { cylEventTags } = require('../example/miniprogram/utils/cyl_demo_tags')
  assert.deepStrictEqual(cylEventTags([{ name: 'load', detail: 'https://a.example' }, { name: 'bridgeready', detail: '' }]), [
    { title: '1 load', subtitle: 'https://a.example' },
    { title: '2 bridgeready', subtitle: 'bridgeready' },
  ])
  assert.deepStrictEqual(cylEventTags(undefined), [])
})

test('the session counts the events the cyl-web-view reported, marks them read and clears them', () => {
  const { cylCreateDemoSession } = require('../example/miniprogram/utils/cyl_demo_session')
  const session = cylCreateDemoSession()
  let calls = 0
  session.subscribe(() => { calls += 1 })
  session.markEventsRead()
  assert.strictEqual(calls, 0, 'nothing unread: the listeners are not told')
  session.addEvent('load', 'https://a.example')
  session.addEvent('bridgeready')
  assert.deepStrictEqual(session.state.events, [{ name: 'load', detail: 'https://a.example' }, { name: 'bridgeready', detail: '' }])
  assert.strictEqual(session.state.unreadEvents, 2)
  session.markEventsRead()
  assert.strictEqual(session.state.unreadEvents, 0)
  assert.strictEqual(session.state.events.length, 2)
  session.clearEvents()
  assert.deepStrictEqual(session.state.events, [])
  assert.strictEqual(calls, 4)
})

test('app.json has the tab pages the shared tab bar configuration names, the plus button\'s page in the middle', () => {
  const app = json(path.join(miniprogram, 'app.json'))
  const page = (attributes) => 'pages/' + attributes.CYLTabBarItemPageIdentifier + '/index'
  const tabs = SHARED.tabBar.CYLTabBarControllerTabBarItemsAttributes.map(page)
  const plus = page(SHARED.tabBar.CYLTabBarControllerPlusButton)
  assert.strictEqual(app.tabBar.custom, true)
  assert.deepStrictEqual(app.tabBar.list.map((entry) => entry.pagePath), tabs.slice(0, 2).concat(plus, tabs.slice(2)))
  assert.deepStrictEqual(app.tabBar.list.map((entry) => entry.pagePath), TAB_PAGES)
  assert.deepStrictEqual(app.tabBar.list.map((entry) => entry.text), SHARED.tabBar.CYLTabBarControllerTabBarItemsAttributes.slice(0, 2).map((item) => item.CYLTabBarItemTitle)
    .concat(SHARED.tabBar.CYLTabBarControllerPlusButton.CYLTabBarItemTitle, SHARED.tabBar.CYLTabBarControllerTabBarItemsAttributes.slice(2).map((item) => item.CYLTabBarItemTitle)))
  TAB_PAGES.forEach((tab) => assert.ok(app.pages.includes(tab), tab))
  // [EN] The copy of the shared files is written by the install script and git-ignored: never kept by hand. [CN] 共用文件的副本由安装脚本写出并被 git 忽略：绝不手工维护。
  assert.ok(fs.readFileSync(path.join(root, 'example', '.gitignore'), 'utf8').split(/\r?\n/).includes('miniprogram/shared/'))
  const script = fs.readFileSync(path.join(root, 'example', 'scripts', 'cyl_install_components.js'), 'utf8')
  ;['Configurations/cyl_tabbar_configuration.json', 'catalog/cyl_webview_catalog.json', 'catalog/cyl_webview_addresses.json'].forEach((file) => assert.ok(script.includes("'" + file + "'"), file))
})

test('the session tells its listeners, and a removed listener hears nothing', () => {
  const { cylCreateDemoSession } = require('../example/miniprogram/utils/cyl_demo_session')
  const session = cylCreateDemoSession()
  const seen = []
  const stop = session.subscribe((state) => seen.push(Object.assign({}, state)))
  session.set({ address: 'https://a.example' })
  session.set({ report: { call: true } })
  assert.deepStrictEqual(seen.map((state) => [state.address, state.report]), [['https://a.example', null], ['https://a.example', { call: true }]])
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
  ;['cylSearchViewControllerCommit', 'cylTableViewPlaceHolderCommit', 'collectionViewClassifyMenuCommit', 'cylDeallocBlockExecutorCommit', 'cylTabBarControllerCommit'].forEach((key) => {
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
  // [EN] The custom tab bar: the library's component only, and a handler for what it binds. [CN] 自定义 TabBar：只有库的组件，且绑定的处理函数存在。
  assert.deepStrictEqual(json(path.join(miniprogram, 'custom-tab-bar/index.json')).usingComponents, { 'cyl-tab-bar': 'cyl-tab-bar-controller-miniprogram/cyl-tab-bar/index' })
  assert.match(fs.readFileSync(path.join(miniprogram, 'custom-tab-bar/index.js'), 'utf8'), /\n    cyl_onSelect\(/)
  assert.strictEqual(json(path.join(miniprogram, 'app.json')).pages[0], 'pages/browser/index', 'the Browser tab is the first page')
  assert.doesNotMatch(fs.readFileSync(path.join(miniprogram, 'pages/index/index.wxml'), 'utf8'), /cyl-(search|tag|placeholder|refresh)/,
    'nothing but the web-view on its page')
})

test('the second-level address page is a page of app.json but no tab, and its template is the library\'s cyl-search with behaviour attributes only', () => {
  const app = json(path.join(miniprogram, 'app.json'))
  assert.ok(app.pages.includes('pages/address/index'))
  assert.ok(!app.tabBar.list.some((entry) => entry.pagePath === 'pages/address/index'), 'not a tab: WeChat opens it with navigateTo')
  assert.deepStrictEqual(json(path.join(miniprogram, 'pages/address/index.json')).usingComponents, { 'cyl-search': 'cyl-search-view-controller-miniprogram/cyl-search/index' })
  const wxml = fs.readFileSync(path.join(miniprogram, 'pages/address/index.wxml'), 'utf8').replace(/<!--[\s\S]*?-->/g, '')
  assert.deepStrictEqual(wxml.match(/<[a-z][a-z-]*/g), ['<view', '<cyl-search'], 'no list, field or text of the example\'s own (rules 15, 16)')
  // [EN] The URL field preset, the library's launch view with two sections and where its data comes from; nothing of the look (rule 18).
  // [CN] URL 输入框预设、库自带的两分组 launch view 及其数据来源；不含任何外观（规则 18）。
  assert.deepStrictEqual(Object.keys(cylAttributes(wxml.match(/<cyl-search\b[^>]*>/)[0], {})), ['id', 'placeholder', 'closesOnSubmit',
    'urlFieldInput', 'showsHistoryAndSuggestionsLaunchView', 'showsLaunchViewUntilTextChanges', 'cacheName', 'recentTitle', 'suggestionsSectionTitle', 'suggestions',
    'bind:submit', 'bind:suggestionselect', 'bind:close'])
  // [EN] The Browser tab's field is the first-level field: a button that sends fieldtap. [CN] Browser 页的地址栏是一级输入框：作为按钮，点击触发 fieldtap。
  const browser = fs.readFileSync(path.join(miniprogram, 'pages/browser/index.wxml'), 'utf8')
  assert.match(browser, /<cyl-web-address-bar [^>]*editable="\{\{false\}\}" bind:fieldtap="onFieldTap"/)
})

// [EN] The attributes of a tag as values: "{{true}}" / "{{false}}" are booleans, "{{name}}" is data[name], anything else is the text.
// [CN] 把标签的属性读成值："{{true}}" / "{{false}}" 为布尔值，"{{name}}" 为 data[name]，其余为文本本身。
function cylAttributes(tag, data) {
  const attributes = {}
  for (const match of tag.matchAll(/ ([A-Za-z:-]+)="([^"]*)"/g)) {
    const binding = /^\{\{(.*)\}\}$/.exec(match[2])
    attributes[match[1]] = !binding ? match[2] : binding[1] === 'true' ? true : binding[1] === 'false' ? false : data[binding[1]]
  }
  return attributes
}

// ---- [EN] With the libraries installed. [CN] 以下需要已安装各库。

// [EN] The nine image names of the shared configuration: the library's own cylImagePath puts each under the folder
//      index.wxml names, and the install script has copied <name>.png there. The library adds no extension, so the
//      path it gives is not that file (a TODO for CYLTabBarController, docs/Examples.md). The test holds today's path:
//      it fails when the library starts to add an extension, and is then changed to check that the path is the file.
// [CN] 共用配置中的九个图片名：库自身的 cylImagePath 把每个名称放到 index.wxml 指定的目录之下，安装脚本已把 <name>.png 复制到该目录。
//      库不添加扩展名，因此它给出的路径并不是该文件（CYLTabBarController 的 TODO，见 docs/Examples.md）。本测试固定当前的路径：
//      库开始添加扩展名时它会失败，届时改为检查该路径就是该文件。
test('installed: the tab image names resolve under shared/images, where the install script copied their PNG files', { skip }, () => {
  const { cylImagePath } = require(path.join(npmRoot, 'cyl-tab-bar-controller-miniprogram', 'cyl-tab-bar', 'cyl_configuration.js'))
  const base = fs.readFileSync(path.join(miniprogram, 'custom-tab-bar/index.wxml'), 'utf8').match(/ image-base-path="([^"]+)"/)[1]
  assert.strictEqual(base, '/shared/images')
  const names = SHARED.tabBar.CYLTabBarControllerTabBarItemsAttributes
    .flatMap((item) => [item.CYLTabBarItemImage, item.CYLTabBarItemSelectedImage])
    .concat(SHARED.tabBar.CYLTabBarControllerPlusButton.CYLTabBarItemImage)
  assert.strictEqual(names.length, 9)
  names.forEach((name) => {
    assert.strictEqual(cylImagePath(name, { imageBasePath: base }), base + '/' + name)
    assert.ok(fs.existsSync(path.join(miniprogram, base, name + '.png')), name + '.png')
  })
})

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
  json(path.join(miniprogram, 'app.json')).pages.concat('custom-tab-bar/index').forEach((page) => visitComponent(path.join(miniprogram, page)))
  assert.deepStrictEqual(missing, [])
  const reached = (name) => Array.from(components).some((base) => base.startsWith(path.join(npmRoot, name) + path.sep))
  ;['cyl-web-view-controller-miniprogram', 'cyl-search-view-controller-miniprogram', 'cyl-placeholder-miniprogram', 'cyl-tag-list-miniprogram', 'cyl-tab-bar-controller-miniprogram'].forEach((name) => {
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
    removeStorageSync: (key) => { delete storage[key] },
    getAppBaseInfo: () => ({ language: 'en' }),
    nextTick: (run) => run(),
    navigateTo: (options) => calls.push(['navigateTo', options.url]),
    redirectTo: (options) => calls.push(['redirectTo', options.url]),
    switchTab: (options) => calls.push(['switchTab', options.url]),
    navigateBack: () => calls.push(['navigateBack']),
  }
  const load = (page, more) => {
    const file = path.join(miniprogram, page + '.js')
    delete require.cache[require.resolve(file)]
    let options
    global.Page = (definition) => { options = definition }
    // [EN] The custom tab bar is a Component: its methods are called as a page's are. [CN] 自定义 TabBar 是 Component：其方法与页面方法一样调用。
    global.Component = (definition) => { options = Object.assign({}, definition, definition.methods) }
    require(file)
    // [EN] A tab page finds its tab bar with getTabBar(); the stub records the route it is told. [CN] Tab 页面通过 getTabBar() 找到自己的 TabBar；桩记录它收到的路由。
    return Object.assign({ data: JSON.parse(JSON.stringify(options.data)), setData(data) { Object.assign(this.data, data) }, route: page,
      getTabBar: () => ({ cyl_syncWithRoute: (route) => calls.push(['syncTabBar', route]) }) }, options, more)
  }
  try {
    return run(load, calls)
  } finally {
    Module._resolveFilename = resolve
    delete global.wx
    delete global.Page
    delete global.Component
  }
}

// [EN] Creates a component of an installed library with Component() replaced, as that library's own tests do: its real
//      JavaScript (properties, lifetimes, methods, the model), no template. `properties`: the attributes a page gives it.
// [CN] 以替换 Component() 的方式创建已安装库的组件，与该库自身的测试相同：运行其真实的 JavaScript（属性、生命周期、方法、模型），不渲染模板。
//      `properties`：页面传给它的属性。
function cylCreateComponent(folder, properties) {
  const file = path.join(npmRoot, folder, 'index.js')
  delete require.cache[require.resolve(file)]
  let definition
  const keep = global.Component
  global.Component = (options) => { definition = options }
  try {
    require(file)
  } finally {
    global.Component = keep
  }
  const instance = { data: JSON.parse(JSON.stringify(definition.data)), properties: {}, events: [] }
  Object.keys(definition.properties).forEach((key) => { instance.properties[key] = definition.properties[key].value })
  Object.assign(instance.properties, properties)
  Object.assign(instance, definition.methods)
  instance.setData = (values) => Object.keys(values).forEach((key) => {
    instance.data[key] = values[key]
    if (key in instance.properties) instance.properties[key] = values[key]
  })
  instance.triggerEvent = (name, detail) => { instance.events.push([name, detail]) }
  instance.selectComponent = () => null
  definition.lifetimes.created.call(instance)
  definition.lifetimes.attached.call(instance)
  return { instance, definition }
}

test('installed: the Browser tab is the first-level field: a tap opens the second-level page with the current address, the search button opens the page, the text follows the page, and its unload releases the listener', { skip }, () => {
  withMiniProgram({}, (load, calls) => {
    const { cylDemoSession } = require('../example/miniprogram/utils/cyl_demo_session')
    const { CYL_DEMO_URL } = require('../example/miniprogram/utils/cyl_demo_url')
    cylDemoSession.set({ address: '', report: null })
    const before = cylDemoSession.listenerCount()
    const page = load('pages/browser/index')
    page.onLoad()
    page.onShow()
    assert.deepStrictEqual(calls, [['syncTabBar', 'pages/browser/index']])
    calls.length = 0
    assert.strictEqual(cylDemoSession.listenerCount(), before + 1)
    assert.strictEqual(page.data.address, CYL_DEMO_URL)
    page.onTestTap()
    page.onFieldTap()
    // [EN] The page of the web-view reports the page it shows, without onShow in between. [CN] web-view 所在页面报告所显示的页面，其间没有 onShow。
    cylDemoSession.set({ address: 'http://localhost:8765/frame.html' })
    assert.strictEqual(page.data.address, 'http://localhost:8765/frame.html')
    page.onFieldTap()
    page.onGo({ detail: { url: 'http://localhost:8765/frame.html' } })
    assert.deepStrictEqual(calls, [
      ['navigateTo', '/pages/test/index'],
      ['navigateTo', '/pages/address/index?address=' + encodeURIComponent(CYL_DEMO_URL)],
      ['navigateTo', '/pages/address/index?address=' + encodeURIComponent('http://localhost:8765/frame.html')],
      ['navigateTo', '/pages/index/index?url=' + encodeURIComponent('http://localhost:8765/frame.html')],
    ])
    // [EN] The core's field passes the library's own names on: the URL preset, the button mode and its tap. [CN] 核心的地址栏把库自身的名称传下去：URL 预设、按钮模式及其点击事件。
    const bar = cylCreateComponent('cyl-search-view-controller-miniprogram/cyl-search-bar', { urlFieldInput: true, editable: false })
    assert.strictEqual(bar.instance.model.isURLField, true)
    assert.strictEqual(bar.instance.data.returnKeyType, 'go')
    assert.strictEqual(bar.definition.properties.editable.value, true)
    bar.instance.onNotEditableTap()
    assert.deepStrictEqual(bar.instance.events.map((event) => event[0]), ['tapwhilenoteditable'])
    page.onUnload()
    assert.strictEqual(cylDemoSession.listenerCount(), before, 'CYLDeallocBlockExecutor ran the teardown blocks')
    assert.strictEqual(page.cylController.isDetached, true)
    cylDemoSession.set({ address: 'https://example.com/later.html' })
    assert.strictEqual(page.data.address, 'http://localhost:8765/frame.html', 'an unloaded page is not updated')
    cylDemoSession.set({ address: '', report: null })
  })
})

test('installed: the second-level address page gives the library\'s cyl-search only properties it declares; Go and a tag replace the page with the web-view, the history records the completed address, Recent has the clear button, closing goes back', { skip }, () => {
  const storage = {}
  withMiniProgram(storage, (load, calls) => {
    const { cylDemoSession } = require('../example/miniprogram/utils/cyl_demo_session')
    const { cylSharedPageAddress } = require('../example/miniprogram/utils/cyl_demo_url')
    cylDemoSession.set({ address: '', report: null })
    const popular = SHARED.addresses.popular.map(cylSharedPageAddress)
    let search = null
    const page = load('pages/address/index', { selectComponent: (selector) => (selector === '#search' ? search : null) })
    assert.deepStrictEqual(page.data.popular, popular)
    // [EN] The template's attributes, as the values WeChat would hand the component. [CN] 模板中的属性，即微信会交给组件的值。
    const tag = fs.readFileSync(path.join(miniprogram, 'pages/address/index.wxml'), 'utf8').replace(/<!--[\s\S]*?-->/g, '').match(/<cyl-search\b[^>]*>/)[0]
    const attributes = cylAttributes(tag, page.data)
    const properties = {}
    Object.keys(attributes).filter((name) => name !== 'id' && !name.startsWith('bind:')).forEach((name) => { properties[name] = attributes[name] })
    const created = cylCreateComponent('cyl-search-view-controller-miniprogram/cyl-search', properties)
    search = created.instance
    Object.keys(properties).forEach((name) => assert.ok(name in created.definition.properties, 'cyl-search declares ' + name))
    const source = fs.readFileSync(path.join(npmRoot, 'cyl-search-view-controller-miniprogram', 'cyl-search', 'index.js'), 'utf8')
    Object.keys(attributes).filter((name) => name.startsWith('bind:')).forEach((name) => assert.ok(source.includes("triggerEvent('" + name.slice(5) + "'"), 'cyl-search sends ' + name.slice(5)))
    assert.strictEqual(typeof search.setQuery, 'function')
    assert.strictEqual(search.model.searchBarView.isURLField, true, 'urlFieldInput marks the field as an address field')
    assert.strictEqual(search.model.isSearchOpen, false)
    const sections = () => search.data.launchSections.map((section) => [section.title, section.isHistory, section.configuration.sections[0].items.map((item) => item.title)])
    // [EN] The page opens with the current address in the field, over the launch view. [CN] 页面打开时输入框中是当前地址，launch view 仍然显示。
    page.onLoad({ address: encodeURIComponent('https://example.com/cylwebview/index.html') })
    page.onReady()
    assert.strictEqual(search.model.isSearchOpen, true)
    assert.strictEqual(search.data.query, 'https://example.com/cylwebview/index.html')
    assert.deepStrictEqual(sections(), [['Popular', false, popular]])
    // [EN] The library's default look: Liquid Glass tags on a Liquid Glass board, set by the library (rule 18). [CN] 库的默认外观：液态玻璃标签与液态玻璃底板，由库设置（规则 18）。
    assert.strictEqual(search.data.launchSections[0].configuration.style.backgroundStyle, 'liquidGlass')
    assert.strictEqual(search.data.launchSections[0].configuration.style.sectionBackgroundStyle, 'liquidGlass')
    // [EN] Typed without a scheme, then Go: what the component sends is handed to the page as WeChat would.
    // [CN] 输入不带协议的文本后按“前往”：把组件发出的事件按微信的方式交给页面。
    const deliver = (name, handler) => {
      const event = search.events.filter((sent) => sent[0] === name).pop()
      search.events.length = 0
      page[handler]({ detail: event[1] })
    }
    search.onTextChange({ detail: { text: 'localhost:8765/tall.html' } })
    assert.deepStrictEqual(search.data.launchSections, [], 'the person changed the text: the launch view goes')
    search.onSubmit({ detail: { text: 'localhost:8765/tall.html' } })
    deliver('submit', 'onSubmit')
    assert.deepStrictEqual(calls, [['redirectTo', '/pages/index/index?url=' + encodeURIComponent('http://localhost:8765/tall.html')]])
    assert.strictEqual(search.model.isSearchOpen, true, 'Go does not close the search: the page is replaced')
    assert.strictEqual(cylDemoSession.state.address, 'http://localhost:8765/tall.html')
    assert.deepStrictEqual(search.history(), ['http://localhost:8765/tall.html'], 'the completed address, the one that was opened')
    calls.length = 0
    // [EN] The next visit: Recent above Popular; a tap on a Popular tag is submitted through the library. [CN] 下次进入：Recent 在 Popular 之上；点击 Popular 标签时通过库提交。
    search.onTextChange({ detail: { text: '' } })
    assert.deepStrictEqual(sections(), [['Recent', true, ['http://localhost:8765/tall.html']], ['Popular', false, popular]])
    search.onLaunchTagTap({ currentTarget: { dataset: { section: 1 } }, detail: { item: 1 } })
    deliver('suggestionselect', 'onSuggestionSelect')
    deliver('submit', 'onSubmit')
    assert.deepStrictEqual(calls, [['redirectTo', '/pages/index/index?url=' + encodeURIComponent(popular[1])]])
    assert.deepStrictEqual(search.history(), [popular[1], 'http://localhost:8765/tall.html'])
    // [EN] The history is in CYLSearch's store of that name: the one the core's CYLWebAddressHistory reads. [CN] 历史保存在 CYLSearch 该名称的存储中：核心的 CYLWebAddressHistory 读取的就是它。
    const { CYLSearchResources, CYLSearchSuggestionCachePolicy } = require('cyl-search-view-controller-miniprogram')
    assert.deepStrictEqual(CYLSearchResources.suggestionCache(CYLSearchSuggestionCachePolicy.database, 'CYLWebViewAddress').cachedQueries(), search.history())
    // [EN] The clear button of Recent (the library's own handler). [CN] Recent 的清空按钮（库自身的处理函数）。
    search.onTextChange({ detail: { text: '' } })
    search.onClear()
    assert.deepStrictEqual(sections(), [['Popular', false, popular]])
    // [EN] An empty text opens nothing. [CN] 空文本不打开任何页面。
    calls.length = 0
    page.onSubmit({ detail: { text: '  ' } })
    assert.deepStrictEqual(calls, [])
    // [EN] The search closed without an address (the library's back arrow, Cancel or Back): the page goes back.
    // [CN] 搜索在未选择地址的情况下关闭（库的返回箭头、取消或返回手势）：页面后退。
    search.events.length = 0
    search.onBarClose()
    assert.strictEqual(search.model.isSearchOpen, false)
    deliver('close', 'onClose')
    assert.deepStrictEqual(calls, [['navigateBack']])
    cylDemoSession.set({ address: '', report: null })
  })
})

test('installed: the address the page opens is the one the library records: the core\'s rule and CYLSearchURLCompletion agree on the popular addresses and on plain inputs', { skip }, () => {
  withMiniProgram({}, () => {
    const { CYLSearchURLCompletion } = require('cyl-search-view-controller-miniprogram')
    const { cylAddressForInput } = require('../src/index')
    const { cylSharedPageAddress } = require('../example/miniprogram/utils/cyl_demo_url')
    SHARED.addresses.popular.map(cylSharedPageAddress).concat('localhost:8765/tall.html', 'example.com', ' https://a.example/x ', '127.0.0.1:8765/index.html', '10.0.2.2/x').forEach((text) => {
      assert.strictEqual(CYLSearchURLCompletion.completedURL(text), cylAddressForInput(text), text)
    })
  })
})

test('installed: the Demos tab lists the shared catalog with the library\'s model, and a tap opens the item\'s page', { skip }, () => {
  withMiniProgram({}, (load, calls) => {
    const { CYL_DEMO_URL } = require('../example/miniprogram/utils/cyl_demo_url')
    const page = load('pages/demos/index')
    page.onShow()
    const model = require(path.join(npmRoot, 'cyl-tag-list-miniprogram', 'cyl-tag-list', 'model.js'))
    const list = model.normalize(page.data.catalogList)
    assert.deepStrictEqual(list.sections.map((section) => [section.title, section.items.map((item) => [item.title, item.subtitle])]),
      WEB_SECTIONS.map((section) => [section.title, section.items.map((item) => [item.title, item.subtitle])]))
    assert.strictEqual(list.style.backgroundStyle, 'liquidGlass')
    assert.strictEqual(list.style.sectionBackgroundStyle, 'liquidGlass')
    assert.strictEqual(list.defaultVisibleRows, SHARED.catalog.foldRows)
    assert.strictEqual(list.foldControl.position, 'tail')
    assert.strictEqual(model.longPressDecision(list.longPressActions, true), 'callout')
    page.onDemoTap({ detail: { section: 0, item: 1, title: 'syncCall' } })
    page.onDemoTap({ detail: { section: 9, item: 0, title: '' } })
    assert.deepStrictEqual(calls, [['syncTabBar', 'pages/demos/index'], ['navigateTo', '/pages/index/index?url=' + encodeURIComponent(CYL_DEMO_URL + '#syncCall')]])
  })
})

// ---- [EN] The Test panel (docs/Example-Test-Panel.md). [CN] 测试面板。

test('Test panel data: every switch is listed and disabled with its reason, the todo scenario is disabled, every probe is unavailable', () => {
  const { cylToggleItems, cylScenarioItems, cylProbeItems, cylToggleReason } = require('../example/miniprogram/utils/cyl_test_panel')
  const toggles = cylToggleItems(SCENARIOS)
  assert.strictEqual(toggles.length, SCENARIOS.toggles.length, 'no switch is hidden')
  toggles.forEach((tag, index) => {
    assert.strictEqual(tag.enabled, false, tag.title)
    assert.ok(tag.subtitle.length > 0, tag.title)
    assert.strictEqual(tag.subtitle, SCENARIOS.toggles[index].status === 'todo' ? SCENARIOS.toggles[index].todo : SCENARIOS.toggles[index].notReady.miniProgram)
  })
  // [EN] A platform that names an api would get an enabled tag. [CN] 平台给出 api 的开关会是可用标签。
  assert.strictEqual(cylToggleReason({ api: { miniProgram: 'x' }, notReady: {} }), '')
  assert.strictEqual(cylToggleReason({ api: {}, notReady: {} }), 'TODO: no api named for this platform')
  const scenarios = cylScenarioItems(SCENARIOS)
  assert.deepStrictEqual(scenarios.map((tag) => tag.enabled), SCENARIOS.scenarios.map((scenario) => scenario.status !== 'todo'))
  const login = SCENARIOS.scenarios.find((scenario) => scenario.id === 'githubLogin')
  const probes = cylProbeItems(login)
  assert.deepStrictEqual(probes.map((tag) => tag.title), login.probes.map((probe) => probe.id + ': unavailable'))
  assert.ok(probes.every((tag) => /^(a web-view|the Mini Program)/.test(tag.subtitle)))
  assert.deepStrictEqual(cylProbeItems(null), [])
})

test('installed: the Test panel lists switches, scenarios and the probes of the last run; a scenario opens its url', { skip }, () => {
  withMiniProgram({}, (load, calls) => {
    const { CYL_DEMO_URL } = require('../example/miniprogram/utils/cyl_demo_url')
    const page = load('pages/test/index')
    const model = require(path.join(npmRoot, 'cyl-tag-list-miniprogram', 'cyl-tag-list', 'model.js'))
    page.onShow()
    let list = model.normalize(page.data.testList)
    assert.deepStrictEqual(list.sections.map((section) => section.title), ['Switches', 'Scenarios'])
    assert.ok(list.sections[0].items.every((item) => item.enabled === false))
    page.onTagTap({ detail: { section: 0, item: 0 } })
    page.onTagTap({ detail: { section: 1, item: SCENARIOS.scenarios.findIndex((scenario) => scenario.status === 'todo') } })
    assert.deepStrictEqual(calls, [], 'a switch and a todo scenario do nothing')
    page.onTagTap({ detail: { section: 1, item: 0 } })
    assert.deepStrictEqual(calls, [['navigateTo', '/pages/index/index?url=' + encodeURIComponent(SCENARIOS.scenarios[0].url)]])
    page.onShow()
    list = model.normalize(page.data.testList)
    assert.strictEqual(list.sections[2].title, 'Last run: ' + SCENARIOS.scenarios[0].title)
    assert.strictEqual(list.sections[2].items.length, SCENARIOS.scenarios[0].probes.length)
    const relative = load('pages/test/index')
    relative.onTagTap({ detail: { section: 1, item: SCENARIOS.scenarios.findIndex((scenario) => scenario.id === 'localSelfCheck') } })
    assert.strictEqual(calls[1][1], '/pages/index/index?url=' + encodeURIComponent(CYL_DEMO_URL))
  })
})

test('installed: the Self-check page runs the shared page and lists a late report as tags', { skip }, () => {
  withMiniProgram({}, (load, calls) => {
    const { cylDemoSession } = require('../example/miniprogram/utils/cyl_demo_session')
    const { CYL_DEMO_URL } = require('../example/miniprogram/utils/cyl_demo_url')
    cylDemoSession.set({ address: '', report: { old: true } })
    const before = cylDemoSession.listenerCount()
    const page = load('pages/selfcheck/index')
    page.onLoad()
    page.onShow()
    assert.strictEqual(page.data.checkList.sections.length, 2)
    page.onCheckTap({ detail: { section: 1, item: 0, title: 'old' } })
    page.onCheckTap({ detail: { section: 0, item: 0, title: 'Run the self-check' } })
    assert.deepStrictEqual(calls, [['syncTabBar', 'pages/selfcheck/index'], ['navigateTo', '/pages/index/index?url=' + encodeURIComponent(CYL_DEMO_URL)]])
    assert.deepStrictEqual(page.data.checkList.sections.map((section) => section.title), ['Self-check'], 'the check list belongs to one run')
    cylDemoSession.set({ report: { globals: true, syncCall: false } })
    assert.strictEqual(page.data.checkList.sections[1].title, 'Self-check: 1 of 2 passed')
    const model = require(path.join(npmRoot, 'cyl-tag-list-miniprogram', 'cyl-tag-list', 'model.js'))
    const checks = model.normalize(page.data.checkList)
    assert.strictEqual(checks.style.backgroundStyle, 'liquidGlass')
    assert.strictEqual(checks.style.sectionBackgroundStyle, 'liquidGlass')
    assert.deepStrictEqual(checks.sections[1].items.map((item) => [item.title, item.subtitle, item.image]),
      page.data.checkList.sections[1].items.map((tag) => [tag.title, tag.subtitle, tag.image]))
    assert.deepStrictEqual(checks.sections[1].items.map((item) => item.title + ':' + item.subtitle), ['globals:passed', 'syncCall:failed'])
    assert.strictEqual(model.longPressDecision(checks.longPressActions, true), 'callout')
    page.onUnload()
    assert.strictEqual(cylDemoSession.listenerCount(), before)
    cylDemoSession.set({ report: null })
    assert.strictEqual(page.data.checkList.sections.length, 2, 'an unloaded page is not updated')
  })
})

test('installed: the Events tab lists what the cyl-web-view reported, marks it read when shown, and clears it', { skip }, () => {
  withMiniProgram({}, (load, calls) => {
    const { cylDemoSession } = require('../example/miniprogram/utils/cyl_demo_session')
    cylDemoSession.clearEvents()
    const page = load('pages/events/index')
    page.onLoad()
    assert.strictEqual(page.data.eventList, null)
    cylDemoSession.addEvent('load', 'https://example.com/a.html')
    cylDemoSession.addEvent('bridgeready', 'https://example.com/a.html')
    assert.strictEqual(cylDemoSession.state.unreadEvents, 2)
    assert.deepStrictEqual(page.data.eventList.sections[0].items.map((tag) => tag.title), ['1 load', '2 bridgeready'])
    const model = require(path.join(npmRoot, 'cyl-tag-list-miniprogram', 'cyl-tag-list', 'model.js'))
    assert.strictEqual(model.normalize(page.data.eventList).sections[0].showsClearButton, true)
    page.onShow()
    assert.strictEqual(cylDemoSession.state.unreadEvents, 0)
    assert.strictEqual(page.data.eventList.sections[0].items.length, 2)
    page.onClearEvents({ detail: { section: 0, sectionTitle: 'Events' } })
    assert.strictEqual(page.data.eventList, null)
    page.onUnload()
    assert.deepStrictEqual(calls, [['syncTabBar', 'pages/events/index']])
  })
})

test('installed: the About tab lists About and Catalog, searches the catalog titles, and a catalog tag opens its page', { skip }, () => {
  withMiniProgram({}, (load, calls) => {
    const { CYL_DEMO_URL } = require('../example/miniprogram/utils/cyl_demo_url')
    let hidden = 0
    const page = load('pages/about/index', { selectComponent: (selector) => (selector === '#bar' ? { hideKeyboard() { hidden += 1 } } : null) })
    const titles = () => (page.data.aboutList ? page.data.aboutList.sections.map((section) => [section.title, section.items.map((tag) => tag.title)]) : null)
    const all = WEB_SECTIONS.reduce((list, section) => list.concat(section.items.map((item) => item.title)), [])
    assert.deepStrictEqual(titles(), [['About', ['version ' + json(path.join(root, 'example', 'package.json')).version, 'platform wechat-miniprogram', 'origin business domains']], ['Catalog', all]])
    page.onTagTap({ detail: { section: 0, item: 1, title: 'platform wechat-miniprogram' } })
    assert.deepStrictEqual(calls, [], 'an About tag has no page')
    page.onSearchText({ detail: { text: 'co' } })
    assert.deepStrictEqual(titles(), [['Catalog', ['Cookie']]])
    page.onTagTap({ detail: { section: 0, item: 0, title: 'Cookie' } })
    assert.deepStrictEqual(calls, [['navigateTo', '/pages/index/index?url=' + encodeURIComponent(CYL_DEMO_URL + '#cookie')]])
    page.onSearchText({ detail: { text: 'cozzz' } })
    assert.strictEqual(titles(), null)
    page.onSearchText({ detail: { text: '' } })
    assert.strictEqual(titles().length, 2)
    page.onSearchSubmit()
    assert.strictEqual(hidden, 1)
  })
})

test('installed: the custom tab bar hands the shared configuration to the library, which reads four tabs and the plus button with its page', { skip }, () => {
  withMiniProgram({}, (load, calls) => {
    const { cylDemoSession } = require('../example/miniprogram/utils/cyl_demo_session')
    cylDemoSession.clearEvents()
    const before = cylDemoSession.listenerCount()
    const barCalls = []
    const bar = {
      cylSelectPage: (pageIdentifier) => { barCalls.push(['select', pageIdentifier]); return true },
      cylShowBadgeValue: (identifier, value) => barCalls.push(['badge', identifier, value]),
      cylClearBadge: (identifier) => barCalls.push(['clear', identifier]),
    }
    let mounted = false
    const tabBar = load('custom-tab-bar/index', { selectComponent: (selector) => (mounted && selector === '#bar' ? bar : null) })
    assert.deepStrictEqual(tabBar.data.configuration, SHARED.tabBar, 'the shared file, unchanged')
    // [EN] The library's own reader: the tabs in order, the plus button with a page (so a tap selects it and sends select).
    // [CN] 库自身的读取函数：按顺序的各 Tab，以及带页面的加号按钮（因此点击会选中它并发送 select）。
    const { cylReadConfiguration } = require(path.join(npmRoot, 'cyl-tab-bar-controller-miniprogram', 'cyl-tab-bar', 'cyl_configuration.js'))
    const model = cylReadConfiguration(tabBar.data.configuration, {})
    assert.deepStrictEqual(model.items.map((item) => [item.identifier, item.pageIdentifier, item.title]),
      [['browser', 'browser', 'Browser'], ['demos', 'demos', 'Demos'], ['events', 'events', 'Events'], ['about', 'about', 'About']])
    assert.deepStrictEqual([model.plusButton.pageIdentifier, model.plusButton.hasPage, model.plusButton.title], ['selfcheck', true, 'Self-check'])
    tabBar.lifetimes.attached.call(tabBar)
    // [EN] A page shown before the bar is mounted waits until ready. [CN] 在 TabBar 挂载之前显示的页面等到 ready。
    tabBar.cyl_syncWithRoute('pages/demos/index')
    assert.deepStrictEqual(barCalls, [])
    mounted = true
    tabBar.lifetimes.ready.call(tabBar)
    assert.deepStrictEqual(barCalls, [['select', 'demos'], ['clear', 'events']])
    barCalls.length = 0
    cylDemoSession.addEvent('load', 'https://example.com/a.html')
    cylDemoSession.set({ address: 'https://example.com/a.html' })
    cylDemoSession.addEvent('bridgeready')
    cylDemoSession.markEventsRead()
    assert.deepStrictEqual(barCalls, [['badge', 'events', '1'], ['badge', 'events', '2'], ['clear', 'events']], 'only a new count draws the bar')
    tabBar.cyl_onSelect({ detail: { pageIdentifier: 'selfcheck', isPlusButton: true } })
    tabBar.cyl_onSelect({ detail: { pageIdentifier: 'about', isPlusButton: false } })
    assert.deepStrictEqual(calls, [['switchTab', '/pages/selfcheck/index'], ['switchTab', '/pages/about/index']])
    tabBar.lifetimes.detached.call(tabBar)
    assert.strictEqual(cylDemoSession.listenerCount(), before)
    cylDemoSession.clearEvents()
    cylDemoSession.set({ address: '' })
  })
})

test('installed: the page of the web-view reports the address, hands the report over, replaces itself on an error, and its unload resets the engine', { skip }, () => {
  withMiniProgram({}, (load, calls) => {
    const { cylDemoSession } = require('../example/miniprogram/utils/cyl_demo_session')
    cylDemoSession.set({ address: '', report: null })
    cylDemoSession.clearEvents()
    const engine = new CYLJSBridgeEngine()
    const page = load('pages/index/index', { selectComponent: (selector) => (selector === '#web' ? { engine } : null) })
    page.onLoad({ url: encodeURIComponent('https://example.com/a.html?x=1#top') })
    assert.strictEqual(page.data.url, 'https://example.com/a.html?x=1#top')
    engine.dispatchEvent('tick', {})
    page.onPageLoad({ detail: { src: 'https://example.com/b.html#top&' + engine.hash } })
    assert.strictEqual(cylDemoSession.state.address, 'https://example.com/b.html#top')
    page.onBridgeReady()
    page.onPageMessage({ detail: { data: [{ hello: 1 }] } })
    assert.deepStrictEqual(cylDemoSession.state.events.map((event) => event.name + ' ' + event.detail),
      ['load https://example.com/b.html#top', 'bridgeready https://example.com/a.html?x=1#top', 'message [{"hello":1}]'], 'the Events tab lists them')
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
    assert.deepStrictEqual(cylDemoSession.state.events.slice(-2).map((event) => event.name + ' ' + event.detail), ['error https://example.com/missing.html', 'error https://example.com/other.html'])
    cylDemoSession.clearEvents()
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
