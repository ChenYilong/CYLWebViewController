'use strict';
/*
 * [EN] The `document.cookie` hook (TS/src/hook/CYLJSBridgeCookieHook.ts) when native code answers a read, and when it
 *      does not. Run: `node --test TS/test/cookie-hook.test.js`.
 * [CN] `document.cookie` hook 在原生应答与不应答读取时的行为。运行：`node --test TS/test/cookie-hook.test.js`。
 */
const test = require('node:test');
const assert = require('node:assert');
const fs = require('fs');
const path = require('path');
const ts = require(path.join(__dirname, '..', 'node_modules', 'typescript'));

const source = ts.transpileModule(fs.readFileSync(path.join(__dirname, '..', 'src', 'hook', 'CYLJSBridgeCookieHook.ts'), 'utf8'), {
  compilerOptions: { target: ts.ScriptTarget.ES2017, module: ts.ModuleKind.ESNext },
}).outputText.replace(/^import .*$/gm, '').replace(/^export /gm, '');

// [EN] `answer`: what the synchronous call returns. [CN] `answer`：同步调用的返回值。
function read(answer, own) {
  function Doc() {}
  Object.defineProperty(Doc.prototype, 'cookie', { configurable: true, get: () => own, set: () => {} });
  const document = new Doc();
  const window = {
    location: { href: 'https://example.com/' },
    CYLJSBridgeConfig: { ajaxHook: true, cookieGetHook: true },
    CYLJSBridge: { syncCall: () => answer },
  };
  const hook = new Function('window', 'document', 'Document', 'HTMLDocument', source + '\nreturn _CYLJSBridgeCOOKIE;')(window, document, Doc, Doc);
  hook.setupHook();
  return document.cookie;
}

test('the answer of native code is the cookie, also an empty one', () => {
  assert.strictEqual(read({ cookie: 'a=1' }, 'b=2'), 'a=1');
  assert.strictEqual(read({ cookie: '' }, 'b=2'), '');
});

test('without an answer the browser value is read and nothing is thrown', () => {
  for (const answer of [null, undefined, {}, { cookie: null }]) {
    assert.strictEqual(read(answer, 'b=2'), 'b=2', JSON.stringify(answer));
  }
});
