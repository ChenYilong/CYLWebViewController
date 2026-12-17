/**
 * [EN] The pure logic of "Test panel v2" (docs/Example-Test-Panel.md, Panel v2): the scenario cards, the status model, the
 *      verdict wording, the ON / OFF comparison and the locale pick. No import at all (not even React Native or
 *      `cylTestPanelLogic.ts`), so Node runs its test and `tsc --strict` checks it alone
 *      (`node --test --experimental-strip-types example/src/__tests__/cylPanelV2Logic.test.mjs`).
 *      The same sentences and statuses are used by the other platforms.
 * [CN] "测试面板 v2"的纯逻辑（docs/Example-Test-Panel.md，Panel v2）：场景卡片、状态模型、结论措辞、开 / 关对比、语言选择。
 *      不引用任何模块（连 React Native 与 `cylTestPanelLogic.ts` 都不引用），因此 Node 可运行其测试，`tsc --strict` 可单独检查。
 *      其他平台使用相同的句子与状态。
 */

/** [EN] The language of the texts. [CN] 文本语言。 */
export type CYLLocale = 'en' | 'cn';

/** [EN] A text of the data file: a plain string or `{en, cn}`. [CN] 数据文件中的文本：纯字符串或 `{en, cn}`。 */
export type CYLText = string | { en?: string; cn?: string } | undefined;

/** [EN] `zh-Hans-CN` is `cn`, everything else `en`. [CN] `zh-Hans-CN` 为 `cn`，其余为 `en`。 */
export function cylDeviceLocale(tag: string | undefined): CYLLocale {
  return /^zh\b/i.test(tag ?? '') ? 'cn' : 'en';
}

/** [EN] The text in the device language, the English one when that is missing. [CN] 设备语言的文本，缺失时用英文。 */
export function cylPickText(text: CYLText, locale: CYLLocale): string {
  if (typeof text === 'string') {
    return text;
  }
  return (text?.[locale] || text?.en) ?? '';
}

/** [EN] The five statuses of a card and the two "cannot run" ones. [CN] 卡片的五种状态与两种"不能运行"。 */
export type CYLStatus = 'Not run' | 'Passed' | 'Failed' | 'Manual' | 'Not ported' | 'Not available here';

/** [EN] One probe of a card: `page` is a JavaScript expression, `load` reads how the page load ended, `native` is skipped. [CN] 卡片的一个探针：`page` 是 JavaScript 表达式，`load` 读取页面加载如何结束，`native` 被跳过。 */
export type CYLProbeDef = { id: string; where: 'page' | 'load' | 'native'; js?: string; expect: { op: string; value: unknown } };

/** [EN] One card of the panel. [CN] 面板的一张卡片。 */
export type CYLCard = {
  id: string;
  kind: 'auto' | 'manual' | 'notPorted' | 'unavailable';
  title: string;
  sentence: string;
  situation: string;
  expect: string;
  proves: string;
  url: string;
  /** [EN] The switches that are on when the card runs as declared. [CN] 按声明运行时开启的开关。 */
  switches: string[];
  /** [EN] The switch turned off for the OFF half of the comparison. [CN] 对比的关闭一半所关闭的开关。 */
  keySwitch: string;
  /** [EN] `host=ip` text of the field, `<real IP>` left for the user. [CN] 输入框的 `host=ip` 文本，`<real IP>` 留给用户。 */
  mapping: string;
  probes: CYLProbeDef[];
  /** [EN] Why the card cannot run (kind `unavailable` or `notPorted`). [CN] 卡片不能运行的原因。 */
  reason: string;
};

type RawCase = Record<string, any>;

/**
 * [EN] For the DNS cases that have no `probes` in the data file, what the page must do. A case that is not listed (and has
 *      no probes) is checked by hand.
 * [CN] 数据文件中没有 `probes` 的 DNS 用例，页面应有的表现。没有列出（也没有探针）的用例由人工检查。
 */
const dnsExpectation: Record<string, 'opens' | 'blocked'> = {
  dnsBaseline: 'opens',
  dnsPollutedLoopback: 'blocked',
  dnsCorrectIp: 'opens',
  dnsBadIpFallsBack: 'opens',
  dnsIpInUrl: 'blocked',
  dnsNxdomainHijack: 'blocked',
};

/** [EN] `github.com` of `https://github.com/login`, '' for a placeholder host. [CN] 由地址得到主机名，占位主机返回空。 */
export function cylHostOf(url: string): string {
  const host = /^[a-z][a-z0-9+.-]*:\/\/([^/?#:]+)/i.exec(url)?.[1] ?? '';
  return host.startsWith('<') ? '' : host;
}

/** [EN] The probes of a DNS case without probes in the data file. [CN] 数据文件中没有探针的 DNS 用例的探针。 */
export function cylDnsProbes(id: string, url: string): CYLProbeDef[] {
  const wanted = dnsExpectation[id];
  if (wanted === 'blocked') {
    return [{ id: 'blocked', where: 'load', expect: { op: 'notEquals', value: 'finished' } }];
  }
  if (wanted === 'opens') {
    const host = cylHostOf(url);
    return [
      { id: 'opened', where: 'load', expect: { op: 'equals', value: 'finished' } },
      ...(host ? [{ id: 'hostKept', where: 'page' as const, js: 'location.hostname', expect: { op: 'equals', value: host } }] : []),
    ];
  }
  return [];
}

const localServerReason = 'needs the local web server, TODO for this platform';

/** [EN] The `host=ip` text of a case's `mapping` object. [CN] 用例 `mapping` 对象对应的 `host=ip` 文本。 */
export function cylMappingText(mapping: Record<string, string> | undefined): string {
  return Object.entries(mapping ?? {})
    .map(([host, ip]) => host + '=' + ip)
    .join(', ');
}

function pageProbes(raw: RawCase): CYLProbeDef[] {
  return ((raw.probes ?? []) as RawCase[]).map((probe) => ({
    id: String(probe.id),
    where: probe.where === 'native' ? 'native' : 'page',
    js: probe.js,
    expect: probe.expect,
  }));
}

/** [EN] The plain sentence of "what you should see" of a scenario: its checks in words. [CN] 场景"应该看到什么"的一句话：用文字列出它的检查项。 */
function scenarioExpect(probes: CYLProbeDef[]): string {
  const names = probes.filter((probe) => probe.where === 'page').map((probe) => cylProbeLabel(probe.id, true, undefined));
  return names.length > 0 ? 'Every check passes: ' + names.join('; ') + '.' : '';
}

/**
 * [EN] All cards of the data file, in order: `scenarios`, `dnsPollutionCases`, `localServerScenarios`. [CN] 数据文件的全部卡片，顺序：`scenarios`、`dnsPollutionCases`、`localServerScenarios`。
 */
export function cylBuildCards(
  data: { scenarios?: RawCase[]; dnsPollutionCases?: RawCase[]; localServerScenarios?: RawCase[] },
  locale: CYLLocale
): CYLCard[] {
  const cards: CYLCard[] = [];
  for (const raw of data.scenarios ?? []) {
    const probes = pageProbes(raw);
    const url = String(raw.url ?? '');
    const switches = (raw.runWith ?? []) as string[];
    const why = cylPickText(raw.why, locale);
    const base = {
      id: String(raw.id),
      title: cylPickText(raw.title, locale),
      sentence: why,
      situation: why,
      expect: scenarioExpect(probes),
      proves: '',
      url,
      switches,
      keySwitch: switches.includes('ajaxHook') ? 'ajaxHook' : (switches[0] ?? 'ajaxHook'),
      mapping: '',
      probes,
    };
    if (raw.status === 'todo') {
      cards.push({ ...base, kind: 'notPorted', reason: cylPickText(raw.verified, locale) || String(raw.todoRef ?? '') });
    } else if (!url.includes('://') || url.includes('{port}')) {
      cards.push({ ...base, kind: 'unavailable', reason: localServerReason });
    } else {
      cards.push({ ...base, kind: 'auto', reason: '' });
    }
  }
  for (const raw of data.dnsPollutionCases ?? []) {
    const url = String(raw.url ?? '');
    const probes = Array.isArray(raw.probes) && raw.probes.length > 0 ? pageProbes(raw) : cylDnsProbes(String(raw.id), url);
    const base = {
      id: String(raw.id),
      title: cylPickText(raw.title, locale),
      sentence: cylPickText(raw.situation, locale),
      situation: cylPickText(raw.situation, locale),
      expect: cylPickText(raw.expect, locale),
      proves: cylPickText(raw.proves, locale),
      url,
      switches: Object.entries((raw.switches ?? {}) as Record<string, boolean>)
        .filter(([, on]) => on)
        .map(([id]) => id),
      keySwitch: 'hostMapping',
      mapping: cylMappingText(raw.mapping) || (url.includes('<real IP>') ? 'github.com=<real IP>' : ''),
      probes,
    };
    if (raw.notPorted) {
      cards.push({ ...base, kind: 'notPorted', reason: base.expect });
    } else if (url.includes('{port}') || raw.needs === 'localServer' || raw.automated === true) {
      cards.push({ ...base, kind: 'unavailable', reason: localServerReason });
    } else if (raw.manual || probes.length === 0) {
      cards.push({ ...base, kind: 'manual', reason: '' });
    } else {
      cards.push({ ...base, kind: 'auto', reason: '' });
    }
  }
  for (const raw of data.localServerScenarios ?? []) {
    const why = cylPickText(raw.why ?? raw.situation, locale);
    cards.push({
      id: String(raw.id),
      kind: 'unavailable',
      title: cylPickText(raw.title, locale),
      sentence: why,
      situation: why,
      expect: cylPickText(raw.expect, locale),
      proves: cylPickText(raw.proves, locale),
      url: String(raw.url ?? ''),
      switches: [],
      keySwitch: 'ajaxHook',
      mapping: '',
      probes: [],
      reason: localServerReason,
    });
  }
  return cards;
}

/** [EN] The two lines of a manual card's checklist. [CN] 手动卡片检查清单的两行。 */
export function cylChecklist(card: CYLCard): { kind: 'Do' | 'You should see'; text: string }[] {
  return [
    { kind: 'Do', text: card.situation },
    { kind: 'You should see', text: card.expect },
  ];
}

/** [EN] The verdict of a checklist: any "I did not" fails, all "I saw it" passes, else still manual. [CN] 检查清单的结论：有一个"我没有"即失败，全部"我看到了"即通过，否则仍是手动。 */
export function cylManualStatus(answers: (boolean | undefined)[], lines: number): CYLStatus {
  if (answers.some((answer) => answer === false)) {
    return 'Failed';
  }
  return answers.length >= lines && answers.slice(0, lines).every((answer) => answer === true) ? 'Passed' : 'Manual';
}

/** [EN] One probe after it ran. [CN] 探针运行后的结果。 */
export type CYLJudged = { id: string; ok: boolean; label: string; skipped?: boolean };

/** [EN] The operators: equals, notEquals, contains, greaterThan, containsAll; an unknown one never matches. [CN] 运算符；未知运算符从不匹配。 */
export function cylMatches(expect: { op: string; value: unknown }, actual: unknown): boolean {
  const expected = expect.value;
  switch (expect.op) {
    case 'equals':
      return actual === expected;
    case 'notEquals':
      return actual !== expected;
    case 'contains':
      return typeof actual === 'string' && typeof expected === 'string' && actual.includes(expected);
    case 'greaterThan':
      return typeof actual === 'number' && typeof expected === 'number' && actual > expected;
    case 'containsAll':
      return Array.isArray(actual) && Array.isArray(expected) && expected.every((value) => actual.includes(value));
    default:
      return false;
  }
}

function shown(found: unknown): string {
  const text = typeof found === 'string' ? found : (JSON.stringify(found) ?? 'nothing');
  return text.length > 40 ? text.slice(0, 40) + '...' : text;
}

/** [EN] `csrfToken` to `csrf token`. [CN] 把驼峰的探针标识变成词。 */
function words(id: string): string {
  return id.replace(/([a-z0-9])([A-Z])/g, '$1 $2').toLowerCase();
}

/**
 * [EN] The plain-word label of a probe from its id and the value found (`found` is `undefined` when only the name is wanted).
 *      A probe that is not in the table reads `<words of the id>: <value found>`.
 * [CN] 由探针标识与找到的值得到的白话标签（只要名称时 `found` 为 `undefined`）。表中没有的探针显示为"<标识的词>: <找到的值>"。
 */
export function cylProbeLabel(id: string, ok: boolean, found: unknown): string {
  const value = shown(found);
  const known = found !== undefined;
  switch (id) {
    case 'title':
      return ok ? 'Page title is right' + (known ? ' (' + value + ')' : '') : 'Page title is wrong (' + value + ')';
    case 'form':
      return ok ? 'Login form found' : 'Login form missing';
    case 'fields':
      return ok ? 'User name and password fields found' : 'User name or password field missing';
    case 'csrfToken':
      return ok ? 'Security token present' + (known ? ' (' + value + ' characters)' : '') : 'Security token missing (' + value + ')';
    case 'https':
      return ok ? 'Opened over https' : 'Not opened over https (' + value + ')';
    case 'hostKept':
      return ok ? 'Address still shows the real host name' : 'Address changed to ' + value;
    case 'httpOnlyHidden':
      return ok ? 'Session cookies hidden from the page' : 'Session cookies visible to the page';
    case 'landedOnLogin':
      return ok ? 'Landed on the login page' : 'Did not land on the login page (' + value + ')';
    case 'returnTo':
      return ok ? 'Return address kept' : 'Return address lost (' + value + ')';
    case 'opened':
      return ok ? 'Page opened' : 'Page did not open (' + value + ')';
    case 'blocked':
      return ok ? 'Page did not open, as expected' + (known ? ' (' + value + ')' : '') : 'Page opened, but it should not have';
    default:
      return ok ? words(id) + (known ? ': ' + value : '') : words(id) + ': ' + value;
  }
}

/** [EN] Judges one probe with the value found (`undefined` plus `error` when the probe could not run). [CN] 用找到的值判定一个探针。 */
export function cylJudge(probe: CYLProbeDef, found: unknown, error?: string): CYLJudged {
  if (probe.where === 'native') {
    return { id: probe.id, ok: false, skipped: true, label: 'Skipped: this platform cannot read the cookie store' };
  }
  if (error !== undefined) {
    return { id: probe.id, ok: false, label: words(probe.id) + ': ' + error };
  }
  const ok = cylMatches(probe.expect, found);
  return { id: probe.id, ok, label: cylProbeLabel(probe.id, ok, found) };
}

/** [EN] What one run of a card left. [CN] 卡片一次运行留下的结果。 */
export type CYLOutcome =
  | { type: 'run'; on: CYLJudged[]; off?: CYLJudged[] }
  | { type: 'manual'; answers: (boolean | undefined)[] };

function counted(results: CYLJudged[]): CYLJudged[] {
  return results.filter((result) => !result.skipped);
}

/** [EN] The status chip of a card. The ON half (as declared) decides a comparison. [CN] 卡片的状态标签。对比以开启的一半（按声明）为准。 */
export function cylCardStatus(card: CYLCard, outcome: CYLOutcome | undefined): CYLStatus {
  if (card.kind === 'notPorted') {
    return 'Not ported';
  }
  if (card.kind === 'unavailable') {
    return 'Not available here';
  }
  if (card.kind === 'manual') {
    return cylManualStatus(outcome?.type === 'manual' ? outcome.answers : [], 2);
  }
  if (outcome?.type !== 'run') {
    return 'Not run';
  }
  const ran = counted(outcome.on);
  return ran.length > 0 && ran.every((result) => result.ok) ? 'Passed' : 'Failed';
}

/** [EN] The top strip: counts of Passed, Failed, Not run (a manual card still open is Not run). [CN] 顶部统计条：通过、失败、未运行的数量（尚未回答的手动卡片算未运行）。 */
export function cylSummary(statuses: CYLStatus[]): { passed: number; failed: number; notRun: number } {
  return {
    passed: statuses.filter((status) => status === 'Passed').length,
    failed: statuses.filter((status) => status === 'Failed').length,
    notRun: statuses.filter((status) => status === 'Not run' || status === 'Manual').length,
  };
}

/** [EN] "Run all automated": only the automatic cards; manual, not ported and not available ones are skipped. [CN] "运行全部自动用例"：只含自动卡片，跳过手动、未移植、本平台不可用的卡片。 */
export function cylRunAllIds(cards: CYLCard[]): string[] {
  return cards.filter((card) => card.kind === 'auto').map((card) => card.id);
}

/** [EN] The text of the strip. [CN] 统计条文字。 */
export function cylSummaryText(summary: { passed: number; failed: number; notRun: number }): string {
  return 'Passed ' + summary.passed + ' / Failed ' + summary.failed + ' / Not run ' + summary.notRun;
}

/** [EN] The comparison of the ON and the OFF run. [CN] 开启与关闭两次运行的对比。 */
export function cylCompare(on: CYLJudged[], off: CYLJudged[]): { text: string; matters: boolean; changed: string[] } {
  const onRan = counted(on);
  const offRan = counted(off);
  const changed = onRan.filter((result) => offRan.find((other) => other.id === result.id)?.ok !== result.ok).map((result) => result.id);
  const matters = changed.length > 0;
  const text = matters
    ? 'ON ' + onRan.filter((r) => r.ok).length + '/' + onRan.length + ', OFF ' + offRan.filter((r) => r.ok).length + '/' + offRan.length + ': the switch matters (changed: ' + changed.join(', ') + ')'
    : 'same result: this switch does not matter here';
  return { text, matters, changed };
}

/** [EN] Whether a switch can be served here, with the reason when not. [CN] 开关在本平台能否使用，不能时给出原因。 */
export type CYLSwitchState = { enabled: boolean; reason: string };

/**
 * [EN] Which halves of a card can run. The OFF half needs the key switch. The ON half runs as declared as far as the platform
 *      allows: it is blocked only when the key switch is declared and cannot be served; another declared switch that cannot be
 *      served is listed in `missing` (the run goes on without it, as the v1 panel did). `compareLabel` is the button's text;
 *      when a half cannot run it says which one.
 * [CN] 卡片的哪一半能运行。关闭一半需要关键开关。开启一半在平台允许的范围内按声明运行：只有声明了关键开关而它不可用时才被阻止；
 *      其他不可用的已声明开关列在 `missing` 中（运行照常进行，与 v1 面板一致）。`compareLabel` 是按钮文字，某一半不能运行时会说明是哪一半。
 */
export function cylHalves(card: CYLCard, states: Record<string, CYLSwitchState | undefined>): {
  on: { ok: boolean; reason: string };
  off: { ok: boolean; reason: string };
  missing: string[];
  compareLabel: string;
  compareOk: boolean;
} {
  const key = states[card.keySwitch];
  const keyReason = card.keySwitch + ': ' + (key?.reason ?? 'not available');
  const on = { ok: key?.enabled === true || !card.switches.includes(card.keySwitch), reason: key?.enabled ? '' : keyReason };
  const off = { ok: key?.enabled === true, reason: key?.enabled ? '' : keyReason };
  const missing = card.switches.filter((id) => id !== card.keySwitch && states[id]?.enabled !== true).map((id) => id + ': ' + (states[id]?.reason ?? 'not available'));
  const compareOk = on.ok && off.ok;
  const parts = [on.ok ? '' : 'ON half cannot run: ' + on.reason, off.ok ? '' : 'OFF half cannot run: ' + off.reason].filter((part) => part !== '');
  return { on, off, missing, compareLabel: compareOk ? 'Compare ON vs OFF' : 'Compare ON vs OFF (' + parts.join('; ') + ')', compareOk };
}

/**
 * [EN] The host mapping a run needs: why it cannot start while `<real IP>` is still in the field or the address, else `null`.
 * [CN] 运行所需的主机映射：字段或地址里仍有 `<real IP>` 时不能开始并给出原因，否则返回 `null`。
 */
export function cylBlocker(card: CYLCard, mappingText: string): string | null {
  const needs = card.url.includes('<real IP>') || (card.switches.includes('hostMapping') && card.mapping.includes('<real IP>'));
  return needs && (mappingText.includes('<real IP>') || mappingText.trim() === '') ? 'Type the real IP in the host-mapping field first (replace <real IP>).' : null;
}

/** [EN] The address to load: `<real IP>` of the address becomes the first IP typed in the field. [CN] 要加载的地址：地址中的 `<real IP>` 换成输入框中的第一个 IP。 */
export function cylResolveUrl(url: string, mappingText: string): string {
  const ip = /=([^\s,=]+)/.exec(mappingText)?.[1] ?? '';
  return ip && !ip.includes('<') ? url.split('<real IP>').join(ip) : url;
}
