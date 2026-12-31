import { hapTasks } from '@ohos/hvigor-ohos-plugin';
import * as fs from 'fs';
import * as path from 'path';

// [EN] The example reads the files every platform shares (docs/Examples.md): the tab bar configuration, the demo catalog
//      and the popular addresses of Example-Shared. A HAP can only read files of its own module, so each build copies
//      them into rawfile/ (git-ignored: there is no second copy kept by hand), as the Android example takes
//      Example-Shared as its assets. The shared page (rawfile/web/index.html) is written by scripts/sync-bridge-js.js; the
//      local server pages (web/local/*.html) are copied like the rest.
//      The tab images the configuration names (Example-Shared/images, its README.md) are copied the same way, the SVG
//      of each: pages/Index gives CYLTabBarController an image resolver that reads rawfile/images/<name>.svg.
// [CN] 示例读取各平台共用的文件（docs/Examples.md）：Example-Shared 中的 TabBar 配置、示例目录与热门地址。HAP 只能读取本模块的
//      文件，因此每次构建都把它们拷贝到 rawfile/（已被 git 忽略：不存在手工维护的第二份拷贝），与 Android 示例把
//      Example-Shared 作为 assets 的做法一致。共用页面（rawfile/web/index.html）由 scripts/sync-bridge-js.js 写入。
//      配置文件引用的 Tab 图片（Example-Shared/images，见其 README.md）以同样方式拷贝，每张取 SVG：pages/Index 给
//      CYLTabBarController 设置读取 rawfile/images/<name>.svg 的图片解析器。
const cylEntry = [__dirname, path.join(process.cwd(), 'entry')]
  .find((folder: string) => fs.existsSync(path.join(folder, 'src/main/module.json5')));
if (cylEntry === undefined) {
  throw new Error('entry/hvigorfile.ts: the entry module folder was not found');
}
const cylShared = path.join(cylEntry, '../../../Example-Shared');
const cylImages = fs.readdirSync(path.join(cylShared, 'images'))
  .filter((name: string) => name.endsWith('.svg')).map((name: string) => 'images/' + name);
// [EN] The pages of the example's local web server (docs/Local-Server.md): CYLExampleLocalServer serves rawfile/web/local/
//      under http://127.0.0.1:<port>/web/local/. [CN] 示例本地 Web 服务的页面（docs/Local-Server.md）：CYLExampleLocalServer 把
//      rawfile/web/local/ 提供在 http://127.0.0.1:<port>/web/local/ 之下。
const cylLocalPages = fs.readdirSync(path.join(cylShared, 'web/local'))
  .filter((name: string) => name.endsWith('.html')).map((name: string) => 'web/local/' + name);
// [EN] The pages of the Showcase (docs/Example-Showcase.md), served by the same server. [CN] 展示（Showcase）的页面，由同一服务提供。
const cylShowcasePages = fs.readdirSync(path.join(cylShared, 'web', 'showcase'))
  .filter((name: string) => name.endsWith('.html')).map((name: string) => 'web/showcase/' + name);
// [EN] The DNS pages (the burst card), served by the same server. [CN] DNS 页面（并发请求卡片），由同一服务提供。
const cylDnsPages = fs.readdirSync(path.join(cylShared, 'web', 'dns'))
  .filter((name: string) => name.endsWith('.html')).map((name: string) => 'web/dns/' + name);
for (const file of ['Configurations/cyl_tabbar_configuration.json', 'catalog/cyl_webview_catalog.json',
  'catalog/cyl_webview_addresses.json', 'catalog/cyl_webview_scenarios.json', ...cylImages, ...cylLocalPages,
  ...cylShowcasePages, ...cylDnsPages]) {
  const target = path.join(cylEntry, 'src/main/resources/rawfile', file);
  fs.mkdirSync(path.dirname(target), { recursive: true });
  fs.copyFileSync(path.join(cylShared, file), target);
}

export default {
  system: hapTasks,
  plugins: []
};
