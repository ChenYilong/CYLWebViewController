// [EN] Plain TypeScript with no ArkUI or ArkWeb import, so `node --test` runs it (test/CYLWebViewAddress.test.mjs).
// [CN] 纯 TypeScript，不导入 ArkUI 与 ArkWeb，因此 `node --test` 可以运行（test/CYLWebViewAddress.test.mjs）。

/**
 * [EN] Turns what the user typed in the address field into the address to load (Android: `CYLWebViewActivity.addressForInput`).
 *      A text without a scheme gets one: http for this machine (localhost, 127.0.0.1), https otherwise. The text is
 *      trimmed first. CYLSearchBarView has no API for it yet (docs/Lifecycle.md, gaps).
 * [CN] 把用户在地址栏输入的文本变为要加载的地址（Android：`CYLWebViewActivity.addressForInput`）。没有协议的文本会补上协议：
 *      本机（localhost、127.0.0.1）用 http，其余用 https。先去掉首尾空白。CYLSearchBarView 暂无对应 API（见 docs/Lifecycle.md 的缺口）。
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
