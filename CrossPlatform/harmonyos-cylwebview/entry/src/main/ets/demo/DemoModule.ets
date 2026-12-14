import { deviceInfo } from '@kit.BasicServicesKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { CYLJSBridgeData, CYLJSBridgeEngine, CYLJSBridgeMethod, CYLJSBridgeModule, CYLJSBridgeResponseCallback } from 'cyl-web-view-controller';

/**
 * [EN] The module the shared demo page (Example-Shared/web/index.html) talks to. `report` gets the page's self-check results;
 *      `logsReport` says whether they are written to hilog; `eventDispatched` is called after the page asked for an
 *      event and it was dispatched.
 * [CN] 共用演示页面（Example-Shared/web/index.html）所调用的模块。`report` 接收页面的自检结果；`logsReport` 决定是否把结果写入
 *      hilog；页面请求事件且事件已派发后调用 `eventDispatched`。
 */
export class DemoModule implements CYLJSBridgeModule {
  moduleName: string = 'demo';
  methods: Map<string, CYLJSBridgeMethod> = new Map<string, CYLJSBridgeMethod>();

  constructor(engine: CYLJSBridgeEngine, report: (results: Record<string, Object>) => void = (results: Record<string, Object>): void => {},
    logsReport: boolean = true, eventDispatched: () => void = (): void => {}) {
    this.methods.set('echo', (params: CYLJSBridgeData, callback: CYLJSBridgeResponseCallback | null): void => {
      if (callback !== null) {
        callback(params);
      }
    });
    this.methods.set('deviceInfo', (params: CYLJSBridgeData, callback: CYLJSBridgeResponseCallback | null): void => {
      if (callback !== null) {
        const info: Record<string, Object> = { 'platform': 'harmonyos', 'model': deviceInfo.productModel, 'sdk': deviceInfo.sdkApiVersion };
        callback(info);
      }
    });
    this.methods.set('sendEvent', (params: CYLJSBridgeData, callback: CYLJSBridgeResponseCallback | null): void => {
      const name = params !== null && typeof params['name'] === 'string' ? params['name'] as string : 'demoEvent';
      const data: Record<string, Object> = { 'from': 'native' };
      engine.dispatchEvent(name, data);
      eventDispatched();
    });
    // [EN] The page's self-check; read it with `hdc shell hilog | grep CYLWebViewDemo`. [CN] 页面自检结果；用 `hdc shell hilog | grep CYLWebViewDemo` 查看。
    this.methods.set('report', (params: CYLJSBridgeData, callback: CYLJSBridgeResponseCallback | null): void => {
      if (logsReport) {
        hilog.info(0x0000, 'CYLWebViewDemo', 'report %{public}s', JSON.stringify(params));
      }
      if (params !== null) {
        report(params);
      }
    });
  }
}
