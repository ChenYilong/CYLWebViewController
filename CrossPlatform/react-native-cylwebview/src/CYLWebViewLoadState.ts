/**
 * [EN] One step of a page load, as the native container reports it (`onLoadStateChange`). `finished` also follows
 *      `failed` on Android (`WebViewClient.onPageFinished`).
 * [CN] 原生容器报告的一次加载状态（`onLoadStateChange`）。在 Android 上 `failed` 之后也会有 `finished`（`WebViewClient.onPageFinished`）。
 */
export type CYLWebViewLoadState = {
  state: 'started' | 'progress' | 'finished' | 'failed';
  /** [EN] The address of the page; null with `progress`. [CN] 页面地址；`progress` 时为 null。 */
  url: string | null;
  /** [EN] 0 to 100, with `progress` only. [CN] 0 到 100，仅 `progress` 时有值。 */
  progress: number | null;
  /** [EN] What failed (`net::ERR_…` or `HTTP 404`), with `failed` only. [CN] 失败原因，仅 `failed` 时有值。 */
  description: string | null;
};

const states = ['started', 'progress', 'finished', 'failed'];

/**
 * [EN] Reads the native event (texts that do not apply are "", `progress` is always a number); null for an unknown `state`.
 * [CN] 解析原生事件（不适用的文本为 ""，`progress` 始终是数字）；`state` 未知时返回 null。
 */
export function cylWebViewLoadState(event: {
  state: string;
  url: string;
  progress: number;
  description: string;
}): CYLWebViewLoadState | null {
  if (!states.includes(event.state)) {
    return null;
  }
  const state = event.state as CYLWebViewLoadState['state'];
  return {
    state,
    url: event.url === '' ? null : event.url,
    progress: state === 'progress' ? event.progress : null,
    description: state === 'failed' && event.description !== '' ? event.description : null,
  };
}
