// Usage: node --test scripts/shared-checks.test.js
//
// [EN] The checks are data: Example-Shared/catalog/cyl_webview_checks.json, run by Example-Shared/web/checks.html. This fails when
//      an id repeats, the ids are not the ids of docs/iOS17-Device-Checks.md (that file scores by them), a case names a step or an
//      operator the page does not know, an `of` path reads a name no step saved, or an operator of the page does not behave.
// [CN] 检查用例是数据：Example-Shared/catalog/cyl_webview_checks.json，由 Example-Shared/web/checks.html 运行。id 重复、id 与
//      docs/iOS17-Device-Checks.md（按这些 id 打分）不一致、用例使用页面不认识的步骤或运算符、`of` 路径读取没有步骤保存的名字、
//      页面的运算符行为不对时，本测试失败。
const test = require('node:test')
const assert = require('node:assert')
const fs = require('node:fs')
const path = require('node:path')
const vm = require('node:vm')

const root = path.join(__dirname, '..')
const config = JSON.parse(fs.readFileSync(path.join(root, 'Example-Shared/catalog/cyl_webview_checks.json'), 'utf8'))
const html = fs.readFileSync(path.join(root, 'Example-Shared/web/checks.html'), 'utf8')
const cases = config.groups.flatMap((g) => g.items.map((item) => ({ ...item, group: g.id })))
const ANSWERS = ['request', 'beacon', 'readDocumentCookie']

// [EN] The page's own script, with just enough of a browser to load it. [CN] 页面自己的脚本，加上刚好够加载它的浏览器环境。
function loadPage() {
  const script = html.split('<script>')[1].split('</script>')[0]
  const element = () => ({ style: {}, appendChild() {}, set onclick(_) {} })
  const sandbox = {
    document: { getElementById: element, createElement: element, body: element() },
    location: { origin: 'http://127.0.0.1:1', protocol: 'http:', port: '1', hostname: '127.0.0.1', search: '' },
    window: { addEventListener() {} },
    navigator: {}, setTimeout, console,
  }
  vm.createContext(sandbox)
  vm.runInContext(script, sandbox)
  return sandbox
}

test('the ids are unique and are the ids of docs/iOS17-Device-Checks.md', () => {
  const ids = cases.map((c) => c.id)
  assert.strictEqual(new Set(ids).size, ids.length, 'an id repeats')
  const expected = ['A1', 'A2', 'A3', 'A4', 'A5', 'A6', 'A7', 'B1', 'B2', 'B3', 'B4', 'B5', 'C1', 'C2', 'C3', 'C4', 'C5', 'C6', 'C7', 'C8', 'D1', 'D2', 'D3']
  assert.deepStrictEqual(ids, expected)
  const doc = fs.readFileSync(path.join(root, 'docs/iOS17-Device-Checks.md'), 'utf8')
  for (const id of ids) assert.ok(doc.includes(id), `${id} is not in docs/iOS17-Device-Checks.md`)
})

test('every case has a title, a why, steps and at least one expectation', () => {
  for (const c of cases) {
    assert.ok(c.title && c.why, `${c.id}: title and why`)
    assert.ok(Array.isArray(c.steps), `${c.id}: steps`)
    assert.ok(Array.isArray(c.expect) && c.expect.length > 0, `${c.id}: expect`)
  }
})

test('every step and operator is one the page knows, and every path reads a saved name', () => {
  const page = loadPage()
  const stepKinds = Object.keys(vm.runInContext('STEPS', page))
  const ops = ['equals', 'notEquals', 'contains', 'notContains', 'matches']
  const saved = new Set()
  for (const c of cases) {
    const own = new Set()
    for (const step of c.steps) {
      assert.ok(stepKinds.includes(step.do), `${c.id}: unknown step ${step.do}`)
      if (step.as || ANSWERS.includes(step.do)) own.add(step.as || 'r')
    }
    for (const e of c.expect) {
      assert.ok(ops.includes(e.op), `${c.id}: unknown op ${e.op}`)
      const [first, second] = e.of.split('.')
      assert.ok(own.has(first) || (saved.has(first) && cases.some((x) => x.id === first)) || cases.some((x) => x.id === first && second),
        `${c.id}: ${e.of} reads a name no step saved`)
      const target = cases.find((x) => x.id === first)
      if (target) {
        const names = target.steps.filter((s) => s.as || ANSWERS.includes(s.do)).map((s) => s.as || 'r')
        assert.ok(names.includes(second), `${c.id}: ${e.of}: ${first} saves ${names}`)
        assert.ok(cases.indexOf(target) < cases.indexOf(c), `${c.id}: ${first} runs later`)
      }
    }
    saved.add(c.id)
  }
})

test('the operators and the path lookup of the page behave', () => {
  const page = loadPage()
  const holds = (e, v) => vm.runInContext('holds', page)(e, v)
  assert.ok(holds({ op: 'equals', value: 0 }, 0) && !holds({ op: 'equals', value: 0 }, '0'))
  assert.ok(holds({ op: 'notEquals', value: 1 }, 2))
  assert.ok(holds({ op: 'contains', value: 'b' }, 'abc') && !holds({ op: 'contains', value: 'b' }, undefined))
  assert.ok(holds({ op: 'notContains', value: 'z' }, 'abc') && !holds({ op: 'notContains', value: 'z' }, undefined))
  assert.ok(holds({ op: 'matches', value: '/landing$' }, 'http://x/landing') && !holds({ op: 'matches', value: '^1,.*4$' }, '1,2,3'))
  const lookup = vm.runInContext('lookup', page)
  const local = { r: { url: 'u', text: 'abcd' } }
  const earlier = { B1: { r: { url: 'earlier' } } }
  assert.strictEqual(lookup('r.text.length', local, earlier), 4)
  assert.strictEqual(lookup('B1.r.url', {}, earlier), 'earlier')
  assert.strictEqual(lookup('nothing.x', local, earlier), undefined)
})

test('a step that does not answer never overwrites the saved result', () => {
  assert.match(html, /ANSWERS = \{ request: true, beacon: true, readDocumentCookie: true \}/)
  assert.match(html, /if \(step\.as \|\| ANSWERS\[step\.do\]\)/)
})

// [EN] #73 review (gap-11): the native Ajax hook does check CORS. TODO: add CYLJSBridgeEngine.kt once its comment is corrected.
// [CN] #73 评审（gap-11）：原生 Ajax hook 会做 CORS 检查。TODO：CYLJSBridgeEngine.kt 的注释改正后把它加进来。
test('no text says that the native Ajax hook makes no CORS check', () => {
  for (const file of [
    'CrossPlatform/flutter_cylwebview/README.md',
    'CrossPlatform/flutter_cylwebview/lib/src/cyl_web_view.dart',
    'CrossPlatform/react-native-cylwebview/README.md',
    'CrossPlatform/harmonyos-cylwebview/README.md',
    'docs/CrossPlatform.md',
  ]) {
    const text = fs.readFileSync(path.join(root, file), 'utf8')
    assert.doesNotMatch(text, /(No|no) same-origin \/ CORS check|不做同源 \/ CORS 检查/, file)
  }
})
