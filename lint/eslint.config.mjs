// [EN] ESLint quality profile for JavaScript, TypeScript and TSX: docs/Lint.md. Run through scripts/lint.sh from the repository root.
//      eslint-plugin-sonarjs holds SonarSource's own JS/TS rules (bugs, vulnerabilities, code smells, security hotspots).
//      No typed rules: they need every package installed, and the React Native workspace cannot be installed with npm.
// [CN] JavaScript、TypeScript、TSX 的 ESLint 质量配置：见 docs/Lint.md。从仓库根目录经 scripts/lint.sh 运行。
//      eslint-plugin-sonarjs 是 SonarSource 自己的 JS/TS 规则（缺陷、漏洞、代码异味、安全热点）。
//      不启用类型感知规则：需要安装全部包，而 React Native 工作区无法用 npm 安装。
import js from '@eslint/js';
import reactHooks from 'eslint-plugin-react-hooks';
import sonarjs from 'eslint-plugin-sonarjs';
import globals from 'globals';
import tseslint from 'typescript-eslint';

export default tseslint.config(
  {
    // [EN] Built files (checked against TS/src by scripts/ts-bundle-check.sh and sync-bridge-js.js) and third-party code.
    // [CN] 构建产物（由 scripts/ts-bundle-check.sh 与 sync-bridge-js.js 对照源码检查）与第三方代码。
    ignores: [
      '**/node_modules/**',
      '**/dist/**',
      'Sources/**/Resources/**',
      'Example-Android/cylwebview/src/main/assets/**',
      'CrossPlatform/harmonyos-cylwebview/cylwebview/src/main/resources/rawfile/**',
      'CrossPlatform/react-native-cylwebview/.yarn/**',
      'CrossPlatform/react-native-cylwebview/lib/**',
      'CYLWebViewControllerDemo/Software/Server/fetch.umd.js',
      'CYLWebViewControllerDemo/CYLWebViewControllerDemo/Resources/WebViewJavascriptBridge.js',
      'issues/**',
      'build/**',
    ],
  },
  js.configs.recommended,
  tseslint.configs.recommended,
  sonarjs.configs.recommended,
  {
    languageOptions: {
      globals: { ...globals.browser, ...globals.node, wx: 'readonly', Page: 'readonly', Component: 'readonly', App: 'readonly', getApp: 'readonly' },
    },
    rules: {
      // [EN] Off: the repository records open work in TODO notes (AGENTS.md). [CN] 关闭：仓库用 TODO 记录未完成工作（AGENTS.md）。
      'sonarjs/todo-tag': 'off',
      // [EN] Off: CommonJS is the module system of Node scripts, Mini Program code and the configuration files.
      // [CN] 关闭：Node 脚本、小程序代码与配置文件使用 CommonJS。
      '@typescript-eslint/no-require-imports': 'off',
    },
  },
  {
    files: ['**/*.tsx', '**/*.ts'],
    plugins: { 'react-hooks': reactHooks },
    rules: { 'react-hooks/rules-of-hooks': 'error', 'react-hooks/exhaustive-deps': 'warn' },
  },
  {
    // [EN] Scripts injected into web pages stay ES5 for old web content. [CN] 注入网页的脚本为兼容旧页面保持 ES5。
    files: ['CrossPlatform/bridge-js/*.js', 'CrossPlatform/wechat-miniprogram-cylwebview/h5/**', 'TS/src/lib/fetch.js'],
    rules: { 'no-var': 'off', 'prefer-rest-params': 'off', 'prefer-spread': 'off', '@typescript-eslint/no-this-alias': 'off' },
  },
);
