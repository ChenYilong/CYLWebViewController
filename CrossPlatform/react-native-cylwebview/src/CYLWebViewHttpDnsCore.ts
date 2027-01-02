/**
 * [EN] The native side of `CYLWebViewHttpDns` (`NativeModules.CYLWebViewHttpDns`, Android and iOS).
 * [CN] `CYLWebViewHttpDns` 的原生侧（`NativeModules.CYLWebViewHttpDns`，Android 与 iOS）。
 */
export type CYLWebViewHttpDnsNative = {
  enable(hostMappings: Record<string, string>): Promise<boolean>;
  setHostMappings(hostMappings: Record<string, string>): Promise<void>;
  disable(): Promise<void>;
  isEnabled(): Promise<boolean>;
  getFallbackToSystemDns?: () => Promise<boolean>;
  setFallbackToSystemDns?(value: boolean): Promise<void>;
  setHostAddresses?(hostAddresses: Record<string, string[]>): Promise<void>;
  // [EN] A map, so that null arrives as null. [CN] 使用 map，使 null 原样到达。
  setConnectTimeoutMillis?(options: { connectTimeoutMillis: number | null }): Promise<void>;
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
  enable(hostMappings: Record<string, string>, options?: { fallbackToSystemDns?: boolean }): Promise<boolean>;
  /**
   * [EN] Whether a mapped host whose IPs all fail is looked up with the system DNS (default true). Set false when a wrong mapping must fail visibly
   *      instead of being hidden by the system DNS (DNS case B of docs/Example-DNS-Pollution.md). A host without a mapping is resolved by the system
   *      DNS either way. It reaches the running
   *      proxy and one started later, and stays after `disable` and `enable`. Android: `CYLWebViewHttpDns.fallbackToSystemDns`; no effect without a native side.
   * [CN] 有映射且 IP 全部失败的域名，是否改用系统 DNS 解析（默认 true）。需要让错误的映射明确失败、而不被系统 DNS 掩盖时设为 false
   *      （docs/Example-DNS-Pollution.md 的 DNS 用例 B）。没有映射的域名无论如何都由系统 DNS 解析。立即作用于正在运行的代理，也作用于之后启动的代理，`disable` 与 `enable` 之后保持不变。
   *      Android：`CYLWebViewHttpDns.fallbackToSystemDns`；没有原生侧时无效果。
   */
  setFallbackToSystemDns(value: boolean): Promise<void>;
  /**
   * [EN] The native value; with an older native module without the getter, the value this API last set (true before any call). A caller that
   *      changes the flag for a while reads it first and puts it back afterwards (the example panel does).
   * [CN] 原生侧的值；旧原生模块没有读取方法时为本 API 最近一次设置的值（尚未调用时为 true）。临时修改该开关的调用方先读取，之后恢复（示例面板就是这样做的）。
   */
  fallbackToSystemDns(): Promise<boolean>;
  /** [EN] Replaces the mappings; no effect while disabled. [CN] 替换映射；未启用时无效。 */
  setHostMappings(hostMappings: Record<string, string>): Promise<void>;
  /**
   * [EN] Several IP literals per host, in order of preference: the next is tried when a connection fails. Replaces the
   *      mappings; no effect while disabled, without a native side or with an older one. Android: `CYLWebViewHttpDns.setHostAddresses`.
   * [CN] 每个域名的多个 IP 字面量（按优先顺序）：连接失败时尝试下一个。会替换映射；未启用时、没有原生侧或原生侧较旧时无效。
   *      Android：`CYLWebViewHttpDns.setHostAddresses`。
   */
  setHostAddresses(hostAddresses: Record<string, string[]>): Promise<void>;
  /**
   * [EN] How long the proxy waits for a connection, in milliseconds; null is the default of the core (10000). It reaches the
   *      running proxy and one started later. Android: `CYLWebViewHttpDns.connectTimeoutMillis`; no effect without a native side.
   * [CN] 代理建立连接的超时（毫秒）；null 为核心默认值（10000）。作用于正在运行的代理以及之后启动的代理。
   *      Android：`CYLWebViewHttpDns.connectTimeoutMillis`；没有原生侧时无效果。
   */
  setConnectTimeoutMillis(value: number | null): Promise<void>;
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
  // [EN] The last value this API set, for a native module without the getter. [CN] 本 API 最近一次设置的值，用于没有读取方法的原生模块。
  let fallback = true;
  const hasFlag = (): boolean => typeof native?.setFallbackToSystemDns === 'function';
  const setFlag = async (value: boolean): Promise<void> => {
    if (!hasFlag()) {
      return; // [EN] older native module: nothing to set. [CN] 旧原生模块：无可设置。
    }
    await native!.setFallbackToSystemDns!(value);
    fallback = value;
  };
  const readFlag = async (): Promise<boolean> =>
    typeof native?.getFallbackToSystemDns === 'function' ? native.getFallbackToSystemDns() : fallback;
  return {
    enable: async (hostMappings, options) => {
      if (!native) {
        return false;
      }
      const asked = options?.fallbackToSystemDns;
      // [EN] Read only when it may have to be put back (review of #65). [CN] 仅在可能需要恢复时读取（#65 评审）。
      const previous = asked === undefined ? fallback : await readFlag();
      if (asked !== undefined) {
        await setFlag(asked);
      }
      try {
        const started = await native.enable(hostMappings);
        if (!started && asked !== undefined) {
          await setFlag(previous);
        }
        return started;
      } catch (error) {
        if (asked !== undefined) {
          await setFlag(previous).catch(() => {});
        }
        throw error;
      }
    },
    setFallbackToSystemDns: async (value) => {
      await setFlag(value);
    },
    fallbackToSystemDns: readFlag,
    setHostMappings: async (hostMappings) => {
      await native?.setHostMappings(hostMappings);
    },
    setHostAddresses: async (hostAddresses) => {
      await native?.setHostAddresses?.(hostAddresses);
    },
    setConnectTimeoutMillis: async (value) => {
      await native?.setConnectTimeoutMillis?.({ connectTimeoutMillis: value });
    },
    disable: async () => {
      await native?.disable();
    },
    isEnabled: async () => (native ? await native.isEnabled() : false),
  };
}
