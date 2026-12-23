/**
 * [EN] The native side of `CYLWebViewHttpDns` (`NativeModules.CYLWebViewHttpDns`, Android only).
 * [CN] `CYLWebViewHttpDns` 的原生侧（`NativeModules.CYLWebViewHttpDns`，仅 Android）。
 */
export type CYLWebViewHttpDnsNative = {
  enable(hostMappings: Record<string, string>): Promise<boolean>;
  setHostMappings(hostMappings: Record<string, string>): Promise<void>;
  disable(): Promise<void>;
  isEnabled(): Promise<boolean>;
  setFallbackToSystemDns?(value: boolean): Promise<void>;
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
   * [EN] Whether a host without a mapping, or whose mapped IPs all fail, is looked up with the system DNS (default true). Set false when a polluted or
   *      wrong answer must fail visibly instead of being hidden by the system DNS (DNS case B of docs/Example-DNS-Pollution.md). It reaches the running
   *      proxy and one started later, and stays after `disable` and `enable`. Android: `CYLWebViewHttpDns.fallbackToSystemDns`; no effect without a native side.
   * [CN] 没有映射的域名，或映射的 IP 全部失败时，是否改用系统 DNS 解析（默认 true）。需要让被污染或错误的答案明确失败、而不被系统 DNS 掩盖时设为 false
   *      （docs/Example-DNS-Pollution.md 的 DNS 用例 B）。立即作用于正在运行的代理，也作用于之后启动的代理，`disable` 与 `enable` 之后保持不变。
   *      Android：`CYLWebViewHttpDns.fallbackToSystemDns`；没有原生侧时无效果。
   */
  setFallbackToSystemDns(value: boolean): Promise<void>;
  /**
   * [EN] The value this API last set (true before any call): the native side has no getter. A caller that changes the flag for a while
   *      reads it first and puts it back afterwards (the example panel does).
   * [CN] 本 API 最近一次设置的值（尚未调用时为 true）：原生侧没有读取方法。临时修改该开关的调用方先读取，之后恢复（示例面板就是这样做的）。
   */
  fallbackToSystemDns(): boolean;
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
  // [EN] The last value this API set (the native side has no getter); `enable` puts it back when it fails (review of #65).
  // [CN] 本 API 最近一次设置的值（原生侧没有读取方法）；`enable` 失败时恢复它（#65 评审）。
  let fallback = true;
  const hasFlag = (): boolean => typeof native?.setFallbackToSystemDns === 'function';
  const setFlag = async (value: boolean): Promise<void> => {
    if (!hasFlag()) {
      return; // [EN] older native module: nothing to set. [CN] 旧原生模块：无可设置。
    }
    await native!.setFallbackToSystemDns!(value);
    fallback = value;
  };
  return {
    enable: async (hostMappings, options) => {
      if (!native) {
        return false;
      }
      const previous = fallback;
      const asked = options?.fallbackToSystemDns;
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
    fallbackToSystemDns: () => fallback,
    setHostMappings: async (hostMappings) => {
      await native?.setHostMappings(hostMappings);
    },
    disable: async () => {
      await native?.disable();
    },
    isEnabled: async () => (native ? await native.isEnabled() : false),
  };
}
