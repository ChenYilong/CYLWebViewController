import { util } from '@kit.ArkTS';
import { webview } from '@kit.ArkWeb';
import { common } from '@kit.AbilityKit';
import { CYLIndexPath } from 'cyl-collection-view-classify-menu';
import { CYL_EXAMPLE_RAWFILE, CYLExampleSection, CYLExampleSections, CYLExampleTag } from './CYLExampleShared';

/** [EN] The key of this platform in the `api` and `notReady` maps of the data file. [CN] 本平台在数据文件 `api`、`notReady` 中的键。 */
const CYL_PLATFORM: string = 'harmonyOS';

/**
 * [EN] One switch of Example-Shared/catalog/cyl_webview_scenarios.json. It is enabled only when the file names a
 *      library API for HarmonyOS (`api`) and the switch is not a TODO; otherwise `reason` says why it is disabled.
 * [CN] Example-Shared/catalog/cyl_webview_scenarios.json 中的一个开关。只有数据文件给出了鸿蒙的库 API（`api`）且不是待办项时才可用；
 *      否则 `reason` 说明不可用的原因。
 */
export class CYLExampleToggle {
  id: string = '';
  title: string = '';
  subtitle: string = '';
  input: string | undefined = undefined;
  enabled: boolean = false;
  reason: string = '';
}

/** [EN] One check of a scenario. [CN] 场景中的一项检查。 */
export class CYLExampleProbe {
  id: string = '';
  where: string = '';
  js: string = '';
  read: string = '';
  host: string = '';
  op: string = '';
  expected: Object = '';
}

/** [EN] One scenario: its URL, the switches it runs with and its probes. [CN] 一个场景：URL、运行时开启的开关及其检查项。 */
export class CYLExampleScenario {
  id: string = '';
  title: string = '';
  why: string = '';
  url: string = '';
  runWith: string[] = [];
  probes: CYLExampleProbe[] = [];
  enabled: boolean = true;
  reason: string = '';
}

/** [EN] The outcome of a probe: pass, fail or skipped. [CN] 检查项的结果：通过、失败或跳过。 */
export class CYLExampleProbeResult {
  id: string;
  state: string;
  detail: string;

  constructor(id: string, state: string, detail: string) {
    this.id = id;
    this.state = state;
    this.detail = detail;
  }
}

/** [EN] The data of the Test panel. [CN] 测试面板的数据。 */
export class CYLExampleTestData {
  buttonTitle: string = 'Test';
  toggles: CYLExampleToggle[] = [];
  scenarios: CYLExampleScenario[] = [];
}

/**
 * [EN] A one-section tag list source whose tags can be disabled (`menuItemIsEnabled`); the subtitle (long press) is the
 *      reason. [CN] 只有一个分组、标签可以被禁用（`menuItemIsEnabled`）的列表数据源；副标题（长按）即原因。
 */
export class CYLExampleSwitchSource extends CYLExampleSections {
  enabled: boolean[] = [];

  menuItemIsEnabled: (indexPath: CYLIndexPath) => boolean =
    (indexPath: CYLIndexPath): boolean => this.enabled[indexPath.item];
}

/** [EN] Builds the source of a list from titles, subtitles and enabled flags. [CN] 由标题、副标题与可用标记创建列表数据源。 */
export function cylExampleSwitchSource(titles: string[], subtitles: string[], enabled: boolean[]): CYLExampleSwitchSource {
  const source = new CYLExampleSwitchSource();
  source.enabled = enabled;
  source.sections = [new CYLExampleSection('', titles.map((title: string, index: number): CYLExampleTag =>
    new CYLExampleTag(title, subtitles[index])))];
  return source;
}

/**
 * [EN] Reads the shared data file (copied into rawfile/ by entry/hvigorfile.ts, as the catalog is).
 *      TODO: HarmonyOS serves none of the 13 switches (no `api` entry for it in the file: the Ajax hook, the HTTPDNS
 *      proxy, the pool and the others are not ported), so every switch is disabled with its `notReady` text.
 * [CN] 读取共用数据文件（与目录一样由 entry/hvigorfile.ts 拷贝到 rawfile/）。TODO：鸿蒙不提供这 13 个开关中的任何一个（文件中没有
 *      鸿蒙的 `api` 项：Ajax hook、HTTPDNS 代理、池等均未移植），因此每个开关都显示为不可用并给出 `notReady` 文字。
 */
export function cylExampleTestData(context: common.Context): CYLExampleTestData {
  const bytes = context.resourceManager.getRawFileContentSync('catalog/cyl_webview_scenarios.json');
  const root = JSON.parse(util.TextDecoder.create('utf-8').decodeToString(bytes)) as Record<string, Object>;
  const data = new CYLExampleTestData();
  data.buttonTitle = (root['topRightButton'] as Record<string, Object>)['title'] as string;
  (root['toggles'] as Record<string, Object>[]).forEach((item: Record<string, Object>): void => {
    const toggle = new CYLExampleToggle();
    toggle.id = item['id'] as string;
    toggle.title = item['title'] as string;
    toggle.subtitle = item['subtitle'] as string;
    toggle.input = item['input'] as string | undefined;
    const api = (item['api'] as Record<string, string>)[CYL_PLATFORM] as string | undefined;
    toggle.enabled = api !== undefined && item['status'] !== 'todo';
    if (!toggle.enabled) {
      toggle.reason = item['status'] === 'todo' ? item['todo'] as string :
        (item['notReady'] as Record<string, string>)[CYL_PLATFORM];
    }
    data.toggles.push(toggle);
  });
  (root['scenarios'] as Record<string, Object>[]).forEach((item: Record<string, Object>): void => {
    const scenario = new CYLExampleScenario();
    scenario.id = item['id'] as string;
    scenario.title = item['title'] as string;
    scenario.why = item['why'] as string;
    scenario.url = item['url'] as string;
    scenario.runWith = item['runWith'] as string[];
    (item['probes'] as Record<string, Object>[]).forEach((raw: Record<string, Object>): void => {
      const probe = new CYLExampleProbe();
      probe.id = raw['id'] as string;
      probe.where = raw['where'] as string;
      probe.js = (raw['js'] as string | undefined) ?? '';
      probe.read = (raw['read'] as string | undefined) ?? '';
      probe.host = (raw['host'] as string | undefined) ?? '';
      const expect = raw['expect'] as Record<string, Object>;
      probe.op = expect['op'] as string;
      probe.expected = expect['value'];
      scenario.probes.push(probe);
    });
    // [EN] A TODO scenario, or a page of Example-Shared that needs the local server (no scheme), cannot run here.
    // [CN] 待办场景，或需要本地服务器的 Example-Shared 页面（无协议），在这里无法运行。
    if (item['status'] === 'todo') {
      scenario.enabled = false;
      scenario.reason = 'TODO: ' + (item['verified'] as string);
    } else if (!scenario.url.includes('://')) {
      scenario.enabled = false;
      scenario.reason = 'needs the local server of Example-Shared (' + scenario.url + '), not served by this example';
    }
    data.scenarios.push(scenario);
  });
  return data;
}

/** [EN] The address a scenario loads. [CN] 场景要加载的地址。 */
export function cylExampleScenarioAddress(scenario: CYLExampleScenario): string {
  return scenario.url.includes('://') ? scenario.url : CYL_EXAMPLE_RAWFILE + scenario.url;
}

/**
 * [EN] The operators of the data file: equals, contains, greaterThan, containsAll. `actual` is what the page returned
 *      as text (a string result may come with its quotes, which are removed).
 * [CN] 数据文件的运算符：equals、contains、greaterThan、containsAll。`actual` 为页面返回的文本（字符串结果可能带引号，会去掉）。
 */
export function cylExampleProbePasses(op: string, actual: string, expected: Object): boolean {
  const quoted = actual.length >= 2 && actual.startsWith('"') && actual.endsWith('"');
  const text = quoted ? actual.substring(1, actual.length - 1) : actual;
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

/**
 * [EN] Runs the probes of a scenario in the loaded page: a `page` probe evaluates its JavaScript with
 *      `WebviewController.runJavaScript`; a `native` probe reads the cookie names of its host from the web view's cookie
 *      store (`WebCookieManager.fetchCookieSync`; HarmonyOS has one store, shared by the app and the page).
 * [CN] 在已加载的页面中执行场景的检查项：`page` 检查用 `WebviewController.runJavaScript` 执行其 JavaScript；`native` 检查从 web view 的
 *      Cookie 存储读取其主机的 Cookie 名称（`WebCookieManager.fetchCookieSync`；鸿蒙只有一个存储，App 与页面共用）。
 */
export async function cylExampleRunProbes(controller: webview.WebviewController, scenario: CYLExampleScenario):
  Promise<CYLExampleProbeResult[]> {
  const results: CYLExampleProbeResult[] = [];
  for (const probe of scenario.probes) {
    try {
      let actual = '';
      if (probe.where === 'page') {
        actual = await controller.runJavaScript(probe.js);
      } else {
        const cookie = webview.WebCookieManager.fetchCookieSync('https://' + probe.host);
        actual = cookie.split(';').map((pair: string): string => pair.split('=')[0].trim()).join(',');
      }
      const passed = cylExampleProbePasses(probe.op, actual, probe.expected);
      results.push(new CYLExampleProbeResult(probe.id, passed ? 'PASS' : 'FAIL', actual));
    } catch (error) {
      results.push(new CYLExampleProbeResult(probe.id, 'FAIL', (error as Error).message));
    }
  }
  return results;
}
