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

/** [EN] The value of the load row of a run that timed out: neither loaded nor refused, never a pass (Android: `timedOut`). [CN] 超时运行的“加载”行的值：既没有加载也没有被拒绝，绝不算通过（Android：`timedOut`）。 */
export const CYL_TIMED_OUT_VALUE: string = 'timed out: neither loaded nor refused';

/** [EN] How long the checks wait after the page ended, for the page's own scripts (fetch, XHR) to answer; Android waits 1 s too. [CN] 页面结束后检查项等待的时间，让页面自己的脚本（fetch、XHR）返回；Android 同样等待 1 秒。 */
export const CYL_PROBE_SETTLE_MS: number = 1000;

/** [EN] How long a card whose pass is a failed load waits after the page ended for the failure to be reported. [CN] 以加载失败为通过的卡片，在页面结束后等待失败被报告的时间。 */
export const CYL_LOAD_FAIL_GRACE_MS: number = 3000;

/** [EN] A card without checks waits only this long after the page ended (Android: 300 ms). [CN] 没有检查项的卡片在页面结束后只等这么久（Android：300 毫秒）。 */
export const CYL_NO_PROBE_SETTLE_MS: number = 300;

/** [EN] The blank page every run loads first, so a late event of the previous page cannot end the next run. [CN] 每次运行先加载的空白页，使上一页迟到的事件无法结束下一次运行。 */
export const CYL_BLANK_URL: string = 'about:blank';

/** [EN] The text the person replaces by the IP of their own network. [CN] 使用者要换成自己网络 IP 的占位文字。 */
export const CYL_PLACEHOLDER: string = '<real IP>';

/** [EN] The address the cases of `localServerScenarios` with a `path` are loaded from; `{port}` is the running port. [CN] 带 `path` 的 `localServerScenarios` 用例加载的地址前缀；`{port}` 为运行中的端口。 */
export const CYL_LOCAL_ORIGIN: string = 'http://127.0.0.1:{port}';


/** [EN] The reason of a card that needs the local web server, while the example has not started one. [CN] 示例尚未启动本地 Web 服务器时，需要它的卡片的原因。 */
export const CYL_NEEDS_LOCAL_SERVER: string = 'needs the local web server, TODO for this platform';
/** [EN] The first API level with a proxy override for ArkWeb, which the host mapping needs. [CN] 首个支持 ArkWeb 代理覆盖的 API 版本，主机映射需要它。 */
const CYL_PROXY_OVERRIDE_API: number = 15;

/** [EN] The state of the Compare button: shown only when the case has a compare switch. [CN] Compare 按钮的状态：仅当用例有对比开关时显示。 */
export class CYLCompareState {
  enabled: boolean = false;
  text: string = '';
}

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
  /** [EN] The `compareSwitch` of the data file ('' when it has none). [CN] 数据文件的 `compareSwitch`（没有则为空）。 */
  compareSwitchId: string = '';
  /** [EN] Not empty: the case cannot run yet (the file's `verified` text, else `TODO`). [CN] 非空：用例尚不能运行（文件的 `verified` 文字，否则为 `TODO`）。 */
  todo: string = '';
  /** [EN] Not empty: a test of another kind covers the case (the file's `automated`). [CN] 非空：由另一种测试覆盖（文件的 `automated`）。 */
  automatedBy: string = '';
  /** [EN] The ids of the switches the case runs with (on). [CN] 用例运行时开启的开关 id。 */
  switches: string[] = [];
  /** [EN] The text for the host mapping field, `host=ip` per entry joined by a comma. [CN] 主机映射输入框的预填文字。 */
  mapping: string = '';
  mappingHint: string = '';
  /** [EN] `CYLWebHostMapping.fallbackToSystemDns` during the run. [CN] 运行期间的 `CYLWebHostMapping.fallbackToSystemDns`。 */
  fallbackToSystemDns: boolean = true;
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

/** [EN] True when the text still has the `<real IP>` placeholder. [CN] 文字中仍有 `<real IP>` 占位符。 */
export function cylHasPlaceholder(text: string): boolean {
  return text.includes(CYL_PLACEHOLDER);
}

/**
 * [EN] Builds the cards from the data file. `unserved` maps the id of every switch this platform cannot serve to the
 *      reason. A case that needs such a switch ON (and is not manual) is "Not available here" with that reason; a page
 *      of Example-Shared (no scheme), a `{port}` address, `needs` and `localServerScenarios` need the local server.
 *      With `localServerLive` true (the example starts its own server) the `localServerScenarios` cases run, except those
 *      that need an unserved switch ON (the host mapping).
 * [CN] 由数据文件创建卡片。`unserved` 把本平台无法提供的每个开关 id 映射到原因。需要这类开关开启的用例（非手动）显示
 *      “Not available here”及其原因；Example-Shared 页面（无协议）、含 `{port}` 的地址、`needs` 与 `localServerScenarios` 需要本地服务器。
 *      `localServerLive` 为 true（示例启动自己的服务器）时，`localServerScenarios` 用例可运行，但需要无法提供的开关为 ON 的用例（主机映射）除外。
 */
export function cylParseCases(root: Record<string, Object>, locale: string, unserved: Map<string, string>,
  localServerLive: boolean = false, apiVersion: number = CYL_PROXY_OVERRIDE_API): CYLCase[] {
  const cases: CYLCase[] = [];
  const add = (item: Record<string, Object>, group: string): void => {
    const c = new CYLCase();
    c.id = item['id'] as string;
    c.group = group;
    c.title = cylPickText(item['title'], locale);
    const path = (item['path'] as string | undefined) ?? '';
    // [EN] As Android: a path is an address on the local server with `token={token}`; `{port}` and `{token}` are filled when the card runs. [CN] 与 Android 相同：path 是本地服务器上带 `token={token}` 的地址；`{port}` 与 `{token}` 在卡片运行时填入。
    c.url = (item['url'] as string | undefined) ??
      (path.length > 0 ? CYL_LOCAL_ORIGIN + path + (path.includes('?') ? '&' : '?') + 'token={token}' : '');
    c.expectLoadFail = item['expectLoadFail'] === true;
    c.compareSwitchId = (item['compareSwitch'] as string | undefined) ?? '';
    c.automatedBy = (item['automated'] as string | undefined) ?? '';
    c.probes = cylProbesOf(item['probes'] as Object | undefined);
    c.mapping = cylMappingText(item['mapping'] as Object | undefined);
    c.mappingHint = cylPickText(item['mappingHint'] as Object | undefined, locale);
    c.fallbackToSystemDns = item['fallbackToSystemDns'] !== false;
    c.manual = item['manual'] === true;
    c.notPorted = item['notPorted'] === true;
    const switches = item['switches'] as Record<string, boolean> | undefined;
    if (switches !== undefined) {
      c.switches = Object.keys(switches).filter((key: string): boolean => switches[key] === true);
    } else {
      c.switches = (item['runWith'] as string[] | undefined) ?? [];
    }
    // [EN] As Android: the situation (a scenario's `why` when it has none), its first sentence on the card, then expect and proves. [CN] 与 Android 相同：situation（场景没有时用 `why`）、卡片上的第一句，以及 expect 与 proves。
    const situation = cylPickText(item['situation'] as Object | undefined, locale);
    c.situation = situation.length > 0 ? situation : cylPickText(item['why'] as Object | undefined, locale);
    c.expect = cylPickText(item['expect'] as Object | undefined, locale);
    c.proves = cylPickText(item['proves'] as Object | undefined, locale);
    c.summary = cylFirstSentence(c.situation);
    // [EN] A scenario still runs without its switches (its checks read the page as the library is); a DNS case without its
    //      switch proves nothing. [CN] 场景缺少开关仍可运行（检查项读取库现状下的页面）；DNS 用例缺少开关则没有意义。
    const needsSwitches = group === 'dns' || (group === 'localServer' && c.mapping.length > 0);
    const blocked = needsSwitches ? c.switches.filter((id: string): boolean => unserved.has(id)) : [];
    if (item['status'] === 'todo') {
      c.todo = ((item['verified'] as string | undefined) ?? 'TODO');
    } else if (apiVersion < CYL_PROXY_OVERRIDE_API && c.switches.includes('hostMapping') && !c.notPorted && (group === 'dns' || !c.manual)) {
      // [EN] A DNS card is about the mapping, also when it is done by hand or covered elsewhere. [CN] DNS 卡片考察的就是映射，手动或由别处覆盖时也一样。
      c.available = false;
      c.reason = 'the host mapping needs API 15 (ProxyController.applyProxyOverride); this device has API ' + apiVersion.toString();
    } else if (c.automatedBy.length > 0) {
      c.available = true;
    } else if (localServerLive && blocked.length > 0 && !c.manual && !c.notPorted) {
      c.available = false;
      c.reason = blocked.map((id: string): string => id + ': ' + unserved.get(id)).join('; ');
    } else if (localServerLive && (group === 'localServer' || (c.url.includes('{port}') && c.mapping.length > 0))) {
      c.available = true;
    } else if (group === 'localServer' || item['needs'] !== undefined ||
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
    }
    cases.push(c);
  };
  ((root['scenarios'] as Record<string, Object>[] | undefined) ?? []).forEach(
    (item: Record<string, Object>): void => add(item, 'scenario'));
  ((root['localServerScenarios'] as Record<string, Object>[] | undefined) ?? []).forEach(
    (item: Record<string, Object>): void => add(item, 'localServer'));
  ((root['dnsPollutionCases'] as Record<string, Object>[] | undefined) ?? []).forEach(
    (item: Record<string, Object>): void => add(item, 'dns'));
  return cases;
}

/** [EN] The first sentence, the one line a card shows (as Android: ends at 。！？ or at .!? followed by a space or the end; first letter upper case). [CN] 第一句，卡片上显示的那一行（与 Android 相同：到 。！？ 或后随空白或结尾的 .!? 为止；首字母大写）。 */
export function cylFirstSentence(text: string): string {
  const end = /[。！？]|[.!?](\s|$)/.exec(text);
  const sentence = (end === null ? text.trim() : text.substring(0, end.index + 1).trim());
  return sentence.length > 0 ? sentence.charAt(0).toUpperCase() + sentence.substring(1) : sentence;
}

/** [EN] The sentences of a text, one per checklist line. [CN] 把文字拆成句子，清单每行一句。 */
export function cylSentences(text: string): string[] {
  const result: string[] = [];
  let start = 0;
  for (let i = 0; i < text.length; i++) {
    const ch = text.charAt(i);
    const cjk = ch === '。' || ch === '！' || ch === '？';
    const latin = (ch === '.' || ch === '!' || ch === '?') && (i + 1 >= text.length || /\s/.test(text.charAt(i + 1)));
    if (cjk || latin) {
      result.push(text.substring(start, i + 1).trim());
      start = i + 1;
    }
  }
  result.push(text.substring(start).trim());
  return result.filter((part: string): boolean => part.length > 0);
}

/**
 * [EN] A checklist is a manual case (not ported ones show their text only). Every other card that can run is run by
 *      the panel (a card without checks has the load itself as its check), as on Android.
 * [CN] 清单是手动用例（未移植的只显示文字）。其他可运行的卡片由面板运行（没有检查项的卡片以加载本身为检查），与 Android 相同。
 */
export function cylIsChecklist(c: CYLCase): boolean {
  return !c.notPorted && c.available && c.manual;
}

/** [EN] True for a card "Run all automated" may run: not manual, not ported, no TODO, not covered by another test, available here. [CN] “Run all automated”可运行的卡片：非手动、已移植、无 TODO、不由其他测试覆盖、在本平台可用。 */
export function cylIsAutomated(c: CYLCase): boolean {
  return c.available && !c.manual && !c.notPorted && c.todo.length === 0 && c.automatedBy.length === 0;
}

/** [EN] The real IP of the person's network is needed (`<real IP>` in the mapping or the url). [CN] 需要使用者自己网络的真实 IP（映射或 url 中有 `<real IP>`）。 */
export function cylNeedsRealIp(c: CYLCase): boolean {
  return cylHasPlaceholder(c.url) || cylHasPlaceholder(c.mapping);
}

/** [EN] What "Run all automated" runs, in order: automated, and no real IP needed. [CN] “Run all automated”按顺序运行的卡片：可自动运行且不需要真实 IP。 */
export function cylRunAllQueue(cases: CYLCase[]): CYLCase[] {
  return cases.filter((c: CYLCase): boolean => cylIsAutomated(c) && !cylNeedsRealIp(c));
}

/** [EN] The card has a field: a host mapping, or the IP of the url. [CN] 卡片有输入框：主机映射，或 url 中的 IP。 */
export function cylHasField(c: CYLCase): boolean {
  return c.mapping.length > 0 || cylHasPlaceholder(c.url);
}

/** [EN] The text the field starts with: the mapping of the file, else `<real IP>`. [CN] 输入框的初始文字：文件中的映射，否则为 `<real IP>`。 */
export function cylDefaultFieldText(c: CYLCase): string {
  return c.mapping.length > 0 ? c.mapping : (cylHasPlaceholder(c.url) ? CYL_PLACEHOLDER : '');
}

/** [EN] The label above the field. [CN] 输入框上方的说明。 */
export function cylFieldLabel(c: CYLCase): string {
  return c.mapping.length > 0 ? 'Host mapping (host=ip)' : 'IP for the URL';
}

/** [EN] `text` without blanks around it and without one pair of brackets. [CN] 去掉首尾空白与一对方括号后的 `text`。 */
export function cylBareIp(text: string): string {
  const bare = text.trim();
  // [EN] Only an IPv6 address is written in brackets. [CN] 只有 IPv6 地址用方括号书写。
  return bare.startsWith('[') && bare.endsWith(']') && bare.includes(':') ? bare.substring(1, bare.length - 1) : bare;
}

// [EN] No leading zero: `010` reads as 8. [CN] 不允许前导零：`010` 会被读成 8。
function cylIsIpv4(text: string): boolean {
  const parts = text.split('.');
  return parts.length === 4 && parts.every((part: string): boolean => /^(0|[1-9][0-9]{0,2})$/.test(part) && Number(part) <= 255);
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
function cylMappingRefusal(c: CYLCase, fieldText: string): string {
  if (c.mapping.length === 0 || !c.switches.includes('hostMapping')) {
    return '';
  }
  const pairs = 'type host=ip pairs, separated by commas';
  const hosts: string[] = [];
  let written = true;
  for (const entry of fieldText.split(',').map((part: string): string => part.trim())) {
    if (entry.length === 0) {
      continue;
    }
    const at = entry.indexOf('=');
    const host = entry.substring(0, at < 0 ? 0 : at).trim();
    const ip = at < 0 ? '' : entry.substring(at + 1).trim();
    if (host.length === 0 || ip.length === 0) {
      return pairs;
    }
    hosts.push(host.toLowerCase());
    written = written && cylIsIpLiteral(cylBareIp(ip));
  }
  if (hosts.length === 0) {
    return pairs;
  }
  const missing = c.mapping.split(',').map((part: string): string => part.split('=')[0].trim())
    .filter((host: string): boolean => !hosts.includes(host.toLowerCase()));
  if (missing.length > 0) {
    return 'the mapping has no entry for ' + missing.join(', ');
  }
  return written ? '' : pairs;
}

/** [EN] The reason a run is refused (empty: go on): the field still holds `<real IP>`, or the card's mapping is not typed. [CN] 拒绝运行的原因（为空则继续）：输入框中仍是 `<real IP>`，或没有输入卡片所需的映射。 */
export function cylRefusal(c: CYLCase, fieldText: string): string {
  if ((cylHasPlaceholder(fieldText) && cylHasField(c)) || cylRefusesUrlIp(c.url, fieldText)) {
    return 'Type the real IP in the field first (replace ' + CYL_PLACEHOLDER + ')';
  }
  return cylMappingRefusal(c, fieldText);
}

/** [EN] The url of a run: `<real IP>` replaced by what the person typed. [CN] 一次运行的 url：把 `<real IP>` 换成使用者填写的内容。 */
export function cylRunUrl(c: CYLCase, fieldText: string): string {
  return cylHasPlaceholder(c.url) ? cylUrlWithIp(c.url, fieldText) : c.url;
}

/**
 * [EN] The switch Compare turns off: the file's `compareSwitch` when the case runs with it, else `hostMapping` when the
 *      case brings its own mapping, else `ajaxHook` when it runs with it; '' means nothing to compare.
 * [CN] Compare 关闭的开关：用例使用该开关时取文件的 `compareSwitch`；否则用例自带映射时为 `hostMapping`，再否则使用 `ajaxHook` 时为
 *      `ajaxHook`；空表示无可对比。
 */
export function cylCompareSwitch(c: CYLCase): string {
  if (c.compareSwitchId.length > 0 && c.switches.includes(c.compareSwitchId)) {
    return c.compareSwitchId;
  }
  if (c.switches.includes('hostMapping') && c.mapping.length > 0) {
    return 'hostMapping';
  }
  return c.switches.includes('ajaxHook') ? 'ajaxHook' : '';
}

/** [EN] The switches a card names, split into the ones this platform serves and the ones it does not. [CN] 卡片提到的开关，分为本平台可提供的与不可提供的。 */
export class CYLSwitchUse {
  /** [EN] Every switch of `runWith` plus the compare switch, once. [CN] `runWith` 的全部开关加上对比开关，各一次。 */
  all: string[] = [];
  served: string[] = [];
  unserved: string[] = [];
}

export function cylSwitchUse(c: CYLCase, unserved: Map<string, string>): CYLSwitchUse {
  const use = new CYLSwitchUse();
  const compare = cylCompareSwitch(c);
  use.all = c.switches.concat(compare.length > 0 && !c.switches.includes(compare) ? [compare] : []);
  use.served = use.all.filter((id: string): boolean => !unserved.has(id));
  use.unserved = use.all.filter((id: string): boolean => unserved.has(id));
  return use;
}

/** [EN] The status of a card from its stored verdict (Android's five labels, plus Not available here). [CN] 由已保存的结论得出卡片状态（Android 的五个标签，加上 Not available here）。 */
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
  return c.manual ? CYL_STATUS_MANUAL : CYL_STATUS_NOT_RUN;
}

/** [EN] The title of a status tag: a tick or a cross in front of Passed and Failed. [CN] 状态标签的标题：Passed 与 Failed 前加对勾或叉号。 */
export function cylStatusTitle(status: string): string {
  if (status === CYL_STATUS_PASSED) {
    return '\u2713 Passed';
  }
  return status === CYL_STATUS_FAILED ? '\u2717 Failed' : status;
}

/** [EN] The summary strip, as Android: 'Passed 1   Failed 1   Not run 3' over the status of every card. [CN] 汇总条，与 Android 相同：按每张卡片的状态统计。 */
export function cylSummaryLine(statuses: string[]): string {
  const count = (status: string): number => statuses.filter((s: string): boolean => s === status).length;
  return 'Passed ' + count(CYL_STATUS_PASSED) + '   Failed ' + count(CYL_STATUS_FAILED) + '   Not run ' +
    count(CYL_STATUS_NOT_RUN);
}

/** [EN] The summary strip over the cards and their stored verdicts. [CN] 卡片及其已保存结论的汇总条。 */
export function cylSummaryOf(cases: CYLCase[], verdicts: Map<string, string>): string {
  return cylSummaryLine(cases.map((c: CYLCase): string => cylStatusOf(c, verdicts.get(c.id) ?? CYL_VERDICT_NONE)));
}

/**
 * [EN] The verdicts without that of one card: a card whose proxy or local server did not start did not run.
 * [CN] 去掉某张卡片结论后的结论表：代理或本地服务器未能启动的卡片没有运行。
 */
export function cylWithoutVerdict(verdicts: Map<string, string>, id: string): Map<string, string> {
  const next = new Map<string, string>(verdicts);
  next.delete(id);
  return next;
}

/** [EN] The section title above the first card of a group ('' for any other card): as Android, in the order scenarios, local server, DNS. [CN] 每组第一张卡片上方的分组标题（其他卡片为空）：与 Android 相同，顺序为场景、本地服务、DNS。 */
export function cylSectionTitle(cases: CYLCase[], index: number): string {
  const c = cases[index];
  if (index > 0 && cases[index - 1].group === c.group) {
    return '';
  }
  const size = cases.filter((other: CYLCase): boolean => other.group === c.group).length;
  const title = c.group === 'scenario' ? 'Real pages' :
    (c.group === 'localServer' ? 'Local server (the app\'s own web server, offline)' : 'DNS pollution cases');
  return title + ' (' + size + ')';
}

/** [EN] 'Running 2 of 5: title' and 'Run all finished: 5 scenarios run'. [CN] Run all 的进度与结束文字。 */
export function cylRunAllProgress(index: number, total: number, title: string): string {
  return 'Running ' + (index + 1) + ' of ' + total + ': ' + title;
}

export function cylRunAllDone(total: number, notRun: string[] = []): string {
  return 'Run all finished: ' + (total - notRun.length) + ' scenarios run' + notRun.map((line: string): string => '\nNot run: ' + line).join('');
}

/** [EN] The line while one card runs. [CN] 一张卡片运行时的文字。 */
export function cylRunningText(title: string, compare: boolean): string {
  return compare ? 'Running ' + title + ' with the switch ON, then OFF...' : 'Running ' + title + '...';
}

/** [EN] The line of a card checked by another kind of test. [CN] 由另一种测试覆盖的卡片的说明。 */
export function cylCoveredText(automatedBy: string): string {
  return 'Checked by the JVM test ' + automatedBy + ', not on the phone: nothing to run here.';
}

export const CYL_NOT_PORTED_TEXT: string = 'Not ported: there is nothing to run on this platform.';

/** [EN] The "Do" and "You should see" lines of a checklist, one item per sentence. [CN] 检查清单的“Do”与“You should see”，每句一项。 */
export class CYLChecklistLine {
  label: string;
  items: string[];

  constructor(label: string, items: string[]) {
    this.label = label;
    this.items = items;
  }
}

export function cylChecklist(c: CYLCase): CYLChecklistLine[] {
  const lines: CYLChecklistLine[] = [];
  if (c.situation.length > 0) {
    lines.push(new CYLChecklistLine('Do', cylSentences(c.situation)));
  }
  if (c.expect.length > 0) {
    lines.push(new CYLChecklistLine('You should see', cylSentences(c.expect)));
  }
  return lines;
}

/** [EN] The verdict of a person's button: 'I saw it' passes, 'I did not' fails. [CN] 使用者按钮的结论：“I saw it”为通过，“I did not”为失败。 */
export function cylManualVerdict(saw: boolean): string {
  return saw ? CYL_VERDICT_PASSED : CYL_VERDICT_FAILED;
}

const CYL_WORDS: Record<string, string> = {
  csrf: 'CSRF', https: 'HTTPS', http: 'HTTP', url: 'URL', dns: 'DNS', xhr: 'XHR', sso: 'SSO', id: 'ID', ip: 'IP',
  js: 'JS', sid: 'sid'
};

/** [EN] Plain words of a probe id, as Android: `csrfToken` becomes 'CSRF token', `httpOnlyHidden` 'HTTP only hidden'. [CN] 检查项 id 的白话名称，与 Android 相同。 */
export function cylProbeLabel(id: string): string {
  const words = id.replace(/([a-z0-9])([A-Z])/g, '$1 $2').split(' ').filter((w: string): boolean => w.length > 0)
    .map((w: string): string => CYL_WORDS[w.toLowerCase()] ?? (w.charAt(0).toLowerCase() + w.substring(1)));
  const text = words.join(' ');
  return text.length > 0 ? text.charAt(0).toUpperCase() + text.substring(1) : text;
}

/** [EN] One line of a result: a check, its plain-words label, whether it holds and the value found. [CN] 结果中的一行：检查项、白话名称、是否成立、找到的值。 */
export class CYLRunRow {
  id: string;
  label: string;
  ok: boolean;
  value: string;

  constructor(id: string, label: string, ok: boolean, value: string) {
    this.id = id;
    this.label = label;
    this.ok = ok;
    this.value = value;
  }
}

/** [EN] The value found, shortened for the screen (quotes removed, 60 characters at most). [CN] 找到的值，为显示而缩短（去掉引号，最多 60 个字符）。 */
export function cylShorten(raw: string): string {
  let text = raw;
  if (text.length >= 2 && text.startsWith('"') && text.endsWith('"')) {
    text = text.substring(1, text.length - 1);
  }
  text = text.split('\\"').join('"');
  return text.length > 60 ? text.substring(0, 57) + '...' : text;
}

/** [EN] The row of one check. [CN] 一项检查的一行。 */
export function cylProbeRow(id: string, passed: boolean, found: string): CYLRunRow {
  return new CYLRunRow(id, cylProbeLabel(id), passed, cylShorten(found));
}

/**
 * [EN] The rows of a run: the first row is the load itself ('Page loads', or 'Page did not load: expected' with
 *      `expectLoadFail`), then one row per check. A page that did not load fails every check; with `expectLoadFail`
 *      there are no check rows and the case passes only when the page did NOT load.
 * [CN] 一次运行的各行：第一行是加载本身（“Page loads”，有 `expectLoadFail` 时为“Page did not load: expected”），随后每项检查一行。
 *      页面未加载则所有检查失败；有 `expectLoadFail` 时没有检查行，只有页面“没有加载”才算通过。
 *      `timedOut`: neither loaded nor refused in 30 s, its own result and never a pass, not even with `expectLoadFail` ("timed out" is not "refused").
 *      `timedOut`：30 秒内既没有加载也没有被拒绝，是单独的结果，绝不算通过，即使有 `expectLoadFail`（“超时”不等于“被拒绝”）。
 */
export function cylRunRows(expectLoadFail: boolean, loaded: boolean, loadError: string, probes: CYLRunRow[], timedOut: boolean = false): CYLRunRow[] {
  const why = loadError.length > 0 ? loadError : 'did not load';
  const rows: CYLRunRow[] = [];
  if (timedOut) {
    rows.push(new CYLRunRow('load', 'Page ended within ' + CYL_SCENARIO_TIMEOUT_MS / 1000 + ' s', false, CYL_TIMED_OUT_VALUE));
    if (!expectLoadFail) {
      probes.forEach((p: CYLRunRow): void => {
        rows.push(new CYLRunRow(p.id, p.label, false, 'page did not load'));
      });
    }
    return rows;
  }
  if (expectLoadFail) {
    rows.push(new CYLRunRow('load', 'Page did not load: expected', !loaded, loaded ? 'it loaded' : why));
    return rows;
  }
  rows.push(new CYLRunRow('load', 'Page loads', loaded, loaded ? 'loaded' : why));
  probes.forEach((p: CYLRunRow): void => {
    rows.push(loaded ? p : new CYLRunRow(p.id, p.label, false, 'page did not load'));
  });
  return rows;
}

export function cylScore(rows: CYLRunRow[]): string {
  return rows.filter((r: CYLRunRow): boolean => r.ok).length + '/' + rows.length;
}

export function cylRowsPassed(rows: CYLRunRow[]): boolean {
  return rows.every((r: CYLRunRow): boolean => r.ok);
}

/** [EN] The verdict stored for a card after a run: passed when every row passed. [CN] 运行后为卡片保存的结论：所有行通过则为通过。 */
export function cylVerdictOf(rows: CYLRunRow[]): string {
  return cylRowsPassed(rows) ? CYL_VERDICT_PASSED : CYL_VERDICT_FAILED;
}

/** [EN] Up to four labels in lower case, then '...'. [CN] 最多四个小写名称，其后加 “...”。 */
function cylNames(rows: CYLRunRow[]): string {
  return rows.slice(0, 4).map((r: CYLRunRow): string => r.label.toLowerCase()).join(', ') + (rows.length > 4 ? ', ...' : '');
}

/** [EN] The summary of a single run. [CN] 单次运行的总结。 */
export function cylSingleSummary(rows: CYLRunRow[], expectLoadFail: boolean): string {
  const passed = cylRowsPassed(rows);
  if (rows.length > 0 && rows[0].id === 'load' && rows[0].value === CYL_TIMED_OUT_VALUE) {
    return 'Timed out after ' + CYL_SCENARIO_TIMEOUT_MS / 1000 + ' s: the page neither loaded nor was refused, so this is not a pass';
  }
  if (expectLoadFail) {
    return passed ? 'Page did not load: expected' : 'Page loaded, but this scenario expects it not to load';
  }
  return passed ? cylScore(rows) + ' checks passed' :
    cylScore(rows) + ' checks passed, failed: ' + cylNames(rows.filter((r: CYLRunRow): boolean => !r.ok));
}

/** [EN] ON versus OFF: which checks changed, and whether the switch matters here. [CN] 开启与关闭的对比：哪些检查变了，这个开关在这里是否重要。 */
export class CYLComparison {
  matters: boolean = false;
  changed: string[] = [];
  summary: string = '';
}

/**
 * [EN] Compares the run as declared (ON) with the run with the key switch off (OFF): 'ON 4/4, OFF 2/4: the switch
 *      matters (changed: form, fields)' or 'Same result (ON 4/4, OFF 4/4): this switch does not matter here'. A row is
 *      changed when it passes in one run and fails (or is missing) in the other.
 * [CN] 比较按声明运行（ON）与关闭关键开关后的运行（OFF）。一行在一次运行中通过、在另一次失败（或缺失）即为 changed。
 */
export function cylCompare(on: CYLRunRow[], off: CYLRunRow[]): CYLComparison {
  const result = new CYLComparison();
  const changed = on.filter((row: CYLRunRow): boolean => {
    const other = off.find((p: CYLRunRow): boolean => p.id === row.id);
    return other === undefined || other.ok !== row.ok;
  });
  result.changed = changed.map((r: CYLRunRow): string => r.id);
  result.matters = changed.length > 0;
  result.summary = result.matters
    ? 'ON ' + cylScore(on) + ', OFF ' + cylScore(off) + ': the switch matters (changed: ' + cylNames(changed) + ')'
    : 'Same result (ON ' + cylScore(on) + ', OFF ' + cylScore(off) + '): this switch does not matter here';
  return result;
}

/** [EN] The plain sentence of the Compare button when the key switch cannot be flipped. [CN] 关键开关无法切换时 Compare 按钮的说明。 */
export function cylCompareState(c: CYLCase, unserved: Map<string, string>): CYLCompareState {
  const state = new CYLCompareState();
  const key = cylCompareSwitch(c);
  const reason = unserved.get(key);
  if (key.length === 0 || !cylIsAutomated(c)) {
    return state;
  }
  if (reason !== undefined) {
    state.text = key + ': ' + CYL_CANNOT_FLIP + ' (' + reason + '), so the ON half and the OFF half cannot both run';
  } else {
    state.enabled = true;
  }
  return state;
}

/**
 * [EN] The operators of the data file: equals, contains, greaterThan, containsAll. `actual` is what the page returned as
 *      text (a string result may come with its quotes, which are removed). `containsAll`: every expected entry is one of
 *      the entries of the actual array, or of the actual text split at commas (as Android).
 * [CN] 数据文件的运算符：equals、contains、greaterThan、containsAll。`actual` 为页面返回的文本（字符串结果可能带引号，会去掉）。
 *      `containsAll`：期望的每一项都在实际数组中，或在按逗号拆分的实际文本中（与 Android 相同）。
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
    return text.trim().length > 0 && Number(text) > Number(expected);
  }
  if (op === 'containsAll') {
    let have: string[] = text.split(',').map((part: string): string => part.trim());
    if (text.startsWith('[')) {
      try {
        have = (JSON.parse(text) as Object[]).map((part: Object): string => String(part));
      } catch (error) {
        have = text.split(',').map((part: string): string => part.trim());
      }
    }
    return (expected as string[]).every((value: string): boolean => have.includes(value));
  }
  return false;
}

/** [EN] The text of the Switches section: the switches this platform cannot serve, one per line with the reason. [CN] Switches 区块的文字：本平台无法提供的开关，每行一个并附原因。 */
export function cylUnservedText(titles: Map<string, string>, unserved: Map<string, string>): string {
  const lines: string[] = [];
  unserved.forEach((reason: string, id: string): void => {
    lines.push('- ' + (titles.get(id) ?? id) + ': ' + reason);
  });
  return 'Not available on HarmonyOS:\n' + lines.join('\n');
}

/** [EN] The switches that hold page rules of the Ajax hook. [CN] 保存 Ajax hook 页面规则的开关。 */
export const CYL_PAGE_RULE_SWITCHES: string[] = ['hookIncludedPages', 'hookExcludedPages'];

export class CYLPageRuleSet {
  included: string[] = ['*'];
  excluded: string[] = [];
}

export class CYLPageRulesTap {
  rules: CYLPageRuleSet = new CYLPageRuleSet();
  refused: string[] = [];
}

export class CYLPageRuleResult {
  rules: CYLPageRuleSet = new CYLPageRuleSet();
  /** [EN] True when the switch was turned on without a rule: `rules` are then the ones that were given. [CN] 开启开关但没有规则时为 true，此时 `rules` 保持传入的值。 */
  refused: boolean = false;
}

/** [EN] A switch is on while its rules differ from the library's default (every page included, none excluded). [CN] 规则与库的默认值（包含全部页面、不排除任何页面）不同即视为开启。 */
export function cylPageRuleOn(rules: CYLPageRuleSet, id: string): boolean {
  if (id === 'hookIncludedPages') {
    return rules.included.length !== 1 || rules.included[0] !== '*';
  }
  return rules.excluded.length > 0;
}

/** [EN] The switch `id` set `on` with the comma separated origin rules of `text`, as on iOS; off puts the default back. [CN] 用 `text` 中逗号分隔的来源规则把开关 `id` 设为 `on`，与 iOS 一致；关闭时恢复默认值。 */
export function cylPageRuleApply(current: CYLPageRuleSet, id: string, on: boolean, text: string): CYLPageRuleResult {
  const typed = text.split(',').map((rule: string): string => rule.trim()).filter((rule: string): boolean => rule.length > 0);
  const result = new CYLPageRuleResult();
  result.rules.included = current.included;
  result.rules.excluded = current.excluded;
  if (on && typed.length === 0) {
    result.refused = true;
  } else if (id === 'hookIncludedPages') {
    result.rules.included = on ? typed : ['*'];
  } else {
    result.rules.excluded = on ? typed : [];
  }
  return result;
}

/**
 * [EN] One tap, or Go in the field of `pressed` (else ''): only a switch whose state `selected` changes, and the pressed one, take their fields.
 *      `refused` names those turned on without a rule.
 * [CN] 一次点按，或在 `pressed` 的输入框按“前往”（否则为 ''）：只有状态被 `selected` 改变的开关和按下“前往”的开关读取其输入框。
 *      `refused` 为开启时没有规则的开关。
 */
export function cylPageRulesTap(current: CYLPageRuleSet, selected: string[], pressed: string,
  textOf: (id: string) => string): CYLPageRulesTap {
  const result = new CYLPageRulesTap();
  result.rules = current;
  CYL_PAGE_RULE_SWITCHES.forEach((id: string): void => {
    const on = selected.includes(id);
    if (on === cylPageRuleOn(current, id) && id !== pressed) {
      return;
    }
    const applied = cylPageRuleApply(result.rules, id, on, textOf(id));
    if (applied.refused) {
      result.refused.push(id);
    }
    result.rules = applied.rules;
  });
  return result;
}

/** [EN] The line of the switches of a card this platform cannot serve. [CN] 卡片所用开关中本平台无法提供的一行。 */
export function cylUnservedLine(use: CYLSwitchUse, titles: Map<string, string>): string {
  return 'Not available on HarmonyOS: ' + use.unserved.map((id: string): string => titles.get(id) ?? id).join(', ');
}

/** [EN] The line naming the switch Compare turns off. [CN] 说明 Compare 关闭哪个开关的一行。 */
export function cylCompareLine(c: CYLCase, titles: Map<string, string>): string {
  const key = cylCompareSwitch(c);
  return 'Compare turns off: ' + (titles.get(key) ?? key);
}

/** [EN] What the panel does after the `hostMapping` switch settled. [CN] `hostMapping` 开关结束后面板要做的事。 */
export interface CYLMappingOutcome {
  message: string;
  /** [EN] Load the page again, so it goes (or no longer goes) through the proxy. [CN] 重新加载页面，使其经过（或不再经过）代理。 */
  reload: boolean;
  /** [EN] Take the tag back: the switch did not come on. [CN] 取消标签的选中：开关没有打开。 */
  untag: boolean;
}

/**
 * [EN] `on`: what was asked; `reason`: why `enable` failed (null: it did not); `enabled`: the switch now (a newer call may have
 *      changed it); `running`: a card is running, which loads its own page.
 * [CN] `on`：请求的状态；`reason`：`enable` 失败原因（null 表示成功）；`enabled`：开关当前状态（可能已被更新的调用改变）；
 *      `running`：有卡片正在运行（它会自己加载页面）。
 */
export function cylMappingOutcome(on: boolean, reason: string | null, port: number, enabled: boolean, running: boolean): CYLMappingOutcome {
  const message = reason !== null ? 'Host mapping: ' + reason :
    (on ? 'Host mapping ON: proxy on 127.0.0.1:' + port.toString() : 'Host mapping OFF');
  return { message: message, reload: !running && reason === null && enabled === on, untag: on && reason !== null && !enabled };
}

/** [EN] Which of the `served` tags stay selected when `off` is taken back. [CN] 取消 `off` 后 `served` 标签中哪些保持选中。 */
export function cylSwitchFlags(served: string[], selected: string[], off: string): boolean[] {
  return served.map((id: string): boolean => id !== off && selected.includes(id));
}

// [EN] A probe asked right after the load can be early: failed ones are asked again for up to 8 s of waiting.
// [CN] 刚加载完就执行的检查可能过早：失败的检查再次执行，最多等待 8 秒。
export const CYL_ASK_AGAIN_TIMES: number = 16;
export const CYL_ASK_AGAIN_MS: number = 500;

export async function cylAskAgain(count: number, ask: (index: number) => Promise<CYLRunRow>,
  sleep: (ms: number) => Promise<void>, inTime: () => boolean = (): boolean => true): Promise<CYLRunRow[]> {
  const rows: CYLRunRow[] = [];
  for (let i = 0; i < count; i++) {
    rows.push(await ask(i));
  }
  // [EN] The first round always asks every check; later ones stop when the run's time is nearly over.
  // [CN] 第一轮总是执行全部检查；之后的重问在运行时间即将用完时停止。
  for (let again = 0; again < CYL_ASK_AGAIN_TIMES && inTime() && rows.some((row: CYLRunRow): boolean => !row.ok); again++) {
    await sleep(CYL_ASK_AGAIN_MS);
    for (let i = 0; i < count; i++) {
      if (!rows[i].ok && inTime()) {
        rows[i] = await ask(i);
      }
    }
  }
  return rows;
}

/** [EN] The host mapping of a run: one that is on is turned off first, so no tunnel of the run before is used; then
 *      `mapping` (null: none) is turned on. [CN] 一次运行的主机映射：已开启的先关闭，避免沿用上一次运行的隧道；再开启 `mapping`（null 表示不用）。 */
export async function cylRunHostMapping(enabled: boolean, mapping: string | null, disable: () => Promise<void>,
  enable: (mapping: string) => Promise<void>): Promise<void> {
  if (enabled) {
    await disable();
  }
  if (mapping !== null) {
    await enable(mapping);
  }
}

/** [EN] The mapping a run of `c` needs: its field's text, else the start parameter's; null when the card runs with the switch off. [CN] 运行 `c` 所需的映射：其输入框文字，否则为启动参数；卡片关闭该开关时为 null。 */
export function cylRunMapping(c: CYLCase, fieldText: string, startText: string): string | null {
  if (!c.switches.includes('hostMapping')) {
    return null;
  }
  return cylHasField(c) ? fieldText : startText;
}

/** [EN] The positions of the `served` tags to show selected: those in `on`. [CN] `served` 标签中应显示为选中的位置：在 `on` 中的项。 */
export function cylSelectedPositions(served: string[], on: string[]): number[] {
  const positions: number[] = [];
  served.forEach((id: string, index: number): void => {
    if (on.includes(id)) {
      positions.push(index);
    }
  });
  return positions;
}

/** [EN] The switches that are on after a tag change: only the `served` ones follow `selected`, the others keep their state. [CN] 标签改变后应开启的开关：只有 `served` 中的跟随 `selected`，其余保持原状。 */
export function cylMergedSwitches(served: string[], selected: string[], on: string[]): string[] {
  return on.filter((id: string): boolean => !served.includes(id)).concat(selected);
}
