import { util } from '@kit.ArkTS';
import { webview } from '@kit.ArkWeb';
import { common } from '@kit.AbilityKit';
import { i18n } from '@kit.LocalizationKit';
import { deviceInfo } from '@kit.BasicServicesKit';
import { CYLIndexPath } from 'cyl-collection-view-classify-menu';
import { CYL_EXAMPLE_RAWFILE, CYLExampleSection, CYLExampleSections, CYLExampleTag } from './CYLExampleShared';
import { CYLExampleLocalServer } from './CYLExampleLocalServer';
import {
  CYLCase, CYLCaseProbe, CYLRunRow, cylParseCases, cylProbePasses, cylProbeRow, cylRunUrl, cylAskAgain
} from './CYLExampleScenarioLogic';
import { CYLShowcaseDemo, cylShowcaseParse } from './CYLExampleShowcaseLogic';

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

/** [EN] The data of the Test panel. [CN] 测试面板的数据。 */
export class CYLExampleTestData {
  buttonTitle: string = 'Test';
  toggles: CYLExampleToggle[] = [];
  /** [EN] The cards (scenarios and DNS cases), parsed by CYLExampleScenarioLogic. [CN] 卡片（场景与 DNS 用例），由 CYLExampleScenarioLogic 解析。 */
  cases: CYLCase[] = [];
  /** [EN] The id and the reason of every switch this platform cannot serve. [CN] 本平台无法提供的每个开关的 id 与原因。 */
  unserved: Map<string, string> = new Map<string, string>();
  toggleTitles: Map<string, string> = new Map<string, string>();
  /** [EN] The demos of the Showcase on this platform. [CN] 本平台的展示示例。 */
  showcase: CYLShowcaseDemo[] = [];
  locale: string = 'en';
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
 *      A switch with a `harmonyOS` entry under `api` in the file is served; every other one is disabled with its `notReady` or `todo` text.
 * [CN] 读取共用数据文件（与目录一样由 entry/hvigorfile.ts 拷贝到 rawfile/）。文件中 `api` 下有 `harmonyOS` 项的开关可用；其余开关显示为不可用，并给出 `notReady` 或 `todo` 文字。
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
  data.toggles.forEach((toggle: CYLExampleToggle): void => {
    data.toggleTitles.set(toggle.id, toggle.title);
    if (!toggle.enabled) {
      data.unserved.set(toggle.id, toggle.reason);
    }
  });
  // [EN] `true`: the example starts its own local server (CYLExampleLocalServer), so the "Local server" cards can run. [CN] `true`：示例会启动自己的本地服务器（CYLExampleLocalServer），因此“Local server”卡片可以运行。
  data.cases = cylParseCases(root, i18n.System.getSystemLanguage(), data.unserved, true, deviceInfo.sdkApiVersion);
  data.showcase = cylShowcaseParse(root);
  data.locale = i18n.System.getSystemLanguage();
  return data;
}

/**
 * [EN] The address a scenario loads (`<real IP>` replaced by the field's text): a page of Example-Shared (no scheme) from the
 *      rawfile folder, a `{port}` address with the running port of the example's local server (start it first:
 *      `CYLExampleLocalServer.start`).
 * [CN] 场景要加载的地址（`<real IP>` 换成输入框中的文字）：Example-Shared 的页面（无协议）取自 rawfile 目录，含 `{port}` 的地址使用
 *      示例本地服务器运行中的端口（需先启动：`CYLExampleLocalServer.start`）。
 */
export function cylExampleScenarioAddress(scenario: CYLCase, fieldText: string = ''): string {
  const url = cylRunUrl(scenario, fieldText);
  if (url.includes('{port}')) {
    return CYLExampleLocalServer.resolve(url);
  }
  return url.includes('://') ? url : CYL_EXAMPLE_RAWFILE + url;
}

/**
 * [EN] Runs the probes of a card in the loaded page: a `page` probe evaluates its JavaScript with
 *      `WebviewController.runJavaScript`; a `native` probe reads the cookie names of its host from the web view's cookie
 *      store (`WebCookieManager.fetchCookieSync`; HarmonyOS has one store, shared by the app and the page).
 * [CN] 在已加载的页面中执行卡片的检查项：`page` 检查用 `WebviewController.runJavaScript` 执行其 JavaScript；`native` 检查从 web view 的
 *      Cookie 存储读取其主机的 Cookie 名称（`WebCookieManager.fetchCookieSync`；鸿蒙只有一个存储，App 与页面共用）。
 */
export async function cylExampleRunProbes(controller: webview.WebviewController, probes: CYLCaseProbe[],
  inTime: () => boolean): Promise<CYLRunRow[]> {
  const ask = async (index: number): Promise<CYLRunRow> => {
    const probe = probes[index];
    try {
      let actual = '';
      if (probe.where === 'page') {
        actual = await controller.runJavaScript(probe.js);
      } else {
        const cookie = webview.WebCookieManager.fetchCookieSync('https://' + probe.host);
        actual = cookie.split(';').map((pair: string): string => pair.split('=')[0].trim()).join(',');
      }
      return cylProbeRow(probe.id, cylProbePasses(probe.op, actual, probe.expected), actual);
    } catch (error) {
      return cylProbeRow(probe.id, false, (error as Error).message);
    }
  };
  return cylAskAgain(probes.length, ask, (ms: number): Promise<void> => new Promise<void>((resolve: () => void): void => {
    setTimeout(resolve, ms);
  }), inTime);
}
