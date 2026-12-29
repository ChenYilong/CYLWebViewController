/**
 * [EN] The pure logic of "Test panel v2" (docs/Example-Test-Panel.md, Panel v2), aligned with the Android panel (PR #61,
 *      `CYLExamplePanelModel.kt`): the scenario cards, the status model, the verdict wording, the ON / OFF comparison, the plain
 *      words of a check, the Run all queue and the locale pick. Every sentence and rule is the Android one; where React Native cannot
 *      do something (the local web server except on Android, the cookie store, a switch without a JavaScript call) the card keeps its own reason text
 *      in Android's sentence shape. No import at all (not even React Native or `cylTestPanelLogic.ts`), so Node runs its test and
 *      `tsc --strict` checks it alone (`node --test --experimental-strip-types example/src/__tests__/cylPanelV2Logic.test.mjs`).
 * [CN] "测试面板 v2"的纯逻辑（docs/Example-Test-Panel.md，Panel v2），与 Android 面板（PR #61，`CYLExamplePanelModel.kt`）对齐：
 *      场景卡片、状态模型、结论措辞、开 / 关对比、检查项白话名称、"全部自动运行"队列、语言选择。每个句子与规则都是 Android 的；
 *      React Native 做不到的事（Android 之外的本地 Web 服务、Cookie 存储、没有 JavaScript 调用的开关）保留自己的原因文字，句式用 Android 的。
 *      不引用任何模块（连 React Native 与 `cylTestPanelLogic.ts` 都不引用），因此 Node 可运行其测试，`tsc --strict` 可单独检查。
 */

/** [EN] The language of the texts. [CN] 文本语言。 */
export type CYLLocale = 'en' | 'cn';

/** [EN] A text of the data file: a plain string or `{en, cn}`. [CN] 数据文件中的文本：纯字符串或 `{en, cn}`。 */
export type CYLText = string | { en?: string; cn?: string } | undefined;

/** [EN] `zh-Hans-CN` is `cn`, everything else `en`. [CN] `zh-Hans-CN` 为 `cn`，其余为 `en`。 */
export function cylDeviceLocale(tag: string | undefined): CYLLocale {
  return /^zh\b/i.test(tag ?? '') ? 'cn' : 'en';
}

/** [EN] The text in the device language; an empty one falls back to the other language. [CN] 设备语言的文本；为空则退回另一种语言。 */
export function cylPickText(text: CYLText, locale: CYLLocale): string {
  if (typeof text === 'string') {
    return text;
  }
  const en = text?.en ?? '';
  const cn = text?.cn ?? '';
  return locale === 'cn' ? (cn.trim() !== '' ? cn : en) : en.trim() !== '' ? en : cn;
}

/** [EN] The five statuses of a card (the same labels as Android). [CN] 卡片的五种状态（标签与 Android 相同）。 */
export type CYLStatus = 'Not run' | 'Passed' | 'Failed' | 'Manual' | 'Not ported';

/** [EN] The title of a status tag: a tick or a cross in front of Passed and Failed. [CN] 状态标签的标题：通过与失败前面带对勾或叉号。 */
export function cylStatusTitle(status: CYLStatus): string {
  return status === 'Passed' ? '✓ Passed' : status === 'Failed' ? '✗ Failed' : status;
}

/** [EN] One check of a card: `page` is a JavaScript expression, `native` reads the app's cookie store (skipped here). [CN] 卡片的一项检查：`page` 是 JavaScript 表达式，`native` 读取 App 的 Cookie 存储（本平台跳过）。 */
export type CYLProbeDef = { id: string; where: 'page' | 'native'; js?: string; host?: string; expect: { op: string; value: unknown } };

/** [EN] The three lists of the data file as the panel's groups (the section titles are in the panel). [CN] 数据文件三个列表对应面板的分组。 */
export type CYLGroup = 'Real page' | 'Local server' | 'DNS pollution';

/**
 * [EN] What a card is on this platform: `auto` runs from a button; `manual` is a checklist; `notPorted` shows its text only; `covered` is
 *      checked by a unit test of another platform (`automated` in the file); `cannotRun` cannot run here yet (a TODO case, or one that
 *      needs something React Native does not have: its `reason` says what). The last three have no Run button.
 * [CN] 卡片在本平台的类别：`auto` 可由按钮运行；`manual` 是检查清单；`notPorted` 只显示文字；`covered` 由其他平台的单元测试覆盖（文件中的 `automated`）；
 *      `cannotRun` 暂时不能运行（TODO 用例，或需要 React Native 没有的东西，原因在 `reason`）。后三类没有运行按钮。
 */
export type CYLKind = 'auto' | 'manual' | 'notPorted' | 'covered' | 'cannotRun';

/** [EN] One card of the panel. [CN] 面板的一张卡片。 */
export type CYLCard = {
  id: string;
  group: CYLGroup;
  kind: CYLKind;
  title: string;
  /** [EN] The first sentence of the situation, the one line the card shows. [CN] situation 的第一句，卡片上显示的那一行。 */
  summary: string;
  situation: string;
  expect: string;
  proves: string;
  url: string;
  /** [EN] The switches that are on when the card runs as declared (`runWith`). [CN] 按声明运行时开启的开关（`runWith`）。 */
  switches: string[];
  /** [EN] The switch the Compare button turns off; null: nothing to compare. [CN] "对比"按钮关闭的开关；null 表示无可对比。 */
  compareSwitch: string | null;
  /** [EN] The `host=ip` text the field starts with: the case's `mapping`, else `<real IP>` when the address has it, else ''. [CN] 输入框的初始 `host=ip` 文本：用例的 `mapping`，地址中有 `<real IP>` 时为 `<real IP>`，否则为空。 */
  mapping: string;
  hasMapping: boolean;
  expectLoadFail: boolean;
  /** [EN] The text the expected failure has on this platform; null: any failure passes. [CN] 期望的失败在本平台的文字；null 表示任何失败都通过。 */
  loadErrorContains: string | null;
  /** [EN] `fallbackToSystemDns` of a DNS case, set for the run only; null: the run sets true. The value from before the run is put back. [CN] DNS 用例的 `fallbackToSystemDns`，仅本次运行有效；null 表示本次运行设为 true。运行后恢复运行前的值。 */
  fallbackToSystemDns: boolean | null;
  needsRealIp: boolean;
  probes: CYLProbeDef[];
  /** [EN] The test that checks a `covered` case, or the reason of a `cannotRun` one. [CN] 覆盖 `covered` 用例的测试，或 `cannotRun` 用例的原因。 */
  reason: string;
};

type RawCase = Record<string, any>;

/** [EN] The placeholder of an IP only the person's own network knows. [CN] 只有使用者自己网络才知道的 IP 的占位符。 */
export const CYL_PLACEHOLDER = '<real IP>';

const localServerReason = 'needs the local web server, which the package has on Android only';

// [EN] The self-check page: the built-in routes do not serve its cases. [CN] 自检页面：内置路由不提供其用例所需的接口。
const selfCheckReason = 'its 23 cases need routes the built-in local server does not have (/beacon, /form, /r302, /setc)';

// [EN] As on Android (`pathUrl`): the port and the token of the running server replace the two marks. [CN] 与 Android（`pathUrl`）一致：运行中服务的端口与令牌替换两个占位符。
const localPathUrl = (path: string): string => 'http://127.0.0.1:{port}' + path + (path.includes('?') ? '&' : '?') + 'token={token}';

/** [EN] `url` with the running server's port and token. [CN] 把运行中服务的端口与令牌填入 `url`。 */
export function cylLocalUrl(url: string, port: number, token: string): string {
  return url.split('{port}').join(String(port)).split('{token}').join(token);
}

/** [EN] The first sentence (what a card shows), capitalised. [CN] 第一句（卡片显示的内容），首字母大写。 */
export function cylFirstSentence(text: string): string {
  const end = /[。！？]|[.!?](\s|$)/.exec(text);
  const sentence = (end === null ? text : text.slice(0, end.index + 1)).trim();
  return sentence.charAt(0).toUpperCase() + sentence.slice(1);
}

/** [EN] Sentences of a text, one per line of a checklist. [CN] 把文字拆成句子，清单每行一句。 */
export function cylSentences(text: string): string[] {
  return text
    .replace(/([。！？])/g, '$1\n')
    .replace(/([.!?])\s+/g, '$1\n')
    .split('\n')
    .map((line) => line.trim())
    .filter((line) => line !== '');
}

/** [EN] The `host=ip` text of a case's `mapping` object, pairs separated by commas. [CN] 用例 `mapping` 对象对应的 `host=ip` 文本，以逗号分隔。 */
export function cylMappingText(mapping: Record<string, string> | undefined): string {
  return Object.entries(mapping ?? {})
    .map(([host, ip]) => host + '=' + ip)
    .join(',');
}

function probesOf(raw: RawCase): CYLProbeDef[] {
  return ((raw.probes ?? []) as RawCase[]).map((probe) => ({
    id: String(probe.id),
    where: probe.where === 'native' ? 'native' : 'page',
    js: probe.js,
    host: probe.host,
    expect: probe.expect,
  }));
}

/**
 * [EN] All cards of the data file, in the order of the Android panel: `scenarios`, `localServerScenarios`, `dnsPollutionCases`.
 * [CN] 数据文件的全部卡片，顺序与 Android 面板相同：`scenarios`、`localServerScenarios`、`dnsPollutionCases`。
 */
export function cylBuildCards(
  data: { scenarios?: RawCase[]; dnsPollutionCases?: RawCase[]; localServerScenarios?: RawCase[] },
  locale: CYLLocale,
  // [EN] The platform has `CYLLocalServer`. [CN] 本平台有 `CYLLocalServer`。
  localServer: boolean = true,
): CYLCard[] {
  const groups: [CYLGroup, RawCase[]][] = [
    ['Real page', data.scenarios ?? []],
    ['Local server', data.localServerScenarios ?? []],
    ['DNS pollution', data.dnsPollutionCases ?? []],
  ];
  const cards: CYLCard[] = [];
  for (const [group, list] of groups) {
    for (const raw of list) {
      const url = String(raw.url ?? (raw.path !== undefined ? localPathUrl(String(raw.path)) : ''));
      // [EN] `scenarios` list the switches in `runWith`; the other two lists in `switches` (the `true` ones). [CN] `scenarios` 的开关在 `runWith`；另两个列表在 `switches`（值为 true 的）。
      const switches: string[] = Array.isArray(raw.runWith)
        ? raw.runWith
        : Object.entries((raw.switches ?? {}) as Record<string, boolean>)
            .filter(([, on]) => on)
            .map(([id]) => id);
      const mappingObject = (raw.mapping ?? {}) as Record<string, string>;
      const hasMapping = Object.keys(mappingObject).length > 0;
      const situation = cylPickText(raw.situation, locale) || cylPickText(raw.why, locale);
      const compareSwitch =
        typeof raw.compareSwitch === 'string' && switches.includes(raw.compareSwitch)
          ? raw.compareSwitch
          : switches.includes('hostMapping') && hasMapping
            ? 'hostMapping'
            : switches.includes('ajaxHook')
              ? 'ajaxHook'
              : null;
      const todo = raw.status === 'todo' ? String(raw.verified ?? 'TODO') : null;
      const automatedBy = typeof raw.automated === 'string' && raw.automated !== '' ? raw.automated : null;
      const manual = raw.manual === true;
      const notPorted = raw.notPorted === true;
      const needsRealIp = url.includes(CYL_PLACEHOLDER) || Object.values(mappingObject).some((ip) => ip.includes(CYL_PLACEHOLDER));
      let kind: CYLKind = 'auto';
      let reason = '';
      if (url === 'web/checks.html') {
        kind = 'cannotRun';
        reason = selfCheckReason;
      } else if (notPorted) {
        kind = 'notPorted';
      } else if (manual) {
        kind = 'manual';
      } else if (automatedBy !== null) {
        kind = 'covered';
        reason = 'Checked by the JVM test ' + automatedBy + ', not on the phone: nothing to run here.';
      } else if (todo !== null) {
        kind = 'cannotRun';
        reason = todo;
      } else if ((!url.includes('://') || url.includes('{port}')) && !localServer) {
        kind = 'cannotRun';
        reason = localServerReason;
      }
      cards.push({
        id: String(raw.id),
        group,
        kind,
        title: cylPickText(raw.title, locale),
        summary: cylFirstSentence(situation),
        situation,
        expect: cylPickText(raw.expect, locale),
        proves: cylPickText(raw.proves, locale),
        url,
        switches,
        compareSwitch,
        mapping: hasMapping ? cylMappingText(mappingObject) : url.includes(CYL_PLACEHOLDER) ? CYL_PLACEHOLDER : '',
        hasMapping: hasMapping || url.includes(CYL_PLACEHOLDER),
        expectLoadFail: raw.expectLoadFail === true,
        // [EN] The texts are Android WebView's. [CN] 这些文字来自 Android WebView。
        loadErrorContains: localServer && typeof raw.loadErrorContains === 'string' ? raw.loadErrorContains : null,
        fallbackToSystemDns: typeof raw.fallbackToSystemDns === 'boolean' ? raw.fallbackToSystemDns : null,
        needsRealIp,
        probes: probesOf(raw),
        reason,
      });
    }
  }
  return cards;
}

/** [EN] The status a card starts with. [CN] 卡片的初始状态。 */
export function cylStatus0(card: CYLCard): CYLStatus {
  return card.kind === 'notPorted' ? 'Not ported' : card.kind === 'manual' ? 'Manual' : 'Not run';
}

/** [EN] A Run button can run it on its own. [CN] 可由运行按钮自行运行。 */
export function cylAutomated(card: CYLCard): boolean {
  return card.kind === 'auto';
}

/** [EN] The two lists of a manual card's checklist: Do, then You should see, one line per sentence. [CN] 手动卡片检查清单的两部分：Do 与 You should see，每句一行。 */
export function cylChecklist(card: CYLCard): { title: 'Do' | 'You should see'; lines: string[] }[] {
  return [
    { title: 'Do', lines: cylSentences(card.situation) },
    { title: 'You should see', lines: cylSentences(card.expect) },
  ];
}

// region checks / 检查项

const WORDS: Record<string, string> = { csrf: 'CSRF', https: 'HTTPS', http: 'HTTP', url: 'URL', dns: 'DNS', xhr: 'XHR', sso: 'SSO', id: 'ID', ip: 'IP', js: 'JS', sid: 'sid' };

/** [EN] `csrfToken` becomes "CSRF token", `httpOnlyHidden` "HTTP only hidden". [CN] 把 `csrfToken` 变成 "CSRF token"。 */
export function cylProbeLabel(id: string): string {
  const words = id
    .replace(/([a-z0-9])([A-Z])/g, '$1 $2')
    .split(' ')
    .filter((word) => word !== '')
    .map((word) => WORDS[word.toLowerCase()] ?? word.charAt(0).toLowerCase() + word.slice(1));
  const text = words.join(' ');
  return text.charAt(0).toUpperCase() + text.slice(1);
}

function asText(value: unknown): string {
  if (value === null || value === undefined) {
    return 'null';
  }
  if (typeof value === 'number' && Number.isFinite(value) && Math.floor(value) === value) {
    return String(Math.trunc(value));
  }
  return typeof value === 'string' ? value : JSON.stringify(value);
}

/** [EN] Whether a check passes: equals, contains, greaterThan, containsAll (every expected entry is one of the actual array's entries, or of the actual text split at commas); an unknown operator never matches. [CN] 一项检查是否通过：equals、contains、greaterThan、containsAll；未知运算符从不匹配。 */
export function cylMatches(expect: { op: string; value: unknown }, actual: unknown): boolean {
  switch (expect.op) {
    case 'equals':
      return asText(actual) === asText(expect.value);
    case 'contains':
      return asText(actual).includes(asText(expect.value));
    case 'greaterThan': {
      const have = Number(asText(actual));
      const want = Number(asText(expect.value));
      return !Number.isNaN(have) && !Number.isNaN(want) && asText(actual).trim() !== '' && have > want;
    }
    case 'containsAll': {
      const have = Array.isArray(actual) ? actual.map(asText) : asText(actual).split(',').map((entry) => entry.trim());
      return Array.isArray(expect.value) && expect.value.map(asText).every((entry) => have.includes(entry));
    }
    default:
      return false;
  }
}

/** [EN] The value found, shortened to one line. [CN] 找到的值，缩短为一行。 */
export function cylShorten(found: unknown): string {
  const text = found === undefined ? 'null' : asText(found);
  return text.length > 60 ? text.slice(0, 57) + '...' : text;
}

// endregion

// region runs / 运行

/** [EN] One line of a result: a check, its plain-words label, whether it holds and the value found; `skipped` ones are not counted. [CN] 结果中的一行：检查项、白话名称、是否成立、找到的值；`skipped` 的不计数。 */
export type CYLRow = { id: string; label: string; ok: boolean; value: string; skipped?: boolean };

/** [EN] The outcome of one run: one row per check, the first row is the load itself. [CN] 一次运行的结果：每项检查一行，第一行是加载本身。 */
export type CYLRun = {
  rows: CYLRow[];
  /** [EN] The page neither finished nor failed in `CYL_LIMIT_SECONDS` s: its own result, never a pass (Android: `timedOut`). [CN] 页面在 `CYL_LIMIT_SECONDS` 秒内既没有结束也没有失败：单独的结果，绝不算通过（Android：`timedOut`）。 */
  timedOut?: boolean;
  /** [EN] A card that expects a failure got one with another text. [CN] 期望失败的卡片得到了另一种文字的失败。 */
  otherError?: boolean;
};

/** [EN] Seconds a run may take before it counts as timed out. [CN] 一次运行超过多少秒算超时。 */
export const CYL_LIMIT_SECONDS = 30;

function counted(run: CYLRun): CYLRow[] {
  return run.rows.filter((row) => row.skipped !== true);
}

/** [EN] `3/4`: the checks that hold over the checks that ran. [CN] `3/4`：成立的检查数 / 已运行的检查数。 */
export function cylScore(run: CYLRun): string {
  const rows = counted(run);
  return rows.filter((row) => row.ok).length + '/' + rows.length;
}

/** [EN] Every check that ran holds. [CN] 已运行的检查全部成立。 */
export function cylPassed(run: CYLRun): boolean {
  return counted(run).every((row) => row.ok);
}

/** [EN] One check as a row after it ran (`found` is `undefined` when the value could not be read). [CN] 一项检查运行后的一行。 */
export function cylRow(probe: CYLProbeDef, found: unknown): CYLRow {
  return { id: probe.id, label: cylProbeLabel(probe.id), ok: cylMatches(probe.expect, found), value: cylShorten(found) };
}

// [EN] A check asked right after the load can be early: a failed one is asked again, 8 s of waiting in all.
// [CN] 刚加载完就执行的检查可能过早：失败的检查再次执行，共等待 8 秒。
export const cylProbeRetry = { times: 16, everyMs: 500 };

export async function cylAskAgain(probes: CYLProbeDef[], ask: (probe: CYLProbeDef) => Promise<CYLRow>,
  sleep: (ms: number) => Promise<void>, inTime: () => boolean = () => true): Promise<CYLRow[]> {
  const rows: CYLRow[] = [];
  for (const probe of probes) {
    rows.push(await ask(probe));
  }
  // [EN] The first round always asks every check; later ones stop when the run's time is nearly over, so a late page ends with
  //      what its checks found. [CN] 第一轮总是执行全部检查；之后的重问在运行时间即将用完时停止，较晚加载的页面以检查结果结束。
  for (let again = 0; again < cylProbeRetry.times && inTime() && rows.some((row) => !row.ok && !row.skipped); again++) {
    await sleep(cylProbeRetry.everyMs);
    for (const [i, probe] of probes.entries()) {
      const row = rows[i];
      if (row !== undefined && !row.ok && !row.skipped && inTime()) {
        rows[i] = await ask(probe);
      }
    }
  }
  return rows;
}

/** [EN] The row of a check this platform cannot run (the cookie store). [CN] 本平台无法运行的检查（Cookie 存储）所在的行。 */
export function cylSkippedRow(probe: CYLProbeDef): CYLRow {
  return { id: probe.id, label: cylProbeLabel(probe.id), ok: false, value: 'skipped: React Native cannot read the cookie store', skipped: true };
}

/**
 * [EN] Builds the rows of a run. `loaded` false means the page did not load (`loadError` says why); the checks cannot run then and count as
 *      failed. With `expectLoadFail` the scenario passes only when the page did NOT load, and its checks are not run.
 * [CN] 生成一次运行的各行。`loaded` 为 false 表示页面未加载（原因见 `loadError`）；此时检查无法运行，计为失败。
 *      有 `expectLoadFail` 时，只有页面"没有加载"才算通过，且不运行其检查。
 *      `timedOut`: neither loaded nor refused in `CYL_LIMIT_SECONDS` s, its own result and never a pass, not even with `expectLoadFail` ("timed out" is not "refused").
 *      `timedOut`：在 `CYL_LIMIT_SECONDS` 秒内既没有加载也没有被拒绝，是单独的结果，绝不算通过，即使有 `expectLoadFail`（"超时"不等于"被拒绝"）。
 */
export function cylRun(expectLoadFail: boolean, loaded: boolean, loadError: string | null, probes: CYLRow[], timedOut = false, loadErrorContains: string | null = null): CYLRun {
  if (timedOut) {
    const row: CYLRow = { id: 'load', label: 'Page ended within ' + CYL_LIMIT_SECONDS + ' s', ok: false, value: 'timed out: neither loaded nor refused' };
    const rest = expectLoadFail ? [] : probes.map((probe): CYLRow => ({ id: probe.id, label: probe.label, ok: false, value: 'page did not load' }));
    return { rows: [row, ...rest], timedOut: true };
  }
  const first: CYLRow = expectLoadFail
    ? { id: 'load', label: 'Page did not load: expected', ok: !loaded && (loadErrorContains === null || (loadError ?? '').includes(loadErrorContains)), value: loaded ? 'it loaded' : (loadError ?? 'did not load') }
    : { id: 'load', label: 'Page loads', ok: loaded, value: loaded ? 'loaded' : (loadError ?? 'did not load') };
  const rest = expectLoadFail ? [] : probes.map((row): CYLRow => (loaded ? row : { id: row.id, label: row.label, ok: false, value: 'page did not load' }));
  return { rows: [first, ...rest], otherError: expectLoadFail && !loaded && !first.ok };
}

/** [EN] A run that could not finish (the load failed, or `timedOut`: 30 s passed). [CN] 未能完成的运行（加载失败，或 `timedOut`：超过 30 秒）。 */
export function cylFailedRun(card: CYLCard, why: string, timedOut = false): CYLRun {
  return cylRun(card.expectLoadFail, false, why, card.probes.map((probe) => ({ id: probe.id, label: cylProbeLabel(probe.id), ok: false, value: '' })), timedOut, card.loadErrorContains);
}

/** [EN] Result shown to the person: a summary line, whether it is good news (null: neutral) and one column per run. [CN] 展示给使用者的结果：一行总结、是否是好消息（null 为中性）、每次运行一列。 */
export type CYLOutcome = { summary: string; good: boolean | null; columns: [string, CYLRun][] };

function names(rows: CYLRow[]): string {
  return (
    rows
      .slice(0, 4)
      .map((row) => row.label.toLowerCase())
      .join(', ') + (rows.length > 4 ? ', ...' : '')
  );
}

/** [EN] The summary of a single run. [CN] 单次运行的总结。 */
export function cylSingle(run: CYLRun, expectLoadFail: boolean): CYLOutcome {
  const passed = cylPassed(run);
  let summary: string;
  if (run.timedOut) {
    summary = 'Timed out after ' + CYL_LIMIT_SECONDS + ' s: the page neither loaded nor was refused, so this is not a pass';
  } else if (expectLoadFail && passed) {
    summary = 'Page did not load: expected';
  } else if (expectLoadFail) {
    summary = run.otherError ? 'Page did not load, but not with the error this scenario expects' : 'Page loaded, but this scenario expects it not to load';
  } else if (passed) {
    summary = cylScore(run) + ' checks passed';
  } else {
    summary = cylScore(run) + ' checks passed, failed: ' + names(counted(run).filter((row) => !row.ok));
  }
  return { summary, good: passed, columns: [['Result', run]] };
}

/** [EN] ON versus OFF: which checks changed, and whether the switch matters here. [CN] 开启与关闭的对比：哪些检查变了，这个开关在这里是否重要。 */
export function cylCompare(on: CYLRun, off: CYLRun): CYLOutcome {
  const offRows = counted(off);
  const changed = counted(on).filter((row) => offRows.find((other) => other.id === row.id)?.ok !== row.ok);
  const summary =
    changed.length === 0
      ? 'Same result (ON ' + cylScore(on) + ', OFF ' + cylScore(off) + '): this switch does not matter here'
      : 'ON ' + cylScore(on) + ', OFF ' + cylScore(off) + ': the switch matters (changed: ' + names(changed) + ')';
  return { summary, good: cylPassed(on), columns: [['ON', on], ['OFF', off]] };
}

/** [EN] The status after a run: Passed when the declared (ON) run passed. [CN] 运行后的状态：按声明（开启）运行通过则为 Passed。 */
export function cylStatusOf(declared: CYLRun): CYLStatus {
  return cylPassed(declared) ? 'Passed' : 'Failed';
}

/** [EN] The text of the summary strip. [CN] 汇总条文字。 */
export function cylSummaryLine(statuses: CYLStatus[]): string {
  const count = (status: CYLStatus) => statuses.filter((candidate) => candidate === status).length;
  return 'Passed ' + count('Passed') + '   Failed ' + count('Failed') + '   Not run ' + count('Not run');
}

/** [EN] What "Run all automated" runs, in order: automated, and no real IP needed. [CN] "全部自动运行"按顺序运行的场景：可自动运行且不需要真实 IP。 */
export function cylRunAll(cards: CYLCard[]): CYLCard[] {
  return cards.filter((card) => cylAutomated(card) && !card.needsRealIp);
}

/** [EN] How long one run may take: 30 seconds, so a page that never ends cannot block the panel or the Run all queue. [CN] 一次运行最长时间：30 秒，永不结束的页面不会卡住面板或"全部自动运行"队列。 */
export const CYL_RUN_LIMIT_MS = 30000;

/** [EN] The wait after the load event for scripts that build the page late: 1 s, 300 ms when nothing is checked. [CN] load 事件之后给晚构建页面的脚本的等待：1 秒，没有检查项时 300 毫秒。 */
export function cylSettleMs(card: CYLCard): number {
  return card.probes.length === 0 ? 300 : 1000;
}

// endregion

// region the field / 输入框

/** [EN] `text` without blanks around it and without one pair of brackets. [CN] 去掉首尾空白与一对方括号后的 `text`。 */
export function cylBareIp(text: string): string {
  const bare = text.trim();
  // [EN] Only an IPv6 address is written in brackets. [CN] 只有 IPv6 地址用方括号书写。
  return bare.startsWith('[') && bare.endsWith(']') && bare.includes(':') ? bare.substring(1, bare.length - 1) : bare;
}

// [EN] No leading zero: `010` reads as 8. [CN] 不允许前导零：`010` 会被读成 8。
function cylIsIpv4(text: string): boolean {
  const parts = text.split('.');
  return parts.length === 4 && parts.every((part: string): boolean => /^(0|[1-9]\d{0,2})$/.test(part) && Number(part) <= 255);
}

/** [EN] True for an IPv4 or IPv6 address written out, as on Android; no name is looked up. [CN] 文本是写出的 IPv4 或 IPv6 地址时为 true（与 Android 一致）；不做域名解析。 */
export function cylIsIpLiteral(text: string): boolean {
  if (!text.includes(':')) {
    return cylIsIpv4(text);
  }
  let address = text;
  const last = text.substring(text.lastIndexOf(':') + 1);
  // [EN] An IPv4 tail stands for two groups. [CN] IPv4 结尾相当于两组。
  if (last.includes('.')) {
    if (!cylIsIpv4(last)) {
      return false;
    }
    address = text.substring(0, text.length - last.length) + '0:0';
  }
  const halves = address.split('::');
  if (halves.length > 2) {
    return false;
  }
  let count = 0;
  for (const half of halves) {
    for (const group of half === '' ? [] : half.split(':')) {
      if (!/^[0-9a-fA-F]{1,4}$/.test(group)) {
        return false;
      }
      count++;
    }
  }
  return halves.length === 2 ? count < 8 : count === 8;
}

/** [EN] A url that needs the person's IP does not run without one: a failed load would pass a case that expects it. [CN] 需要使用者填写 IP 的 url，没有 IP 时不运行：否则期望加载失败的用例会误判通过。 */
export function cylRefusesUrlIp(url: string, text: string): boolean {
  return url.includes(CYL_PLACEHOLDER) && !cylIsIpLiteral(cylBareIp(text));
}

/** [EN] `url` with the typed IP; IPv6 goes in one pair of brackets. [CN] 把输入的 IP 填入 `url`；IPv6 加一对方括号。 */
export function cylUrlWithIp(url: string, text: string): string {
  const ip = cylBareIp(text);
  return url.split(CYL_PLACEHOLDER).join(ip.includes(':') ? '[' + ip + ']' : ip);
}

/**
 * [EN] Why a card with a mapping of its own does not run with what is typed, or null: it needs a `host=ip` entry with a written address
 * for each of its hosts, else the normal DNS would answer and the card could pass (Android: `cylMappingRefusal`).
 * [CN] 自带映射的卡片用当前输入不能运行的原因，可运行时为 null：它的每个主机都需要一条写明地址的 `host=ip`，否则由普通 DNS 应答，卡片
 * 可能误判通过（Android：`cylMappingRefusal`）。
 */
function cylMappingRefusal(card: CYLCard, fieldText: string, off: string | null): string | null {
  const own = card.mapping ?? '';
  if (!own.includes('=') || !card.switches?.includes('hostMapping') || off === 'hostMapping') {
    return null;
  }
  const pairs = 'type host=ip pairs, separated by commas';
  const typed = fieldText.split(',').map((entry) => entry.trim()).filter((entry) => entry !== '').map((entry) => entry.split('=').map((part) => part.trim()));
  if (typed.length === 0 || typed.some((parts) => parts.length !== 2 || !parts[0] || !parts[1])) {
    return pairs;
  }
  const hosts = typed.map((parts) => parts[0]!.toLowerCase());
  const missing = own.split(',').map((pair) => pair.split('=')[0]!.trim()).filter((host) => !hosts.includes(host.toLowerCase()));
  if (missing.length > 0) {
    return 'the mapping has no entry for ' + missing.join(', ');
  }
  return typed.every((parts) => cylIsIpLiteral(cylBareIp(parts[1]!))) ? null : pairs;
}

/** [EN] Why a run is refused, or null: `<real IP>` is still in the field, or the card's mapping is not typed. `off`: the switch Compare turns off. [CN] 运行被拒绝的原因，可运行时为 null：输入框中仍有 `<real IP>`，或没有输入卡片所需的映射。`off`：Compare 关闭的开关。 */
export function cylBlocker(card: CYLCard, fieldText: string, off: string | null = null): string | null {
  if ((fieldText.includes(CYL_PLACEHOLDER) && card.hasMapping) || cylRefusesUrlIp(card.url, fieldText)) {
    return 'Type the real IP in the field first (replace ' + CYL_PLACEHOLDER + ')';
  }
  return cylMappingRefusal(card, fieldText, off);
}

/** [EN] The address to load: `<real IP>` of the address becomes the field's text. [CN] 要加载的地址：地址中的 `<real IP>` 换成输入框中的文本。 */
export function cylResolveUrl(url: string, fieldText: string): string {
  return url.includes(CYL_PLACEHOLDER) ? cylUrlWithIp(url, fieldText) : url;
}

/** [EN] The label above the field. [CN] 输入框上方的标签。 */
export function cylFieldLabel(card: CYLCard): string {
  return card.mapping.includes('=') ? 'Host mapping (host=ip)' : 'IP for the URL';
}

// endregion

// region switches / 开关

/** [EN] Whether a switch can be served here, with the reason when not. [CN] 开关在本平台能否使用，不能时给出原因。 */
export type CYLSwitchState = { enabled: boolean; reason: string };

/**
 * [EN] Why Compare cannot start: its key switch cannot be served here (`Title: reason`, the shape of Android's refusal), else `null`. A
 *      declared switch that cannot be served is only listed ("Not available on React Native: ..."); the run goes on without it.
 * [CN] 对比为何不能开始：关键开关在本平台不可用（`标题: 原因`，与 Android 的拒绝信息同形），否则为 `null`。其他声明了但不可用的开关只列出
 *      （"Not available on React Native: ..."），运行照常进行。
 */
export function cylCompareBlocker(card: CYLCard, titles: Record<string, string>, states: Record<string, CYLSwitchState | undefined>): string | null {
  const key = card.compareSwitch;
  if (key === null || states[key]?.enabled === true) {
    return null;
  }
  return (titles[key] ?? key) + ': ' + (states[key]?.reason ?? 'not available');
}

/** [EN] The switches a card uses (`runWith` and the compare switch) that cannot be served here. [CN] 卡片用到的（`runWith` 与对比开关）本平台无法提供的开关。 */
export function cylUnavailableSwitches(card: CYLCard, states: Record<string, CYLSwitchState | undefined>): string[] {
  const used = [...new Set([...card.switches, ...(card.compareSwitch === null ? [] : [card.compareSwitch])])];
  return used.filter((id) => states[id]?.enabled !== true);
}

// endregion
