#!/usr/bin/env node
/*
 * [EN] Copies the package's mini program folder (../src) to miniprogram/miniprogram_npm/<package name>/, the layout
 *      WeChat DevTools' "Build npm" gives, without npm or the network (npm installs a file: dependency as a symbolic
 *      link, which some drives cannot hold).
 * [CN] 把本包的小程序目录（../src）复制到 miniprogram/miniprogram_npm/<包名>/，与微信开发者工具「构建 npm」的目录结构相同，
 *      不需要 npm 或网络（npm 用符号链接安装 file: 依赖，有些磁盘无法保存符号链接）。
 */
const fs = require('node:fs')
const path = require('node:path')

const example = path.join(__dirname, '..')
const manifest = JSON.parse(fs.readFileSync(path.join(example, 'package.json'), 'utf8'))
Object.entries(manifest.dependencies).forEach(([name, spec]) => {
  const folder = path.resolve(example, String(spec).slice('file:'.length))
  const dependency = JSON.parse(fs.readFileSync(path.join(folder, 'package.json'), 'utf8'))
  const target = path.join(example, 'miniprogram', 'miniprogram_npm', name)
  fs.rmSync(target, { recursive: true, force: true })
  fs.cpSync(path.join(folder, dependency.miniprogram), target, { recursive: true })
  console.log('installed: ' + path.relative(example, target))
})
