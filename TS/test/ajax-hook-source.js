'use strict';
/*
 * [EN] Turns TS/src/hook/CYLJSBridgeAjaxHook.ts into plain JavaScript for the two tests in this folder: types removed,
 *      `import` lines and `export` keywords dropped, so the code can run inside `new Function` with fake page objects.
 * [CN] 把 TS/src/hook/CYLJSBridgeAjaxHook.ts 转成纯 JavaScript，供本目录的两个测试使用：去掉类型、`import` 行与 `export`
 *      关键字，使代码可以在 `new Function` 中配合模拟的页面对象运行。
 */
const fs = require('fs');
const path = require('path');
const ts = require(path.join(__dirname, '..', 'node_modules', 'typescript'));

const sourceFile = path.join(__dirname, '..', 'src', 'hook', 'CYLJSBridgeAjaxHook.ts');

function ajaxHookSource() {
  const output = ts.transpileModule(fs.readFileSync(sourceFile, 'utf8'), {
    compilerOptions: { target: ts.ScriptTarget.ES2017, module: ts.ModuleKind.ESNext },
  }).outputText;
  return output.replace(/^import .*$/gm, '').replace(/^export /gm, '');
}

module.exports = { ajaxHookSource, sourceFile };
