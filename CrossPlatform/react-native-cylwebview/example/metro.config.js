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
  conditions: ['react-native-cylwebview-source', 'react-native-cyl-tag-list-source'],
});

// [EN] The tag list is not part of this monorepo (vendor/): Metro reads its TypeScript sources directly instead of its
//      unbuilt `lib/` (as CYLSearchViewController's React Native example does with CYLTabBarController's tab bar).
// [CN] 标签列表不属于本 monorepo（vendor/）：Metro 直接读取其 TypeScript 源码，而不是尚未构建的 `lib/`
//      （与 CYLSearchViewController 的 React Native 示例对 CYLTabBarController 标签栏的做法相同）。
const tagList = path.resolve(__dirname, 'vendor/CollectionViewClassifyMenu/react-native/react-native-cyl-tag-list');
config.watchFolders = [...(config.watchFolders || []), tagList];
const resolveRequest = config.resolver.resolveRequest;
config.resolver.resolveRequest = (context, moduleName, platform) =>
  moduleName === 'cyl-collection-view-classify-menu-react-native'
    ? { type: 'sourceFile', filePath: path.join(tagList, 'src', 'index.tsx') }
    : (resolveRequest || context.resolveRequest)(context, moduleName, platform);

module.exports = config;
