const path = require('node:path');
const { getDefaultConfig } = require('@react-native/metro-config');
const { withMetroConfig } = require('react-native-monorepo-config');

const root = path.resolve(__dirname, '..');

/**
 * Metro configuration
 * https://facebook.github.io/metro/docs/configuration
 *
 * @type {import('metro-config').MetroConfig}
 */
const config = withMetroConfig(getDefaultConfig(__dirname), {
  root,
  dirname: __dirname,
  // [EN] The libraries' TypeScript sources: this package, and CollectionViewClassifyMenu's tag list (vendor/, scripts/fetch-classifymenu.sh).
  // [CN] 各库的 TypeScript 源码：本包，以及 CollectionViewClassifyMenu 的标签列表（vendor/，scripts/fetch-classifymenu.sh）。
  conditions: [
    'react-native-cylwebview-source',
    'react-native-cyl-tag-list-source',
    'react-native-cyltabbar-source',
    'cyl-search-view-controller-react-native-source',
  ],
});

// [EN] The tag list is not part of this monorepo (vendor/): Metro reads its TypeScript sources directly instead of its
//      unbuilt `lib/` (as CYLSearchViewController's React Native example does with CYLTabBarController's tab bar).
// [CN] 标签列表不属于本 monorepo（vendor/）：Metro 直接读取其 TypeScript 源码，而不是尚未构建的 `lib/`
//      （与 CYLSearchViewController 的 React Native 示例对 CYLTabBarController 标签栏的做法相同）。
// [EN] The same for CYLTabBarController's tab bar and CYLSearchViewController's search bar and search page
//      (scripts/fetch-cyltabbar.sh, scripts/fetch-cylsearch.sh).
// [CN] CYLTabBarController 的标签栏、CYLSearchViewController 的搜索栏与搜索页同样处理
//      （scripts/fetch-cyltabbar.sh、scripts/fetch-cylsearch.sh）。
const vendored = {
  'cyl-collection-view-classify-menu-react-native': path.resolve(__dirname, 'vendor/CollectionViewClassifyMenu/react-native/react-native-cyl-tag-list'),
  'cyl-tab-bar-controller-react-native': path.resolve(__dirname, 'vendor/CYLTabBarController/CrossPlatform/react-native-cyltabbar'),
  'cyl-search-view-controller-react-native': path.resolve(__dirname, 'vendor/CYLSearchViewController/CrossPlatform/react-native-cylsearch'),
};
// [EN] Example-Shared (the tab bar configuration, the catalog, the addresses): src/CYLExampleShared.ts reads the shared
//      files themselves, so there is no second copy.
// [CN] Example-Shared（标签栏配置、示例目录、地址）：src/CYLExampleShared.ts 直接读取共用文件本身，没有第二份副本。
const shared = path.resolve(root, '../../Example-Shared');
config.watchFolders = [...(config.watchFolders || []), ...Object.values(vendored), shared];
const resolveRequest = config.resolver.resolveRequest;
config.resolver.resolveRequest = (context, moduleName, platform) =>
  vendored[moduleName]
    ? { type: 'sourceFile', filePath: path.join(vendored[moduleName], 'src', 'index.tsx') }
    : (resolveRequest || context.resolveRequest)(context, moduleName, platform);

module.exports = config;
