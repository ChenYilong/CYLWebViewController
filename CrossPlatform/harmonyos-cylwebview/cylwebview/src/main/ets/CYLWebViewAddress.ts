// [EN] Plain TypeScript with no ArkUI or ArkWeb import, so `node --test` runs it (test/CYLWebViewAddress.test.mjs).
// [CN] 纯 TypeScript，不导入 ArkUI 与 ArkWeb，因此 `node --test` 可以运行（test/CYLWebViewAddress.test.mjs）。

/**
 * [EN] Turns what the user typed in the address field into the address to load (Android: `CYLWebViewActivity.addressForInput`).
 *      A text without a scheme gets one: http for this machine (localhost, 127.0.0.1), https otherwise. The text is
 *      trimmed first. Since CYLSearchViewController 4b8e0123 the container's default is the library's
 *      CYLSearchURLCompletion.completedURL; this function stays exported, with its node tests, for apps that pass it as addressForInput.
 *      Here *.localhost names, and every IP literal except 127.0.0.1, get https.
 * [CN] 把用户在地址栏输入的文本变为要加载的地址（Android：`CYLWebViewActivity.addressForInput`）。没有协议的文本会补上协议：
 *      本机（localhost、127.0.0.1）用 http，其余用 https。先去掉首尾空白。自 CYLSearchViewController 4b8e0123 起，容器默认使用库的 CYLSearchURLCompletion.completedURL；本函数连同其 node 测试
 *      仍然导出，供把它作为 addressForInput 传入的应用使用。本函数对 *.localhost 名称以及 127.0.0.1 以外的所有 IP 字面量补 https。
 */
export function cylAddressForInput(text: string): string {
  const trimmed = text.trim();
  if (/^[A-Za-z][A-Za-z0-9+.-]*:\/\//.test(trimmed)) {
    return trimmed;
  }
  if (/^(localhost|127\.0\.0\.1)([:\/]|$)/.test(trimmed)) {
    return 'http://' + trimmed;
  }
  return 'https://' + trimmed;
}

/**
 * [EN] Whether a committed navigation is the top page's. `Web.onRefreshAccessedHistory` also fires when a frame inside
 *      the page commits (seen on the emulator: an iframe of another origin), with the frame's URL, and its event has
 *      no main-frame flag. `committed` is the event's URL, `topPage` is `WebviewController.getUrl()` at that moment
 *      (the address of the top page). An empty or undefined `topPage` (the controller could not be asked) is true:
 *      the event is all there is.
 * [CN] 已提交的导航是否属于顶层页面。页面内的 frame 提交导航时 `Web.onRefreshAccessedHistory` 也会触发（模拟器上确认：
 *      另一个来源的 iframe），事件中是 frame 的 URL，且没有主 frame 标志。`committed` 为事件的 URL，`topPage` 为当时的
 *      `WebviewController.getUrl()`（顶层页面的地址）。`topPage` 为空或 undefined（无法询问 controller）时返回 true：只能以事件为准。
 */
export function cylIsTopPageAddress(committed: string, topPage: string | undefined): boolean {
  return topPage === undefined || topPage.length === 0 || committed === topPage;
}

/**
 * [EN] Whether a back or forward button of the address field is enabled: the answer of the web controller
 *      (`WebviewController.accessBackward()` / `accessForward()`, given as `ask`), and false when it cannot be asked
 *      (it throws while no Web component is attached). So a button is never enabled without a history entry behind it.
 * [CN] 地址栏的后退或前进按钮是否可用：即 web controller 的回答（`WebviewController.accessBackward()` /
 *      `accessForward()`，以 `ask` 传入）；无法询问时（未绑定 Web 组件时会抛出异常）为 false。因此没有历史记录时按钮不会可用。
 */
export function cylHistoryStepAllowed(ask: () => boolean): boolean {
  try {
    return ask() === true;
  } catch (error) {
    return false;
  }
}

/**
 * [EN] A text that is equal for two `src` values of `CYLWebView` that name the same page. A string is itself; a resource
 *      (`$rawfile('web/index.html')`) is its JSON text: every evaluation of `$rawfile` gives a new object, so a parent
 *      that builds again (a colour mode change, for one) hands over another object for the same file, and comparing
 *      the objects would load the page again.
 * [CN] 对于指向同一页面的两个 `CYLWebView` `src` 值，返回相同的文本。字符串即其本身；资源（`$rawfile('web/index.html')`）
 *      为其 JSON 文本：每次执行 `$rawfile` 都得到新对象，父组件重新 build（例如深浅色切换）时会为同一文件传入另一个对象，
 *      若比较对象本身就会重新加载页面。
 */
export function cylSourceKey(src: string | object): string {
  return typeof src === 'string' ? src : JSON.stringify(src);
}
