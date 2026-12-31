// Usage: node --test scripts/shared-scenarios.test.js
//
// [EN] The test panel is data: Example-Shared/catalog/cyl_webview_scenarios.json (docs/Example-Test-Panel.md). This fails when an id
//      repeats, a scenario names a switch that does not exist, a platform is neither served nor explained for a switch, a probe uses
//      an operator the examples do not know, or an API named for iOS or Android cannot be found in the sources.
// [CN] 测试面板是数据：Example-Shared/catalog/cyl_webview_scenarios.json（docs/Example-Test-Panel.md）。id 重复、场景引用不存在的开关、
//      某个平台对某个开关既没有接口也没有说明、探针使用未知运算符、或为 iOS / Android 写出的接口在源码中找不到时，本测试失败。
const test = require('node:test')
const assert = require('node:assert')
const fs = require('node:fs')
const path = require('node:path')

const root = path.join(__dirname, '..')
const config = JSON.parse(fs.readFileSync(path.join(root, 'Example-Shared/catalog/cyl_webview_scenarios.json'), 'utf8'))
const OPERATORS = ['equals', 'contains', 'greaterThan', 'containsAll']

function sources(dir, exts) {
  const out = []
  for (const name of fs.readdirSync(dir, { withFileTypes: true })) {
    if (['node_modules', 'build', '.gradle', '.yarn'].includes(name.name)) continue
    const p = path.join(dir, name.name)
    if (name.isDirectory()) out.push(...sources(p, exts))
    else if (exts.some((e) => name.name.endsWith(e))) out.push(fs.readFileSync(p, 'utf8'))
  }
  return out
}
const swift = sources(path.join(root, 'Sources'), ['.swift']).join('\n')
const kotlin = sources(path.join(root, 'Example-Android/cylwebview/src/main'), ['.kt']).join('\n')

const harmony = sources(path.join(root, 'CrossPlatform/harmonyos-cylwebview/cylwebview/src/main/ets'), ['.ets', '.ts']).join('\n')

test('ids are unique', () => {
  for (const list of [config.toggles, config.scenarios]) {
    const ids = list.map((x) => x.id)
    assert.strictEqual(new Set(ids).size, ids.length, 'an id repeats: ' + ids.join(','))
  }
})

test('every platform is either served or explained for every switch', () => {
  for (const t of config.toggles) {
    for (const p of config.platforms) {
      const served = Boolean(t.api && t.api[p])
      const explained = Boolean(t.notReady && t.notReady[p])
      assert.ok(served || explained, `${t.id}: ${p} has neither an API nor a notReady text`)
      assert.ok(!(served && explained), `${t.id}: ${p} has both`)
    }
    for (const p of [...Object.keys(t.api || {}), ...Object.keys(t.notReady || {})]) {
      assert.ok(config.platforms.includes(p), `${t.id}: unknown platform ${p}`)
    }
  }
})

test('a switch that is TODO says why and serves no platform', () => {
  for (const t of config.toggles.filter((x) => x.status === 'todo')) {
    assert.ok(t.todo, `${t.id}: a todo switch needs a todo text`)
    assert.deepStrictEqual(Object.keys(t.api || {}), [], `${t.id}: a todo switch has an API`)
  }
})

test('scenarios name existing switches and known operators', () => {
  const ids = new Set(config.toggles.map((t) => t.id))
  for (const s of config.scenarios) {
    for (const id of s.runWith) assert.ok(ids.has(id), `${s.id}: unknown switch ${id}`)
    assert.ok(s.todoRef, `${s.id}: todoRef is empty`)
    if (s.status !== 'todo') assert.ok(s.url, `${s.id}: no url`)
    const probeIds = s.probes.map((p) => p.id)
    assert.strictEqual(new Set(probeIds).size, probeIds.length, `${s.id}: a probe id repeats`)
    for (const p of s.probes) {
      assert.ok(OPERATORS.includes(p.expect.op), `${s.id}.${p.id}: unknown operator ${p.expect.op}`)
      assert.ok(['page', 'native'].includes(p.where), `${s.id}.${p.id}: where`)
      if (p.where === 'page') assert.ok(p.js, `${s.id}.${p.id}: no js`)
      else assert.ok(p.read && p.host, `${s.id}.${p.id}: a native probe needs read and host`)
    }
  }
})

test('the page probes are valid JavaScript', () => {
  for (const s of config.scenarios) {
    for (const p of s.probes.filter((x) => x.where === 'page')) {
      assert.doesNotThrow(() => new Function('return (' + p.js + ')'), `${s.id}.${p.id}: ${p.js}`)
    }
  }
})

test('the iOS, Android and HarmonyOS APIs named exist in the sources', () => {
  const tokens = (text) => text.match(/[A-Za-z_][A-Za-z0-9_]{5,}/g) || []
  const skip = new Set(['engine', 'config', 'widget', 'Cronet', 'trait', 'process', 'setting', 'iOS', 'completion', 'directory', 'scheme', 'hostMappings', 'iOS17'])
  for (const t of config.toggles) {
    for (const [platform, text] of Object.entries(t.api || {})) {
      const haystack = platform === 'ios' ? swift : platform === 'android' ? kotlin : platform === 'harmonyOS' ? harmony : null
      if (!haystack) continue
      // [EN] The identifiers that start with CYL or are camelCase members: each must appear somewhere in the sources.
      // [CN] 以 CYL 开头或为小驼峰成员的标识符：每个都必须出现在源码中。
      for (const name of tokens(text).filter((n) => !skip.has(n) && (/^CYL/.test(n) || /[a-z][A-Z]/.test(n)))) {
        assert.ok(haystack.includes(name), `${t.id}: ${platform} API ${name} is not in the sources`)
      }
    }
  }
})

// [EN] `localServerScenarios`: pages of the phone's own web server (docs/Local-Server.md). The Android and the HarmonyOS Test panels read them so far.
// [CN] `localServerScenarios`：手机自带 Web 服务的页面（docs/Local-Server.md）。目前 Android 与鸿蒙的测试面板读取。
test('local server scenarios: ids, bilingual text, known switches, url or path', () => {
  const list = config.localServerScenarios
  assert.ok(Array.isArray(list) && list.length > 0, 'localServerScenarios is missing')
  const ids = list.map((x) => x.id)
  assert.strictEqual(new Set(ids).size, ids.length, 'an id repeats: ' + ids.join(','))
  const switches = new Set(config.toggles.map((t) => t.id))
  for (const s of list) {
    for (const key of ['title', 'situation', 'expect', 'proves']) {
      assert.ok(s[key] && s[key].en && s[key].cn, `${s.id}: ${key} needs en and cn text`)
    }
    for (const id of Object.keys(s.switches || {})) assert.ok(switches.has(id), `${s.id}: unknown switch ${id}`)
    assert.ok(typeof s.switches === 'object', `${s.id}: switches is missing`)
    assert.ok(Boolean(s.path) !== Boolean(s.url), `${s.id}: exactly one of path and url`)
    if (s.path) assert.ok(s.path.startsWith('/'), `${s.id}: path starts with /`)
    if (s.url) {
      assert.ok(s.url.includes('{port}'), `${s.id}: a url on the local server uses {port}`)
      assert.ok(s.url.includes('token={token}'), `${s.id}: a url on the local server carries token={token}`)
    }
    if (s.mapping) {
      assert.ok(s.switches.hostMapping === true, `${s.id}: a mapping needs hostMapping on`)
      for (const [host, ip] of Object.entries(s.mapping)) assert.ok(host && ip, `${s.id}: empty mapping entry`)
    }
    assert.ok(s.expectLoadFail || s.probes.length > 0, `${s.id}: needs probes or expectLoadFail`)
    const probeIds = s.probes.map((p) => p.id)
    assert.strictEqual(new Set(probeIds).size, probeIds.length, `${s.id}: a probe id repeats`)
    for (const p of s.probes) {
      assert.ok(OPERATORS.includes(p.expect.op), `${s.id}.${p.id}: unknown operator ${p.expect.op}`)
      assert.strictEqual(p.where, 'page', `${s.id}.${p.id}: only page probes`)
      assert.doesNotThrow(() => new Function('return (' + p.js + ')'), `${s.id}.${p.id}: ${p.js}`)
    }
  }
})

test('local server scenarios: the pages and endpoints they open exist', () => {
  const routes = ['/web/', '/echo', '/status/', '/slow', '/cookie', '/dns', '/sso/start']
  for (const s of config.localServerScenarios) {
    const target = s.path || new URL(s.url.replace('{port}', '1').replace('{token}', 't')).pathname
    assert.ok(routes.some((r) => target.startsWith(r)), `${s.id}: ${target} is served by no route of CYLExampleLocalServer`)
    const file = target.split('?')[0]
    if (file.startsWith('/web/')) assert.ok(fs.existsSync(path.join(root, 'Example-Shared', file.slice(1))), `${s.id}: ${file} is not in Example-Shared`)
  }
})

test('DNS pollution cases are plain: bilingual title, what you should see, what it proves', () => {
  const ids = new Set(config.toggles.map((t) => t.id))
  const seen = new Set()
  assert.ok(config.dnsPollutionCases.length >= 7)
  for (const c of config.dnsPollutionCases) {
    assert.ok(!seen.has(c.id), `${c.id} repeats`)
    seen.add(c.id)
    for (const key of ['title', 'situation', 'expect', 'proves']) {
      assert.ok(c[key] && c[key].en && c[key].cn, `${c.id}: ${key} needs en and cn`)
    }
    assert.ok(c.url, `${c.id}: no url`)
    for (const id of Object.keys(c.switches)) assert.ok(ids.has(id), `${c.id}: unknown switch ${id}`)
    for (const [host, ip] of Object.entries(c.mapping || {})) {
      assert.ok(host.length > 0, `${c.id}: empty host`)
      assert.ok(ip === '<real IP>' || /^\d{1,3}(\.\d{1,3}){3}$/.test(ip), `${c.id}: ${ip} is not an IPv4 literal or the <real IP> placeholder`)
      assert.ok(c.switches.hostMapping === true, `${c.id}: a mapping needs the hostMapping switch on`)
    }
    for (const u of c.sources) assert.ok(/^https:\/\//.test(u), `${c.id}: source ${u}`)
  }
})

// [EN] Panel v2 (Android): optional `compareSwitch` and `expectLoadFail` on any scenario list. `compareSwitch` is the switch the Compare ON vs OFF
//      button turns off, so it must be a known switch that the scenario turns on.
// [CN] 面板 v2（Android）：任一场景列表可带可选的 `compareSwitch` 与 `expectLoadFail`。`compareSwitch` 是“对比开 / 关”按钮要关闭的开关，
//      因此必须是已知开关，且场景本身把它开启。
test('panel v2: compareSwitch is a switch the scenario turns on; expectLoadFail is a boolean', () => {
  const ids = new Set(config.toggles.map((t) => t.id))
  for (const key of ['scenarios', 'localServerScenarios', 'dnsPollutionCases']) {
    for (const s of config[key]) {
      if (s.expectLoadFail !== undefined) assert.strictEqual(typeof s.expectLoadFail, 'boolean', `${s.id}: expectLoadFail`)
      if (s.compareSwitch === undefined) continue
      assert.ok(ids.has(s.compareSwitch), `${s.id}: unknown compareSwitch ${s.compareSwitch}`)
      const on = Array.isArray(s.runWith) ? s.runWith : Object.keys(s.switches || {}).filter((k) => s.switches[k] === true)
      assert.ok(on.includes(s.compareSwitch), `${s.id}: compareSwitch ${s.compareSwitch} is not turned on by the scenario`)
    }
  }
})

test('panel v2: a case that expects the load to fail has no probes (nothing to run in a page that did not load)', () => {
  for (const key of ['scenarios', 'localServerScenarios', 'dnsPollutionCases']) {
    for (const s of config[key]) if (s.expectLoadFail) assert.ok(!(s.probes || []).length, `${s.id}: expectLoadFail with probes`)
  }
})

const showcasePages = fs.readdirSync(path.join(root, 'Example-Shared/web/showcase')).filter((f) => f.endsWith('.html')).map((f) => 'showcase/' + f)

test('dnsPollutionCases on the local server carry token={token}', () => {
  for (const s of config.dnsPollutionCases) if ((s.url || '').includes('{port}')) assert.ok(s.url.includes('token={token}'), `${s.id}: a url on the local server carries token={token}`)
})

test('local server pages: no referrer, and links and forms go through withToken', () => {
  const read = (p) => fs.readFileSync(path.join(root, 'Example-Shared', 'web', p), 'utf8')
  // The token sits in the address: a page must not send it on in a Referer header.
  for (const p of ['local/index.html', 'local/echo.html', 'local/sso.html', 'dns/burst.html']) {
    assert.ok(/<meta name="referrer" content="no-referrer">/.test(read(p)), `${p}: <meta name="referrer" content="no-referrer"> is missing`)
  }
  assert.ok(/\.action = withToken\('\/echo'\)/.test(read('local/echo.html')), 'echo.html: the form action does not go through withToken')
  assert.ok(/querySelectorAll\('#list a'\)[\s\S]*withToken\(a\.getAttribute\('href'\)\)/.test(read('local/index.html')), 'index.html: links are not rewritten with withToken')
  assert.ok(/querySelectorAll\('#intro a'\)[\s\S]*withToken\(a\.getAttribute\('href'\)\)/.test(read('local/sso.html')), 'sso.html: links are not rewritten with withToken')
})

// [EN] Optional `fallbackToSystemDns` (boolean) on a DNS case: the case runs with the proxy's system-DNS fallback set to it (the default is true). Only
//      case B switches it off, so that the pollution cannot be hidden by the fallback; case D keeps the default on purpose and says so.
// [CN] DNS 用例的可选字段 `fallbackToSystemDns`（布尔）：用例运行时把代理的“回退到系统 DNS”设为该值（默认 true）。只有用例 B 把它关闭，
//      使污染不会被回退掩盖；用例 D 有意保持默认开启，并在文字中说明。
test('DNS cases: fallbackToSystemDns is a boolean; only case B turns it off; case D says the fallback is on', () => {
  const off = []
  for (const c of config.dnsPollutionCases) {
    if (c.fallbackToSystemDns === undefined) continue
    assert.strictEqual(typeof c.fallbackToSystemDns, 'boolean', `${c.id}: fallbackToSystemDns`)
    if (c.fallbackToSystemDns === false) off.push(c.id)
  }
  assert.deepStrictEqual(off, ['dnsPollutedLoopback'])
  const byId = Object.fromEntries(config.dnsPollutionCases.map((c) => [c.id, c]))
  assert.ok(/fallback is switched off/.test(byId.dnsPollutedLoopback.situation.en), 'case B situation names the switch')
  assert.ok(/fallback is ON by design/.test(byId.dnsBadIpFallsBack.situation.en), 'case D situation says the fallback is on')
})

test('local server pages carry the token: one identical snippet, and every request URL goes through withToken', () => {
  const pages = ['local/index.html', 'local/echo.html', 'local/sso.html', 'dns/burst.html', ...showcasePages]
  const snippets = pages.map((p) => {
    const text = fs.readFileSync(path.join(root, 'Example-Shared', 'web', p), 'utf8')
    const m = text.match(/\/\* cyl-token:begin[\s\S]*?cyl-token:end \*\//)
    assert.ok(m, `${p}: the token snippet is missing`)
    return m[0].replace(/\r/g, '')
  })
  for (const s of snippets) assert.strictEqual(s, snippets[0], 'the token snippet differs between pages')
  const read = (p) => fs.readFileSync(path.join(root, 'Example-Shared', 'web', p), 'utf8')
  assert.ok(/fetch\(withToken\(/.test(read('local/echo.html')) && /x\.open\('POST', withToken\(/.test(read('local/echo.html')))
  assert.ok(/fetch\(withToken\(/.test(read('dns/burst.html')))
  // The snippet works: with a token it appends it, without one it leaves the URL alone.
  const code = snippets[0].replace(/\/\*[\s\S]*?\*\//g, '')
  const make = (search) => new Function('location', 'URLSearchParams', code + '; return withToken')({ search }, URLSearchParams)
  assert.strictEqual(make('?token=ab')('/x'), '/x?token=ab')
  assert.strictEqual(make('?auto=1&token=a%20b')('/x?i=1'), '/x?i=1&token=a%20b')
  assert.strictEqual(make('?auto=1')('/x?i=1'), '/x?i=1')
})

// [EN] The Showcase (docs/Example-Showcase.md): demo sites for the Android example's Test panel, data in `showcase` of the shared file. Local pages live in
//      Example-Shared/web/showcase and use only the routes every platform's server has; real sites are https (one plain http page says `cleartext: true`).
// [CN] 展示（docs/Example-Showcase.md）：Android 示例测试面板的演示网站，数据在共用文件的 `showcase`。本地页面在 Example-Shared/web/showcase，
//      只使用各平台服务都有的路由；真实网站使用 https（唯一的明文 http 页面写明 `cleartext: true`）。
const showcase = config.showcase
const COMPARE = ['sideBySide', 'sequential', 'none']
const SERVER_ROUTES = ['/web/', '/echo', '/status/', '/slow', '/cookie', '/dns', '/sso/']

test('showcase: ids, bilingual text, known switches, compare mode and platforms', () => {
  const switches = new Set(config.toggles.map((t) => t.id))
  assert.ok(showcase && showcase.title.en && showcase.title.cn && Array.isArray(showcase.demos) && showcase.demos.length >= 6, 'showcase is missing or small')
  const ids = showcase.demos.map((d) => d.id)
  assert.strictEqual(new Set(ids).size, ids.length, 'an id repeats: ' + ids.join(','))
  for (const d of showcase.demos) {
    for (const key of ['title', 'promise', 'caption']) assert.ok(d[key] && d[key].en && d[key].cn, `${d.id}: ${key} needs en and cn text`)
    assert.ok(['real', 'local'].includes(d.site), `${d.id}: site is real or local`)
    assert.ok(COMPARE.includes(d.compare), `${d.id}: compare is one of ${COMPARE}`)
    assert.ok(typeof d.switches === 'object', `${d.id}: switches is missing`)
    for (const id of Object.keys(d.switches)) assert.ok(switches.has(id), `${d.id}: unknown switch ${id}`)
    if (d.compare !== 'none') {
      assert.ok(d.compareSwitch && d.switches[d.compareSwitch] === true, `${d.id}: compare needs a compareSwitch that the demo turns on`)
    }
    assert.ok(Array.isArray(d.platforms) && d.platforms.length > 0, `${d.id}: platforms`)
    for (const p of d.platforms) assert.ok(config.platforms.includes(p), `${d.id}: unknown platform ${p}`)
    for (const id of Object.keys(d.switches)) {
      const toggle = config.toggles.find((t) => t.id === id)
      for (const p of d.platforms) assert.ok(toggle.api && toggle.api[p], `${d.id}: switch ${id} has no API on ${p}, so the demo cannot run there`)
    }
    // [EN] An app with one web view shows the halves one after the other, so it has its own words. [CN] 只有一个 WebView 的 App 先后显示两半，因此另有文字。
    if (d.compare === 'sideBySide') {
      for (const key of ['sequentialPromise', 'sequentialCaption']) assert.ok(d[key] && d[key].en && d[key].cn, `${d.id}: ${key} needs en and cn text`)
    }
    if (d.mapping) assert.ok(d.switches.hostMapping === true, `${d.id}: a mapping needs hostMapping on`)
  }
})

test('showcase: a real site is https (or says cleartext), a local one uses {port} and {token} and a page that exists', () => {
  for (const d of showcase.demos) {
    if (d.site === 'real') {
      assert.ok(d.cleartext ? /^http:\/\//.test(d.url) : /^https:\/\//.test(d.url), `${d.id}: a real site is https, or http with cleartext: true`)
      assert.ok(!d.url.includes('{port}'), `${d.id}: a real site has no {port}`)
      continue
    }
    assert.ok(d.url.includes('{port}') && d.url.includes('token={token}'), `${d.id}: a local url carries {port} and token={token}`)
    const target = new URL(d.url.replace('{port}', '1').replace('{token}', 't')).pathname
    assert.ok(SERVER_ROUTES.some((r) => target.startsWith(r)), `${d.id}: ${target} is served by no route`)
    assert.ok(fs.existsSync(path.join(root, 'Example-Shared', target.slice(1))), `${d.id}: ${target} is not in Example-Shared`)
  }
})

test('showcase pages: one identical token snippet, no external script or style, dark mode, both languages, only the routes of every server', () => {
  assert.ok(showcasePages.length >= 6, 'showcase pages are missing')
  for (const p of showcasePages) {
    const text = fs.readFileSync(path.join(root, 'Example-Shared', 'web', p), 'utf8')
    assert.ok(!/<script[^>]+src=/i.test(text) && !/<link[\s>]/i.test(text) && !/@import/.test(text), `${p}: no external script or stylesheet (a request without the token would be refused)`)
    assert.ok(/prefers-color-scheme:\s*dark/.test(text), `${p}: no dark mode`)
    assert.ok(text.includes('[EN]') && text.includes('[CN]'), `${p}: the header comment needs [EN] and [CN]`)
    assert.ok(/[一-鿿]/.test(text.replace(/<!--[\s\S]*?-->/g, '')), `${p}: the visible text needs Chinese`)
    const routes = [...text.matchAll(/withToken\('(\/[a-z]+)/g)].map((m) => m[1])
    for (const r of routes) assert.ok(SERVER_ROUTES.some((s) => (r + '/').startsWith(s) || r.startsWith(s)), `${p}: ${r} is not a route of every platform's server`)
    for (const m of text.matchAll(/https?:\/\/[a-z0-9.\-]+/gi)) assert.ok(/^https?:\/\/(127\.0\.0\.1|localhost|api\.cyl\.test|example\.com)$/.test(m[0]), `${p}: unexpected host ${m[0]}`)
  }
})

test('showcase: every demo that opens a local page is listed, and every showcase page is used by a demo', () => {
  const used = new Set(showcase.demos.filter((d) => d.site === 'local').map((d) => new URL(d.url.replace('{port}', '1').replace('{token}', 't')).pathname.replace('/web/', '')))
  for (const p of showcasePages) assert.ok(used.has(p), `${p} is not opened by any demo`)
})

// [EN] Case M: the script of burst.html runs n requests c at a time and publishes window.cylBurstResult (the probe reads it). Run
//      here with a stubbed page and an in-memory fetch that counts what the page sends: no socket and no time limit, so the load of
//      the machine cannot change the counts; not a browser. `/status/200?i=..` is what the local servers answer.
// [CN] 用例 M：burst.html 的脚本每次并发 c 个、共发 n 个请求，并发布 window.cylBurstResult（探针读取它）。这里用桩页面和内存中的
//      fetch 运行，由它统计页面发出的请求：不用套接字、不限时间，所以机器负载不会改变计数；不是浏览器。本地服务对 `/status/200?i=..` 应答 200。
test('burst.html counts ok and failed requests and keeps the concurrency at c', async () => {
  const html = fs.readFileSync(path.join(root, 'Example-Shared/web/dns/burst.html'), 'utf8')
  const script = html.match(/<script>([\s\S]*?)<\/script>/)[1]
  let live = 0
  let peak = 0
  let sent = []
  async function answer(url) {
    sent.push(url)
    live++
    peak = Math.max(peak, live)
    await new Promise(setImmediate)
    live--
    return { ok: url.includes('/status/200'), text: async () => 'x' }
  }
  async function runPage(query) {
    sent = []
    const nodes = {}
    const sandbox = {
      URLSearchParams,
      Date,
      Math,
      Promise,
      location: { search: query, protocol: 'http:', port: '8080' },
      document: {
        getElementById: (id) => (nodes[id] = nodes[id] || { textContent: '', addEventListener() {} }),
      },
      fetch: answer,
    }
    sandbox.window = sandbox
    require('node:vm').runInNewContext(script, sandbox)
    // [EN] Bounded in turns of the event loop, not in time: 500 requests one at a time need about 500. [CN] 按事件循环轮数设限，而不是按时间。
    for (let i = 0; i < 100000 && !sandbox.cylBurstDone; i++) await new Promise(setImmediate)
    assert.ok(sandbox.cylBurstDone, 'the burst finished')
    return JSON.parse(sandbox.cylBurstResult)
  }
  const good = await runPage('?n=12&c=3&path=/status/200')
  assert.strictEqual(good.ok, 12)
  assert.strictEqual(good.failed, 0)
  assert.strictEqual(sent.length, 12)
  assert.ok(peak <= 3 && peak >= 2, 'concurrency stays at c, saw ' + peak)
  const bad = await runPage('?n=5&c=2&path=/status/404')
  assert.strictEqual(bad.ok, 0)
  assert.strictEqual(bad.failed, 5)
  // [EN] Review of #50: the input is bounded and the path stays on this origin. [CN] #50 评审：输入有上限，路径只能是本源路径。
  const huge = await runPage('?n=10000000&c=1000&path=/status/200')
  assert.strictEqual(huge.n, 500)
  assert.strictEqual(huge.c, 16)
  assert.strictEqual(huge.ok, 500)
  assert.strictEqual(sent.length, 500, 'the page sends all n requests')
  // eslint-disable-next-line sonarjs/no-clear-text-protocols -- [EN] a dummy base that only parses a relative URL. [CN] 仅用于解析相对网址的占位基址。
  assert.strictEqual(new Set(sent.map((u) => new URL(u, 'http://x').searchParams.get('i'))).size, 500, 'each request once')
  for (const evil of ['https://evil.example/x', '//evil.example/x', 'ping']) {
    const r = await runPage('?n=3&c=1&path=' + encodeURIComponent(evil))
    assert.strictEqual(r.ok, 3, 'a path that is not "/..." falls back to /status/200: ' + evil)
  }
  // [EN] `host` takes only api.cyl.test, on the port of the page. [CN] `host` 只接受 api.cyl.test，端口与页面相同。
  await runPage('?n=2&c=1&host=api.cyl.test')
  assert.ok(sent.every((u) => u.startsWith('http://api.cyl.test:8080/status/200?')), sent.join())
  await runPage('?n=2&c=1&host=evil.example')
  assert.ok(sent.every((u) => u.startsWith('/status/200?')), sent.join())
  const junk = await runPage('?n=abc&c=-4')
  assert.strictEqual(junk.n, 50)
  assert.strictEqual(junk.c, 1)
})

// [EN] #73 review (docs-1): the HarmonyOS example server needs a token; no document may say it runs without one.
// [CN] #73 评审（docs-1）：鸿蒙示例服务需要令牌；任何文档都不能说它不需要。
test('the documents say that the HarmonyOS example server needs a token', () => {
  const server = fs.readFileSync(path.join(root, 'CrossPlatform/harmonyos-cylwebview/entry/src/main/ets/example/CYLExampleLocalServer.ets'), 'utf8')
  assert.match(server, /token/)
  for (const doc of ['docs/Local-Server.md', 'docs/Example-Showcase.md', 'docs/Example-Test-Panel.md']) {
    const text = fs.readFileSync(path.join(root, doc), 'utf8')
    assert.doesNotMatch(text, /HarmonyOS (example )?server takes no token|HarmonyOS servers?, which run without a token|鸿蒙示例服务不使用令牌|鸿蒙服务照常工作/, doc)
  }
})

// [EN] A card that expects a failure may name the text of it, so another failure does not pass. [CN] 期望失败的卡片可写明失败文字，使别的失败不算通过。
test('loadErrorContains: only with expectLoadFail, and on the two local failure cards', () => {
  const all = [...config.localServerScenarios, ...config.dnsPollutionCases, ...config.scenarios]
  for (const s of all.filter((x) => x.loadErrorContains !== undefined)) {
    assert.ok(typeof s.loadErrorContains === 'string' && s.loadErrorContains.length > 0, `${s.id}: loadErrorContains is a text`)
    assert.strictEqual(s.expectLoadFail, true, `${s.id}: loadErrorContains without expectLoadFail`)
  }
  const text = Object.fromEntries(all.filter((x) => x.loadErrorContains).map((x) => [x.id, x.loadErrorContains]))
  assert.deepStrictEqual(text, { localStatus: 'HTTP 503', localDnsUnmapped: 'ERR_NAME_NOT_RESOLVED' })
})
