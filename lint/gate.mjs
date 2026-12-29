// [EN] The new-code gate, as SonarCloud's "new code": reads every report of scripts/lint.sh, prints the counts, and fails only
//      for a finding on a line that differs from the base commit. Existing code does not fail it, and no baseline file is kept.
//      Usage: node lint/gate.mjs <report dir> <base commit>. Exit 0: no new finding; 1: new findings; 2: a report cannot be read.
// [CN] 新代码门禁（对应 SonarCloud 的 new code）：读取 scripts/lint.sh 的全部报告并打印数量，只有与基准提交不同的行上出现发现时才失败。
//      既有代码不导致失败，也不保存基线文件。退出码 0：无新发现；1：有新发现；2：报告无法读取。
import { execFileSync } from 'node:child_process';
import { existsSync, readFileSync, readdirSync, realpathSync } from 'node:fs';
import path from 'node:path';

const [dir, base] = process.argv.slice(2);
const root = realpathSync(process.cwd());
// [EN] git comes from PATH on purpose: this is a developer tool. [CN] 有意从 PATH 查找 git：这是开发工具。
// eslint-disable-next-line sonarjs/no-os-command-from-path
const git = (...args) => execFileSync('git', ['-c', 'core.quotepath=false', ...args], { encoding: 'utf8', maxBuffer: 1 << 28 });

// [EN] File -> added or changed line numbers; an untracked file is new as a whole. [CN] 文件 -> 新增或修改的行号；未跟踪文件整体视为新代码。
const changed = new Map();
let current;
for (const line of git('diff', '-U0', '--no-color', '--no-ext-diff', '--src-prefix=a/', '--dst-prefix=b/', base).split('\n')) {
  if (line.startsWith('+++ ')) {
    current = line.startsWith('+++ b/') ? line.slice(6).replace(/\t$/, '') : undefined;
  } else if (current && line.startsWith('@@')) {
    const [, start, count = '1'] = /\+(\d+)(?:,(\d+))?/.exec(line);
    const lines = changed.get(current) ?? new Set();
    for (let i = 0; i < Number(count); i += 1) lines.add(Number(start) + i);
    changed.set(current, lines);
  }
}
const untracked = new Set(git('ls-files', '--others', '--exclude-standard', '-z').split('\0').filter(Boolean));

const relative = (file) => {
  const absolute = path.resolve(root, file);
  return path.relative(root, existsSync(absolute) ? realpathSync(absolute) : absolute);
};
const unescapeXml = (s = '') => s.replace(/&lt;/g, '<').replace(/&gt;/g, '>').replace(/&quot;/g, '"').replace(/&apos;/g, "'").replace(/&#10;/g, ' ').replace(/&amp;/g, '&');
const attribute = (tag, name) => unescapeXml(new RegExp(`\\s${name}="([^"]*)"`).exec(tag)?.[1]);
const byLine = (text, pattern) => text.split('\n').flatMap((line) => {
  const found = pattern.exec(line);
  return found ? [found.groups] : [];
});

const parsers = {
  eslint: (text) => JSON.parse(text).flatMap((f) => f.messages.map((m) => ({ file: f.filePath, line: m.line, rule: m.ruleId ?? 'parse', message: m.message }))),
  swiftlint: (text) => JSON.parse(text).map((f) => ({ file: f.file, line: f.line, rule: f.rule_id, message: f.reason })),
  ruff: (text) => JSON.parse(text).map((f) => ({ file: f.filename, line: f.location.row, rule: f.code ?? 'syntax', message: f.message })),
  codelinter: (text) => JSON.parse(text).flatMap((f) => f.messages.map((m) => ({ file: f.filePath, line: m.line, rule: m.rule, message: m.message }))),
  detekt: (text) => text.split('<file ').slice(1).flatMap((block) => {
    const file = attribute(` ${block.slice(0, block.indexOf('>'))}`, 'name');
    return [...block.matchAll(/<error [^>]*>/g)].map(([tag]) => ({ file, line: Number(attribute(tag, 'line')), rule: attribute(tag, 'source'), message: attribute(tag, 'message') }));
  }),
  androidlint: (text) => [...text.matchAll(/<issue\s([\s\S]*?)<\/issue>/g)].flatMap(([issue]) => {
    const head = issue.slice(0, issue.indexOf('>'));
    const location = /<location\s[\s\S]*?\/>/.exec(issue)?.[0] ?? '';
    return [{ file: attribute(location, 'file'), line: Number(attribute(location, 'line') || 1), rule: attribute(head, 'id'), message: attribute(head, 'message') }];
  }),
  shellcheck: (text) => byLine(text, /^(?<file>.+?):(?<line>\d+):\d+: \w+: (?<message>.*) \[(?<rule>SC\d+)\]$/),
  actionlint: (text) => byLine(text, /^(?<file>.+?):(?<line>\d+):\d+: (?<message>.*) \[(?<rule>[\w-]+)\]$/),
  yamllint: (text) => byLine(text, /^(?<file>.+?):(?<line>\d+):\d+: \[\w+\] (?<message>.*?)(?: \((?<rule>[\w-]+)\))?$/),
  markdownlint: (text) => byLine(text, /^(?<file>.+?):(?<line>\d+)(?::\d+)?(?: error| warning)? (?<rule>MD\d+)\/(?<message>.*)$/),
  xmllint: (text) => byLine(text, /^(?<file>.+?):(?<line>\d+): (?<rule>[\w ]+error) ?: (?<message>.*)$/),
  json: (text) => byLine(text, /^(?<file>.+?):(?<line>\d+):\d+: (?<message>.*) \[(?<rule>json)\]$/),
  dart: (text) => text.split('\n').filter((l) => /^(ERROR|WARNING|INFO)\|/.test(l)).map((l) => {
    const [, , rule, file, line, , , ...message] = l.split('|');
    return { file, line: Number(line), rule: rule.toLowerCase(), message: message.join('|') };
  }),
};

let fresh = 0;
const rows = [];
for (const name of readdirSync(dir).sort()) {
  // [EN] Report names are <parser>[-<part>].report. [CN] 报告命名为 <解析器>[-<部分>].report。
  if (!name.endsWith('.report')) continue;
  const tool = name.slice(0, -'.report'.length);
  const parse = parsers[tool.split('-')[0]];
  let findings;
  try {
    findings = parse(readFileSync(path.join(dir, name), 'utf8'));
  } catch (error) {
    console.error(`error: cannot read ${name}: ${error.message}`);
    process.exit(2);
  }
  let count = 0;
  for (const finding of findings) {
    const file = relative(finding.file);
    const line = Number(finding.line) || 1;
    if (!untracked.has(file) && !changed.get(file)?.has(line)) continue;
    count += 1;
    console.log(`${file}:${line}: ${finding.rule}: ${finding.message}`);
    if (process.env.GITHUB_ACTIONS) console.log(`::error file=${file},line=${line}::${finding.rule}: ${String(finding.message).replace(/%/g, '%25').replace(/\r?\n/g, ' ')}`);
  }
  fresh += count;
  rows.push([tool, findings.length, count]);
}
console.log('\ntool | findings in the tree | on new lines');
for (const row of rows) console.log(row.join(' | '));
console.log(fresh ? `\nlint: FAIL, ${fresh} finding(s) on new lines` : '\nlint: OK, no finding on new lines');
process.exit(fresh ? 1 : 0);
