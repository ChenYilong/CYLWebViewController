'use strict';
/*
 * [EN] Runs the unit tests of the folder `cyl-ajax-hook` (test/unit.js; only its `wait` is changed here, see there) against the engine merged into
 *      TS/src/hook/CYLJSBridgeAjaxHook.ts. unit.js takes a source folder: this test writes the merged file there as
 *      `xhr-hook.js`. Every case of the folder (its change list: #29 #33 #40 #53 #88 #91 #95 #97 #98 #105 #112 #116
 *      #118 #130 #132 #133 #134 #137) so has a test on the merged code. Run: `node TS/test/ajax-hook-engine.test.js`.
 * [CN] 用 `cyl-ajax-hook` 文件夹自带的单元测试（test/unit.js；仅改了 `wait`，见该处）测试合并进 TS/src/hook/CYLJSBridgeAjaxHook.ts 的引擎。
 *      unit.js 接受一个源码目录：本测试把合并后的文件以 `xhr-hook.js` 写入该目录。这样文件夹覆盖的每个场景
 *      （见其 change list）在合并后的代码上都有测试。运行：`node TS/test/ajax-hook-engine.test.js`。
 */
const fs = require('fs');
const os = require('os');
const path = require('path');
const { spawnSync } = require('child_process');
const { ajaxHookSource } = require('./ajax-hook-source');

const unitTest = path.join(__dirname, '..', '..', 'cyl-ajax-hook', 'test', 'unit.js');
const directory = fs.mkdtempSync(path.join(os.tmpdir(), 'cyl-ajax-hook-engine-'));
fs.writeFileSync(path.join(directory, 'xhr-hook.js'), ajaxHookSource());

const result = spawnSync(process.execPath, [unitTest, directory], { stdio: 'inherit' });
fs.rmSync(directory, { recursive: true, force: true });
process.exit(result.status === 0 ? 0 : 1);
