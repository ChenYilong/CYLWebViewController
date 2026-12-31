// [EN] Plain TypeScript with no ArkUI or ArkWeb import, so `node --test` runs it (test/CYLWebViewAddress.test.mjs).
// [CN] 纯 TypeScript，不导入 ArkUI 与 ArkWeb，因此 `node --test` 可以运行（test/CYLWebViewAddress.test.mjs）。

/**
 * [EN] Turns what the user typed in the address field into the address to load, by the shared rule of the address field
 *      (CYLSearchViewController's `CYLSearchURLCompletion.completedURL`, the container's default): surrounding spaces are removed; an
 *      empty text stays empty; a text with a scheme stays; any other (also `//host`) gets http for localhost, *.localhost and every
 *      IP literal, else https. Repeated here as plain TypeScript for apps and node tests that use it without the field.
 * [CN] 按地址栏的共用规则（CYLSearchViewController 的 `CYLSearchURLCompletion.completedURL`，即容器默认值）把用户输入的文本变为要加载的地址：
 *      去掉首尾空白；空文本仍为空；带协议的文本保持原样；其他（含 `//host`）对 localhost、*.localhost 与所有 IP 字面量补 http，其余补 https。
 *      这里以纯 TypeScript 重复实现，供不使用地址栏的应用与 node 测试使用。
 */
export function cylAddressForInput(text: string): string {
  const trimmed = text.trim();
  if (trimmed === '' || cylHasScheme(trimmed)) {
    return trimmed;
  }
  const rest = trimmed.startsWith('//') ? trimmed.substring(2) : trimmed;
  return (cylIsLocalOrLiteralHost(cylHostOfInput(rest)) ? 'http://' : 'https://') + rest;
}

// [EN] `localhost:8765` is a host with a port, not a scheme. [CN] `localhost:8765` 是带端口的主机，不是协议。
function cylHasScheme(text: string): boolean {
  if (/^[A-Za-z][A-Za-z0-9+.-]*:\/\//.test(text)) {
    return true;
  }
  const prefix = /^[A-Za-z][A-Za-z0-9+.-]*:/.exec(text);
  return prefix !== null && !/^\d{1,5}([/?#][\s\S]*)?$/.test(text.substring(prefix[0].length));
}

// [EN] The host of a text without a scheme, without user information and port. [CN] 无协议文本中的主机，不含用户信息与端口。
function cylHostOfInput(text: string): string {
  const authority = text.split(/[/?#]/)[0];
  const host = authority.substring(authority.lastIndexOf('@') + 1);
  return host.startsWith('[') ? host.split(']')[0] + ']' : host.split(':')[0];
}

function cylIsLocalOrLiteralHost(host: string): boolean {
  const name = host.toLowerCase();
  return name === 'localhost' || name.endsWith('.localhost') || (name.startsWith('[') && name.endsWith(']')) ||
    cylIsIPv4(name);
}

function cylIsIPv4(name: string): boolean {
  const parts = name.split('.');
  return parts.length === 4 && parts.every((part: string): boolean => /^(25[0-5]|2[0-4]\d|1?\d?\d)$/.test(part));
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
