/**
 * [EN] What the Test panel's switch `eventLog` shows: the newest hooked requests, from
 *      `CYLJSBridgeConfig.ajaxHookEventHandler`. On from the start, until it is switched off. It only watches, so a run and a
 *      Showcase demo leave it as it is.
 * [CN] 测试面板开关 `eventLog` 显示的内容：来自 `CYLJSBridgeConfig.ajaxHookEventHandler` 的最新被接管请求。启动即开启，直到被关闭。
 *      它只做观察，因此卡片运行与展示示例不会改动它。
 */
// eslint-disable-next-line @typescript-eslint/no-wrapper-object-types -- [EN] ArkTS callers have no `unknown`, and `object` excludes strings and numbers. [CN] ArkTS 调用方没有 `unknown`，`object` 不含字符串与数字。
export type CYLExampleEventHandler = (event: string, info: Record<string, Object>) => void;

const KEPT = 20;

export class CYLExampleEventLog {
  /** [EN] Newest first. [CN] 最新的在前。 */
  lines: string[] = [];
  isOn: boolean = false;
  onChange: (() => void) | null = null;

  private turnedOff: boolean = false;
  private install: (handler: CYLExampleEventHandler | null) => void;
  private handler: CYLExampleEventHandler;

  constructor(install: (handler: CYLExampleEventHandler | null) => void) {
    this.install = install;
    // eslint-disable-next-line @typescript-eslint/no-wrapper-object-types -- [EN] ArkTS callers have no `unknown`, and `object` excludes strings and numbers. [CN] ArkTS 调用方没有 `unknown`，`object` 不含字符串与数字。
    this.handler = (event: string, info: Record<string, Object>): void => {
      let line = event + ' ' + info['url'] + ' ' + info['error'];
      if (event === 'requestFinished') {
        line = event + ' ' + info['method'] + ' ' + info['status'] + ' ' + info['size'] + ' B ' + info['time'] + ' ms ' + info['url'];
      } else if (event === 'pageSwitchedHook') {
        line = event + ' ' + info['enabled'] + ' ' + info['url'];
      }
      this.lines = [line].concat(this.lines.slice(0, KEPT - 1));
      this.changed();
    };
  }

  start(): void {
    if (!this.turnedOff && !this.isOn) {
      this.set(true);
    }
  }

  set(on: boolean): void {
    this.isOn = on;
    this.turnedOff = !on;
    if (!on) {
      this.lines = [];
    }
    this.install(on ? this.handler : null);
    this.changed();
  }

  private changed(): void {
    const listener = this.onChange;
    if (listener !== null) {
      listener();
    }
  }
}
