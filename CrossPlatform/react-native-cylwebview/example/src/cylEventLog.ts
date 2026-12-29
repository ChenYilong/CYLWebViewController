/*
 * [EN] What the Test panel's switch `eventLog` shows: the newest hooked requests, from
 *      `CYLWebViewHostControl.setAjaxHookEventHandler`. On from the start, until it is switched off. It only watches, so a run
 *      and a Showcase demo leave it as it is.
 * [CN] 测试面板开关 `eventLog` 显示的内容：来自 `CYLWebViewHostControl.setAjaxHookEventHandler` 的最新被接管请求。启动即开启，
 *      直到被关闭。它只做观察，因此卡片运行与展示示例不会改动它。
 */
export type CYLEventControl = {
  setAjaxHookEventHandler(handler: ((event: string, info: Record<string, unknown>) => void) | null): Promise<void>;
};

const KEPT = 20;

export function createCYLEventLog(control: CYLEventControl) {
  let lines: string[] = [];
  let on = false;
  let turnedOff = false;
  const listeners = new Set<() => void>();
  const changed = () => listeners.forEach((listener) => listener());
  const add = (event: string, info: Record<string, unknown>) => {
    let line = `${event} ${info.url} ${info.error}`;
    if (event === 'requestFinished') {
      line = `${event} ${info.method} ${info.status} ${info.size} B ${info.time} ms ${info.url}`;
    } else if (event === 'pageSwitchedHook') {
      line = `${event} ${info.enabled} ${info.url}`;
    }
    lines = [line, ...lines.slice(0, KEPT - 1)];
    changed();
  };
  const set = async (value: boolean) => {
    on = value;
    turnedOff = !value;
    if (!value) {
      lines = [];
    }
    changed();
    await control.setAjaxHookEventHandler(value ? add : null);
  };
  return {
    /** [EN] Newest first. [CN] 最新的在前。 */
    lines: () => lines,
    isOn: () => on,
    set,
    start: async () => {
      if (!turnedOff) {
        await set(true);
      }
    },
    subscribe: (listener: () => void) => {
      listeners.add(listener);
      return () => {
        listeners.delete(listener);
      };
    },
  };
}
