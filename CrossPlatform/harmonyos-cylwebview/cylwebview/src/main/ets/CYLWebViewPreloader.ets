// [EN] The "web view pool" of HarmonyOS: what ArkWeb offers to have a page ready sooner (see `CYLWebViewPoolPolicy.ts` for why it is
//      not a pool of instances). All calls are static, refuse bad input with a reason instead of throwing, and do nothing
//      while `isEnabled` is false (the switch `webViewPool`).
//      UNVERIFIED: static code from the ArkWeb reference (`WebviewController.initializeWebEngine`, `prepareForPageLoad`,
//      `prefetchPage`), compiled (`hvigorw assembleHap`, 2026-12-19) but not run on a device (docs/HarmonyOS-Pool-HostMapping.md).
// [CN] 鸿蒙的“WebView 池”：ArkWeb 提供的让页面更快就绪的能力（为何不是实例池见 `CYLWebViewPoolPolicy.ts`）。所有调用均为静态，
//      对错误输入返回原因而不抛出，`isEnabled` 为 false（开关 `webViewPool`）时什么都不做。
//      未验证：依据 ArkWeb 参考文档的静态代码，已编译（`hvigorw assembleHap`，2026-12-19），未在设备上运行（docs/HarmonyOS-Pool-HostMapping.md）。
import { webview } from '@kit.ArkWeb';
import { BusinessError } from '@kit.BasicServicesKit';
import { CYLPrefetchGate, cylPreconnectSockets, cylPreloadableUrl } from './CYLWebViewPoolPolicy';

export class CYLWebViewPreloader {
  /** [EN] The switch. Off by default, as on Android (`usesWebViewPool`). [CN] 开关。默认关闭，与 Android（`usesWebViewPool`）相同。 */
  static isEnabled: boolean = false;
  private static engineReady: boolean = false;
  private static gate: CYLPrefetchGate = new CYLPrefetchGate();

  /**
   * [EN] Loads the web engine's library before the first Web component (once per process; call it in `onCreate` of the
   *      ability, on the main thread, never on a worker). Returns null when done, else the reason.
   * [CN] 在第一个 Web 组件之前加载网络引擎库（每个进程一次；在 ability 的 `onCreate` 中于主线程调用，不要在工作线程）。完成返回 null，否则返回原因。
   */
  static warmUp(): string | null {
    if (!CYLWebViewPreloader.isEnabled) {
      return 'webViewPool is off';
    }
    if (CYLWebViewPreloader.engineReady) {
      return null;
    }
    try {
      webview.WebviewController.initializeWebEngine();
      CYLWebViewPreloader.engineReady = true;
      return null;
    } catch (error) {
      return 'initializeWebEngine failed: ' + (error as BusinessError).message;
    }
  }

  /**
   * [EN] DNS and socket set-up for a URL before it is loaded (`prepareForPageLoad`): 1 to 6 sockets.
   * [CN] 在加载 URL 之前完成 DNS 与 socket 建立（`prepareForPageLoad`）：1 到 6 个 socket。
   */
  static preconnect(url: string, sockets: number = 2): string | null {
    if (!CYLWebViewPreloader.isEnabled) {
      return 'webViewPool is off';
    }
    if (!cylPreloadableUrl(url)) {
      return 'not an http(s) URL';
    }
    try {
      webview.WebviewController.prepareForPageLoad(url, true, cylPreconnectSockets(sockets));
      return null;
    } catch (error) {
      return 'prepareForPageLoad failed: ' + (error as BusinessError).message;
    }
  }

  /**
   * [EN] Downloads the resources of a page in the background (`prefetchPage`) so the next load of it takes them from the cache
   *      (about 5 minutes). The controller must be attached to a Web component.
   * [CN] 在后台下载页面资源（`prefetchPage`），下一次加载时从缓存读取（约 5 分钟）。controller 必须已绑定到 Web 组件。
   */
  static prefetch(controller: webview.WebviewController, url: string): string | null {
    if (!CYLWebViewPreloader.isEnabled) {
      return 'webViewPool is off';
    }
    const refusal = CYLWebViewPreloader.gate.tryPrefetch(url, Date.now());
    if (refusal !== null) {
      return refusal;
    }
    try {
      controller.prefetchPage(url);
      return null;
    } catch (error) {
      return 'prefetchPage failed: ' + (error as BusinessError).message;
    }
  }

  /** [EN] Switch off: forget what was prefetched. [CN] 关闭时：忘记已预取的内容。 */
  static disable(): void {
    CYLWebViewPreloader.isEnabled = false;
    CYLWebViewPreloader.gate.reset();
  }
}
