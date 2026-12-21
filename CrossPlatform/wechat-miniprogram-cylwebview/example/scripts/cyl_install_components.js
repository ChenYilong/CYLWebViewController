#!/usr/bin/env node
/*
 * [EN] Prepares the example for WeChat DevTools: everything goes to miniprogram/miniprogram_npm/, the layout "Build npm"
 *      gives (a mini program cannot load files outside its root). The output is git-ignored.
 *      1. The package itself (the file: dependency of package.json): its mini program folder (../src) is copied, without
 *         npm (npm installs a file: dependency as a symbolic link, which some drives cannot hold).
 *      2. The libraries the example and the address field use, each at the commit pinned in ../package.json, never a
 *         version, a branch or a tag (docs/instructions/examples.md, rule 5). The mechanism is the one of
 *         CYLSearchViewController's own mini program package (its scripts/sync-example.js): a sparse, shallow checkout
 *         of that one commit in vendor/<repository>, then a copy with the licenses.
 *         - CYLSearchViewController (cylSearchViewControllerCommit) -> cyl-search-view-controller-miniprogram
 *           (cyl-search-bar, the address field);
 *         - CYLTableViewPlaceHolder (cylTableViewPlaceHolderCommit) -> cyl-placeholder-miniprogram (cyl-placeholder: the
 *           error page; cyl-refresh; cyl-placeholder-hud). The folder name is the one CYLSearch's components name;
 *         - CollectionViewClassifyMenu (collectionViewClassifyMenuCommit) -> cyl-tag-list-miniprogram (cyl-tag-list: the
 *           history and the check list; cyl-tag-button draws the items of cyl-search-bar). Again CYLSearch's folder name;
 *         - CYLDeallocBlockExecutor (cylDeallocBlockExecutorCommit) -> cyl-dealloc-block-executor-miniprogram (the
 *           lifecycle of the pages).
 *         - CYLTabBarController (cylTabBarControllerCommit) -> cyl-tab-bar-controller-miniprogram (cyl-tab-bar: the root
 *           tab bar of the example, in its custom-tab-bar). The folder name is the package's own name.
 *      3. The data every platform's example shares (Example-Shared: the tab bar configuration, the demo catalog, the
 *         popular addresses), written as one JavaScript module, miniprogram/shared/cyl_shared.js (a mini program loads
 *         no file outside its root, so the files are copied by this script, as the Android example copies them at
 *         build time; never kept by hand). It needs no network and is written before step 2. The PNG files of
 *         Example-Shared/images (the tab images the configuration names; generated there, see its README.md) are copied
 *         to miniprogram/shared/images/, the folder the custom tab bar gives cyl-tab-bar as imageBasePath.
 *      A local checkout replaces the network: CYL_SEARCH_DIR, CYL_PLACEHOLDER_DIR, CYL_CLASSIFYMENU_DIR, CYL_DEALLOC_DIR,
 *      CYL_TABBAR_DIR (the root of a checkout of that repository). CYL_VENDOR_DIR moves vendor/ elsewhere. --package-only
 *      does steps 1 and 3 only.
 * [CN] 为微信开发者工具准备示例：全部放入 miniprogram/miniprogram_npm/，与「构建 npm」的目录结构相同（小程序无法加载根目录之外的文件）。
 *      输出均被 git 忽略。
 *      1. 本包自身（package.json 中的 file: 依赖）：复制其小程序目录（../src），不使用 npm（npm 用符号链接安装 file: 依赖，有些磁盘无法保存）。
 *      2. 示例与地址栏用到的各库，均按 ../package.json 中固定的提交获取，绝不按版本、分支或标签（docs/instructions/examples.md 规则 5）。
 *         机制与 CYLSearchViewController 自己的小程序包相同（其 scripts/sync-example.js）：在 vendor/<仓库名> 中对该提交做稀疏、浅检出，
 *         再连同许可证一起复制。目录名 cyl-placeholder-miniprogram 与 cyl-tag-list-miniprogram 是 CYLSearch 组件中写定的名字。
 *         CYLTabBarController（cylTabBarControllerCommit）安装为 cyl-tab-bar-controller-miniprogram（cyl-tab-bar：示例的根 TabBar，位于其 custom-tab-bar）。
 *      3. 各平台示例共用的数据（Example-Shared：TabBar 配置、示例目录、热门地址）写成一个 JavaScript 模块 miniprogram/shared/cyl_shared.js
 *         （小程序无法加载根目录之外的文件，因此由本脚本复制，与 Android 示例在构建时复制相同；绝不手工维护）。该步骤不需要网络，在第 2 步之前执行。
 *         Example-Shared/images 中的 PNG 文件（配置引用的 Tab 图片；在该目录生成，见其 README.md）复制到 miniprogram/shared/images/，
 *         即自定义 TabBar 传给 cyl-tab-bar 的 imageBasePath 所指目录。
 *      可用本地检出代替网络：CYL_SEARCH_DIR、CYL_PLACEHOLDER_DIR、CYL_CLASSIFYMENU_DIR、CYL_DEALLOC_DIR、CYL_TABBAR_DIR（对应仓库检出的根目录）。
 *      CYL_VENDOR_DIR 可把 vendor/ 放到别处。--package-only 只执行第 1 步与第 3 步。
 */
const fs = require('node:fs')
const path = require('node:path')
const { execFileSync } = require('node:child_process')

const example = path.join(__dirname, '..')
const npmRoot = path.join(example, 'miniprogram', 'miniprogram_npm')
const manifest = JSON.parse(fs.readFileSync(path.join(example, 'package.json'), 'utf8'))
const pins = JSON.parse(fs.readFileSync(path.join(example, '..', 'package.json'), 'utf8'))
const vendor = process.env.CYL_VENDOR_DIR || path.join(example, 'vendor')

// [EN] fs.cpSync crashes Node 22 on Windows for some source folders (CYLSearchViewController's sync-example.js); a plain recursive copy does not.
// [CN] fs.cpSync 在 Windows 的 Node 22 上对某些源目录会崩溃（见 CYLSearchViewController 的 sync-example.js）；普通的递归复制不会。
function copyDir(from, to, filter) {
  fs.mkdirSync(to, { recursive: true })
  for (const entry of fs.readdirSync(from, { withFileTypes: true })) {
    const source = path.join(from, entry.name)
    // [EN] AppleDouble files (._name) of a macOS checkout stay out. [CN] 不复制 macOS 检出中的 AppleDouble 文件（._name）。
    if (entry.name.startsWith('._') || (filter && !filter(source, entry))) continue
    if (entry.isDirectory()) copyDir(source, path.join(to, entry.name), filter)
    else fs.copyFileSync(source, path.join(to, entry.name))
  }
}

function install(from, name, filter) {
  const to = path.join(npmRoot, name)
  fs.rmSync(to, { recursive: true, force: true })
  copyDir(from, to, filter)
  console.log('installed: ' + path.relative(example, to))
  return to
}

function copyLicenses(fromDirs, to) {
  for (const from of fromDirs) {
    if (!fs.existsSync(from)) continue
    for (const name of fs.readdirSync(from)) {
      if (/^(LICENSE|NOTICE)/.test(name) && fs.statSync(path.join(from, name)).isFile()) fs.copyFileSync(path.join(from, name), path.join(to, name))
    }
  }
}

// [EN] A sparse checkout of `folders` of a GitHub repository at `commit`, in vendor/<name>. Only that commit is fetched,
//      shallow, over HTTP/1.1 (CYLSearchViewController's sync-example.js, whose function this is).
// [CN] 在 vendor/<name> 中按 `commit` 稀疏检出 GitHub 仓库的 `folders`。只浅获取该提交，使用 HTTP/1.1（本函数取自 CYLSearchViewController 的 sync-example.js）。
function checkout(name, commit, folders) {
  if (!/^[0-9a-f]{40}$/.test(String(commit))) throw new Error(name + ': package.json has no 40-character commit for it')
  const dir = path.join(vendor, name)
  const git = (...args) => execFileSync('git', ['-c', 'http.version=HTTP/1.1', ...args], { cwd: dir, stdio: ['ignore', 'pipe', 'inherit'] }).toString().trim()
  if (!fs.existsSync(path.join(dir, '.git'))) {
    fs.mkdirSync(dir, { recursive: true })
    git('init', '-q')
    git('remote', 'add', 'origin', 'https://github.com/ChenYilong/' + name + '.git')
  }
  git('config', 'core.longpaths', 'true')
  git('config', 'http.version', 'HTTP/1.1')
  git('sparse-checkout', 'set', ...folders)
  let head = ''
  try { head = git('rev-parse', 'HEAD') } catch (error) { head = '' }
  if (head !== commit || !folders.every((folder) => fs.existsSync(path.join(dir, folder)))) {
    git('fetch', '--depth', '1', '--filter=blob:none', 'origin', commit)
    git('checkout', '--force', 'FETCH_HEAD')
  }
  return dir
}

// [EN] The root of a library: the local checkout named by the environment variable, else the pinned checkout.
// [CN] 某个库的根目录：环境变量指定的本地检出，否则为按固定提交的检出。
function library(name, variable, commit, folders) {
  const local = process.env[variable]
  const root = local || checkout(name, commit, folders)
  // [EN] Written into each installed folder, so the copy says where it came from. [CN] 写入每个安装目录，说明该副本的来源。
  const source = local ? 'local checkout (' + variable + '), expected commit ' + commit : commit
  return { root, mark: (to) => fs.writeFileSync(path.join(to, 'COMMIT'), source + '\n') }
}

// 1. [EN] The package itself. [CN] 本包自身。
Object.entries(manifest.dependencies).forEach(([name, spec]) => {
  const folder = path.resolve(example, String(spec).slice('file:'.length))
  const dependency = JSON.parse(fs.readFileSync(path.join(folder, 'package.json'), 'utf8'))
  install(path.join(folder, dependency.miniprogram), name)
})
// 3. [EN] The shared data of Example-Shared, as one module. [CN] Example-Shared 的共用数据，写成一个模块。
const shared = path.join(example, '..', '..', '..', 'Example-Shared')
const sharedJson = (file) => JSON.parse(fs.readFileSync(path.join(shared, file), 'utf8'))
const sharedTo = path.join(example, 'miniprogram', 'shared')
fs.mkdirSync(sharedTo, { recursive: true })
fs.writeFileSync(path.join(sharedTo, 'cyl_shared.js'), '// Generated by scripts/cyl_install_components.js from Example-Shared; do not edit by hand.\nmodule.exports = '
  + JSON.stringify({
    tabBar: sharedJson('Configurations/cyl_tabbar_configuration.json'),
    catalog: sharedJson('catalog/cyl_webview_catalog.json'),
    addresses: sharedJson('catalog/cyl_webview_addresses.json'),
    scenarios: sharedJson('catalog/cyl_webview_scenarios.json'),
    version: manifest.version,
  }, null, 2) + '\n')
console.log('written: ' + path.relative(example, path.join(sharedTo, 'cyl_shared.js')))
// [EN] The tab images: the PNG files only (the folder also holds their SVG sources and a README). [CN] Tab 图片：只复制 PNG 文件（该目录还有 SVG 源文件与 README）。
const sharedImages = path.join(shared, 'images')
const imagesTo = path.join(sharedTo, 'images')
fs.rmSync(imagesTo, { recursive: true, force: true })
if (fs.existsSync(sharedImages)) {
  copyDir(sharedImages, imagesTo, (file, entry) => entry.isFile() && entry.name.endsWith('.png'))
  console.log('copied: ' + path.relative(example, imagesTo) + ' (' + fs.readdirSync(imagesTo).length + ' files)')
}
if (process.argv.includes('--package-only')) process.exit(0)

// 2. [EN] The libraries, by commit. [CN] 各依赖库，按提交。
const searchFolder = 'CrossPlatform/wechat-miniprogram-cylsearch'
const search = library('CYLSearchViewController', 'CYL_SEARCH_DIR', pins.cylSearchViewControllerCommit, [searchFolder + '/src'])
search.mark(install(path.join(search.root, searchFolder, 'src'), 'cyl-search-view-controller-miniprogram'))

// [EN] Every component folder of the package, side by side (they require one another); the locale .json tables stay out:
//      the code loads their generated .js twins (CYLSearchViewController's sync-example.js).
// [CN] 复制该包的全部组件目录（它们互相引用）；不复制 locales 下的 .json 表：代码加载的是对应生成的 .js 文件。
const placeholderFolder = 'CrossPlatform/wechat-miniprogram-cylplaceholder'
const placeholder = library('CYLTableViewPlaceHolder', 'CYL_PLACEHOLDER_DIR', pins.cylTableViewPlaceHolderCommit, [placeholderFolder + '/src'])
const placeholderTo = install(path.join(placeholder.root, placeholderFolder, 'src'), 'cyl-placeholder-miniprogram',
  (file, entry) => (entry.isDirectory() || path.dirname(file) !== path.join(placeholder.root, placeholderFolder, 'src'))
    && !(file.endsWith('.json') && file.includes(path.sep + 'locales' + path.sep)))
copyLicenses([path.join(placeholder.root, placeholderFolder)], placeholderTo)
placeholder.mark(placeholderTo)

const tagListFolder = 'CrossPlatform/wechat-miniprogram/packages/cyl-tag-list-miniprogram'
const classifyMenu = library('CollectionViewClassifyMenu', 'CYL_CLASSIFYMENU_DIR', pins.collectionViewClassifyMenuCommit, [tagListFolder])
const tagListTo = install(path.join(classifyMenu.root, tagListFolder, 'miniprogram_dist'), 'cyl-tag-list-miniprogram')
copyLicenses([classifyMenu.root, path.join(classifyMenu.root, tagListFolder)], tagListTo)
classifyMenu.mark(tagListTo)

// [EN] The JavaScript files of its MiniProgram folder only (no example, tests or typings). [CN] 只复制其 MiniProgram 目录下的 JavaScript 文件（不含示例、测试与类型声明）。
const dealloc = library('CYLDeallocBlockExecutor', 'CYL_DEALLOC_DIR', pins.cylDeallocBlockExecutorCommit, ['MiniProgram'])
const deallocTo = install(path.join(dealloc.root, 'MiniProgram'), 'cyl-dealloc-block-executor-miniprogram',
  (file, entry) => entry.isFile() && (entry.name.endsWith('.js') || entry.name === 'package.json'))
copyLicenses([dealloc.root], deallocTo)
dealloc.mark(deallocTo)

// [EN] The mini program folder of the package (src), with its LICENSE and NOTICE. [CN] 该包的小程序目录（src），连同其 LICENSE 与 NOTICE。
const tabBarFolder = 'CrossPlatform/wechat-miniprogram-cyltabbar'
const tabBar = library('CYLTabBarController', 'CYL_TABBAR_DIR', pins.cylTabBarControllerCommit, [tabBarFolder + '/src'])
const tabBarTo = install(path.join(tabBar.root, tabBarFolder, 'src'), 'cyl-tab-bar-controller-miniprogram')
copyLicenses([path.join(tabBar.root, tabBarFolder)], tabBarTo)
tabBar.mark(tabBarTo)
