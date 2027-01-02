/**
 * [EN] The native side of `CYLWebViewHostControl` (`NativeModules.CYLWebViewHostControl`, Android and iOS).
 * [CN] `CYLWebViewHostControl` 的原生侧（`NativeModules.CYLWebViewHostControl`，Android 与 iOS）。
 */
export type CYLWebViewHostControlNative = {
  getState(): Promise<{ ajaxHook: boolean; webViewPool: boolean }>;
  getAllowedOriginRules?: () => Promise<string[]>;
  setAjaxHookIncludedPageRules?: (rules: string[]) => Promise<void>;
  setAjaxHookExcludedPageRules?: (rules: string[]) => Promise<void>;
  setAjaxHook(enabled: boolean): Promise<void>;
  setAjaxHookEventHandlerEnabled?: (enabled: boolean) => Promise<void>;
  setUsesWebViewPool(enabled: boolean): Promise<void>;
  evaluateJavaScript(urlPrefix: string, script: string): Promise<string | null>;
};

/**
 * [EN] JavaScript access to the host settings of the Android core (used by the example's Test panel, docs/Example-Test-Panel.md).
 *      Without a native side (other platforms) `getState` reports both switches off and `evaluateJavaScript` rejects.
 * [CN] 从 JavaScript 访问 Android 核心的宿主设置（供示例的测试面板使用，见 docs/Example-Test-Panel.md）。
 *      没有原生侧（其他平台）时 `getState` 报告两个开关都为关，`evaluateJavaScript` 会 reject。
 */
/** [EN] Where the native side emits its events (`DeviceEventEmitter`). [CN] 原生侧发出事件的地方（`DeviceEventEmitter`）。 */
export type CYLWebViewHostControlEvents = {
  addListener(name: string, listener: (body: Record<string, unknown>) => void): { remove(): void };
};

export const createCYLWebViewHostControl = (
  native: CYLWebViewHostControlNative | undefined,
  events?: CYLWebViewHostControlEvents,
  subscriptions: { remove(): void }[] = []
) => ({
  /** [EN] The switches now: the Ajax hook (`CYLWebViewHost.config.enableAjaxHook`) and the pool (`CYLWebViewHost.usesWebViewPool`). [CN] 当前开关：Ajax hook 与复用池。 */
  getState: async (): Promise<{ ajaxHook: boolean; webViewPool: boolean }> =>
    native ? await native.getState() : { ajaxHook: false, webViewPool: false },
  /**
   * [EN] The origin rules in force: `CYLWebViewHost.config.allowedOriginRules`, those of the web views created from now on
   *      (`*`: every origin). Rejects without the Android native module: an empty list would say that no origin gets the bridge.
   * [CN] 当前生效的来源规则：`CYLWebViewHost.config.allowedOriginRules`，即此后创建的 WebView 所用规则（`*` 表示所有来源）。
   *      没有 Android 原生模块时 reject：空列表会表示任何来源都得不到桥。
   */
  getAllowedOriginRules: async (): Promise<string[]> => {
    if (!native?.getAllowedOriginRules) {
      throw new Error('getAllowedOriginRules needs the Android native module');
    }
    return await native.getAllowedOriginRules();
  },
  /**
   * [EN] `CYLJSBridgeEngine.isAjaxHookEnabled` of every live web view, and the setting of the web views created afterwards. Reload the page to see it.
   * [CN] 设置每个存活 WebView 的 `CYLJSBridgeEngine.isAjaxHookEnabled`，以及之后创建的 WebView 的设置。重新加载页面后生效。
   */
  setAjaxHook: async (enabled: boolean): Promise<void> => {
    await native?.setAjaxHook(enabled);
  },
  /**
   * [EN] The pages the Ajax hook works for, as origin rules ("*", "https://example.com", a "*." host, "https://"), with the
   *      name, syntax and default (`*`) of iOS. Each frame is matched by its own origin. For all web views; a change holds
   *      from the load after it: a page that is loading meanwhile may keep the old script until a reload. No effect without the Android native module.
   * [CN] Ajax hook 生效的页面，以来源规则表示，名称、语法与默认值（`*`）与 iOS 相同。每个 frame 按自身的源匹配。对所有 WebView 生效；
   *      修改自之后发起的加载起生效：修改时正在加载的页面可能沿用旧脚本，直到刷新。没有 Android 原生模块时无效果。
   */
  setAjaxHookIncludedPageRules: async (rules: string[]): Promise<void> => {
    await native?.setAjaxHookIncludedPageRules?.(rules);
  },
  /** [EN] The pages the Ajax hook is off for, whatever the included rules say. Default empty. [CN] 无论包含规则如何都关闭 hook 的页面。默认为空。 */
  setAjaxHookExcludedPageRules: async (rules: string[]): Promise<void> => {
    await native?.setAjaxHookExcludedPageRules?.(rules);
  },
  /**
   * [EN] Told about hooked requests, for the app's own log, with the names, fields and `(event, info)` shape of
   *      `ajaxHookEventHandler` of iOS; null stops it. Each hooked request ends in one of `requestFinished` (`method`,
   *      the final `url`, `status`, `size` in bytes of the body handed to the page, `time` in milliseconds; also for a
   *      status of 400 or more) and `requestFailed` (`url`, `error`); a request the page aborted in neither.
   *      `pageSwitchedHook` (`enabled`, `url`): a page switched its own hook. No headers, no cookies and no bodies. No effect without the Android native module.
   * [CN] 向 App 自己的日志报告被接管的请求，事件名、字段与 `(event, info)` 形式同 iOS 的 `ajaxHookEventHandler`；null 表示停止。
   *      每个被接管的请求以 `requestFinished`（`method`、最终 `url`、`status`、交给页面的 body 字节数 `size`、毫秒 `time`；
   *      状态码 400 及以上也算）或 `requestFailed`（`url`、`error`）之一结束；页面中止的请求两者都不上报。
   *      `pageSwitchedHook`（`enabled`、`url`）：页面切换了自己的 hook。不含请求头、Cookie 与 body。没有 Android 原生模块时无效果。
   */
  setAjaxHookEventHandler: async (
    handler: ((event: string, info: Record<string, unknown>) => void) | null
  ): Promise<void> => {
    if (!native?.setAjaxHookEventHandlerEnabled || !events) return;
    subscriptions.splice(0).forEach((subscription) => subscription.remove());
    if (handler) {
      subscriptions.push(
        events.addListener('CYLAjaxHookEvent', ({ event, ...info }) => handler(String(event), info))
      );
    }
    await native.setAjaxHookEventHandlerEnabled(handler !== null);
  },
  /** [EN] `CYLWebViewHost.usesWebViewPool`: read when a web view is created, so it applies to web views made afterwards. [CN] `CYLWebViewHost.usesWebViewPool`：创建 WebView 时读取，只对之后创建的 WebView 生效。 */
  setUsesWebViewPool: async (enabled: boolean): Promise<void> => {
    await native?.setUsesWebViewPool(enabled);
  },
  /**
   * [EN] Runs a JavaScript expression in the live web view whose address starts with `urlPrefix` and resolves its value
   *      (JSON decoded; `null` for undefined). Rejects when no web view shows such an address.
   * [CN] 在地址以 `urlPrefix` 开头的存活 WebView 中执行 JavaScript 表达式，返回其值（经 JSON 解码；undefined 为 `null`）。没有这样的 WebView 时 reject。
   */
  evaluateJavaScript: async (urlPrefix: string, script: string): Promise<unknown> => {
    if (!native) {
      throw new Error('evaluateJavaScript needs the Android native module');
    }
    const raw = await native.evaluateJavaScript(urlPrefix, script);
    return raw == null ? null : JSON.parse(raw);
  },
});
