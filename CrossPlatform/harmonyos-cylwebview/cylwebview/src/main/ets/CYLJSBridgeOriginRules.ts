// [EN] Plain TypeScript with no ArkUI or ArkWeb import, so `node --test` runs it (test/CYLJSBridgeOriginRules.test.mjs).
// [CN] 纯 TypeScript，不导入 ArkUI 与 ArkWeb，因此 `node --test` 可以运行（test/CYLJSBridgeOriginRules.test.mjs）。

interface CYLOrigin {
  scheme: string;
  host: string;
  port: number;
}

function cylDefaultPort(scheme: string): number {
  if (scheme === 'http' || scheme === 'ws') {
    return 80;
  }
  return scheme === 'https' || scheme === 'wss' ? 443 : -1;
}

/** [EN] Scheme, host and port of a URL or of a rule; null without `://`. [CN] URL 或规则的协议、主机与端口；不含 `://` 时为 null。 */
function cylParseOrigin(text: string): CYLOrigin | null {
  const separator = text.indexOf('://');
  if (separator <= 0) {
    return null;
  }
  const scheme = text.substring(0, separator).toLowerCase();
  let authority = text.substring(separator + 3);
  const end = authority.search(/[\/?#]/);
  if (end >= 0) {
    authority = authority.substring(0, end);
  }
  authority = authority.substring(authority.lastIndexOf('@') + 1);
  let host = authority;
  let port = cylDefaultPort(scheme);
  // [EN] An IPv6 host is in brackets and has colons of its own. [CN] IPv6 主机写在方括号内，自身含冒号。
  let portColon = authority.lastIndexOf(':');
  if (authority.charAt(0) === '[') {
    const bracket = authority.indexOf(']:');
    portColon = bracket < 0 ? -1 : bracket + 1;
  }
  if (portColon >= 0) {
    host = authority.substring(0, portColon);
    const portText = authority.substring(portColon + 1);
    if (!/^\d+$/.test(portText)) {
      return null;
    }
    port = Number(portText);
  }
  return { scheme: scheme, host: host.toLowerCase(), port: port };
}

function cylMatchesRule(rule: string, origin: CYLOrigin): boolean {
  const pattern = cylParseOrigin(rule);
  if (pattern === null || pattern.scheme !== origin.scheme) {
    return false;
  }
  // [EN] A scheme alone: every URL of that scheme. [CN] 只有协议：该协议的所有 URL。
  if (pattern.host === '') {
    return true;
  }
  if (pattern.port !== origin.port) {
    return false;
  }
  if (pattern.host.indexOf('*.') === 0) {
    const suffix = pattern.host.substring(1);
    return origin.host.length > suffix.length && origin.host.substring(origin.host.length - suffix.length) === suffix;
  }
  return pattern.host === origin.host;
}

/**
 * [EN] True when `url` matches one of the origin rules. The rules are those of the Android library
 *      (CYLJSBridgeOriginRules.kt): `"*"` (everything), `"https://example.com"`, `"https://example.com:8443"`,
 *      `"https://*.example.com"` (subdomains, not `example.com` itself), or a scheme alone, `"resource://"`. A rule
 *      without a port means the default port of its scheme. The engine uses it for the sync calls that arrive through
 *      `Web.onPrompt`, with `CYLJSBridgeConfig.scriptRules`.
 * [CN] `url` 符合某条来源规则时为 true。规则与 Android 库（CYLJSBridgeOriginRules.kt）相同：`"*"`（全部）、
 *      `"https://example.com"`、带端口、`"https://*.example.com"`（仅子域名）、或只有协议（如 `"resource://"`）。
 *      规则未写端口时为该协议的默认端口。引擎用它配合 `CYLJSBridgeConfig.scriptRules` 检查经 `Web.onPrompt` 到达的同步调用。
 */
export function cylOriginMatches(rules: Array<string>, url: string | null | undefined): boolean {
  if (rules.indexOf('*') >= 0) {
    return true;
  }
  if (typeof url !== 'string') {
    return false;
  }
  const origin = cylParseOrigin(url);
  if (origin === null) {
    return false;
  }
  for (let i = 0; i < rules.length; i++) {
    if (cylMatchesRule(rules[i], origin)) {
      return true;
    }
  }
  return false;
}
