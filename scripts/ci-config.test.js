// [EN] Settings of the repository that no build would miss until they break: run with `node --test scripts/ci-config.test.js`.
// [CN] 仓库中一些出问题之前没有构建会发现的设置：用 `node --test scripts/ci-config.test.js` 运行。
const test = require('node:test');
const assert = require('node:assert');
const fs = require('node:fs');
const path = require('node:path');
const { execFileSync } = require('node:child_process');

const root = path.join(__dirname, '..');
// [EN] A Windows checkout may have CRLF line ends; the patterns below are written for LF. [CN] Windows 检出可能是 CRLF 换行；下面的模式按 LF 编写。
const read = (file) => fs.readFileSync(path.join(root, file), 'utf8').replace(/\r\n/g, '\n');

test('CI compiles the React Native device tests', () => {
  const workflow = read('.github/workflows/cross-platform.yml');
  const job = workflow.slice(workflow.indexOf('\n  react-native-example-apk:'));
  // [EN] Autolinking names the Gradle project after the npm package, not after its folder.
  // [CN] 自动链接按 npm 包名（而不是目录名）命名 Gradle 工程。
  const { name } = JSON.parse(read('CrossPlatform/react-native-cylwebview/package.json'));
  assert.match(job, new RegExp(`^\\s*(run: )?\\./gradlew :${name}:compileDebugAndroidTestKotlin\\b`, 'm'));
});

test('every committed gradlew is executable', () => {
  const lines = execFileSync('git', ['ls-files', '-s', '--', '*gradlew'], { cwd: root, encoding: 'utf8' }).trim().split('\n');
  for (const line of lines) assert.ok(line.startsWith('100755 '), line);
});

// [EN] No lock file is committed, so the bundle check is stable only with exact versions.
// [CN] 不提交锁文件，因此只有精确版本号能让 JavaScript 包检查保持稳定。
test('TS/package.json names exact tool versions', () => {
  const { dependencies = {}, devDependencies = {} } = JSON.parse(read('TS/package.json'));
  for (const [name, version] of Object.entries({ ...dependencies, ...devDependencies })) {
    assert.match(version, /^\d+\.\d+\.\d+$/, `${name}: ${version}`);
  }
});

// [EN] A new test file that no job names is run by nothing. [CN] 没有任务点名的新测试文件不会被任何地方运行。
test('the bridge-script job runs every TS/test file', () => {
  const workflow = read('.github/workflows/cross-platform.yml');
  const job = workflow.slice(workflow.indexOf('\n  bridge-script:'), workflow.indexOf('\n  android:'));
  const commands = job.split('\n').filter((line) => /^\s*(run: )?node /.test(line)).join('\n');
  const files = fs.readdirSync(path.join(root, 'TS/test')).filter((name) => name.endsWith('.test.js'));
  for (const name of files) assert.ok(commands.includes(`TS/test/${name}`), `TS/test/${name}`);
});

// [EN] Without the component libraries the Mini Program tests that need them are skipped, and a skip does not fail a run.
// [CN] 没有组件库时，需要它们的小程序测试会被跳过，而跳过不会让任务失败。
test('the bridge-script job installs the Mini Program components and fails on a skipped test', () => {
  const workflow = read('.github/workflows/cross-platform.yml');
  const job = workflow.slice(workflow.indexOf('\n  bridge-script:'), workflow.indexOf('\n  android:'));
  const step = job.slice(job.indexOf('- name: Mini Program'), job.indexOf('- name: React Native dispatcher'));
  assert.match(step, /shell: bash/);
  assert.match(step, /npm run install-components --prefix example\n[\s\S]*node --test --test-reporter=tap test\/\*\.test\.js \| tee [\s\S]*grep -qx '# skipped 0'/);
});
