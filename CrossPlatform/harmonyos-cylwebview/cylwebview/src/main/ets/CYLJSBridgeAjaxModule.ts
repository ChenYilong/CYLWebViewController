// [EN] The native `ajax` module of HarmonyOS: with `CYLJSBridgeConfig.enableAjaxHook` the page's XMLHttpRequest (and fetch,
//      built on it) is sent by native code. A port of Android's CYLJSBridgeModuleXMLHttpRequestDispatcher and
//      CYLJSBridgeXMLHttpRequest. Plain TypeScript with no ArkUI import: the network, the cookie store and the text
//      codecs are interfaces, so `node --test` runs it with fakes.
//      Compiled and run on the emulator, not on a physical device (docs/HarmonyOS-Parity.md).
// [CN] 鸿蒙的原生 `ajax` 模块：开启 `CYLJSBridgeConfig.enableAjaxHook` 后，页面的 XMLHttpRequest（及基于它的 fetch）由原生发送。
//      移植自 Android 的 CYLJSBridgeModuleXMLHttpRequestDispatcher 与 CYLJSBridgeXMLHttpRequest。纯 TypeScript，不导入 ArkUI：
//      网络、Cookie 存储与文本编解码都是接口，因此 `node --test` 可用替身运行。
//      已编译并在模拟器上运行，未在真机上运行（docs/HarmonyOS-Parity.md）。
import type { CYLJSBridgeData, CYLJSBridgeMethod, CYLJSBridgeModule, CYLJSBridgeResponseCallback } from './CYLJSBridgeModule';
import { cylFrameOriginOf, cylOriginHeaderOf, cylPageOf } from './CYLJSBridgeFrameOrigin';
import { cylJSBridgeError } from './CYLJSBridgeMessageDispatcher';
import { CYL_AJAX_REDIRECTS, cylAjaxResponseLimit } from './CYLAjaxSizeLimit';

/** [EN] One answer of the network. `headers`: lower-case name to values, `Set-Cookie` as separate values. [CN] 网络的一次应答。 */
export interface CYLAjaxResponse {
  status: number;
  statusText: string;
  headers: Map<string, string[]>;
  body: Uint8Array;
  /**
   * [EN] The URL that answered. A transport that does not follow redirects gives the request's URL. The module checks CORS against this URL and refuses
   *      an answer without it, so another origin's answer cannot pass for the requested one. [CN] 实际应答的 URL。不跟随重定向的传输层给出请求的 URL。
   *      模块按此 URL 做 CORS 检查，缺少它的应答会被拒绝，因此其他源的应答无法冒充请求的地址。
   */
  url: string | undefined;
  /** [EN] The transport stopped at `CYLAjaxRequest.maxResponseBytes`; `body` is empty. [CN] 传输层在 `CYLAjaxRequest.maxResponseBytes` 处停止接收；`body` 为空。 */
  tooLarge?: boolean;
}

/** [EN] What the transport gets: no redirect is followed by it (the module follows them). [CN] 传给传输层的请求：传输层不得自行跟随重定向。 */
export interface CYLAjaxRequest {
  /** [EN] The id of the page's request (the same for the preflight and every hop): what `abort` gets. [CN] 页面请求的 id（预检与每一跳相同）：`abort` 的参数。 */
  token: string;
  method: string;
  url: string;
  headers: Map<string, string>;
  body: Uint8Array | null;
  timeoutMs: number;
  /** [EN] A transport may stop an answer over this many bytes; the module checks it in any case. [CN] 传输层可在应答超过此字节数时停止接收；模块无论如何都会检查。 */
  maxResponseBytes?: number;
  /** [EN] `fetch(…, {keepalive: true})`: it may run after its page was left. [CN] `fetch(…, {keepalive: true})`：可能在页面离开后仍在执行。 */
  keepalive?: boolean;
}

/** [EN] The entry point for HTTPDNS and for the network library of the app. [CN] 接入 HTTPDNS 与 App 网络库的位置。 */
export interface CYLAjaxTransport {
  /** [EN] Rejects when the request fails, or after `abort`. [CN] 请求失败或 `abort` 之后以拒绝结束。 */
  send(request: CYLAjaxRequest): Promise<CYLAjaxResponse>;
  /** [EN] Stops the running call of this token (`CYLAjaxRequest.token`) and no other. [CN] 只中止此令牌（`CYLAjaxRequest.token`）正在进行的调用，不影响其他请求。 */
  abort(token: string): void;
}

/** [EN] ArkWeb has one cookie store, shared with the page: the cookie header and Set-Cookie of every hop. [CN] ArkWeb 只有一个与页面共用的 Cookie 存储。 */
export interface CYLAjaxCookieStore {
  cookieHeader(url: string): string | null;
  setCookie(url: string, setCookieValue: string): void;
}

export interface CYLAjaxCodec {
  base64Decode(text: string): Uint8Array;
  base64Encode(bytes: Uint8Array): string;
  utf8Encode(text: string): Uint8Array;
  /** [EN] Decodes with a charset name; an unknown name falls back to UTF-8. [CN] 按字符集解码；未知字符集回退 UTF-8。 */
  decode(bytes: Uint8Array, charset: string | null): string;
}

const METHODS: Array<string> = ['GET', 'POST', 'PUT', 'DELETE', 'HEAD', 'OPTIONS', 'PATCH'];
const SIMPLE_METHODS: Array<string> = ['GET', 'HEAD', 'POST'];
const SIMPLE_CONTENT_TYPES: Array<string> = ['application/x-www-form-urlencoded', 'multipart/form-data', 'text/plain'];
const MAX_REDIRECTS = 20;
const DEFAULT_TIMEOUT_MS = 30000;

// [EN] The headers that describe a body: they go when a redirect drops it, as in the Fetch standard.
// [CN] 描述请求体的请求头：重定向丢弃请求体时一并移除（同 Fetch 标准）。
const BODY_HEADERS: Array<string> = ['content-type', 'content-encoding', 'content-language', 'content-location'];

/** [EN] scheme://host:port with the default port made explicit; null when the URL has no host. [CN] 源；URL 无主机时为 null。 */
export function cylAjaxOriginOf(url: string | null | undefined): string | null {
  const m = /^([a-zA-Z][a-zA-Z0-9+.-]*):\/\/(?:[^/?#@]*@)?(\[[^\]]+\]|[^/?#:]+)(?::(\d+))?/.exec(url ?? '');
  if (m === null) {
    return null;
  }
  const scheme = m[1].toLowerCase();
  const port = m[3] !== undefined ? m[3] : scheme === 'http' ? '80' : scheme === 'https' ? '443' : '-1';
  return scheme + '://' + m[2].toLowerCase() + ':' + port;
}

/** [EN] The `Origin` header of a page: no default port. [CN] 页面的 `Origin` 请求头：不写默认端口。 */
export function cylAjaxOriginHeaderOf(url: string | null | undefined): string | null {
  return cylOriginHeaderOf(url);
}

/** [EN] What tells the calling origins apart; "null" is an opaque one. [CN] 用于区分调用源；"null" 为不透明源。 */
export function cylAjaxCallerKey(address: string | null): string {
  const page = cylPageOf(address);
  return page.toLowerCase().startsWith('file:') ? 'file' : cylAjaxOriginOf(page) ?? 'null';
}

/**
 * [EN] The `Referer` of a page's request: the page's value when it is of the calling frame's origin, only the origin for
 *      another origin, nothing from https to http or without an origin.
 * [CN] 页面请求的 `Referer`：页面给出的值属于调用 frame 的源时使用；发往其他源时只发送源；https 到 http 或没有源时不发送。
 */
export function cylAjaxReferer(candidate: string | null, frame: string | null, target: string): string | null {
  // [EN] An empty value: the page's referrer policy asks for none. [CN] 空值：页面的 referrer 策略要求不发送。
  if (candidate === '' || frame === null || frame === 'null' || (frame.startsWith('https:') && !/^https:/i.test(target))) {
    return null;
  }
  if (candidate === null || cylOriginHeaderOf(candidate) !== frame || cylOriginHeaderOf(target) !== frame) {
    return frame + '/';
  }
  return candidate.split('#')[0];
}

// [EN] The request headers the Fetch standard forbids to scripts. [CN] Fetch 标准禁止脚本设置的请求头。
const FORBIDDEN_HEADERS: Array<string> = ['accept-charset', 'accept-encoding', 'access-control-request-headers',
  'access-control-request-method', 'connection', 'content-length', 'cookie', 'cookie2', 'date', 'dnt', 'expect', 'host',
  'keep-alive', 'origin', 'referer', 'set-cookie', 'te', 'trailer', 'transfer-encoding', 'upgrade', 'via'];

// [EN] A header name is an HTTP token. [CN] 请求头名称必须是 HTTP token。
const HEADER_NAME: RegExp = /^[!#$%&'*+\-.^_`|~0-9A-Za-z]+$/;

export function cylAjaxHeaderValue(value: string): string {
  return value.replace(/^[ \t\r\n]+|[ \t\r\n]+$/g, '');
}

export function cylAjaxIsForbiddenHeader(name: string, given: string): boolean {
  const value = cylAjaxHeaderValue(given);
  // [EN] A name with `:` or a line break would write another header. [CN] 含 `:` 或换行的名称会写出另一个请求头。
  if (!HEADER_NAME.test(name) || /[\r\n\u0000]/.test(value)) {
    return true;
  }
  const lower = name.toLowerCase();
  if (FORBIDDEN_HEADERS.includes(lower) || lower.startsWith('proxy-') || lower.startsWith('sec-')) {
    return true;
  }
  return ['x-http-method', 'x-http-method-override', 'x-method-override'].includes(lower) &&
    value.split(',').some((part: string): boolean => ['CONNECT', 'TRACE', 'TRACK'].includes(part.trim().toUpperCase()));
}

// [EN] The same host, one a subdomain of the other, or both named by the app; an IP address has no subdomains.
// [CN] 主机相同、一方是另一方的子域、或两者都由 App 列出；IP 地址没有子域。
export function cylAjaxIsOwnSite(pageOrigin: string | null, target: string, listed: Array<string>): boolean {
  const host = (url: string | null): string => {
    const m = /^[a-z][a-z0-9+.-]*:\/\/(\[[^\]]*\]|[^:\/?#]+)/i.exec(url ?? '');
    return m === null ? '' : m[1].toLowerCase();
  };
  const page = host(pageOrigin);
  const other = host(target);
  if (page === '') {
    return false;
  }
  if (page === other) {
    return true;
  }
  const address = (name: string): boolean => name.startsWith('[') || /^[0-9.]+$/.test(name);
  if (!address(page) && !address(other) && (page.endsWith('.' + other) || other.endsWith('.' + page))) {
    return true;
  }
  const own = listed.map((name: string): string => name.toLowerCase());
  return own.includes(page) && own.includes(other);
}

// [EN] As mixed content in a browser: an http address other than the device's loopback is not for an https page.
// [CN] 与浏览器的混合内容规则一致：https 页面不能请求设备回环地址以外的 http 地址。
function cylAjaxIsInsecureHttp(url: string): boolean {
  const m = /^http:\/\/(\[[^\]]*\]|[^:\/]+)/.exec(cylAjaxOriginOf(url) ?? '');
  return m !== null && m[1] !== 'localhost' && m[1] !== '[::1]' && !/^127\.\d+\.\d+\.\d+$/.test(m[1]);
}

const INSECURE_TEXT = 'blocked: an https page cannot request an http address';

// [EN] A null page origin is a `file:` page or a call of the app: same-origin. [CN] pageOrigin 为 null 即 `file:` 页面或 App 的调用：按同源处理。
export function cylAjaxIsSameOrigin(url: string, pageOrigin: string | null): boolean {
  return pageOrigin === null || cylAjaxOriginOf(url) === pageOrigin;
}

/**
 * [EN] `new URL(url, base)` as a browser resolves it (RFC 3986), for the URL given to `open` and for `Location`. Written by hand:
 *      ArkTS has no global `URL` (the compiler reports "Cannot find name 'URL'"), and this file imports no ArkUI API.
 * [CN] 按浏览器规则（RFC 3986）解析相对 URL，用于 `open` 的 URL 与 `Location`。手写实现：ArkTS 没有全局 `URL`（编译器报
 *      "Cannot find name 'URL'"），且本文件不导入任何 ArkUI API。
 */
export function cylAjaxResolve(url: string, base: string | null): string {
  const target = cylAjaxCleanUrl(url);
  if (/^[a-zA-Z][a-zA-Z0-9+.-]*:/.test(target)) {
    return cylAjaxNormalizePath(target);
  }
  const parts = base === null ? null : /^([a-zA-Z][a-zA-Z0-9+.-]*:)(\/\/[^/?#]*)?([^?#]*)(\?[^#]*)?/.exec(base);
  if (parts === null) {
    return url;
  }
  const scheme = parts[1];
  const authority = parts[2] ?? '';
  const basePath = parts[3] ?? '';
  const baseQuery = parts[4] ?? '';
  if (target.startsWith('//')) {
    return cylAjaxNormalizePath(scheme + target);
  }
  if (target === '') {
    return scheme + authority + basePath + baseQuery;
  }
  if (target.startsWith('#')) {
    return scheme + authority + basePath + baseQuery + target;
  }
  if (target.startsWith('?')) {
    return scheme + authority + basePath + target;
  }
  if (target.startsWith('/')) {
    return cylAjaxNormalizePath(scheme + authority + target);
  }
  const directory = basePath.substring(0, basePath.lastIndexOf('/') + 1);
  return cylAjaxNormalizePath(scheme + authority + (authority !== '' && directory === '' ? '/' : directory) + target);
}

/** [EN] As a browser: no surrounding spaces, no tab or newline, and `\` counts as `/` before the query. [CN] 与浏览器一致。 */
export function cylAjaxCleanUrl(url: string): string {
  const text = url.replace(/[\t\n\r]/g, '').replace(/^[\u0000-\u0020]+|[\u0000-\u0020]+$/g, '');
  const found = text.search(/[?#]/);
  const end = found < 0 ? text.length : found;
  return text.substring(0, end).replace(/\\/g, '/') + text.substring(end);
}

/**
 * [EN] `url` rebuilt as `scheme://host[:port]/…` without user info; null when it is not http or https, or its host has
 *      anything but ASCII letters, digits, `.`, `-`, `_` (or is not an IPv6 literal). There is no IDN function here, so a
 *      host that is not ASCII is refused.
 * [CN] 把 `url` 重建为不含用户信息的 `scheme://host[:port]/…`；非 http / https，或主机含 ASCII 字母、数字、`.`、`-`、`_`
 *      之外的字符（且不是 IPv6 字面量）时返回 null。此处没有 IDN 函数，非 ASCII 主机被拒绝。
 */
export function cylAjaxCanonicalUrl(url: string): string | null {
  const parts = /^(https?):\/\/([^\/?#]*)([\s\S]*)$/i.exec(cylAjaxCleanUrl(url));
  if (parts === null) {
    return null;
  }
  const hostPort = /^(\[[0-9A-Fa-f:.]+\]|[^\[\]:]*)(?::([0-9]*))?$/.exec(parts[2].substring(parts[2].lastIndexOf('@') + 1));
  if (hostPort === null) {
    return null;
  }
  let host = hostPort[1];
  const port = hostPort[2] ?? '';
  const valid = host.startsWith('[') ? host.includes(':') : /^[A-Za-z0-9._-]+$/.test(host);
  if (!valid || (port !== '' && Number(port) > 65535)) {
    return null;
  }
  if (!host.startsWith('[')) {
    const address = cylAjaxIpv4Host(host);
    if (address === null) {
      return null;
    }
    host = address;
  }
  const rest = parts[3].startsWith('/') ? parts[3] : '/' + parts[3];
  const scheme = parts[1].toLowerCase();
  // [EN] As a browser: the default port is not written. [CN] 与浏览器一致：不写默认端口。
  const implied = port === '' || Number(port) === (scheme === 'https' ? 443 : 80);
  return scheme + '://' + host.toLowerCase() + (implied ? '' : ':' + port) + rest;
}

/**
 * [EN] A host whose last label is a number is an IPv4 address, read as a browser does (1 to 4 parts, `0x` hex, a leading
 *      0 octal) and written as four decimal numbers; null when that fails. Any other host is returned unchanged.
 * [CN] 最后一段为数字的主机是 IPv4 地址，按浏览器方式解析（1 至 4 段、`0x` 十六进制、前导 0 八进制）并写成四个十进制数；
 *      解析失败返回 null。其他主机原样返回。
 */
function cylAjaxIpv4Host(host: string): string | null {
  const labels = host.split('.');
  if (labels.length > 1 && labels[labels.length - 1] === '') {
    labels.pop();
  }
  if (!/^([0-9]+|0[xX][0-9A-Fa-f]*)$/.test(labels[labels.length - 1])) {
    return host;
  }
  if (labels.length > 4) {
    return null;
  }
  let address = 0;
  for (let i = 0; i < labels.length; i++) {
    const label = labels[i];
    let value: number;
    if (/^0[xX][0-9A-Fa-f]*$/.test(label)) {
      value = label.length === 2 ? 0 : parseInt(label.substring(2), 16);
    } else if (/^0[0-7]*$/.test(label)) {
      value = parseInt(label, 8);
    } else if (/^[1-9][0-9]*$/.test(label)) {
      value = parseInt(label, 10);
    } else {
      return null;
    }
    const last = i === labels.length - 1;
    if (value >= (last ? Math.pow(256, 4 - i) : 256)) {
      return null;
    }
    address += last ? value : value * Math.pow(256, 3 - i);
  }
  return [3, 2, 1, 0].map((power: number): number => Math.floor(address / Math.pow(256, power)) % 256).join('.');
}

/** [EN] Removes `.` and `..` segments of the path and gives an empty path of a host URL the path `/`. [CN] 去掉路径中的 `.` 与 `..`；有主机而路径为空时补 `/`。 */
function cylAjaxNormalizePath(absolute: string): string {
  const m = /^([a-zA-Z][a-zA-Z0-9+.-]*:\/\/[^/?#]*)([^?#]*)(.*)$/.exec(absolute);
  if (m === null) {
    return absolute;
  }
  const out: Array<string> = [];
  const segments = m[2].split('/');
  segments.forEach((segment: string, index: number): void => {
    if (segment === '..') {
      if (out.length > 1) {
        out.pop();
      }
    } else if (segment !== '.') {
      out.push(segment);
    }
    if ((segment === '.' || segment === '..') && index === segments.length - 1) {
      out.push('');
    }
  });
  const path = out.join('/');
  return m[1] + (path === '' ? '/' : path) + m[3];
}

const FORM_TYPES: Array<string> = ['application/x-www-form-urlencoded', 'multipart/form-data', 'text/plain'];

const STATUS_TEXT: Record<number, string> = {
  200: 'OK', 201: 'Created', 202: 'Accepted', 204: 'No Content', 206: 'Partial Content', 301: 'Moved Permanently', 302: 'Found',
  303: 'See Other', 304: 'Not Modified', 307: 'Temporary Redirect', 308: 'Permanent Redirect', 400: 'Bad Request',
  401: 'Unauthorized', 403: 'Forbidden', 404: 'Not Found', 405: 'Method Not Allowed', 409: 'Conflict', 410: 'Gone',
  413: 'Payload Too Large', 415: 'Unsupported Media Type', 418: "I'm a teapot", 422: 'Unprocessable Entity', 429: 'Too Many Requests',
  500: 'Internal Server Error', 501: 'Not Implemented', 502: 'Bad Gateway', 503: 'Service Unavailable', 504: 'Gateway Timeout'
};

/** [EN] `net.http` gives no reason phrase: the standard one of the code ('' for an unknown code). [CN] `net.http` 不给原因短语：用状态码的标准短语（未知码为空）。 */
export function cylAjaxStatusText(status: number): string {
  return STATUS_TEXT[status] ?? '';
}

export function cylAjaxCharsetOf(mimeType: string): string | null {
  for (const part of mimeType.split(';')) {
    const pair = part.split('=');
    if (pair.length === 2 && pair[0].trim().toLowerCase() === 'charset') {
      const value = pair[1].trim().replace(/^"|"$/g, '');
      return value === '' ? null : value;
    }
  }
  return null;
}

function headerValue(headers: Map<string, string[]>, name: string): string | null {
  const values = headers.get(name.toLowerCase());
  return values !== undefined && values.length > 0 ? values[0].trim() : null;
}

function headerList(headers: Map<string, string[]>, name: string): Array<string> {
  const values = headers.get(name.toLowerCase()) ?? [];
  const out: Array<string> = [];
  for (const value of values) {
    for (const item of value.split(',')) {
      if (item.trim() !== '') {
        out.push(item.trim());
      }
    }
  }
  return out;
}

export function cylAjaxCorsAllows(headers: Map<string, string[]>, pageOrigin: string | null, withCredentials: boolean): boolean {
  const allowed = headerValue(headers, 'Access-Control-Allow-Origin');
  if (allowed === null) {
    return false;
  }
  if (allowed === '*') {
    return !withCredentials;
  }
  // [EN] A page without an origin ("null") is allowed by the text "null" only. [CN] 没有源（"null"）的页面只能由文本 "null" 允许。
  if (pageOrigin === 'null' ? allowed !== 'null' : cylAjaxOriginOf(allowed) !== pageOrigin) {
    return false;
  }
  return !withCredentials || (headerValue(headers, 'Access-Control-Allow-Credentials') ?? '').toLowerCase() === 'true';
}

const SAFE_RESPONSE_HEADERS: Array<string> = ['cache-control', 'content-language', 'content-length', 'content-type', 'expires',
  'last-modified', 'pragma'];

// [EN] Whether the page may read a header of an answer that needs CORS: the safelisted response headers and those of
//      `Access-Control-Expose-Headers`, where `*` counts only without credentials. `name` is in lower case.
// [CN] 页面能否读取需要 CORS 的应答中的响应头：CORS 安全名单内的响应头，以及 `Access-Control-Expose-Headers` 列出的响应头；
//      `*` 仅在不带凭据时有效。`name` 为小写。
function cylAjaxIsExposedHeader(name: string, headers: Map<string, string[]>, withCredentials: boolean): boolean {
  if (SAFE_RESPONSE_HEADERS.includes(name)) {
    return true;
  }
  const exposed = headerList(headers, 'Access-Control-Expose-Headers').map((value: string): string => value.toLowerCase());
  return exposed.includes(name) || (!withCredentials && exposed.includes('*'));
}

/** [EN] The headers that make a cross-origin request non-simple (they need a preflight). [CN] 使跨源请求成为“非简单请求”的请求头。 */
export function cylAjaxUnsafeHeaderNames(headers: Map<string, string>, contentType: string | null): Array<string> {
  const names: Array<string> = [];
  headers.forEach((value: string, name: string): void => {
    const lower = name.toLowerCase();
    if (['user-agent', 'referer', 'cookie', 'origin', 'host', 'content-length', 'connection', 'content-type'].includes(lower)) {
      return;
    }
    if (['accept', 'accept-language', 'content-language'].includes(lower)) {
      if (value.length > 128) {
        names.push(lower);
      }
      return;
    }
    names.push(lower);
  });
  if (contentType !== null && !SIMPLE_CONTENT_TYPES.includes(contentType.split(';')[0].trim().toLowerCase())) {
    names.push('content-type');
  }
  return names.sort();
}

export function cylAjaxPreflightAllows(headers: Map<string, string[]>, pageOrigin: string | null, withCredentials: boolean,
  method: string, unsafeHeaders: Array<string>): boolean {
  if (!cylAjaxCorsAllows(headers, pageOrigin, withCredentials)) {
    return false;
  }
  const methods = headerList(headers, 'Access-Control-Allow-Methods');
  if (!(SIMPLE_METHODS.includes(method) || methods.includes(method) || (!withCredentials && methods.includes('*')))) {
    return false;
  }
  const allowed = headerList(headers, 'Access-Control-Allow-Headers').map((h: string): string => h.toLowerCase());
  return unsafeHeaders.every((h: string): boolean => allowed.includes(h) || (!withCredentials && allowed.includes('*') && h !== 'authorization'));
}

class CYLAjaxBody {
  bytes: Uint8Array;
  contentType: string | null;
  overridesContentType: boolean;
  /** [EN] Sent when neither the page nor the body names a type: `net.http` would add `application/json`. [CN] 页面与请求体都未指定类型时发送：否则 `net.http` 会补上 `application/json`。 */
  fallbackContentType: string;

  constructor(bytes: Uint8Array, contentType: string | null, overridesContentType: boolean, fallbackContentType: string = 'text/plain;charset=UTF-8') {
    this.fallbackContentType = fallbackContentType;
    this.bytes = bytes;
    this.contentType = contentType;
    this.overridesContentType = overridesContentType;
  }
}

function percentEscaped(text: string): string {
  return encodeURIComponent(text).replace(/[!'()*]/g, (c: string): string => '%' + c.charCodeAt(0).toString(16).toUpperCase());
}

function quoted(text: string): string {
  return text.replace(/"/g, '%22').replace(/\r/g, '%0D').replace(/\n/g, '%0A');
}

function fromBase64(value: Object | null | undefined, codec: CYLAjaxCodec): Uint8Array {
  if (typeof value !== 'string') {
    return new Uint8Array(0);
  }
  const parts = value.split(',');
  let encoded = (parts.length === 2 ? parts[1] : value).replace(/\s/g, '');
  encoded += '='.repeat((4 - encoded.length % 4) % 4);
  try {
    return codec.base64Decode(encoded);
  } catch (error) {
    return new Uint8Array(0);
  }
}

function concat(chunks: Array<Uint8Array>): Uint8Array {
  let size = 0;
  chunks.forEach((c: Uint8Array): void => { size += c.length; });
  const out = new Uint8Array(size);
  let offset = 0;
  chunks.forEach((c: Uint8Array): void => { out.set(c, offset); offset += c.length; });
  return out;
}

/**
 * [EN] The request body the page sent (`bodyType` String, Blob, ArrayBuffer, FormData), as Android's CYLJSBridgeAjaxBodyHelper.
 * [CN] 页面发送的请求体（`bodyType`：String、Blob、ArrayBuffer、FormData），与 Android 的 CYLJSBridgeAjaxBodyHelper 一致。
 */
export function cylAjaxBody(request: Record<string, Object> | null, codec: CYLAjaxCodec, boundarySeed: string = Math.random().toString(16).slice(2, 18)): CYLAjaxBody | null {
  if (request === null || request['value'] === undefined || request['value'] === null) {
    return null;
  }
  const value = request['value'];
  const bodyType = typeof request['bodyType'] === 'string' ? request['bodyType'] as string : 'String';
  const enctype = typeof request['formEnctype'] === 'string' ? request['formEnctype'] as string : '';
  if (bodyType === 'Blob' || bodyType === 'ArrayBuffer') {
    return new CYLAjaxBody(fromBase64(value, codec), null, false, 'application/octet-stream');
  }
  if (bodyType !== 'FormData') {
    // [EN] Only a form type becomes the Content-Type: the value comes from the page. [CN] 只有表单类型会成为 Content-Type：该值来自页面。
    return new CYLAjaxBody(codec.utf8Encode(String(value)), FORM_TYPES.includes(enctype) ? enctype : null, false);
  }
  const form = value as Record<string, Object>;
  const fileKeys = new Set<string>((form['fileKeys'] as Array<string> | undefined) ?? []);
  const entries = (form['formData'] as Array<Array<Object>> | undefined) ?? [];
  if (enctype === 'multipart/form-data') {
    const boundary = '----CYLJSBridgeFormBoundary' + boundarySeed;
    const chunks: Array<Uint8Array> = [];
    const write = (text: string): void => { chunks.push(codec.utf8Encode(text)); };
    for (const pair of entries) {
      if (pair.length < 2) {
        continue;
      }
      const key = String(pair[0]);
      const file = fileKeys.has(key) ? pair[1] as Record<string, Object> : null;
      write('--' + boundary + '\r\n');
      if (file !== null) {
        const name = typeof file['name'] === 'string' && file['name'] !== '' ? file['name'] as string : key;
        const type = typeof file['type'] === 'string' && file['type'] !== '' ? file['type'] as string : 'application/octet-stream';
        write('Content-Disposition: form-data; name="' + quoted(key) + '"; filename="' + quoted(name) + '"\r\n');
        write('Content-Type: ' + type + '\r\n\r\n');
        chunks.push(fromBase64(file['data'], codec));
      } else {
        write('Content-Disposition: form-data; name="' + quoted(key) + '"\r\n\r\n');
        write(String(pair[1]));
      }
      write('\r\n');
    }
    write('--' + boundary + '--\r\n');
    return new CYLAjaxBody(concat(chunks), 'multipart/form-data; boundary=' + boundary, true);
  }
  const fields: Array<string> = [];
  for (const pair of entries) {
    if (pair.length < 2) {
      continue;
    }
    const key = String(pair[0]);
    const file = fileKeys.has(key) ? pair[1] as Record<string, Object> : null;
    const text = file !== null ? (typeof file['name'] === 'string' && file['name'] !== '' ? file['name'] as string : key) : String(pair[1]);
    fields.push(percentEscaped(key) + '=' + percentEscaped(text));
  }
  if (enctype === 'text/plain') {
    return new CYLAjaxBody(codec.utf8Encode(fields.join('\r\n')), 'text/plain', false);
  }
  return new CYLAjaxBody(codec.utf8Encode(fields.join('&')), 'application/x-www-form-urlencoded', false);
}

const STATE_OPENED = 1;
const STATE_HEADERS_RECEIVED = 2;
const STATE_LOADING = 3;
const STATE_DONE = 4;

class CYLAjaxRequestState {
  id: string;
  // [EN] Calling origin and id: the same id from another origin is another request. [CN] 调用源与 id：其他源的相同 id 是另一个请求。
  key: string = '';
  method: string | null = null;
  url: string | null = null;
  async: boolean = true;
  headers: Map<string, string> = new Map<string, string>();
  responseCharset: string | null = null;
  pageOrigin: string | null = null;
  // [EN] The calling page is https. [CN] 调用页面为 https。
  secure: boolean = false;
  originHeader: string | null = null;
  // [EN] Where the script may pass the answers on; null for a call of the app. [CN] 脚本可把应答转给哪个源；App 的调用为 null。
  frameOrigin: string | null = null;
  fromPage: boolean = false;
  pageReferer: string | null = null;
  withCredentials: boolean = false;
  aborted: boolean = false;
  // [EN] The page's `xhr.timeout` ended this request. [CN] 页面的 `xhr.timeout` 结束了本请求。
  timedOut: boolean = false;
  done: boolean = false;
  silent: boolean = false;
  sending: boolean = false;
  // [EN] `fetch(…, {keepalive: true})`: goes on after the page is left. [CN] `fetch(…, {keepalive: true})`：页面离开后继续。
  keepalive: boolean = false;
  // [EN] For the app's event: when `send` ran, the address of the hop that was sent, and the body handed to the page. [CN] 供 App 事件使用：`send` 的时间、最后发送那一跳的地址、交给页面的 body 字节数。
  startedAt: number = 0;
  finalUrl: string = '';
  answerBytes: number = 0;
  // [EN] Its error may quote the body, so the event does not repeat it. [CN] 其错误可能引用 body，事件中不转述。
  bodyUnreadable: boolean = false;
  // [EN] A network error's own message, for the app's event only. [CN] 网络错误的原始消息，仅供 App 事件使用。
  failure: string = '';

  constructor(id: string) {
    this.id = id;
  }
}

// [EN] Modules whose top address is asked for the page rules only: frames of other origins are served. Not exported by the package. [CN] 仅为页面规则询问顶层地址的模块：其他源的 frame 照常服务。包不导出。
const CYL_AJAX_ANY_ORIGIN: WeakSet<object> = new WeakSet<object>();
export function cylAjaxServeOtherOrigins(module: CYLJSBridgeAjaxModule): void {
  CYL_AJAX_ANY_ORIGIN.add(module);
}

/**
 * [EN] The `ajax` module. `evaluateJavaScript` runs a script in the page. A synchronous XMLHttpRequest cannot be served:
 *      ArkWeb's `onPrompt` is answered at once, while a request needs the network; it ends with status 0 and errorType
 *      `error` (a limit, documented).
 *      The origin of a request is the one the web view reports for the calling frame; `href` of the message only resolves
 *      relative addresses. A call without a reported origin counts as an opaque origin, and only the origin that opened a
 *      request continues it (a synchronous `send` finds its synchronous request by id). Calls of the app (`dispatchCall`)
 *      keep same-origin access. Of the page's headers, those a browser forbids to scripts are dropped. `file:` pages keep same-origin access. The report is the frame's address, so a sandboxed
 *      frame counts as the origin of its address. Methods: create, open, setRequestHeader, overrideMimeType, send, abort.
 * [CN] `ajax` 模块。`evaluateJavaScript` 在页面中执行脚本。同步 XMLHttpRequest 无法支持：ArkWeb 的 `onPrompt` 须立即应答，
 *      而请求需要网络；它以状态 0、errorType `error` 结束（限制，已写入文档）。方法：create、open、setRequestHeader、
 *      overrideMimeType、send、abort。
 *      请求的源是 WebView 报告的调用 frame 的源；消息中的 `href` 只用于解析相对地址。未报告源的调用按不透明源处理，且只有
 *      打开请求的源能继续该请求（同步 `send` 按 id 查找其同步请求）。App 的调用（`dispatchCall`）保持同源访问。页面请求头中
 *      浏览器禁止脚本设置的会被丢弃。`file:` 页面保持同源访问。报告值是 frame 的地址，因此沙箱 frame 按其地址的源计算。
 */
export class CYLJSBridgeAjaxModule implements CYLJSBridgeModule {
  moduleName: string = 'ajax';
  methods: Map<string, CYLJSBridgeMethod> = new Map<string, CYLJSBridgeMethod>();

  /** [EN] Where this module's events go; the engine gives them to `CYLJSBridgeConfig.ajaxHookEventHandler`. [CN] 本模块事件的去向；engine 交给 `CYLJSBridgeConfig.ajaxHookEventHandler`。 */
  // eslint-disable-next-line @typescript-eslint/no-wrapper-object-types -- [EN] ArkTS callers have no `unknown`, and `object` excludes strings and numbers. [CN] ArkTS 调用方没有 `unknown`，`object` 不含字符串与数字。
  eventHandler: ((event: string, info: Record<string, Object>) => void) | null = null;

  /** [EN] Hosts that count as one site for cookies. [CN] 视为同一站点的主机。 */
  sameSiteHosts: Array<string> = [];

  /** [EN] Set from `CYLJSBridgeConfig.ajaxMaxResponseBytes`; 0: by the free memory. [CN] 由 `CYLJSBridgeConfig.ajaxMaxResponseBytes` 设置；0 表示按可用内存决定。 */
  maxResponseBytes: number = 0;

  /** [EN] The bytes of memory the app can still use; null: unknown. [CN] 应用还可使用的内存字节数；null 表示未知。 */
  freeBytes: () => number | null = (): number | null => null;

  /**
   * [EN] Set where only frames of the top page's origin are served (ArkWeb may report a kept proxy object with another
   *      frame's address), and where page rules need the top address for an `about:` caller: asks the top page for its address. The web view's own URL is not that: it differs
   *      after `loadData` with a base URL and during a pending load. Calls of pages wait for the answer.
   * [CN] 仅服务与顶层页面同源的 frame 时（ArkWeb 可能用其他 frame 的地址报告保留下来的代理对象），以及页面规则需要为 `about:`
   *      调用方取得顶层地址时设置：向顶层页面询问其
   *      地址。WebView 自身的 URL 并不等同：带 base URL 的 `loadData` 之后以及加载进行中时两者不同。页面的调用等待应答。
   */
  askTopOrigin: (() => Promise<string>) | null = null;

  // [EN] Null: not known yet. [CN] null 表示尚未知晓。
  private topOrigin: string | null = null;
  private asking: boolean = false;
  private held: Array<() => void> = [];
  private pageNumber: number = 0;

  private requests: Map<string, CYLAjaxRequestState> = new Map<string, CYLAjaxRequestState>();
  private evaluateJavaScript: (script: string) => void;
  private transport: CYLAjaxTransport;
  private cookies: CYLAjaxCookieStore;
  private codec: CYLAjaxCodec;

  constructor(evaluateJavaScript: (script: string) => void, transport: CYLAjaxTransport, cookies: CYLAjaxCookieStore, codec: CYLAjaxCodec) {
    this.evaluateJavaScript = evaluateJavaScript;
    this.transport = transport;
    this.cookies = cookies;
    this.codec = codec;
    this.methods.set('create', (params: CYLJSBridgeData, callback: CYLJSBridgeResponseCallback | null, caller?: string | null,
      sync?: boolean): void => {
      if (sync === true) {
        return;
      }
      this.state(params, caller ?? null, true);
    });
    this.methods.set('open', (params: CYLJSBridgeData, callback: CYLJSBridgeResponseCallback | null, caller?: string | null,
      sync?: boolean): void => {
      if (sync === true) {
        return;
      }
      this.open(params, caller ?? null);
    });
    this.methods.set('setRequestHeader', (params: CYLJSBridgeData, callback: CYLJSBridgeResponseCallback | null, caller?: string | null,
      sync?: boolean): void => {
      if (sync === true) {
        return;
      }
      const name = this.text(params, 'headerName');
      const request = this.state(params, caller ?? null, false);
      const given = params !== null ? params['headerValue'] : null;
      const value = cylAjaxHeaderValue(given === undefined || given === null ? '' : String(given));
      if (request !== undefined && name !== null && !((caller ?? null) !== null && cylAjaxIsForbiddenHeader(name, value))) {
        for (const existing of Array.from(request.headers.keys())) {
          if (existing.toLowerCase() === name.toLowerCase()) {
            request.headers.delete(existing);
          }
        }
        request.headers.set(name, value);
      }
    });
    this.methods.set('overrideMimeType', (params: CYLJSBridgeData, callback: CYLJSBridgeResponseCallback | null, caller?: string | null,
      sync?: boolean): void => {
      if (sync === true) {
        return;
      }
      const mime = this.text(params, 'mimetype');
      const request = this.state(params, caller ?? null, false);
      if (request !== undefined && mime !== null) {
        request.responseCharset = cylAjaxCharsetOf(mime) ?? request.responseCharset;
      }
    });
    this.methods.set('send', (params: CYLJSBridgeData, callback: CYLJSBridgeResponseCallback | null, caller?: string | null,
      sync?: boolean): void => {
      this.send(params, callback, caller ?? null, sync === true);
    });
    // [EN] The page switched its own hook (`enableAjaxHook(0 / 1)`): nothing changes here, the app is told. [CN] 页面切换了自己的 hook：原生端无需改变，只告知 App。
    this.methods.set('setAjaxHookEnabled', (params: CYLJSBridgeData, callback: CYLJSBridgeResponseCallback | null, caller?: string | null,
      sync?: boolean): void => {
      if (sync !== true) {
        this.pageSwitched(params, callback, caller ?? null);
      }
    });
    this.methods.set('abort', (params: CYLJSBridgeData, callback: CYLJSBridgeResponseCallback | null, caller?: string | null,
      sync?: boolean): void => {
      if (sync === true) {
        return;
      }
      const request = this.state(params, caller ?? null, false);
      if (request !== undefined && !request.done && !request.aborted && params !== null && params['timedOut'] === true) {
        request.timedOut = true;
      }
      this.abort(request);
    });
    // [EN] Calls of a page wait, in order, until the top origin is known. A `prompt()` call never waits: the page is
    //      blocked, so the question could not be answered. [CN] 页面的调用按顺序等待顶层源。`prompt()` 调用从不等待：页面被阻塞，问题无法得到应答。
    Array.from(this.methods.keys()).forEach((name: string): void => {
      const method = this.methods.get(name) as CYLJSBridgeMethod;
      this.methods.set(name, (params: CYLJSBridgeData, callback: CYLJSBridgeResponseCallback | null, caller?: string | null,
        sync?: boolean): void => {
        if (this.askTopOrigin !== null && this.topOrigin === null && this.needsTopAddress(caller ?? null) && sync !== true) {
          // [EN] As in the dispatcher: a method that throws is answered as failed, and the calls behind it still run.
          //      [CN] 与分发器一致：抛出异常的方法按失败应答，其后的调用照常执行。
          this.held.push((): void => {
            try {
              method(params, callback, caller, sync);
            } catch (error) {
              if (callback !== null) {
                callback(cylJSBridgeError('failed', name + ': ' + String(error)));
              }
            }
          });
          this.prepareTopOrigin();
          return;
        }
        method(params, callback, caller, sync);
      });
    });
  }

  /** [EN] Asks for the top page's origin once per page, when it is needed. [CN] 每个页面在需要时询问一次顶层页面的源。 */
  prepareTopOrigin(): void {
    const ask = this.askTopOrigin;
    if (ask === null || this.topOrigin !== null || this.asking) {
      return;
    }
    this.asking = true;
    const page = this.pageNumber;
    const settle = (answer: string): void => {
      if (page !== this.pageNumber) {
        return;
      }
      this.asking = false;
      // [EN] `runJavaScript` gives a string as JSON. [CN] `runJavaScript` 以 JSON 形式返回字符串。
      this.topOrigin = answer.replace(/^"|"$/g, '');
      const calls = this.held;
      this.held = [];
      calls.forEach((call: () => void): void => call());
      // [EN] No answer is not kept: the next call asks again. [CN] 不保留失败结果：下一次调用重新询问。
      if (this.topOrigin === '') {
        this.topOrigin = null;
      }
    };
    try {
      ask().then(settle, (): void => settle(''));
    } catch (error) {
      settle('');
    }
  }

  /**
   * [EN] A new page: its requests end, with no message to the page. With `keepsKeepalive` (a page was left) a keepalive
   *      request that was sent goes on, also with no message.
   * [CN] 新页面：旧请求结束，且不向页面发消息。`keepsKeepalive` 为 true（页面已离开）时，已发送的 keepalive 请求继续执行，同样不发消息。
   */
  cancelAll(keepsKeepalive: boolean = false): void {
    this.pageNumber++;
    this.topOrigin = null;
    this.asking = false;
    this.held = [];
    const current = Array.from(this.requests.values());
    this.requests.clear();
    current.forEach((request: CYLAjaxRequestState): void => {
      request.silent = true;
      if (!(keepsKeepalive && request.keepalive && request.async && request.sending)) {
        this.abort(request);
      }
    });
  }

  private text(params: CYLJSBridgeData, key: string): string | null {
    const value = params === null ? undefined : params[key];
    return value === undefined || value === null ? null : String(value);
  }

  private state(params: CYLJSBridgeData, caller: string | null, create: boolean): CYLAjaxRequestState | undefined {
    const id = this.text(params, 'id');
    if (id === null) {
      return undefined;
    }
    const key = (caller === null ? 'app' : cylAjaxCallerKey(caller)) + ' ' + id;
    const existing = this.requests.get(key);
    if (existing !== undefined || !create) {
      return existing;
    }
    const made = new CYLAjaxRequestState(id);
    made.key = key;
    this.requests.set(key, made);
    return made;
  }

  private needsTopAddress(caller: string | null): boolean {
    return caller !== null && (!CYL_AJAX_ANY_ORIGIN.has(this) || caller.toLowerCase().startsWith('about:'));
  }

  // [EN] The page the rules read an `about:` caller against: the top page's answer where it is asked for, else the web view's address. [CN] 页面规则判断 `about:` 调用方所依据的页面：询问顶层页面时取其应答，否则取 WebView 的地址。
  private rulesPage(): string {
    return this.askTopOrigin === null ? this.pageAddress() : this.topOrigin ?? '';
  }

  private refused(caller: string | null): boolean {
    return this.askTopOrigin !== null && !CYL_AJAX_ANY_ORIGIN.has(this) && caller !== null &&
      (this.topOrigin === null || this.topOrigin === '' || cylAjaxCallerKey(caller) !== cylAjaxCallerKey(this.topOrigin));
  }

  // [EN] The page rules, by the calling frame's address; null: every page. Calls of the app (no caller) pass. [CN] 页面规则，按调用 frame 的地址；null：所有页面。App 的调用（无 caller）不受限。
  pageHooked: ((caller: string, shownPage: string) => boolean) | null = null;

  // [EN] The page the web view shows, for `pageSwitchedHook`. [CN] WebView 显示的页面，用于 `pageSwitchedHook`。
  pageAddress: () => string = (): string => '';

  private pageSwitched(params: CYLJSBridgeData, callback: CYLJSBridgeResponseCallback | null, caller: string | null): void {
    const accepted = caller !== null && (this.pageHooked === null || this.pageHooked(caller, this.rulesPage()));
    // eslint-disable-next-line @typescript-eslint/no-wrapper-object-types -- [EN] ArkTS callers have no `unknown`, and `object` excludes strings and numbers. [CN] ArkTS 调用方没有 `unknown`，`object` 不含字符串与数字。
    const value: Object | undefined = params === null || params === undefined ? undefined : (params as Record<string, Object>)['enable'];
    const enabled = accepted && (value === true || value === 1);
    const handler = this.eventHandler;
    if (accepted && handler !== null) {
      // eslint-disable-next-line @typescript-eslint/no-wrapper-object-types -- [EN] ArkTS callers have no `unknown`, and `object` excludes strings and numbers. [CN] ArkTS 调用方没有 `unknown`，`object` 不含字符串与数字。
      const info: Record<string, Object> = { 'enabled': enabled, 'url': this.loggable(this.pageAddress()) };
      try {
        handler('pageSwitchedHook', info);
      } catch (error) {
        console.warn('CYLJSBridge: ajaxHookEventHandler threw ' + String(error));
      }
    }
    if (callback !== null) {
      callback({ 'enabled': enabled });
    }
  }

  // [EN] An address for the app's log: no user name, no password, no fragment. [CN] 写入 App 日志的地址：不含用户名、密码与片段。
  private loggable(address: string): string {
    return (cylAjaxCanonicalUrl(address) ?? address.replace(/\/\/[^/?#]*@/, '//')).split('#')[0];
  }

  private open(params: CYLJSBridgeData, caller: string | null): void {
    const outsideRules = caller !== null && this.pageHooked !== null && !this.pageHooked(caller, this.rulesPage());
    if (outsideRules || this.refused(caller)) {
      const refused = this.state(params, caller, true);
      if (refused !== undefined) {
        refused.frameOrigin = caller === null || caller === 'null' ? null : cylFrameOriginOf(caller);
        refused.done = false;
        refused.aborted = false;
        refused.timedOut = false;
        const target = this.text(params, 'url') ?? '';
        const base = this.text(params, 'href');
        refused.url = base === null ? target : cylAjaxResolve(target, base) ?? target;
        refused.finalUrl = refused.url;
        this.finish(refused, this.errorProperties(refused, 0,
          outsideRules ? 'blocked: the Ajax hook is off for this page' : 'blocked: only frames of the top page are served', 'error'), null);
      }
      return;
    }
    const request = this.state(params, caller, true);
    if (request === undefined || params === null) {
      return;
    }
    const href = this.text(params, 'href');
    const url = this.text(params, 'url');
    const absolute = url === null ? href : cylAjaxResolve(url, href);
    const method = (this.text(params, 'method') ?? '').toUpperCase();
    request.async = params['async'] !== false;
    const page = cylPageOf(caller);
    const trusted = caller === null || page.toLowerCase().startsWith('file:');
    request.pageOrigin = trusted ? null : cylAjaxOriginOf(page) ?? 'null';
    request.originHeader = trusted ? null : cylOriginHeaderOf(page) ?? 'null';
    request.secure = !trusted && page.toLowerCase().startsWith('https:');
    // [EN] "null" is a frame the web view cannot tell: the answer names no origin. [CN] "null" 表示 WebView 无法识别的 frame：应答不带源。
    request.frameOrigin = caller === null || caller === 'null' ? null : cylFrameOriginOf(caller);
    request.fromPage = caller !== null;
    const given = this.text(params, 'referer');
    request.pageReferer = given !== null && /[\r\n\u0000]/.test(given) ? null : given;
    request.withCredentials = params['withCredentials'] === true;
    request.keepalive = params['keepalive'] === true;
    if (!METHODS.includes(method) || absolute === null) {
      request.url = absolute ?? url ?? '';
      request.finalUrl = request.url;
      request.aborted = false;
      request.timedOut = false;
      this.finish(request, this.errorProperties(request, 405, 'Method Not Allowed', 'error'), null);
      return;
    }
    request.method = method;
    request.url = absolute;
    request.finalUrl = absolute;
    request.done = false;
    request.aborted = false;
    request.timedOut = false;
    request.sending = false;
    request.headers.clear();
    const userAgent = this.text(params, 'useragent');
    const referer = this.text(params, 'referer');
    if (userAgent !== null && userAgent !== '' && !(request.fromPage && /[\r\n\u0000]/.test(userAgent))) {
      request.headers.set('User-Agent', userAgent);
    }
    if (!request.fromPage && referer !== null && referer !== '') {
      request.headers.set('Referer', referer);
    }
    if (request.async) {
      this.sendProperties(this.stateProperties(request, STATE_OPENED, 0, ''));
    }
  }

  private send(params: CYLJSBridgeData, callback: CYLJSBridgeResponseCallback | null, caller: string | null, sync: boolean): void {
    let request = sync ? undefined : this.state(params, caller, false);
    if (sync) {
      // [EN] A prompt tells nothing sure about the frame: the newest synchronous request a page opened by message with this id.
      // [CN] prompt 无法可靠说明 frame：取页面以消息打开的、该 id 的最新同步请求。
      const id = this.text(params, 'id');
      const waiting = Array.from(this.requests.values()).filter((opened: CYLAjaxRequestState): boolean =>
        opened.id === id && !opened.async && opened.fromPage);
      request = waiting.length === 0 ? undefined : waiting[waiting.length - 1];
    }
    if (request === undefined || request.method === null || request.url === null) {
      // [EN] A page waiting inside `prompt()` is always answered. [CN] 阻塞在 `prompt()` 中的页面总能得到应答。
      if (sync && callback !== null) {
        callback({ 'id': this.text(params, 'id') ?? '', 'readyState': STATE_DONE, 'status': 0, 'statusText': 'the request is not open', 'ajaxType': 1, 'errorType': 'error' });
      }
      return;
    }
    request.aborted = false;
    request.timedOut = false;
    request.sending = true;
    request.startedAt = Date.now();
    request.finalUrl = request.url;
    request.answerBytes = 0;
    request.bodyUnreadable = false;
    request.failure = '';
    if (!request.async || callback !== null) {
      // [EN] A synchronous request is a limit of ArkWeb's onPrompt (see the class comment). [CN] 同步请求受 ArkWeb onPrompt 限制（见类注释）。
      this.finish(request, this.errorProperties(request, 0, 'synchronous XMLHttpRequest is not supported on HarmonyOS', 'error'), callback);
      return;
    }
    const timeout = params !== null && typeof params['timeout'] === 'number' && (params['timeout'] as number) > 0 ?
      Math.min(Math.max(params['timeout'] as number, 1000), 2147483647) : DEFAULT_TIMEOUT_MS;
    const responseType = params !== null && typeof params['responseType'] === 'string' ? (params['responseType'] as string).toLowerCase() : '';
    this.perform(request, params, timeout, responseType).then((properties: Record<string, Object>): void => {
      this.finish(request, properties, null);
    });
  }

  private abort(request: CYLAjaxRequestState | undefined): void {
    if (request === undefined || request.done || request.aborted) {
      return;
    }
    request.aborted = true;
    if (!request.sending) {
      // [EN] Opened and never sent: nothing runs, so nothing would finish it; drop it here (no growth until the next page).
      // [CN] 只 open 未 send：没有任何进行中的调用会结束它，在此移除（避免在下一个页面之前一直增长）。
      request.done = true;
      if (this.requests.get(request.key) === request) {
        this.requests.delete(request.key);
      }
      // [EN] The page's `xhr.timeout` ran out before `send` (a large body still being read): the app is told, the page knows.
      // [CN] 页面的 `xhr.timeout` 在 `send` 之前到期（大请求体仍在读取）：告知 App，页面自己已知道。
      if (request.timedOut && request.method !== null) {
        this.report(request, this.errorProperties(request, 0, '', 'timeout'));
      }
      return;
    }
    this.transport.abort(request.key);
  }

  private finish(request: CYLAjaxRequestState, properties: Record<string, Object>, callback: CYLJSBridgeResponseCallback | null): void {
    if (request.done) {
      return;
    }
    request.done = true;
    if (callback !== null) {
      callback(properties);
    } else if (!request.silent) {
      this.sendProperties(properties);
    }
    if (this.requests.get(request.key) === request) {
      this.requests.delete(request.key);
      this.evaluateJavaScript('window._CYLJSBridgeXHR&&window._CYLJSBridgeXHR.deleteObject(' + JSON.stringify(request.id) + ')');
    }
    this.report(request, properties);
  }

  // [EN] The one event of a request that is over; none when the page aborted it (leaving the page does). [CN] 请求结束时的唯一事件；页面中止（离开页面亦然）时不上报。
  // eslint-disable-next-line @typescript-eslint/no-wrapper-object-types -- [EN] ArkTS callers have no `unknown`, and `object` excludes strings and numbers. [CN] ArkTS 调用方没有 `unknown`，`object` 不含字符串与数字。
  private report(request: CYLAjaxRequestState, properties: Record<string, Object>): void {
    const handler = this.eventHandler;
    if (handler === null || (!request.timedOut && (request.aborted || properties['errorType'] === 'abort'))) {
      return;
    }
    const url = this.loggable(request.finalUrl);
    try {
      const tooLong = request.timedOut || properties['errorType'] === 'timeout';
      if (!tooLong && properties['errorType'] === undefined) {
        // eslint-disable-next-line @typescript-eslint/no-wrapper-object-types -- [EN] ArkTS callers have no `unknown`, and `object` excludes strings and numbers. [CN] ArkTS 调用方没有 `unknown`，`object` 不含字符串与数字。
        const info: Record<string, Object> = { 'method': request.method ?? '', 'url': url, 'status': Number(properties['status'] ?? 0),
          'size': request.answerBytes, 'time': Math.max(0, Date.now() - request.startedAt) };
        handler('requestFinished', info);
      } else {
        // [EN] For a timeout, the text iOS reports. [CN] 超时时使用与 iOS 相同的文字。
        let error: string = 'The request timed out.';
        if (!tooLong && request.bodyUnreadable) {
          error = 'the request body could not be read';
        } else if (!tooLong) {
          error = request.failure !== '' ? request.failure : String(properties['statusText'] ?? '');
        }
        // eslint-disable-next-line @typescript-eslint/no-wrapper-object-types -- [EN] ArkTS callers have no `unknown`, and `object` excludes strings and numbers. [CN] ArkTS 调用方没有 `unknown`，`object` 不含字符串与数字。
        const info: Record<string, Object> = { 'url': url, 'error': error };
        handler('requestFailed', info);
      }
    } catch (error) {
      console.warn('CYLJSBridge: ajaxHookEventHandler threw ' + String(error));
    }
  }

  private sendProperties(properties: Record<string, Object>): void {
    // [EN] A string, not an object: the page passes it on to its iframes with postMessage. [CN] 传字符串：页面会用 postMessage 转发给 iframe。
    this.evaluateJavaScript('window._CYLJSBridgeXHR&&window._CYLJSBridgeXHR.setProperties(' + JSON.stringify(JSON.stringify(properties)) + ')');
  }

  private stateProperties(request: CYLAjaxRequestState, readyState: number, status: number, statusText: string): Record<string, Object> {
    const properties: Record<string, Object> = { 'id': request.id, 'readyState': readyState, 'status': status, 'statusText': statusText, 'ajaxType': 1 };
    if (request.frameOrigin !== null) {
      properties['frameOrigin'] = request.frameOrigin;
    }
    return properties;
  }

  private errorProperties(request: CYLAjaxRequestState, status: number, statusText: string, errorType: string): Record<string, Object> {
    const properties = this.stateProperties(request, STATE_DONE, status, statusText);
    properties['errorType'] = errorType;
    return properties;
  }

  // [EN] `opaque`: the chain's origin is "null" (see `perform`). [CN] `opaque`：链条的源为 "null"（见 `perform`）。
  private async preflight(request: CYLAjaxRequestState, url: string, method: string, unsafe: Array<string>, timeout: number,
    opaque: boolean): Promise<Record<string, Object> | null> {
    const headers = new Map<string, string>();
    const originHeader = opaque ? 'null' : request.originHeader;
    if (originHeader !== null) {
      headers.set('Origin', originHeader);
    }
    headers.set('Access-Control-Request-Method', method);
    if (unsafe.length > 0) {
      headers.set('Access-Control-Request-Headers', unsafe.join(','));
    }
    const answer = await this.transport.send({ token: request.key, method: 'OPTIONS', url: url, headers: headers, body: null, timeoutMs: timeout,
      keepalive: request.keepalive });
    if (request.aborted) {
      return this.errorProperties(request, 0, 'aborted', 'abort');
    }
    // [EN] As a browser: a preflight must not be redirected to another origin. [CN] 与浏览器一致：预检不得被重定向到其他源。
    if (answer.url === undefined || cylAjaxOriginOf(answer.url) !== cylAjaxOriginOf(url) || answer.status < 200 || answer.status > 299 ||
      !cylAjaxPreflightAllows(answer.headers, opaque ? 'null' : request.pageOrigin, request.withCredentials, method, unsafe)) {
      return this.blocked(request, 'blocked by CORS preflight', url);
    }
    return null;
  }

  // [EN] Null when no preflight is needed or the server allows the request; run for the first URL and for every redirect.
  //      `foreign`: this URL or an earlier one of the chain is not of the page's origin.
  // [CN] 无需预检或服务器允许时返回 null；首个 URL 与每次重定向时执行。`foreign`：本 URL 或链条中更早的 URL 不属于页面的源。
  private preflightIfNeeded(request: CYLAjaxRequestState, url: string, method: string, headers: Map<string, string>, body: CYLAjaxBody | null,
    timeout: number, foreign: boolean, opaque: boolean): Promise<Record<string, Object> | null> | null {
    if (!foreign) {
      return null;
    }
    let contentType: string | null = null;
    if (body !== null && method !== 'GET' && method !== 'HEAD') {
      contentType = body.overridesContentType ? body.contentType : this.headerOf(headers, 'Content-Type') ?? body.contentType;
    } else {
      contentType = this.headerOf(headers, 'Content-Type');
    }
    const unsafe = cylAjaxUnsafeHeaderNames(headers, contentType);
    if (SIMPLE_METHODS.includes(method) && unsafe.length === 0) {
      return null;
    }
    return this.preflight(request, url, method, unsafe, timeout, opaque);
  }

  // [EN] Redirects are followed here, as on Android: cookies are read and saved at every hop, and the method and body
  //      change as in a browser (301 / 302 POST and 303 become GET). [CN] 与 Android 相同，重定向在此处理：每一跳读取并保存 Cookie。
  private async perform(request: CYLAjaxRequestState, params: CYLJSBridgeData, timeout: number, responseType: string): Promise<Record<string, Object>> {
    let method = request.method as string;
    // [EN] Parsed once: only the rebuilt address goes to the origin check, the cookie store, the preflight and the transport.
    // [CN] 只解析一次：来源判断、Cookie 存储、预检与传输层都只使用重建后的地址。
    const address = cylAjaxCanonicalUrl(request.url as string);
    if (address === null) {
      return this.errorProperties(request, 0, 'blocked: not a usable http or https address', 'error');
    }
    let url: string = address;
    if (request.secure && cylAjaxIsInsecureHttp(url)) {
      return this.blocked(request, INSECURE_TEXT, url);
    }
    const headers = new Map<string, string>(request.headers);
    const origin = request.pageOrigin;
    let body: CYLAjaxBody | null;
    try {
      body = cylAjaxBody(params, this.codec);
    } catch (error) {
      request.bodyUnreadable = true;
      return this.errorProperties(request, 0, String(error), 'error');
    }
    let status = 0;
    // [EN] The redirect rules of the Fetch standard. `foreign`: a URL of the chain was not of the page's origin; from then
    //      on every answer needs CORS and cookies need `withCredentials`, also on the page's origin. `opaque`: a foreign
    //      origin redirected to a different one; `Origin` is "null" from then on. A null page origin is never foreign.
    // [CN] Fetch 标准的重定向规则。`foreign`：链条中有 URL 不属于页面的源；此后每个应答都需要 CORS，Cookie 需要
    //      `withCredentials`，回到页面的源也一样。`opaque`：其他源重定向到了另一个源；此后 `Origin` 为 "null"。
    //      页面源为 null 时永远不是 foreign。
    let foreign = !cylAjaxIsSameOrigin(url, origin);
    let opaque = false;
    try {
      const first = this.preflightIfNeeded(request, url, method, headers, body, timeout, foreign, opaque);
      // [EN] No `await` without a preflight: the transport gets the request within `send`, so `abort` reaches it. [CN] 无预检时不 `await`：传输层在 `send` 内拿到请求，`abort` 才能作用到它。
      if (first !== null) {
        const refusal = await first;
        if (refusal !== null) {
          return refusal;
        }
      }
      // [EN] Once per request, and the memory is read only without a setting. [CN] 每个请求计算一次；仅在未设置时读取内存。
      const limit = cylAjaxResponseLimit(this.maxResponseBytes, this.maxResponseBytes > 0 ? null : this.freeBytes());
      for (let hop = 0; hop <= MAX_REDIRECTS; hop++) {
        if (request.aborted) {
          return this.errorProperties(request, 0, 'aborted', 'abort');
        }
        const sent = body !== null && method !== 'GET' && method !== 'HEAD' ? body : null;
        const outgoing = new Map<string, string>();
        headers.forEach((value: string, name: string): void => {
          const lower = name.toLowerCase();
          if (lower === 'cookie' || (sent !== null && sent.overridesContentType && lower === 'content-type')) {
            return;
          }
          if (sent === null && lower === 'content-type' && hop > 0) {
            return;
          }
          outgoing.set(name, value);
        });
        if (sent !== null && sent.contentType !== null && (sent.overridesContentType || this.headerOf(headers, 'Content-Type') === null)) {
          outgoing.set('Content-Type', sent.contentType);
        } else if (sent !== null && this.headerOf(outgoing, 'Content-Type') === null) {
          outgoing.set('Content-Type', sent.fallbackContentType);
        }
        const sendsCookies = request.withCredentials || !foreign;
        const originHeader = opaque ? 'null' : request.originHeader;
        if (request.fromPage && this.headerOf(outgoing, 'Referer') === null) {
          const referer = cylAjaxReferer(request.pageReferer, request.originHeader, url);
          if (referer !== null) {
            outgoing.set('Referer', referer);
          }
        }
        if (foreign && originHeader !== null) {
          outgoing.set('Origin', originHeader);
        }
        // [EN] ArkWeb tells nothing about SameSite, so another site gets no cookie. [CN] ArkWeb 不提供 SameSite 信息，其他站点不带 Cookie。
        if (sendsCookies && (cylAjaxIsSameOrigin(url, origin) || cylAjaxIsOwnSite(origin, url, this.sameSiteHosts))) {
          const cookie = this.cookies.cookieHeader(url);
          if (cookie !== null && cookie !== '') {
            outgoing.set('Cookie', cookie);
          }
        }
        request.finalUrl = url;
        const answer = await this.transport.send({ token: request.key, method: method, url: url, headers: outgoing, body: sent === null ? null : sent.bytes, timeoutMs: timeout,
          maxResponseBytes: limit, keepalive: request.keepalive });
        const answered = answer.url;
        if (answered === undefined || answered === '') {
          return this.blocked(request, 'blocked by CORS', url);
        }
        // [EN] A transport may have followed redirects itself: from here on the URL is the one that answered. [CN] 传输层可能自行跟随了重定向：此后 URL 以实际应答者为准。
        const reached = cylAjaxCanonicalUrl(answered);
        if (reached === null) {
          return this.errorProperties(request, 0, 'blocked: answered by an unusable address', 'error');
        }
        url = reached;
        request.finalUrl = url;
        if (request.secure && cylAjaxIsInsecureHttp(url)) {
          return this.blocked(request, INSECURE_TEXT, url);
        }
        status = answer.status;
        foreign = foreign || !cylAjaxIsSameOrigin(url, origin);
        const corsOrigin = opaque ? 'null' : origin;
        if (request.withCredentials || !foreign) {
          for (const value of answer.headers.get('set-cookie') ?? []) {
            this.cookies.setCookie(url, value);
          }
        }
        const location = headerValue(answer.headers, 'Location');
        if (CYL_AJAX_REDIRECTS.includes(status) && location !== null) {
          if (hop === MAX_REDIRECTS) {
            return this.errorProperties(request, 0, 'too many redirects', 'error');
          }
          // [EN] As a browser: a redirect answer of another origin needs CORS too. [CN] 与浏览器一致：其他源的重定向应答同样需要 CORS。
          if (foreign && !cylAjaxCorsAllows(answer.headers, corsOrigin, request.withCredentials)) {
            return this.blocked(request, 'blocked by CORS', url);
          }
          const previous = url;
          const next = cylAjaxCanonicalUrl(cylAjaxResolve(location, url));
          if (next === null) {
            return this.errorProperties(request, 0, 'blocked: redirect to an unusable address', 'error');
          }
          url = next;
          request.finalUrl = url;
          if (request.secure && cylAjaxIsInsecureHttp(url)) {
            return this.blocked(request, INSECURE_TEXT, url);
          }
          if (cylAjaxOriginOf(previous) !== cylAjaxOriginOf(url)) {
            opaque = opaque || !cylAjaxIsSameOrigin(previous, origin);
            for (const name of Array.from(headers.keys())) {
              if (name.toLowerCase() === 'authorization') {
                headers.delete(name);
              }
            }
          }
          if ((status === 303 && method !== 'HEAD') || ((status === 301 || status === 302) && method === 'POST')) {
            method = 'GET';
            body = null;
            for (const name of Array.from(headers.keys())) {
              if (BODY_HEADERS.includes(name.toLowerCase())) {
                headers.delete(name);
              }
            }
          }
          foreign = foreign || !cylAjaxIsSameOrigin(url, origin);
          const again = this.preflightIfNeeded(request, url, method, headers, body, timeout, foreign, opaque);
          if (again !== null) {
            const refusal = await again;
            if (refusal !== null) {
              return refusal;
            }
          }
          continue;
        }
        if (request.aborted) {
          return this.errorProperties(request, 0, 'aborted', 'abort');
        }
        if (foreign && !cylAjaxCorsAllows(answer.headers, corsOrigin, request.withCredentials)) {
          return this.blocked(request, 'blocked by CORS', url);
        }
        // [EN] Before the body is copied into text or base64. [CN] 在 body 被复制为文本或 base64 之前。
        if (answer.tooLarge === true || answer.body.byteLength > limit) {
          return this.errorProperties(request, 0, 'the answer is larger than ' + limit + ' bytes', 'error');
        }
        const pageHeaders: Record<string, Object> = {};
        let contentType: string | null = null;
        answer.headers.forEach((values: string[], name: string): void => {
          if (name === 'set-cookie' || name === 'set-cookie2') {
            return;
          }
          if (name === 'content-type') {
            contentType = values[0];
          }
          if (!foreign || cylAjaxIsExposedHeader(name, answer.headers, request.withCredentials)) {
            pageHeaders[name] = values.join(', ');
          }
        });
        const statusText = answer.statusText !== '' ? answer.statusText : cylAjaxStatusText(status);
        const headersProperties = this.stateProperties(request, STATE_HEADERS_RECEIVED, status, statusText);
        headersProperties['headers'] = pageHeaders;
        headersProperties['responseURL'] = url.split('#')[0];
        if (!request.silent) {
          this.sendProperties(headersProperties);
        }
        const loadingProperties = this.stateProperties(request, STATE_LOADING, status, statusText);
        loadingProperties['responseURL'] = url.split('#')[0];
        if (!request.silent) {
          this.sendProperties(loadingProperties);
        }
        // [EN] A left page's `keepalive` answer reaches nobody. [CN] 已离开页面的 `keepalive` 应答不交给任何人。
        request.answerBytes = request.silent ? 0 : answer.body.byteLength;
        const result = this.stateProperties(request, STATE_DONE, status, statusText);
        result['headers'] = pageHeaders;
        // [EN] The address after the redirects, the page's `responseURL`; only for an answer that passed CORS.
        // [CN] 重定向之后的地址，即页面的 `responseURL`；只给通过 CORS 检查的应答。
        result['responseURL'] = url.split('#')[0];
        if (responseType === 'arraybuffer' || responseType === 'blob') {
          result['responseText'] = '';
          result['responseBase64'] = this.codec.base64Encode(answer.body);
        } else {
          const charset = request.responseCharset ?? (contentType === null ? null : cylAjaxCharsetOf(contentType));
          result['responseText'] = this.codec.decode(answer.body, charset);
        }
        return result;
      }
      return this.errorProperties(request, 0, 'too many redirects', 'error');
    } catch (error) {
      // [EN] The message of a network error may name an address: the log has it, the page gets the code.
      // [CN] 网络错误的消息可能包含地址：写入日志，页面只得到错误码。
      console.warn('CYLJSBridge: ' + String(error));
      const code = (error as Record<string, Object> | null)?.['code'];
      // [EN] Only for errors with a code (the network's): others may quote a header or the body. [CN] 仅限带错误码的（网络）错误：其他错误可能引用请求头或 body。
      if (typeof code === 'number') {
        // eslint-disable-next-line @typescript-eslint/no-wrapper-object-types -- [EN] ArkTS callers have no `unknown`, and `object` excludes strings and numbers. [CN] ArkTS 调用方没有 `unknown`，`object` 不含字符串与数字。
        request.failure = 'network error ' + code + ': ' + String((error as Record<string, Object>)['message']);
      }
      // [EN] 1007900028: rcp's own limit, the same as the page's, ran out. [CN] 1007900028：rcp 自身的时限（与页面相同）到期。
      let errorType: string = code === 1007900028 ? 'timeout' : 'error';
      if (request.aborted) {
        errorType = 'abort';
      }
      return this.errorProperties(request, 0, typeof code === 'number' ? 'network error ' + code : 'network error', errorType);
    }
  }

  // [EN] The page's text carries no address: it goes to the native log only. [CN] 交给页面的文本不含地址：地址只写入原生日志。
  private blocked(request: CYLAjaxRequestState, text: string, address: string): Record<string, Object> {
    console.warn('CYLJSBridge: ' + text + ': ' + address);
    return this.errorProperties(request, 0, text, 'error');
  }

  private headerOf(headers: Map<string, string>, name: string): string | null {
    for (const [key, value] of headers) {
      if (key.toLowerCase() === name.toLowerCase()) {
        return value;
      }
    }
    return null;
  }
}
