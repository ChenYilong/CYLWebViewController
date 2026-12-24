import { NativeModules, Platform } from 'react-native';

/**
 * [EN] The native side of `CYLWebViewHostControl` (`NativeModules.CYLWebViewHostControl`, Android only).
 * [CN] `CYLWebViewHostControl` 的原生侧（`NativeModules.CYLWebViewHostControl`，仅 Android）。
 */
type CYLWebViewHostControlNative = {
  getState(): Promise<{ ajaxHook: boolean; webViewPool: boolean }>;
  getAllowedOriginRules?: () => Promise<string[]>;
  setAjaxHookIncludedPageRules?: (rules: string[]) => Promise<void>;
  setAjaxHookExcludedPageRules?: (rules: string[]) => Promise<void>;
  setAjaxHook(enabled: boolean): Promise<void>;
  setUsesWebViewPool(enabled: boolean): Promise<void>;
  evaluateJavaScript(urlPrefix: string, script: string): Promise<string | null>;
};

const native: CYLWebViewHostControlNative | undefined =
  Platform.OS === 'android' ? (NativeModules.CYLWebViewHostControl as CYLWebViewHostControlNative | undefined) : undefined;

/**
 * [EN] JavaScript access to the host settings of the Android core (used by the example's Test panel, docs/Example-Test-Panel.md).
 *      Without a native side (other platforms) `getState` reports both switches off and `evaluateJavaScript` rejects.
 * [CN] 从 JavaScript 访问 Android 核心的宿主设置（供示例的测试面板使用，见 docs/Example-Test-Panel.md）。
 *      没有原生侧（其他平台）时 `getState` 报告两个开关都为关，`evaluateJavaScript` 会 reject。
 */
export const CYLWebViewHostControl = {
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
   *      from the next page that is loaded. No effect without the Android native module.
   * [CN] Ajax hook 生效的页面，以来源规则表示，名称、语法与默认值（`*`）与 iOS 相同。每个 frame 按自身的源匹配。对所有 WebView 生效；
   *      修改自下一个加载的页面起生效。没有 Android 原生模块时无效果。
   */
  setAjaxHookIncludedPageRules: async (rules: string[]): Promise<void> => {
    await native?.setAjaxHookIncludedPageRules?.(rules);
  },
  /** [EN] The pages the Ajax hook is off for, whatever the included rules say. Default empty. [CN] 无论包含规则如何都关闭 hook 的页面。默认为空。 */
  setAjaxHookExcludedPageRules: async (rules: string[]): Promise<void> => {
    await native?.setAjaxHookExcludedPageRules?.(rules);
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
};
