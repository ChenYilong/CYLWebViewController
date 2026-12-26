// [EN] Plain TypeScript with no ArkUI or ArkWeb import, so `node --test` runs it (test/CYLWebViewPageLifecycle.test.mjs).
// [CN] 纯 TypeScript，不导入 ArkUI 与 ArkWeb，因此 `node --test` 可以运行（test/CYLWebViewPageLifecycle.test.mjs）。

/** [EN] Android's `REBUILD_QUIET_MILLIS`. [CN] 即 Android 的 `REBUILD_QUIET_MILLIS`。 */
export const CYL_RENDER_RELOAD_QUIET_MS = 10000;

/**
 * [EN] Whether a page whose render process ended is loaded again: not when the last loss (`last`, 0: none) was a moment
 *      before `now`, so a page that ends its process on every load does not loop.
 * [CN] 渲染进程退出的页面是否重新加载：若上一次退出（`last`，0 表示没有）就发生在 `now` 之前不久则不加载，避免
 *      “每次加载都使进程退出”的页面造成死循环。
 */
export function cylRenderReloadAllowed(last: number, now: number): boolean {
  return last === 0 || now - last >= CYL_RENDER_RELOAD_QUIET_MS;
}

/**
 * [EN] One page shown in the web view, from the start of its load until the next page starts or the web view goes away
 *      (Android: `CYLWebViewPage`). It is the owner CYLDeallocBlockExecutor's registry is asked for: what is registered
 *      on it lives as long as the page. `index` is 0 before the first page start and one more for every page start (a
 *      reload is a new page).
 * [CN] WebView 中展示的一个页面：从开始加载，到下一个页面开始加载或 WebView 消失为止（Android：`CYLWebViewPage`）。它是向
 *      CYLDeallocBlockExecutor 取注册表时的 owner：注册在它上面的内容与该页面同寿命。`index`：第一次页面开始之前为 0，
 *      每次页面开始加载加一（刷新也算新页面）。
 */
export class CYLWebViewPage {
  readonly index: number;

  constructor(index: number) {
    this.index = index;
  }
}

/**
 * [EN] The teardown blocks of a page, as `CYLWebViewPageLifecycle` needs them. `cylWebViewPageLifecycle()`
 *      (CYLWebViewContainer.ets) gives the one that calls CYLDeallocBlockExecutor's `LifecycleRegistry.of(page)`:
 *      `blockCount`, `addDeallocCallback`, `cancelDeallocCallback`, `runDealloc`. It is an interface because this file
 *      cannot import an ArkTS module, and so that the tests run with and without the library.
 * [CN] `CYLWebViewPageLifecycle` 所需的页面 teardown block 操作。`cylWebViewPageLifecycle()`（CYLWebViewContainer.ets）提供
 *      调用 CYLDeallocBlockExecutor `LifecycleRegistry.of(page)` 的实现：`blockCount`、`addDeallocCallback`、
 *      `cancelDeallocCallback`、`runDealloc`。之所以是接口：本文件不能导入 ArkTS 模块，且测试需在有无该库时都能运行。
 */
export interface CYLWebViewPageCleanups {
  /** [EN] How many cleanups wait for `page` to go away. [CN] 等待 `page` 离开的清理动作数量。 */
  count(page: CYLWebViewPage): number;
  /**
   * [EN] Adds a cleanup of `page`; with a key it replaces the one added before under that key. Returns its identifier.
   * [CN] 为 `page` 添加清理动作；带 key 时替换此前以同一 key 添加的那个。返回其标识。
   */
  add(page: CYLWebViewPage, cleanup: () => void, key: string | undefined): number;
  /** [EN] Removes one cleanup of `page` without running it; true when one was removed. [CN] 移除 `page` 的一个清理动作且不执行；确有移除时返回 true。 */
  cancel(page: CYLWebViewPage, identifier: number): boolean;
  /** [EN] Runs the cleanups of `page` in the order they were added, once. [CN] 按添加顺序执行 `page` 的清理动作，仅一次。 */
  run(page: CYLWebViewPage): void;
}

/**
 * [EN] The lifecycle of the pages of one web view, kept with CYLDeallocBlockExecutor (docs/instructions/lifecycle.md,
 *      rule 5; Android: `CYLWebViewPageLifecycle`): a cleanup registered for the current page is a teardown block of
 *      that page's registry, and it runs once when the page goes away: a navigation or a reload (`pageStarted`) or the
 *      end of the web view (`destroy`). `CYLWebViewContainer` calls both; an app only adds and cancels cleanups.
 *      Create one with `cylWebViewPageLifecycle()`.
 * [CN] 一个 WebView 中各页面的生命周期，交由 CYLDeallocBlockExecutor 管理（docs/instructions/lifecycle.md 规则 5；
 *      Android：`CYLWebViewPageLifecycle`）：为当前页面注册的清理动作即该页面注册表的 teardown block，在页面离开时执行一次：
 *      导航或刷新（`pageStarted`），或 WebView 结束（`destroy`）。两者均由 `CYLWebViewContainer` 调用；应用只需添加与取消清理动作。
 *      用 `cylWebViewPageLifecycle()` 创建。
 */
export class CYLWebViewPageLifecycle {
  private cleanups: CYLWebViewPageCleanups;
  // [EN] Held strongly here: the registry holds its owner weakly. [CN] 这里强引用：注册表对 owner 只持弱引用。
  private page: CYLWebViewPage = new CYLWebViewPage(0);
  private destroyed: boolean = false;

  constructor(cleanups: CYLWebViewPageCleanups) {
    this.cleanups = cleanups;
  }

  /** [EN] The page that is shown. [CN] 当前展示的页面。 */
  get currentPage(): CYLWebViewPage {
    return this.page;
  }

  /** [EN] True after `destroy`. [CN] 调用 `destroy` 之后为 true。 */
  get isDestroyed(): boolean {
    return this.destroyed;
  }

  /** [EN] How many cleanups wait for the current page to go away. [CN] 等待当前页面离开的清理动作数量。 */
  get pageCleanupCount(): number {
    return this.destroyed ? 0 : this.cleanups.count(this.page);
  }

  /**
   * [EN] Registers `cleanup` for the current page; it runs once, when that page goes away. With a `key`, it replaces
   *      the cleanup registered before under that key for this page. Returns the identifier for `cancelPageCleanup`.
   *      After `destroy` there is no page: `cleanup` runs at once and 0 is returned.
   * [CN] 为当前页面注册 `cleanup`；在该页面离开时执行一次。带 `key` 时替换本页面此前以同一 key 注册的清理动作。
   *      返回可用于 `cancelPageCleanup` 的标识。`destroy` 之后已没有页面：`cleanup` 立即执行，返回 0。
   */
  addPageCleanup(cleanup: () => void, key?: string): number {
    if (this.destroyed) {
      cleanup();
      return 0;
    }
    return this.cleanups.add(this.page, cleanup, key);
  }

  /** [EN] Removes a cleanup of the current page without running it; true when one was removed. [CN] 移除当前页面的一个清理动作且不执行；确有移除时返回 true。 */
  cancelPageCleanup(identifier: number): boolean {
    return !this.destroyed && this.cleanups.cancel(this.page, identifier);
  }

  /**
   * [EN] A page starts to load (a navigation or a reload): the cleanups of the page before it run, in the order they
   *      were registered, then `currentPage` is the new page. Call it from `Web.onPageBegin`.
   * [CN] 页面开始加载（导航或刷新）：先按注册顺序执行上一个页面的清理动作，然后 `currentPage` 变为新页面。在 `Web.onPageBegin` 中调用。
   */
  pageStarted(): void {
    if (this.destroyed) {
      return;
    }
    this.cleanups.run(this.page);
    this.page = new CYLWebViewPage(this.page.index + 1);
  }

  /**
   * [EN] The web view goes away: the cleanups of the current page run. Call it from `aboutToDisappear`.
   * [CN] WebView 消失：执行当前页面的清理动作。在 `aboutToDisappear` 中调用。
   */
  destroy(): void {
    if (this.destroyed) {
      return;
    }
    this.cleanups.run(this.page);
    this.destroyed = true;
  }
}

/**
 * [EN] Whether a main frame answer of [status] keeps the page the server sent (`keepsServerErrorPage`): 401, 403 and 404 only,
 *      and not an answer with `Content-Length: 0`, which has no page.
 * [CN] 主 frame 的 [status] 应答是否保留服务器发来的页面（`keepsServerErrorPage`）：仅 401、403、404，且 `Content-Length: 0`
 *      的应答没有页面，不保留。
 */
export function cylKeepsServerPage(keeps: boolean, status: number, contentLength: string | undefined): boolean {
  return keeps && (status === 401 || status === 403 || status === 404) && (contentLength === undefined || contentLength.trim() !== '0');
}
