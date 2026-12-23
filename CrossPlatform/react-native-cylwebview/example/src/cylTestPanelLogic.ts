/**
 * [EN] The pure logic of the Test panel (docs/Example-Test-Panel.md): which switch is usable on React Native, how a probe's
 *      expectation is checked, the host mappings typed into the field. No React Native import, so Node runs its test
 *      (`node --test --experimental-strip-types example/src/__tests__/cylTestPanelLogic.test.mjs`).
 * [CN] 测试面板的纯逻辑（docs/Example-Test-Panel.md）：某个开关在 React Native 上是否可用、探针期望如何比较、输入框中的主机映射。
 *      不引用 React Native，因此 Node 即可运行其测试。
 */

/** [EN] A switch of `cyl_webview_scenarios.json`. [CN] `cyl_webview_scenarios.json` 的一个开关。 */
export type CYLTestToggle = {
  id: string;
  title: string;
  subtitle: string;
  status?: string;
  todo?: string;
  input?: string;
  api: Partial<Record<string, string>>;
  notReady: Partial<Record<string, string>>;
};

/** [EN] The key of this platform in `api` and `notReady`. [CN] 本平台在 `api` 与 `notReady` 中的键。 */
export const CYL_TEST_PLATFORM = 'reactNative';

/**
 * [EN] A switch is usable when it is not a TODO, names an `api` for this platform, and the example has a JavaScript call for it
 *      (`callable`). Otherwise the reason is shown on the disabled tag; a switch is never hidden.
 * [CN] 开关可用的条件：不是 TODO、为本平台写了 `api`，且示例有对应的 JavaScript 调用（`callable`）。否则在禁用的标签上显示原因，开关绝不隐藏。
 */
export function cylToggleState(toggle: CYLTestToggle, callable: ReadonlySet<string>): { enabled: boolean; reason: string } {
  if (toggle.status === 'todo') {
    return { enabled: false, reason: toggle.todo ?? toggle.notReady[CYL_TEST_PLATFORM] ?? 'TODO' };
  }
  const api = toggle.api[CYL_TEST_PLATFORM];
  if (!api) {
    return { enabled: false, reason: toggle.notReady[CYL_TEST_PLATFORM] ?? 'not available on this platform' };
  }
  if (!callable.has(toggle.id)) {
    return { enabled: false, reason: 'TODO: ' + api + ' has no JavaScript call' };
  }
  return { enabled: true, reason: api };
}

/** [EN] One expectation of a probe. [CN] 探针的一个期望。 */
export type CYLTestExpect = { op: string; value: unknown };

/** [EN] equals, contains, greaterThan, containsAll; an unknown operator never matches. [CN] 四个比较运算符；未知运算符从不匹配。 */
export function cylProbeMatches(expect: CYLTestExpect, actual: unknown): boolean {
  const expected = expect.value;
  switch (expect.op) {
    case 'equals':
      return actual === expected;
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

/** [EN] `https://github.com` of `https://github.com/login`; the address prefix that finds the web view. [CN] 由完整地址得到 `https://主机`，用来找到对应的 WebView。 */
export function cylOrigin(url: string): string {
  return /^[a-z][a-z0-9+.-]*:\/\/[^/?#]+/i.exec(url)?.[0] ?? url;
}

/**
 * [EN] Whether the end (finished or failed) of the page at [stateUrl] ends the wait for the load of [loadUrl]: only a page of the same origin does (for
 *      `about:blank` only `about:blank`). What cannot be told apart by the address is a late end of an earlier page of the SAME origin: the Test panel
 *      protects against it by loading `about:blank` first and waiting for its end (review of #54).
 * [CN] 位于 [stateUrl] 的页面结束（完成或失败）是否结束对 [loadUrl] 加载的等待：只有同源页面算（`about:blank` 只认 `about:blank`）。仅凭地址分不出的是同源上一个页面的迟到结束：
 *      测试面板先加载 `about:blank` 并等待其结束来防范（#54 评审）。
 */
export function cylEndBelongsToLoad(stateUrl: string | null | undefined, loadUrl: string): boolean {
  return (stateUrl ?? '').startsWith(cylOrigin(loadUrl));
}

/** [EN] `a.com=1.2.3.4, b.com=5.6.7.8` to a map (spaces around host and ip are dropped); null when a pair is badly typed. Empty text: an empty map. [CN] 把逗号分隔的 `host=ip` 列表转为映射（去掉 host 与 ip 两侧空格）；有写错的项时返回 null。空文本得到空映射。 */
export function cylParseHostMappings(text: string): Record<string, string> | null {
  const mappings: Record<string, string> = {};
  for (const entry of text.split(',')) {
    if (entry.trim() === '') {
      continue;
    }
    const parts = entry.split('=').map((part) => part.trim());
    const [host, ip] = parts;
    if (parts.length !== 2 || !host || !ip || /\s/.test(host + ip)) {
      return null;
    }
    mappings[host] = ip;
  }
  return mappings;
}
