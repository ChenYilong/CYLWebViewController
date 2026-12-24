// [EN] Settings of the repository that no build would miss until they break: run with `node --test scripts/ci-config.test.js`.
// [CN] 仓库中一些出问题之前没有构建会发现的设置：用 `node --test scripts/ci-config.test.js` 运行。
const test = require('node:test');
const assert = require('node:assert');
const fs = require('node:fs');
const path = require('node:path');
const { execFileSync } = require('node:child_process');

const root = path.join(__dirname, '..');
const read = (file) => fs.readFileSync(path.join(root, file), 'utf8');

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
