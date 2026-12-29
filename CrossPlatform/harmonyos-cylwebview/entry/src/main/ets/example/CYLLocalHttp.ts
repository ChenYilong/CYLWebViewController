/**
 * [EN] The pure HTTP side of the phone's own web server on HarmonyOS (docs/Local-Server.md, H1 of
 *      docs/Local-Server-CrossPlatform.md): an incremental request parser, a router and the response writer. It has no
 *      ArkUI and no HarmonyOS import, so `node --test --experimental-strip-types entry/test/CYLLocalHttp.test.mjs` runs it;
 *      the socket part (`CYLLocalServer.ets`) only feeds bytes in and writes bytes out. ArkTS compiles this file too:
 *      no `any`, no object literal types, no enum, no global TextEncoder / TextDecoder (bytes are converted here).
 *      Same behaviour as the Android `CYLLocalServer`: longest prefix wins, no route is a 404, a handler that throws is a
 *      500, `Connection: close`, `Cache-Control: no-store` unless a handler sets it, an optional token (403). Limits here:
 *      the head at most 16 KiB (else 431), the body at most 1 MiB (else 413; Android answers 413 above 8 MiB),
 *      `Transfer-Encoding` other than `identity` is 501 (Android accepts a chunked body), a malformed request is 400, and a
 *      path with a `..` segment, plain or percent-encoded, is 400.
 * [CN] 鸿蒙上手机自带 Web 服务的纯 HTTP 部分（docs/Local-Server.md，docs/Local-Server-CrossPlatform.md 的 H1）：增量请求解析器、
 *      路由器与响应写出。不依赖 ArkUI 与鸿蒙模块，因此可用 `node --test --experimental-strip-types
 *      entry/test/CYLLocalHttp.test.mjs` 运行；socket 部分（`CYLLocalServer.ets`）只负责送入字节、写出字节。ArkTS 同样会编译
 *      本文件：不使用 `any`、对象字面量类型、enum，也不使用全局 TextEncoder / TextDecoder（字节转换在这里完成）。
 *      行为与 Android 的 `CYLLocalServer` 相同：最长前缀优先、无匹配为 404、处理器抛错为 500、`Connection: close`、
 *      除非处理器设置否则加 `Cache-Control: no-store`、可选令牌（403）。本实现的限制：请求头最多 16 KiB（否则 431），请求体最多
 *      1 MiB（否则 413；Android 超过 8 MiB 时应答 413），`Transfer-Encoding` 不是 `identity` 为 501（Android 接受分块请求体），
 *      格式错误为 400，路径含 `..` 段（明文或百分号编码）为 400。
 */

/** [EN] The largest head (request line and headers) and body accepted. [CN] 接受的请求头（请求行与头部）与请求体的最大字节数。 */
export const CYL_MAX_HEAD_BYTES: number = 16384;
export const CYL_MAX_BODY_BYTES: number = 1048576;
export const CYL_MAX_HEADER_LINES: number = 100;

/** [EN] The states of [CYLRequestParser]. [CN] [CYLRequestParser] 的状态。 */
export const CYL_PARSE_MORE: number = 0;
export const CYL_PARSE_DONE: number = 1;
export const CYL_PARSE_ERROR: number = 2;

// MARK: - text and bytes

/** [EN] UTF-8 bytes of a text (surrogate pairs become 4 bytes; a lone surrogate becomes U+FFFD). [CN] 文本的 UTF-8 字节（代理对为 4 字节；孤立代理项变为 U+FFFD）。 */
export function cylUtf8Encode(text: string): Uint8Array {
  const bytes: number[] = [];
  for (let i = 0; i < text.length; i++) {
    let code = text.charCodeAt(i);
    if (code >= 0xd800 && code <= 0xdbff && i + 1 < text.length) {
      const low = text.charCodeAt(i + 1);
      if (low >= 0xdc00 && low <= 0xdfff) {
        code = 0x10000 + ((code - 0xd800) << 10) + (low - 0xdc00);
        i++;
      }
    }
    if (code >= 0xd800 && code <= 0xdfff) {
      code = 0xfffd;
    }
    if (code < 0x80) {
      bytes.push(code);
    } else if (code < 0x800) {
      bytes.push(0xc0 | (code >> 6), 0x80 | (code & 0x3f));
    } else if (code < 0x10000) {
      bytes.push(0xe0 | (code >> 12), 0x80 | ((code >> 6) & 0x3f), 0x80 | (code & 0x3f));
    } else {
      bytes.push(0xf0 | (code >> 18), 0x80 | ((code >> 12) & 0x3f), 0x80 | ((code >> 6) & 0x3f), 0x80 | (code & 0x3f));
    }
  }
  return Uint8Array.from(bytes);
}

/** [EN] The text of UTF-8 bytes; an invalid or truncated sequence becomes U+FFFD. [CN] UTF-8 字节对应的文本；非法或被截断的序列变为 U+FFFD。 */
export function cylUtf8Decode(bytes: Uint8Array): string {
  let text = '';
  let i = 0;
  while (i < bytes.length) {
    const first = bytes[i];
    let need = 0;
    let code = first;
    if (first >= 0xc2 && first <= 0xdf) {
      need = 1;
      code = first & 0x1f;
    } else if (first >= 0xe0 && first <= 0xef) {
      need = 2;
      code = first & 0x0f;
    } else if (first >= 0xf0 && first <= 0xf4) {
      need = 3;
      code = first & 0x07;
    } else if (first >= 0x80) {
      text += '\ufffd';
      i++;
      continue;
    }
    let used = 1;
    while (used <= need && i + used < bytes.length && (bytes[i + used] & 0xc0) === 0x80) {
      code = (code << 6) | (bytes[i + used] & 0x3f);
      used++;
    }
    const complete = used === need + 1;
    const overlong = (need === 2 && code < 0x800) || (need === 3 && code < 0x10000);
    const bad = code > 0x10ffff || (code >= 0xd800 && code <= 0xdfff);
    text += complete && !overlong && !bad ? String.fromCodePoint(code) : '\ufffd';
    i += used;
  }
  return text;
}

/** [EN] Each byte as one character (the head of a request is ISO-8859-1). [CN] 每个字节对应一个字符（请求头为 ISO-8859-1）。 */
export function cylLatin1Decode(bytes: Uint8Array, start: number, end: number): string {
  let text = '';
  for (let i = start; i < end; i++) {
    text += String.fromCharCode(bytes[i]);
  }
  return text;
}

function cylConcat(a: Uint8Array, b: Uint8Array): Uint8Array {
  if (a.length === 0) {
    return b;
  }
  const joined = new Uint8Array(a.length + b.length);
  joined.set(a, 0);
  joined.set(b, a.length);
  return joined;
}

function cylHexValue(code: number): number {
  if (code >= 48 && code <= 57) {
    return code - 48;
  }
  if (code >= 65 && code <= 70) {
    return code - 55;
  }
  if (code >= 97 && code <= 102) {
    return code - 87;
  }
  return -1;
}

/**
 * [EN] Percent-decodes a text into bytes (`plusIsSpace` for form text); undefined when a `%` is not followed by two hex
 *      digits. [CN] 把文本按百分号解码为字节（表单文本时 `+` 为空格）；`%` 后不是两位十六进制时返回 undefined。
 */
export function cylPercentDecodeBytes(text: string, plusIsSpace: boolean): Uint8Array | undefined {
  const out: number[] = [];
  const raw = cylUtf8Encode(text);
  for (let i = 0; i < raw.length; i++) {
    const byte = raw[i];
    if (byte === 0x25) {
      const high = i + 1 < raw.length ? cylHexValue(raw[i + 1]) : -1;
      const low = i + 2 < raw.length ? cylHexValue(raw[i + 2]) : -1;
      if (high < 0 || low < 0) {
        return undefined;
      }
      out.push(high * 16 + low);
      i += 2;
    } else if (byte === 0x2b && plusIsSpace) {
      out.push(0x20);
    } else {
      out.push(byte);
    }
  }
  return Uint8Array.from(out);
}

/** [EN] Like Java's `URLDecoder`: `+` is a space, `%XX` is a byte of UTF-8; a bad sequence leaves the text as it is. [CN] 同 Java 的 `URLDecoder`：`+` 为空格，`%XX` 为 UTF-8 的一个字节；非法序列时保持原文。 */
export function cylFormDecode(text: string): string {
  const bytes = cylPercentDecodeBytes(text, true);
  return bytes === undefined ? text : cylUtf8Decode(bytes);
}

/** [EN] Like Java's `URLEncoder`: letters, digits and `.-*_` stay, a space is `+`, everything else is `%XX` of UTF-8 (so `(none)` is `%28none%29`). [CN] 同 Java 的 `URLEncoder`：字母、数字与 `.-*_` 保持，空格为 `+`，其余为 UTF-8 的 `%XX`（因此 `(none)` 变为 `%28none%29`）。 */
export function cylFormEncode(text: string): string {
  const hex = '0123456789ABCDEF';
  let out = '';
  const bytes = cylUtf8Encode(text);
  for (let i = 0; i < bytes.length; i++) {
    const b = bytes[i];
    const plain = (b >= 48 && b <= 57) || (b >= 65 && b <= 90) || (b >= 97 && b <= 122) || b === 0x2e || b === 0x2d ||
      b === 0x2a || b === 0x5f;
    if (plain) {
      out += String.fromCharCode(b);
    } else if (b === 0x20) {
      out += '+';
    } else {
      out += '%' + hex.charAt(b >> 4) + hex.charAt(b & 15);
    }
  }
  return out;
}

/**
 * [EN] False when the path, after percent-decoding, has a `..` segment (also with `\` as separator), a NUL byte, or a bad
 *      percent sequence: `/web/../x`, `/web/%2e%2e/x`, `/web/%2E%2E%2Fx`, `/web/..%5cx`.
 * [CN] 路径经百分号解码后含 `..` 段（`\` 也算分隔符）、NUL 字节或非法百分号序列时返回 false：`/web/../x`、`/web/%2e%2e/x`、
 *      `/web/%2E%2E%2Fx`、`/web/..%5cx`。
 */
export function cylIsSafePath(path: string): boolean {
  const bytes = cylPercentDecodeBytes(path, false);
  if (bytes === undefined) {
    return false;
  }
  const decoded = cylUtf8Decode(bytes);
  if (decoded.includes('\u0000')) {
    return false;
  }
  return !decoded.replace(/\\/g, '/').split('/').some((segment: string): boolean => segment === '..');
}

// MARK: - request

/** [EN] One header of a response; `Set-Cookie` can repeat because a response has a list of these. [CN] 响应的一个头；响应持有一个列表，因此 `Set-Cookie` 可以重复。 */
export class CYLHeaderPair {
  name: string;
  value: string;

  constructor(name: string, value: string) {
    this.name = name;
    this.value = value;
  }
}

/**
 * [EN] One request. Header names are lower case; a header sent twice is joined with ", ". [host] is the Host header (a
 *      handler tells `127.0.0.1` from `localhost` by it).
 * [CN] 一个请求。头名称为小写；重复出现的头以 ", " 连接。[host] 是 Host 头（处理器据此区分 `127.0.0.1` 与 `localhost`）。
 */
export class CYLLocalRequest {
  method: string = '';
  /** [EN] The path as sent (not decoded), without the query. [CN] 原样的路径（未解码），不含查询。 */
  path: string = '';
  query: string = '';
  headers: Map<string, string> = new Map<string, string>();
  body: Uint8Array = new Uint8Array(0);

  get host(): string {
    return this.headers.get('host') ?? '';
  }

  get bodyText(): string {
    return cylUtf8Decode(this.body);
  }

  /** [EN] The header of this lower-case name, or undefined. [CN] 该小写名称的头，没有则为 undefined。 */
  header(name: string): string | undefined {
    return this.headers.get(name);
  }

  /** [EN] The decoded value of a query parameter (`+` is a space), or undefined. [CN] 查询参数解码后的值（`+` 为空格），没有则为 undefined。 */
  param(name: string): string | undefined {
    for (const pair of this.query.split('&')) {
      const cut = pair.indexOf('=');
      const key = cut < 0 ? pair : pair.substring(0, cut);
      if (key === name) {
        return cut < 0 ? '' : cylFormDecode(pair.substring(cut + 1));
      }
    }
    return undefined;
  }
}

function cylFindHeadEnd(bytes: Uint8Array): number {
  for (let i = 0; i + 3 < bytes.length; i++) {
    if (bytes[i] === 13 && bytes[i + 1] === 10 && bytes[i + 2] === 13 && bytes[i + 3] === 10) {
      return i;
    }
  }
  return -1;
}

/**
 * [EN] Reads one request from chunks of any size: `feed` each chunk; `state` is MORE until the whole request is there, then
 *      DONE (`request` is set) or ERROR (`status` is 400, 413, 431 or 501). Bytes after the body are ignored.
 * [CN] 从任意大小的分块读取一个请求：逐块 `feed`；整个请求到齐前 `state` 为 MORE，之后为 DONE（`request` 已设置）或
 *      ERROR（`status` 为 400、413、431 或 501）。请求体之后的字节被忽略。
 */
export class CYLRequestParser {
  state: number = CYL_PARSE_MORE;
  status: number = 0;
  reason: string = '';
  request: CYLLocalRequest | undefined = undefined;
  private buffer: Uint8Array = new Uint8Array(0);
  private head: CYLLocalRequest | undefined = undefined;
  private bodyStart: number = 0;
  private bodyLength: number = 0;

  feed(chunk: Uint8Array): number {
    if (this.state !== CYL_PARSE_MORE) {
      return this.state;
    }
    this.buffer = cylConcat(this.buffer, chunk);
    if (this.head === undefined) {
      const end = cylFindHeadEnd(this.buffer);
      if (end < 0) {
        if (this.buffer.length > CYL_MAX_HEAD_BYTES) {
          return this.fail(431, 'request head too large');
        }
        return this.state;
      }
      if (end + 4 > CYL_MAX_HEAD_BYTES) {
        return this.fail(431, 'request head too large');
      }
      if (!this.readHead(cylLatin1Decode(this.buffer, 0, end), end + 4)) {
        return this.state;
      }
    }
    if (this.buffer.length - this.bodyStart >= this.bodyLength) {
      const request = this.head as CYLLocalRequest;
      request.body = this.buffer.slice(this.bodyStart, this.bodyStart + this.bodyLength);
      this.request = request;
      this.state = CYL_PARSE_DONE;
    }
    return this.state;
  }

  private fail(status: number, reason: string): number {
    this.status = status;
    this.reason = reason;
    this.state = CYL_PARSE_ERROR;
    return this.state;
  }

  // [EN] Returns false when the head is wrong (the parser is then in ERROR). [CN] 请求头有误时返回 false（解析器随即为 ERROR）。
  private readHead(text: string, bodyStart: number): boolean {
    const lines = text.split('\r\n');
    const parts = lines[0].split(' ');
    if (parts.length !== 3 || !/^[A-Z]+$/.test(parts[0]) || !parts[2].startsWith('HTTP/1.')) {
      this.fail(400, 'bad request line');
      return false;
    }
    const target = parts[1];
    if (!target.startsWith('/')) {
      this.fail(400, 'bad request target');
      return false;
    }
    if (lines.length - 1 > CYL_MAX_HEADER_LINES) {
      this.fail(431, 'too many header lines');
      return false;
    }
    const request = new CYLLocalRequest();
    request.method = parts[0];
    const noFragment = target.includes('#') ? target.substring(0, target.indexOf('#')) : target;
    const cut = noFragment.indexOf('?');
    request.path = cut < 0 ? noFragment : noFragment.substring(0, cut);
    request.query = cut < 0 ? '' : noFragment.substring(cut + 1);
    for (let i = 1; i < lines.length; i++) {
      const colon = lines[i].indexOf(':');
      if (colon <= 0) {
        this.fail(400, 'bad header line');
        return false;
      }
      const name = lines[i].substring(0, colon).trim().toLowerCase();
      const value = lines[i].substring(colon + 1).trim();
      const before = request.headers.get(name);
      request.headers.set(name, before === undefined ? value : before + ', ' + value);
    }
    const coding = request.headers.get('transfer-encoding');
    if (coding !== undefined && coding.toLowerCase() !== 'identity') {
      this.fail(501, 'transfer encoding not supported');
      return false;
    }
    const length = request.headers.get('content-length');
    if (length !== undefined) {
      if (!/^[0-9]{1,9}$/.test(length)) {
        this.fail(400, 'bad content length');
        return false;
      }
      this.bodyLength = Number(length);
      if (this.bodyLength > CYL_MAX_BODY_BYTES) {
        this.fail(413, 'request body too large');
        return false;
      }
    }
    this.head = request;
    this.bodyStart = bodyStart;
    return true;
  }
}

// MARK: - response

/**
 * [EN] The answer of a handler. `headers` is a list of pairs (`Set-Cookie` can repeat). `Content-Length` and
 *      `Connection: close` are added by [cylSerializeResponse]. `delayMs` is a wait the socket server honours before it
 *      writes (the `/slow` route), so this file stays free of timers.
 * [CN] 处理器的应答。`headers` 是成对的列表（`Set-Cookie` 可重复）。`Content-Length` 与 `Connection: close` 由
 *      [cylSerializeResponse] 添加。`delayMs` 是 socket 服务器在写出前等待的毫秒数（`/slow` 路由），因此本文件不含计时器。
 */
export class CYLLocalResponse {
  status: number = 200;
  body: Uint8Array = new Uint8Array(0);
  contentType: string = 'text/html; charset=utf-8';
  headers: CYLHeaderPair[] = [];
  delayMs: number = 0;

  /** [EN] A text response. [CN] 文本响应。 */
  static text(text: string, status: number = 200, contentType: string = 'text/html; charset=utf-8',
    headers: CYLHeaderPair[] = []): CYLLocalResponse {
    const response = new CYLLocalResponse();
    response.status = status;
    response.body = cylUtf8Encode(text);
    response.contentType = contentType;
    response.headers = headers;
    return response;
  }

  /** [EN] A 302 to `location`. [CN] 指向 `location` 的 302。 */
  static redirect(location: string, headers: CYLHeaderPair[] = []): CYLLocalResponse {
    const response = new CYLLocalResponse();
    response.status = 302;
    response.headers = [new CYLHeaderPair('Location', location)].concat(headers);
    return response;
  }
}

/** [EN] The reason phrase of a status; the same table as Android, "Status" for the rest. [CN] 状态码的原因短语；与 Android 相同的表，其余为 "Status"。 */
export function cylReasonOf(status: number): string {
  const table: Map<number, string> = new Map<number, string>([
    [200, 'OK'], [204, 'No Content'], [301, 'Moved Permanently'], [302, 'Found'], [304, 'Not Modified'],
    [400, 'Bad Request'], [401, 'Unauthorized'], [403, 'Forbidden'], [404, 'Not Found'], [413, 'Payload Too Large'],
    [418, "I'm a teapot"], [431, 'Request Header Fields Too Large'], [500, 'Internal Server Error'],
    [501, 'Not Implemented'], [503, 'Service Unavailable']
  ]);
  return table.get(status) ?? 'Status';
}

/**
 * [EN] The bytes to write: status line, `Content-Type`, `Content-Length` (bytes, not characters), `Connection: close`,
 *      `Cache-Control: no-store` unless the handler set one, the handler's headers, then the body (not for HEAD).
 * [CN] 要写出的字节：状态行、`Content-Type`、`Content-Length`（字节数而非字符数）、`Connection: close`、除非处理器设置否则加
 *      `Cache-Control: no-store`、处理器的头，然后是正文（HEAD 没有正文）。
 */
export function cylSerializeResponse(response: CYLLocalResponse, method: string): Uint8Array {
  let head = 'HTTP/1.1 ' + response.status + ' ' + cylReasonOf(response.status) + '\r\n';
  head += 'Content-Type: ' + response.contentType + '\r\nContent-Length: ' + response.body.length + '\r\nConnection: close\r\n';
  if (!response.headers.some((pair: CYLHeaderPair): boolean => pair.name.toLowerCase() === 'cache-control')) {
    head += 'Cache-Control: no-store\r\n';
  }
  response.headers.forEach((pair: CYLHeaderPair): void => {
    head += pair.name + ': ' + pair.value + '\r\n';
  });
  head += '\r\n';
  const headBytes = cylUtf8Encode(head);
  return method === 'HEAD' ? headBytes : cylConcat(headBytes, response.body);
}

/** [EN] The response of a request the parser refused. [CN] 解析器拒绝的请求所对应的响应。 */
export function cylErrorResponse(parser: CYLRequestParser): CYLLocalResponse {
  return CYLLocalResponse.text(parser.reason, parser.status, 'text/plain; charset=utf-8');
}

// MARK: - router

export type CYLLocalHandler = (request: CYLLocalRequest) => CYLLocalResponse;

class CYLLocalRoute {
  prefix: string;
  handler: CYLLocalHandler;

  constructor(prefix: string, handler: CYLLocalHandler) {
    this.prefix = prefix;
    this.handler = handler;
  }
}

/** [EN] The route rule of iOS and Android: `/echo` answers `/echo` and `/echo/x`, never `/echoes`. [CN] 与 iOS、Android 相同的路由规则：`/echo` 匹配 `/echo` 与 `/echo/x`，不匹配 `/echoes`。 */
function cylRouteMatches(path: string, prefix: string): boolean {
  return prefix.endsWith('/') ? path.startsWith(prefix) : path === prefix || path.startsWith(prefix + '/');
}

/**
 * [EN] Routes by path prefix, longest prefix first. With a `token`, a request must carry it as the `token` query parameter
 *      or the `x-cyl-token` header, else 403 (checked before the path).
 * [CN] 按路径前缀路由，最长前缀优先。设置了 `token` 时，请求必须以 `token` 查询参数或 `x-cyl-token` 头带上它，否则 403（先于路径检查）。
 */
export class CYLLocalRouter {
  private routes: CYLLocalRoute[] = [];
  private token: string | undefined;
  private allowedHosts: string[] | undefined;

  /**
   * [EN] `allowedHosts` (lower case, without a port): a request whose Host header names another host, or none, is a 403, so a web
   *      page that points its own name at 127.0.0.1 (DNS rebinding) is refused. [CN] `allowedHosts`（小写、不含端口）：Host 头指向
   *      其他主机或缺失的请求返回 403，因此把自己的域名指向 127.0.0.1 的网页（DNS 重绑定）会被拒绝。
   */
  constructor(token: string | undefined = undefined, allowedHosts: string[] | undefined = undefined) {
    this.token = token;
    this.allowedHosts = allowedHosts;
  }

  /** [EN] Answers `prefix` and the paths below it (whole path parts; a prefix ending in `/` answers what is below it); a second call with the same prefix replaces the first. [CN] 处理 `prefix` 及其下的路径（按完整路径段；以 `/` 结尾的前缀处理其下的路径）；相同前缀再次调用会替换。 */
  route(prefix: string, handler: CYLLocalHandler): void {
    this.routes = this.routes.filter((route: CYLLocalRoute): boolean => route.prefix !== prefix);
    this.routes.push(new CYLLocalRoute(prefix, handler));
  }

  handle(request: CYLLocalRequest): CYLLocalResponse {
    if (this.allowedHosts !== undefined && !this.allowedHosts.includes(request.host.toLowerCase().replace(/:\d*$/, ''))) {
      return CYLLocalResponse.text('forbidden: host not allowed', 403, 'text/plain; charset=utf-8');
    }
    if (this.token !== undefined && request.param('token') !== this.token && request.header('x-cyl-token') !== this.token) {
      return CYLLocalResponse.text('forbidden: token missing or wrong', 403, 'text/plain; charset=utf-8');
    }
    if (!cylIsSafePath(request.path)) {
      return CYLLocalResponse.text('bad path: ' + request.path, 400, 'text/plain; charset=utf-8');
    }
    let best: CYLLocalRoute | undefined = undefined;
    for (const route of this.routes) {
      if (cylRouteMatches(request.path, route.prefix) && (best === undefined || route.prefix.length > best.prefix.length)) {
        best = route;
      }
    }
    if (best === undefined) {
      return CYLLocalResponse.text('no route for ' + request.path, 404, 'text/plain; charset=utf-8');
    }
    try {
      return best.handler(request);
    } catch (error) {
      return CYLLocalResponse.text('handler failed: ' + (error as Error).message, 500, 'text/plain; charset=utf-8');
    }
  }
}

// MARK: - deadline

/** [EN] How long a client has to send its whole request, and how long the answer may take after its delay. [CN] 客户端发完整个请求的时限，以及应答在延迟之后允许的发送时间。 */
export const CYL_REQUEST_DEADLINE_MS: number = 15000;

/**
 * [EN] The one timer of a connection. `start` sets the total time for the request (bytes that trickle in do not extend it);
 *      `answering` replaces it with the response's own delay plus the same time to send; `stop` ends it.
 * [CN] 每个连接唯一的计时器。`start` 设定接收请求的总时限（零星到达的字节不会延长）；`answering` 换成响应自身的延迟加同样的
 *      发送时限；`stop` 结束计时。
 */
export class CYLConnectionDeadline {
  private timer: number = -1;
  private expire: () => void;
  private timeoutMs: number;

  constructor(expire: () => void, timeoutMs: number = CYL_REQUEST_DEADLINE_MS) {
    this.expire = expire;
    this.timeoutMs = timeoutMs;
  }

  start(): void {
    this.arm(this.timeoutMs);
  }

  answering(delayMs: number): void {
    this.arm(delayMs + this.timeoutMs);
  }

  stop(): void {
    if (this.timer !== -1) {
      clearTimeout(this.timer);
      this.timer = -1;
    }
  }

  private arm(ms: number): void {
    this.stop();
    this.timer = setTimeout((): void => {
      this.timer = -1;
      this.expire();
    }, ms) as number;
  }
}

// MARK: - files

/** [EN] The MIME type of a file name by extension (`.wasm` is `application/wasm`); the table of Android's `mimeOf`. [CN] 按扩展名得到文件的 MIME 类型（`.wasm` 为 `application/wasm`）；与 Android `mimeOf` 相同的表。 */
export function cylMimeOf(name: string): string {
  const dot = name.lastIndexOf('.');
  const extension = dot < 0 ? '' : name.substring(dot + 1).toLowerCase();
  const table: Map<string, string> = new Map<string, string>([
    ['html', 'text/html; charset=utf-8'], ['htm', 'text/html; charset=utf-8'],
    ['js', 'text/javascript; charset=utf-8'], ['mjs', 'text/javascript; charset=utf-8'],
    ['css', 'text/css; charset=utf-8'], ['json', 'application/json; charset=utf-8'], ['wasm', 'application/wasm'],
    ['txt', 'text/plain; charset=utf-8'], ['svg', 'image/svg+xml'], ['png', 'image/png'], ['jpg', 'image/jpeg'],
    ['jpeg', 'image/jpeg'], ['gif', 'image/gif'], ['webp', 'image/webp'], ['mp4', 'video/mp4'], ['mp3', 'audio/mpeg']
  ]);
  return table.get(extension) ?? 'application/octet-stream';
}

/**
 * [EN] The answer of an asset route: the file below `prefix` (`<prefix>index.html` for a path that ends in `/`), read by
 *      `read` (relative path, no leading slash; undefined when there is no such file), 404 otherwise. The router has
 *      already refused `..`.
 * [CN] 资源路由的应答：`prefix` 之下的文件（以 `/` 结尾的路径对应 `<prefix>index.html`），由 `read`（相对路径，无前导斜杠；
 *      文件不存在时返回 undefined）读取，否则 404。`..` 已被路由器拒绝。
 */
export function cylAssetResponse(request: CYLLocalRequest, prefix: string, root: string,
  read: (file: string) => Uint8Array | undefined): CYLLocalResponse {
  // [EN] Percent-decoded once, as on iOS and Android; a backslash is no part of a file name here. [CN] 与 iOS、Android 一致，只做一次百分号解码；反斜杠不作为文件名的一部分。
  const decoded = cylPercentDecodeBytes(request.path.substring(prefix.length), false);
  let relative = decoded === undefined ? '' : cylUtf8Decode(decoded);
  if (decoded === undefined || relative.includes('\\')) {
    return CYLLocalResponse.text('not found', 404, 'text/plain; charset=utf-8');
  }
  if (relative.length === 0 || relative.endsWith('/')) {
    relative += 'index.html';
  }
  const file = (root.replace(/\/+$/, '') + '/' + relative).replace(/^\/+/, '');
  const bytes = read(file);
  if (bytes === undefined) {
    return CYLLocalResponse.text('not found: ' + file, 404, 'text/plain; charset=utf-8');
  }
  const response = new CYLLocalResponse();
  response.body = bytes;
  response.contentType = cylMimeOf(file);
  return response;
}
