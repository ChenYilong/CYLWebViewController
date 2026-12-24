// [EN] The rules of the HarmonyOS preload ("pool") that need no ArkUI: which calls are allowed and when. ArkWeb has no
//      reusable Web instance to hand out (a Web component belongs to a page of the UI tree), so the HarmonyOS "pool" is what
//      the platform offers: engine start-up, socket preconnect (`prepareForPageLoad`, 1 to 6 sockets) and page prefetch
//      (`prefetchPage`: one URL, not twice within 500 ms, cached about 5 minutes). Read in the ArkWeb reference on 2026-12-18.
//      UNVERIFIED: compiled (`hvigorw assembleHap`, 2026-12-19), node-tested, not run on an emulator or a device
//      (docs/HarmonyOS-Pool-HostMapping.md).
// [CN] 鸿蒙预加载（“池”）中不依赖 ArkUI 的规则：哪些调用允许、何时允许。ArkWeb 没有可复用的 Web 实例可供取用（Web 组件属于 UI 树中的
//      页面），因此鸿蒙的“池”就是平台提供的能力：引擎启动、预连接（`prepareForPageLoad`，1 到 6 个 socket）、页面预取（`prefetchPage`：
//      只取一个 URL，500 毫秒内不得重复调用，缓存约 5 分钟）。依据 2026-12-18 的 ArkWeb 参考文档。
//      未验证：已编译（`hvigorw assembleHap`，2026-12-19），有 node 测试，未在模拟器或设备上运行
//      （docs/HarmonyOS-Pool-HostMapping.md）。

export const CYL_PREFETCH_MIN_INTERVAL_MS: number = 500;
export const CYL_PRECONNECT_MAX_SOCKETS: number = 6;
const MAX_URL_LENGTH: number = 2 * 1024 * 1024;

/** [EN] http or https only, within the length ArkWeb accepts (error 17100002 otherwise). [CN] 仅 http 或 https，且不超过 ArkWeb 接受的长度（否则错误 17100002）。 */
export function cylPreloadableUrl(url: string): boolean {
  return url.length <= MAX_URL_LENGTH && /^https?:\/\/[^/?#\s]+/i.test(url);
}

/** [EN] `numSockets` of `prepareForPageLoad` must be 1 to 6 (error 17100013 otherwise). [CN] `prepareForPageLoad` 的 `numSockets` 必须为 1 到 6（否则错误 17100013）。 */
export function cylPreconnectSockets(requested: number): number {
  if (!Number.isFinite(requested)) {
    return 1;
  }
  return Math.min(Math.max(Math.floor(requested), 1), CYL_PRECONNECT_MAX_SOCKETS);
}

/**
 * [EN] Decides whether a prefetch may run now. `now` is a millisecond clock (injected, so a test needs no timer). A call
 *      inside the interval, a URL that is not http(s), and the same URL while its cache entry is fresh are refused.
 * [CN] 判断现在能否预取。`now` 为毫秒时钟（注入，测试不需要定时器）。间隔内的调用、非 http(s) 的 URL、以及缓存仍新鲜的同一 URL 都被拒绝。
 */
export class CYLPrefetchGate {
  static readonly CACHE_MS: number = 5 * 60 * 1000;
  private lastCall: number = -Infinity;
  private fetchedAt: Map<string, number> = new Map<string, number>();

  /** [EN] Returns null when allowed (and records the call), else the reason. [CN] 允许时返回 null（并记录本次调用），否则返回原因。 */
  tryPrefetch(url: string, now: number): string | null {
    if (!cylPreloadableUrl(url)) {
      return 'not an http(s) URL';
    }
    if (now - this.lastCall < CYL_PREFETCH_MIN_INTERVAL_MS) {
      return 'prefetchPage cannot run twice within 500 ms';
    }
    const previous = this.fetchedAt.get(url);
    if (previous !== undefined && now - previous < CYLPrefetchGate.CACHE_MS) {
      return 'already prefetched, the cache entry is still fresh';
    }
    this.lastCall = now;
    this.fetchedAt.set(url, now);
    return null;
  }

  /** [EN] Forgets what was prefetched (after `clearPrefetchedResource`, or when the switch goes off). [CN] 忘记已预取的内容。 */
  reset(): void {
    this.lastCall = -Infinity;
    this.fetchedAt.clear();
  }
}
