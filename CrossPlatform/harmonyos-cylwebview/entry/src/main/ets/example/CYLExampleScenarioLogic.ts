/**
 * [EN] The pure logic of the Test panel v2 (docs/Example-Test-Panel.md, "Panel v2"): the cards, their status, the
 *      wording of a verdict, the ON / OFF comparison. No ArkUI and no HarmonyOS import, so `node --test
 *      --experimental-strip-types entry/test/CYLExampleScenarioLogic.test.mjs` runs it. Keep it free of `any` and of
 *      object literal types: ArkTS compiles it too.
 * [CN] 测试面板 v2（docs/Example-Test-Panel.md「Panel v2」）的纯逻辑：卡片、状态、结论措辞、ON / OFF 对比。不依赖 ArkUI 与鸿蒙模块，
 *      因此可用 `node --test --experimental-strip-types entry/test/CYLExampleScenarioLogic.test.mjs` 运行。不要使用 `any` 与对象
 *      字面量类型：ArkTS 同样会编译它。
 */

/** [EN] The status chips of a card. [CN] 卡片的状态标签。 */
export const CYL_STATUS_NOT_RUN: string = 'Not run';
export const CYL_STATUS_PASSED: string = 'Passed';
export const CYL_STATUS_FAILED: string = 'Failed';
export const CYL_STATUS_MANUAL: string = 'Manual';
export const CYL_STATUS_NOT_PORTED: string = 'Not ported';
export const CYL_STATUS_NOT_AVAILABLE: string = 'Not available here';

/** [EN] The verdicts a run (or a person) stores for a card. [CN] 一次运行（或使用者）为卡片保存的结论。 */
export const CYL_VERDICT_NONE: string = '';
export const CYL_VERDICT_PASSED: string = 'passed';
export const CYL_VERDICT_FAILED: string = 'failed';

/** [EN] The timeout of one scenario in "Run all automated". [CN] “Run all automated”中每个场景的超时。 */
export const CYL_SCENARIO_TIMEOUT_MS: number = 30000;

/** [EN] How long the checks wait after the page ended, for the page's own scripts (fetch, XHR) to answer; Android waits 1 s too. [CN] 页面结束后检查项等待的时间，让页面自己的脚本（fetch、XHR）返回；Android 同样等待 1 秒。 */
export const CYL_PROBE_SETTLE_MS: number = 1000;

/** [EN] How long a card whose pass is a failed load waits after the page ended for the failure to be reported. [CN] 以加载失败为通过的卡片，在页面结束后等待失败被报告的时间。 */
export const CYL_LOAD_FAIL_GRACE_MS: number = 3000;

/** [EN] The reason of a card that needs the local web server, while the example has not started one. [CN] 示例尚未启动本地 Web 服务器时，需要它的卡片的原因。 */
export const CYL_NEEDS_LOCAL_SERVER: string = 'needs the local web server, TODO for this platform';

/** [EN] The address the cases of `localServerScenarios` with a `path` are loaded from; `{port}` is the running port. [CN] 带 `path` 的 `localServerScenarios` 用例加载的地址前缀；`{port}` 为运行中的端口。 */
export const CYL_LOCAL_ORIGIN: string = 'http://127.0.0.1:{port}';

/** [EN] The plain sentence of the Compare button when the key switch cannot be flipped. [CN] 关键开关无法切换时 Compare 按钮的说明。 */
export const CYL_CANNOT_FLIP: string = 'this platform cannot flip this switch';

/** [EN] One check of a card, as in the data file. [CN] 卡片中的一项检查（数据文件中的格式）。 */
export class CYLCaseProbe {
  id: string = '';
  where: string = '';
  js: string = '';
  host: string = '';
  op: string = '';
  expected: Object = '';
}

/** [EN] One card: a scenario, a DNS pollution case or a local server scenario. [CN] 一张卡片：场景、DNS 污染用例或本地服务器场景。 */
export class CYLCase {
  id: string = '';
  group: string = 'scenario';
  title: string = '';
  /** [EN] The one plain sentence on the card. [CN] 卡片上的一句话。 */
  summary: string = '';
  situation: string = '';
  expect: string = '';
  proves: string = '';
  url: string = '';
  /** [EN] A failed load is the pass (an HTTP error status, an address nobody resolves). [CN] 加载失败即为通过（HTTP 错误状态码、无人解析的地址）。 */
  expectLoadFail: boolean = false;
  /** [EN] The ids of the switches the case runs with (on). [CN] 用例运行时开启的开关 id。 */
  switches: string[] = [];
  /** [EN] The text for the host mapping field, `host=ip` per entry joined by a comma. [CN] 主机映射输入框的预填文字。 */
  mapping: string = '';
  mappingHint: string = '';
  manual: boolean = false;
  notPorted: boolean = false;
  available: boolean = true;
  reason: string = '';
  probes: CYLCaseProbe[] = [];
}

/** [EN] The device locale is Chinese when its tag starts with `zh`. [CN] 设备语言标签以 `zh` 开头即为中文。 */
export function cylIsChinese(locale: string): boolean {
  return locale.toLowerCase().startsWith('zh');
}

/**
 * [EN] The text of a field that is a plain string or an object with `en` and `cn`: `cn` on a Chinese device, else `en`;
 *      `en` when `cn` is missing, and the other way round when `en` is missing.
 * [CN] 字段是纯字符串或含 `en`、`cn` 的对象：中文设备取 `cn`，否则取 `en`；缺 `cn` 时回退 `en`，缺 `en` 时回退 `cn`。
 */
export function cylPickText(value: Object | undefined, locale: string): string {
  if (value === undefined || value === null) {
    return '';
  }
  if (typeof value === 'string') {
    return value;
  }
  const record = value as Record<string, string>;
  const en = record['en'] ?? '';
  const cn = record['cn'] ?? '';
  if (cylIsChinese(locale)) {
    return cn.length > 0 ? cn : en;
  }
  return en.length > 0 ? en : cn;
}

/** [EN] A `host=ip` text of a mapping object. [CN] 把映射对象写成 `host=ip` 文字。 */
export function cylMappingText(mapping: Object | undefined): string {
  if (mapping === undefined || mapping === null) {
    return '';
  }
  const record = mapping as Record<string, string>;
  return Object.keys(record).map((host: string): string => host + '=' + record[host]).join(',');
}

function cylProbesOf(raw: Object | undefined): CYLCaseProbe[] {
  const probes: CYLCaseProbe[] = [];
  if (raw === undefined || raw === null) {
    return probes;
  }
  (raw as Record<string, Object>[]).forEach((item: Record<string, Object>): void => {
    const probe = new CYLCaseProbe();
    probe.id = item['id'] as string;
    probe.where = item['where'] as string;
    probe.js = (item['js'] as string | undefined) ?? '';
    probe.host = (item['host'] as string | undefined) ?? '';
    const expect = item['expect'] as Record<string, Object>;
    probe.op = expect['op'] as string;
    probe.expected = expect['value'];
    probes.push(probe);
  });
  return probes;
}

/** [EN] True when the text still has a placeholder the person must fill (`<real IP>`, `{port}`). [CN] 文字中仍有需使用者填写的占位符。 */
export function cylHasPlaceholder(text: string): boolean {
  return text.includes('<') || text.includes('{port}');
}

/**
 * [EN] Builds the cards from the data file. `unserved` maps the id of every switch this platform cannot serve to the
 *      reason. A case that needs such a switch ON (and is not manual) is "Not available here" with that reason. With
 *      `localServerLive` false, a page of Example-Shared (no scheme), a `{port}` address, `needs` and every
 *      `localServerScenarios` case need the local server (the old reason); with it true (the example starts its own
 *      server) the local server cases run, except those that need an unserved switch ON (the host mapping).
 * [CN] 由数据文件创建卡片。`unserved` 把本平台无法提供的每个开关 id 映射到原因。需要这类开关开启的用例（非手动）显示
 *      “Not available here”及其原因。`localServerLive` 为 false 时，Example-Shared 页面（无协议）、含 `{port}` 的地址、`needs`
 *      与所有 `localServerScenarios` 用例需要本地服务器（原有原因）；为 true（示例启动自己的服务器）时，本地服务器用例可运行，
 *      但需要无法提供的开关为 ON 的用例（主机映射）除外。
 */
export function cylParseCases(root: Record<string, Object>, locale: string, unserved: Map<string, string>,
  localServerLive: boolean = false): CYLCase[] {
  const cases: CYLCase[] = [];
  const add = (item: Record<string, Object>, group: string): void => {
    const c = new CYLCase();
    c.id = item['id'] as string;
    c.group = group;
    c.title = cylPickText(item['title'], locale);
    const path = (item['path'] as string | undefined) ?? '';
    c.url = (item['url'] as string | undefined) ?? (path.length > 0 ? CYL_LOCAL_ORIGIN + path : '');
    c.expectLoadFail = item['expectLoadFail'] === true;
    c.probes = cylProbesOf(item['probes'] as Object | undefined);
    c.mapping = cylMappingText(item['mapping'] as Object | undefined);
    c.mappingHint = cylPickText(item['mappingHint'] as Object | undefined, locale);
    c.manual = item['manual'] === true;
    c.notPorted = item['notPorted'] === true;
    const switches = item['switches'] as Record<string, boolean> | undefined;
    if (switches !== undefined) {
      c.switches = Object.keys(switches).filter((key: string): boolean => switches[key] === true);
    } else {
      c.switches = (item['runWith'] as string[] | undefined) ?? [];
    }
    if (group === 'scenario') {
      c.summary = cylPickText(item['why'] as Object | undefined, locale);
      c.situation = c.summary;
      c.expect = c.probes.length > 0 ? 'Every check passes: ' + c.probes.map((p: CYLCaseProbe): string =>
        cylProbeLabel(p.id)).join('; ') + '.' : '';
    } else {
      c.situation = cylPickText(item['situation'] as Object | undefined, locale);
      c.expect = cylPickText(item['expect'] as Object | undefined, locale);
      c.proves = cylPickText(item['proves'] as Object | undefined, locale);
      c.summary = cylFirstSentence(c.situation);
    }
    // [EN] A scenario still runs without its switches (its checks read the page as the library is); a DNS case without its
    //      switch proves nothing. [CN] 场景缺少开关仍可运行（检查项读取库现状下的页面）；DNS 用例缺少开关则没有意义。
    const needsSwitches = group === 'dns' || (group === 'localServer' && c.mapping.length > 0);
    const blocked = needsSwitches ? c.switches.filter((id: string): boolean => unserved.has(id)) : [];
    if (item['status'] === 'todo') {
      c.available = false;
      c.reason = 'TODO: ' + ((item['verified'] as string | undefined) ?? '');
    } else if (localServerLive && blocked.length > 0 && !c.manual && !c.notPorted) {
      c.available = false;
      c.reason = blocked.map((id: string): string => id + ': ' + unserved.get(id)).join('; ');
    } else if (group === 'localServer' && localServerLive) {
      c.available = true;
    } else if (group === 'localServer' || item['needs'] !== undefined || item['automated'] !== undefined ||
      (!c.url.includes('://') && c.url.length > 0) || c.url.includes('{port}')) {
      c.available = false;
      c.reason = CYL_NEEDS_LOCAL_SERVER;
    } else if (c.notPorted) {
      c.available = true;
    } else if (c.manual) {
      c.available = true;
    } else if (blocked.length > 0) {
      c.available = false;
      c.reason = blocked.map((id: string): string => id + ': ' + unserved.get(id)).join('; ');
    } else if (c.url.includes('<')) {
      c.available = false;
      c.reason = 'the address has a placeholder (' + c.url + ') for you to fill in: not served by this example';
    }
    cases.push(c);
  };
  ((root['scenarios'] as Record<string, Object>[] | undefined) ?? []).forEach(
    (item: Record<string, Object>): void => add(item, 'scenario'));
  ((root['dnsPollutionCases'] as Record<string, Object>[] | undefined) ?? []).forEach(
    (item: Record<string, Object>): void => add(item, 'dns'));
  ((root['localServerScenarios'] as Record<string, Object>[] | undefined) ?? []).forEach(
    (item: Record<string, Object>): void => add(item, 'localServer'));
  return cases;
}

/** [EN] The first sentence of a text (up to 160 characters). [CN] 文字的第一句（最多 160 个字符）。 */
export function cylFirstSentence(text: string): string {
  const ends = ['. ', '。', '! ', '? '].map((mark: string): number => text.indexOf(mark)).filter((i: number): boolean => i >= 0);
  const cut = ends.length > 0 ? Math.min(...ends) + 1 : text.length;
  const sentence = text.substring(0, cut).trim();
  return sentence.length > 160 ? sentence.substring(0, 157) + '...' : sentence;
}

/**
 * [EN] Cards without checks (and not manual) that can be opened are checked by the person too: the page is loaded and
 *      the person says what they saw. Cards with checks are automated.
 * [CN] 没有检查项（且非手动）但可打开的卡片也由使用者判断：加载页面后由使用者说明所见。有检查项的卡片是自动的。
 */
export function cylIsChecklist(c: CYLCase): boolean {
  return !c.notPorted && c.available && (c.manual || (c.probes.length === 0 && !c.expectLoadFail));
}

/** [EN] True for a card "Run all automated" runs. [CN] “Run all automated”会运行的卡片。 */
export function cylIsAutomated(c: CYLCase): boolean {
  return c.available && !c.manual && !c.notPorted && (c.probes.length > 0 || c.expectLoadFail);
}

/** [EN] The status chip of a card from its stored verdict. [CN] 由已保存的结论得出卡片的状态标签。 */
export function cylStatusOf(c: CYLCase, verdict: string): string {
  if (c.notPorted) {
    return CYL_STATUS_NOT_PORTED;
  }
  if (!c.available) {
    return CYL_STATUS_NOT_AVAILABLE;
  }
  if (verdict === CYL_VERDICT_PASSED) {
    return CYL_STATUS_PASSED;
  }
  if (verdict === CYL_VERDICT_FAILED) {
    return CYL_STATUS_FAILED;
  }
  return cylIsChecklist(c) ? CYL_STATUS_MANUAL : CYL_STATUS_NOT_RUN;
}

/** [EN] The counts of the summary strip. [CN] 汇总条的计数。 */
export class CYLCounts {
  passed: number = 0;
  failed: number = 0;
  notRun: number = 0;
}

/** [EN] Passed / Failed / Not run over the cards that can run or be checked (not ported and unavailable are left out). [CN] 在可运行或可检查的卡片上统计 Passed / Failed / Not run（未移植与不可用的不计）。 */
export function cylCounts(cases: CYLCase[], verdicts: Map<string, string>): CYLCounts {
  const counts = new CYLCounts();
  cases.forEach((c: CYLCase): void => {
    if (c.notPorted || !c.available) {
      return;
    }
    const verdict = verdicts.get(c.id) ?? CYL_VERDICT_NONE;
    if (verdict === CYL_VERDICT_PASSED) {
      counts.passed++;
    } else if (verdict === CYL_VERDICT_FAILED) {
      counts.failed++;
    } else {
      counts.notRun++;
    }
  });
  return counts;
}

/** [EN] The "Do" and "You should see" lines of a checklist. [CN] 检查清单的“Do”与“You should see”两行。 */
export class CYLChecklistLine {
  label: string;
  text: string;

  constructor(label: string, text: string) {
    this.label = label;
    this.text = text;
  }
}

export function cylChecklist(c: CYLCase): CYLChecklistLine[] {
  const lines: CYLChecklistLine[] = [];
  const doText = c.situation.length > 0 ? c.situation : c.summary;
  if (doText.length > 0) {
    lines.push(new CYLChecklistLine('Do', doText));
  }
  if (c.expect.length > 0) {
    lines.push(new CYLChecklistLine('You should see', c.expect));
  }
  return lines;
}

/** [EN] The verdict of a card whose pass is a failed load: it passes when the load failed. [CN] 以加载失败为通过的卡片的结论：加载失败则通过。 */
export function cylLoadFailVerdict(failed: boolean): string {
  return failed ? CYL_VERDICT_PASSED : CYL_VERDICT_FAILED;
}

/** [EN] The verdict of a person's button: 'I saw it' passes, 'I did not' fails. [CN] 使用者按钮的结论：“I saw it”为通过，“I did not”为失败。 */
export function cylManualVerdict(saw: boolean): string {
  return saw ? CYL_VERDICT_PASSED : CYL_VERDICT_FAILED;
}

const CYL_PROBE_WORDS: Record<string, string> = {
  title: 'Page title is "Sign in to GitHub"',
  form: 'Sign-in form posts to /session',
  fields: 'Login and password fields are there',
  csrfToken: 'The form carries a CSRF token',
  https: 'The page is on https',
  hostKept: 'The page still sees the host name github.com',
  httpOnlyHidden: 'HttpOnly cookies are hidden from the page',
  appStoreHasSession: 'The app cookie store has the session cookie',
  landedOnLogin: 'The redirect landed on the login page',
  returnTo: 'The return address is kept in the redirect'
};

/** [EN] A plain-word label of a probe id; an unknown id becomes words (`csrfToken` -> `csrf token`). [CN] 检查项 id 的通俗说法；未知 id 拆成单词。 */
export function cylProbeLabel(id: string, group: string = 'scenario'): string {
  // [EN] The words above describe the GitHub scenarios; the ids of the other groups (`title`, `form`, ...) only share their spelling.
  // [CN] 上面的说法描述 GitHub 场景；其他分组的 id（`title`、`form` 等）只是拼写相同。
  const known = group === 'scenario' ? CYL_PROBE_WORDS[id] : undefined;
  if (known !== undefined) {
    return known;
  }
  const words = id.replace(/([a-z0-9])([A-Z])/g, '$1 $2').toLowerCase();
  return words.length > 0 ? words.charAt(0).toUpperCase() + words.substring(1) : id;
}

/** [EN] The result of one check: the id, passed or not and the value found. [CN] 一项检查的结果：id、是否通过及所见的值。 */
export class CYLProbeOutcome {
  id: string;
  passed: boolean;
  found: string;
  /** [EN] The group of the card, which decides the wording of the label. [CN] 卡片所属分组，决定说明文字。 */
  group: string;

  constructor(id: string, passed: boolean, found: string, group: string = 'scenario') {
    this.id = id;
    this.passed = passed;
    this.found = found;
    this.group = group;
  }
}

/** [EN] One line of the result list: the mark, the label and, for a failure, what was found. [CN] 结果列表中的一行：标记、说明，失败时加所见的值。 */
export function cylOutcomeLine(outcome: CYLProbeOutcome): string {
  const label = cylProbeLabel(outcome.id, outcome.group);
  if (outcome.passed) {
    return label;
  }
  return outcome.found.length > 0 ? label + ' (found: ' + outcome.found + ')' : label;
}

/** [EN] The mark in front of a line. [CN] 一行前面的标记。 */
export function cylOutcomeMark(outcome: CYLProbeOutcome): string {
  return outcome.passed ? '✓' : '✗';
}

/** [EN] Passed when every check passed (and there was at least one). [CN] 全部检查通过（且至少有一项）才算通过。 */
export function cylVerdictOf(outcomes: CYLProbeOutcome[]): string {
  return outcomes.length > 0 && outcomes.every((o: CYLProbeOutcome): boolean => o.passed) ? CYL_VERDICT_PASSED : CYL_VERDICT_FAILED;
}

/** [EN] The line under a single run: 'Passed 6/8: failed form, fields'. [CN] 单次运行下方的一行。 */
export function cylRunSummary(outcomes: CYLProbeOutcome[]): string {
  const passed = outcomes.filter((o: CYLProbeOutcome): boolean => o.passed).length;
  const failed = outcomes.filter((o: CYLProbeOutcome): boolean => !o.passed).map((o: CYLProbeOutcome): string => o.id);
  const head = (failed.length === 0 ? 'Passed ' : 'Failed ') + passed + '/' + outcomes.length;
  return failed.length === 0 ? head : head + ' (failed: ' + failed.join(', ') + ')';
}

/** [EN] The two runs of Compare ON vs OFF side by side. [CN] Compare ON vs OFF 两次运行的并排结果。 */
export class CYLComparison {
  onPassed: number = 0;
  offPassed: number = 0;
  total: number = 0;
  matters: boolean = false;
  changed: string[] = [];
  summary: string = '';
}

/**
 * [EN] Compares the run as declared (ON) with the run with the key switch off (OFF): 'ON 8/8, OFF 3/8: the switch
 *      matters (changed: form, fields)' or 'same result: this switch does not matter here'. A check is changed when it
 *      passes in one run and fails in the other.
 * [CN] 比较按声明运行（ON）与关闭关键开关后的运行（OFF）。一项检查在一次运行中通过、另一次失败即为“changed”。
 */
export function cylCompare(on: CYLProbeOutcome[], off: CYLProbeOutcome[]): CYLComparison {
  const result = new CYLComparison();
  result.total = on.length;
  result.onPassed = on.filter((o: CYLProbeOutcome): boolean => o.passed).length;
  result.offPassed = off.filter((o: CYLProbeOutcome): boolean => o.passed).length;
  on.forEach((o: CYLProbeOutcome): void => {
    const other = off.find((p: CYLProbeOutcome): boolean => p.id === o.id);
    if (other === undefined || other.passed !== o.passed) {
      result.changed.push(o.id);
    }
  });
  result.matters = result.changed.length > 0;
  result.summary = result.matters
    ? 'ON ' + result.onPassed + '/' + result.total + ', OFF ' + result.offPassed + '/' + result.total +
      ': the switch matters (changed: ' + result.changed.join(', ') + ')'
    : 'same result: this switch does not matter here';
  return result;
}

/** [EN] The switch that Compare flips: `hostMapping` for DNS cases, `ajaxHook` for the others. [CN] Compare 切换的开关：DNS 用例为 `hostMapping`，其余为 `ajaxHook`。 */
export function cylKeySwitch(c: CYLCase): string {
  return c.group === 'dns' ? 'hostMapping' : 'ajaxHook';
}

/** [EN] The state of the Compare button. [CN] Compare 按钮的状态。 */
export class CYLCompareState {
  enabled: boolean = false;
  text: string = '';
}

/**
 * [EN] Compare runs only where the key switch is live. `unserved` has the reason of every switch this platform cannot
 *      serve; the button then says plainly that the platform cannot flip the switch, and why.
 * [CN] 只有关键开关可用时 Compare 才可运行。`unserved` 记录本平台无法提供的开关及原因；此时按钮明确说明本平台无法切换该开关及原因。
 */
export function cylCompareState(c: CYLCase, unserved: Map<string, string>): CYLCompareState {
  const state = new CYLCompareState();
  const key = cylKeySwitch(c);
  const reason = unserved.get(key);
  if (!cylIsAutomated(c)) {
    state.text = c.available ? 'Compare needs a case with automatic checks' : c.reason;
  } else if (reason !== undefined) {
    state.text = key + ': ' + CYL_CANNOT_FLIP + ' (' + reason + '), so the ON half and the OFF half cannot both run';
  } else {
    state.enabled = true;
    state.text = 'runs twice: as declared, then with ' + key + ' off';
  }
  return state;
}

/**
 * [EN] The operators of the data file: equals, contains, greaterThan, containsAll. `actual` is what the page returned as
 *      text (a string result may come with its quotes, which are removed).
 * [CN] 数据文件的运算符：equals、contains、greaterThan、containsAll。`actual` 为页面返回的文本（字符串结果可能带引号，会去掉）。
 */
export function cylProbePasses(op: string, actual: string, expected: Object): boolean {
  const quoted = actual.length >= 2 && actual.startsWith('"') && actual.endsWith('"');
  let text = quoted ? actual.substring(1, actual.length - 1) : actual;
  if (quoted) {
    // [EN] `runJavaScript` returns a string result JSON-encoded: decode it, so a page text with quotes or backslashes
    //      (`{\"a\":1}`) is compared as the page has it. [CN] `runJavaScript` 以 JSON 编码返回字符串结果：先解码，
    //      这样含引号或反斜杠的页面文本按页面原样比较。
    try {
      text = JSON.parse(actual) as string;
    } catch (error) {
      text = actual.substring(1, actual.length - 1);
    }
  }
  if (op === 'equals') {
    return text === String(expected);
  }
  if (op === 'contains') {
    return text.includes(String(expected));
  }
  if (op === 'greaterThan') {
    return Number(text) > Number(expected);
  }
  if (op === 'containsAll') {
    return (expected as string[]).every((value: string): boolean => text.includes(value));
  }
  return false;
}
