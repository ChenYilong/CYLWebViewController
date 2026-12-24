/**
 * [EN] Origins as the web view reports the calling frame. `frameOrigin` of an answer is where the script may pass it on:
 *      "null" (nowhere) without an origin and for `file:`.
 * [CN] WebView 报告的调用 frame 的源。应答中的 `frameOrigin` 指明脚本可把它转给哪个源：没有源以及 `file:` 时为 "null"（不转发）。
 */

/** [EN] A `blob:` address has the origin of the address inside it. [CN] `blob:` 地址的源是其内部地址的源。 */
export function cylPageOf(address: string | null): string {
  const text = address ?? '';
  return text.toLowerCase().startsWith('blob:') ? text.substring('blob:'.length) : text;
}

/** [EN] The `Origin` header of a page: no default port; null without a host. [CN] 页面的 `Origin` 请求头：不写默认端口；没有主机时为 null。 */
export function cylOriginHeaderOf(url: string | null | undefined): string | null {
  const m = /^([a-zA-Z][a-zA-Z0-9+.-]*):\/\/(?:[^/?#@]*@)?(\[[^\]]+\]|[^/?#:]+)(?::(\d+))?/.exec(url ?? '');
  if (m === null) {
    return null;
  }
  const scheme = m[1].toLowerCase();
  const isDefault = (scheme === 'http' && m[3] === '80') || (scheme === 'https' && m[3] === '443');
  return m[3] !== undefined && !isDefault ? scheme + '://' + m[2].toLowerCase() + ':' + m[3] : scheme + '://' + m[2].toLowerCase();
}

export function cylFrameOriginOf(address: string | null): string {
  const page = cylPageOf(address);
  // [EN] ArkWeb reports only the address: an `about:` frame has its parent's origin, which the script knows.
  // [CN] ArkWeb 只报告地址：`about:` frame 的源即父页面的源，由脚本得知。
  if (page.toLowerCase().startsWith('about:')) {
    return 'about:';
  }
  // [EN] A custom scheme page without a host (`myapp:///a`): the script sees `myapp://`. It only names the frame the
  //      answer is for; the CORS origin of such a page stays "null".
  // [CN] 不含主机的自定义 scheme 页面（`myapp:///a`）：脚本看到的是 `myapp://`。它只用于指明应答所属的 frame；
  //      该页面的 CORS 源仍为 "null"。
  const hostless = /^([a-z][a-z0-9+.-]*):\/\/(?:[/?#]|$)/i.exec(page);
  if (hostless !== null && !['http', 'https', 'file', 'data', 'blob', 'about'].includes(hostless[1].toLowerCase())) {
    return hostless[1].toLowerCase() + '://';
  }
  return page.toLowerCase().startsWith('file:') ? 'null' : cylOriginHeaderOf(page) ?? 'null';
}
