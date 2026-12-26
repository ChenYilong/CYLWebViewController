// [EN] Parses every JSON and JSON5 file git knows. Files that allow comments (.json5, tsconfig) are read as JSON5. docs/Lint.md.
// [CN] 解析 git 管理的全部 JSON 与 JSON5 文件。允许注释的文件（.json5、tsconfig）按 JSON5 读取。见 docs/Lint.md。
import { execFileSync } from 'node:child_process';
import { readFileSync } from 'node:fs';
import JSON5 from 'json5';

// [EN] git comes from PATH on purpose: this is a developer tool. [CN] 有意从 PATH 查找 git：这是开发工具。
// eslint-disable-next-line sonarjs/no-os-command-from-path
const files = execFileSync('git', ['ls-files', '-co', '--exclude-standard', '-z', '*.json', '*.json5', ':!issues'], { encoding: 'utf8' }).split('\0').filter(Boolean);
let failed = 0;
for (const file of files) {
  const text = readFileSync(file, 'utf8').replace(/^\uFEFF/, '');
  try {
    if (file.endsWith('.json5') || /(^|\/)tsconfig[^/]*\.json$/.test(file)) JSON5.parse(text);
    else JSON.parse(text);
  } catch (error) {
    failed += 1;
    console.log(`${file}:${error.lineNumber ?? 1}:1: ${error.message} [json]`);
  }
}
console.error(`${files.length} JSON files, ${failed} invalid`);
