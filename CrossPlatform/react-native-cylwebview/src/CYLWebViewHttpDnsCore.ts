/**
 * [EN] The native side of `CYLWebViewHttpDns` (`NativeModules.CYLWebViewHttpDns`, Android only).
 * [CN] `CYLWebViewHttpDns` 的原生侧（`NativeModules.CYLWebViewHttpDns`，仅 Android）。
 */
export type CYLWebViewHttpDnsNative = {
  enable(hostMappings: Record<string, string>): Promise<boolean>;
  setHostMappings(hostMappings: Record<string, string>): Promise<void>;
  disable(): Promise<void>;
  isEnabled(): Promise<boolean>;
};

/**
 * [EN] Opt-in HTTPDNS / IP direct connection (Android: `CYLWebViewHttpDns` of the Android library, see
 *      docs/HTTPDNS-Android.md). Nothing starts until `enable` is called. The app supplies the HTTPDNS answers as IP
 *      literals; a host without a mapping uses the system DNS. Without a native side (other platforms) the calls do
 *      nothing and `enable` and `isEnabled` resolve to false.
 * [CN] 可选启用的 HTTPDNS / IP 直连（Android：Android 库的 `CYLWebViewHttpDns`，见 docs/HTTPDNS-Android.md）。
 *      调用 `enable` 前什么都不启动。HTTPDNS 的结果由 App 以 IP 字面量传入；没有映射的域名使用系统 DNS。
 *      没有原生侧（其他平台）时调用不做任何事，`enable` 与 `isEnabled` 返回 false。
 */
export type CYLWebViewHttpDns = {
  /**
   * [EN] Starts the proxy for every web view of the process. `hostMappings`: host name to IP literal. Resolves to false
   *      when this web view has no proxy override (nothing starts). Calling it again only replaces the mappings.
   * [CN] 为本进程所有 WebView 启动代理。`hostMappings`：域名到 IP 字面量。当前 WebView 不支持代理覆盖时返回 false（不启动任何东西）。
   *      再次调用只替换映射。
   */
  enable(hostMappings: Record<string, string>): Promise<boolean>;
  /** [EN] Replaces the mappings; no effect while disabled. [CN] 替换映射；未启用时无效。 */
  setHostMappings(hostMappings: Record<string, string>): Promise<void>;
  /** [EN] Stops the proxy and restores the default routing. [CN] 停止代理并恢复默认路由。 */
  disable(): Promise<void>;
  /** [EN] True while web views go through the proxy. [CN] WebView 的流量正经由代理时为 true。 */
  isEnabled(): Promise<boolean>;
};

/**
 * [EN] Builds the API on top of a native side, or on none.
 * [CN] 在原生侧之上（或没有原生侧）构建该 API。
 */
export function createCYLWebViewHttpDns(native: CYLWebViewHttpDnsNative | null | undefined): CYLWebViewHttpDns {
  return {
    enable: async (hostMappings) => (native ? await native.enable(hostMappings) : false),
    setHostMappings: async (hostMappings) => {
      await native?.setHostMappings(hostMappings);
    },
    disable: async () => {
      await native?.disable();
    },
    isEnabled: async () => (native ? await native.isEnabled() : false),
  };
}
