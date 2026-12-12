'use strict'
/*
 * [EN] Static checks of the package and the example: the files app.json and the page name exist, and the component
 *      path resolves to src through the package name. The example was not run in WeChat DevTools.
 * [CN] 对包与示例的静态检查：app.json 与页面引用的文件存在，组件路径可通过包名解析到 src。示例未在微信开发者工具中运行。
 */
const test = require('node:test')
const assert = require('node:assert')
const fs = require('fs')
const path = require('path')

const root = path.join(__dirname, '..')
const json = (file) => JSON.parse(fs.readFileSync(path.join(root, file), 'utf8'))

test('every page of app.json has its js, json and wxml files', () => {
  json('example/miniprogram/app.json').pages.forEach((page) => {
    ;['.js', '.json', '.wxml'].forEach((extension) => {
      assert.ok(fs.existsSync(path.join(root, 'example/miniprogram', page + extension)), page + extension)
    })
  })
  assert.ok(fs.existsSync(path.join(root, 'example/miniprogram', json('example/miniprogram/app.json').sitemapLocation)))
})

test('the component path of the page resolves to src through the package name', () => {
  const manifest = json('package.json')
  const example = json('example/package.json')
  assert.strictEqual(example.dependencies[manifest.name], 'file:..')
  const using = json('example/miniprogram/pages/index/index.json').usingComponents['cyl-web-view']
  assert.ok(using.startsWith(manifest.name + '/'))
  const component = path.join(root, manifest.miniprogram, using.slice(manifest.name.length + 1))
  ;['.js', '.json', '.wxml'].forEach((extension) => assert.ok(fs.existsSync(component + extension), component + extension))
  assert.strictEqual(json(path.join(manifest.miniprogram, using.slice(manifest.name.length + 1) + '.json')).component, true)
  assert.ok(fs.existsSync(path.join(root, manifest.main)))
  assert.ok(Object.keys(require(path.join(root, manifest.main))).includes('CYLJSBridgeEngine'))
})

test('the example uses the placeholder AppID, and the package keeps the KKJSBridge license', () => {
  assert.strictEqual(json('example/project.config.json').appid, 'touristappid')
  assert.match(fs.readFileSync(path.join(root, 'LICENSE'), 'utf8'), /Copyright \(c\) 2019 Karosli/)
  assert.match(fs.readFileSync(path.join(root, 'src/LICENSE'), 'utf8'), /Copyright \(c\) 2019 Karosli/)
})

test('no new identifier starts with KK: only the fixed wire strings appear', () => {
  const files = ['src/index.js', 'src/cyl-web-view/index.js', 'src/cyl-web-view/cyl_jsbridge_engine.js', 'src/cyl-web-view/cyl_jsbridge_hash.js',
    'src/cyl-web-view/cyl_jsbridge_module.js', 'src/cyl-web-view/cyl_jsbridge_message_dispatcher.js', 'h5/CYLJSBridgeMiniProgram.js']
  const wire = ['KKJSBridge', 'KKJSBridgeReady', 'KKJSBridgeMessage', 'KKJSBridgeConfig']
  files.forEach((file) => {
    const names = fs.readFileSync(path.join(root, file), 'utf8').match(/\bKK\w*/g) || []
    names.forEach((name) => assert.ok(wire.includes(name), file + ': ' + name))
  })
})
