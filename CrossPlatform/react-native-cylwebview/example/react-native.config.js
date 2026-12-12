const path = require('node:path');
const pkg = require('../package.json');

module.exports = {
  dependencies: {
    [pkg.name]: {
      root: path.join(__dirname, '..'),
      platforms: {
        // [EN] Codegen fails without an explicit (empty) platform entry. [CN] 没有显式的（空）平台项时 codegen 会失败。
        android: {},
        // [EN] Not written yet (../ios/README.md). [CN] 尚未编写（见 ../ios/README.md）。
        ios: null,
      },
    },
  },
};
