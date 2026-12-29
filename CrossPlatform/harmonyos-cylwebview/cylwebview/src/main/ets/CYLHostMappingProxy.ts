// [EN] HTTPDNS for ArkWeb pages: a local proxy that connects a host name to the IP the app resolved. For https (CONNECT) TLS is
//      kept end to end (the page still talks TLS to the real host name, so SNI and the certificate check use the host name); a plain
//      http request is forwarded with a rewritten head, one request per connection.
//      The same design as Android (a local proxy) and iOS (`CYLWebHostMapping`). This file is plain TypeScript with no ArkUI
//      import: the sockets are interfaces, so `node --test` runs it with fakes. The ArkTS side (`TCPSocketServer`,
//      `ProxyController.applyProxyOverride`) is `CYLWebHostMapping.ets`.
//      Run on the emulator (API 21, 2026-12-19, one IP per host). Several IPs per host have node tests only, and no run was on a
//      physical device (docs/HarmonyOS-Pool-HostMapping.md). The system DNS fallback, plain http and the ordered
//      writes toward the server came after that run: node tests only.
// [CN] ArkWeb 页面的 HTTPDNS：本地代理，把主机名连接到 App 解析出的 IP。https（CONNECT）的 TLS 保持端到端（页面仍用真实主机名做 TLS，
//      因此 SNI 与证书校验使用主机名）；明文 http 请求改写请求头后转发，一个连接一个请求。与 Android（本地代理）、iOS（`CYLWebHostMapping`）同一设计。本文件为纯 TypeScript，
//      不导入 ArkUI：socket 是接口，`node --test` 可用替身运行。ArkTS 部分（`TCPSocketServer`、
//      `ProxyController.applyProxyOverride`）在 `CYLWebHostMapping.ets`。
//      已在模拟器上运行（API 21，2026-12-19，每个主机一个 IP）。每个主机多个 IP 只有 node 测试，且未在真机上运行过
//      （docs/HarmonyOS-Pool-HostMapping.md）。系统 DNS 回退、明文 http 与发往服务器的顺序写入在那次运行之后加入，只有 node 测试。

/**
 * [EN] "host=ip" lines or a record to a lower-case map of host to its IPs, in order. One host may have several IPs (several A
 *      records): "host=ip1,ip2", or the same host on more lines. A part without "=" that is an IP belongs to the host before it;
 *      anything else without "=", an empty side or a blank is ignored.
 * [CN] 把 “host=ip” 行或对象转为小写主机名到 IP 列表（保持顺序）的映射。一个主机可有多个 IP（多条 A 记录）：写作 “host=ip1,ip2”，
 *      或多行同一主机。不含 “=” 且是 IP 的部分归属它前面的主机；其他不含 “=”、一侧为空或空白的部分被忽略。
 */
// [EN] `[::1]` as `::1`: `connect` takes the address without brackets. [CN] `[::1]` 变为 `::1`：`connect` 接收不带方括号的地址。
function cylUnbracketed(address: string): string {
  return address.startsWith('[') && address.endsWith(']') ? address.slice(1, -1) : address;
}

export function cylParseHostMappings(input: string | Record<string, string>): Map<string, string[]> {
  const out = new Map<string, string[]>();
  const pairs: Array<Array<string>> = [];
  if (typeof input === 'string') {
    input.split(/[\n,;]/).forEach((line: string): void => {
      const i = line.indexOf('=');
      const part = cylUnbracketed(line.trim());
      if (i > 0) {
        pairs.push([line.slice(0, i), line.slice(i + 1)]);
      } else if (pairs.length > 0 && (cylIPv4Bytes(part) !== null || cylIPv6Groups(part) !== null)) {
        pairs.push([pairs[pairs.length - 1][0], part]);
      }
    });
  } else {
    Object.keys(input).forEach((k: string): void => { pairs.push([k, input[k]]); });
  }
  for (const pair of pairs) {
    const host = pair[0].trim().toLowerCase();
    const ips = pair[1].split(',').map((ip: string): string => cylUnbracketed(ip.trim())).filter((ip: string): boolean => ip !== '');
    if (host !== '' && ips.length > 0) {
      out.set(host, (out.get(host) ?? []).concat(ips));
    }
  }
  return out;
}

export interface CYLConnectHead {
  host: string;
  port: number;
  /** [EN] Bytes of the head, with the blank line. [CN] 请求头的字节数（含空行）。 */
  length: number;
}

/**
 * [EN] The first request of a proxy client: `CONNECT host:port HTTP/1.x`, ended by a blank line. Returns `'incomplete'`
 *      while the blank line has not arrived, `'invalid'` for anything else (another method, a bad port, a head over 8 KB).
 * [CN] 代理客户端的第一个请求：`CONNECT host:port HTTP/1.x`，以空行结束。空行未到时返回 `'incomplete'`，其他情况（别的方法、
 *      端口错误、请求头超过 8 KB）返回 `'invalid'`。
 */
export function cylParseConnectHead(bytes: Uint8Array): CYLConnectHead | 'incomplete' | 'invalid' {
  const limit = Math.min(bytes.length, 8192);
  let end = -1;
  for (let i = 3; i < limit; i++) {
    if (bytes[i] === 10 && bytes[i - 1] === 13 && bytes[i - 2] === 10 && bytes[i - 3] === 13) {
      end = i + 1;
      break;
    }
  }
  if (end < 0) {
    return bytes.length >= 8192 ? 'invalid' : 'incomplete';
  }
  let text = '';
  for (let i = 0; i < end; i++) {
    text += String.fromCharCode(bytes[i]);
  }
  const m = /^CONNECT (\[[0-9a-fA-F:.]+\]|[^\s:\/]+):(\d{1,5}) HTTP\/1\.[01]\r\n/.exec(text);
  if (m === null) {
    return 'invalid';
  }
  const port = Number(m[2]);
  if (port < 1 || port > 65535) {
    return 'invalid';
  }
  return { host: m[1].replace(/^\[|\]$/g, '').toLowerCase(), port: port, length: end };
}

export interface CYLHttpHead {
  host: string;
  port: number;
  /** [EN] Bytes of the head as the client sent it, with the blank line. [CN] 客户端发来的请求头字节数（含空行）。 */
  length: number;
  /** [EN] The head for the server: origin form, `Host` of the address, `Connection: close`. [CN] 发给服务器的请求头：origin 形式、地址中的 `Host`、`Connection: close`。 */
  forward: string;
  bodyLength: number;
}

// [EN] The longest head of a plain http request (its cookies are in it). [CN] 明文 http 请求头的最大长度（含 cookie）。
const CYL_MAX_HTTP_HEAD_BYTES = 64 * 1024;

/**
 * [EN] A plain http request to a proxy: `METHOD http://host[:port]/path HTTP/1.x` and its headers. The head is rewritten for the server, and the
 *      connection serves this one request: `bodyLength` (from `Content-Length`) says where it ends. `'invalid'`: another form, user information,
 *      `Transfer-Encoding`, more than one `Content-Length`, a folded or malformed header line, a head over 64 KiB.
 * [CN] 发给代理的明文 http 请求：`METHOD http://host[:port]/path HTTP/1.x` 及请求头。请求头为服务器改写，一个连接只处理这一个请求：
 *      `bodyLength`（取自 `Content-Length`）决定它在哪里结束。`'invalid'`：其他形式、带用户信息、`Transfer-Encoding`、多个 `Content-Length`、
 *      折行或格式错误的头行、超过 64 KiB 的请求头。
 */
export function cylParseHttpHead(bytes: Uint8Array): CYLHttpHead | 'incomplete' | 'invalid' {
  const head = cylHeadLines(bytes);
  if (head === 'incomplete' || head === 'invalid') {
    return head;
  }
  const lines: string[] = head.lines;
  const request = /^([!#$%&'*+.^_`|~0-9a-z-]+) http:\/\/(\[[0-9a-f:.]+\]|[^\s:/?#@[\]]+)(?::(\d{1,5}))?([/?][^\s#]*)? (HTTP\/1\.[01])$/i.exec(lines[0]);
  if (request === null) {
    return 'invalid';
  }
  const written: string | undefined = request[3];
  const port = written === undefined ? 80 : Number(written);
  if (port < 1 || port > 65535) {
    return 'invalid';
  }
  const fields = cylHeaderFields(lines);
  if (fields === null) {
    return 'invalid';
  }
  let path: string = '/';
  if (request[4] !== undefined) {
    path = request[4].startsWith('?') ? '/' + request[4] : request[4];
  }
  let forward = request[1] + ' ' + path + ' ' + request[5].toUpperCase() + '\r\nHost: ' + request[2] + (written === undefined ? '' : ':' + written) + '\r\n';
  for (let i = 0; i < fields.names.length; i++) {
    if (fields.dropped.indexOf(fields.names[i]) < 0) {
      forward += lines[i + 1] + '\r\n';
    }
  }
  forward += 'Connection: close\r\n\r\n';
  return { host: request[2].replace(/^\[|\]$/g, '').toLowerCase(), port: port, length: head.length, forward: forward, bodyLength: fields.bodyLength };
}

// [EN] The lines of a complete head and its length in bytes. [CN] 完整请求头的各行及其字节长度。
function cylHeadLines(bytes: Uint8Array): { lines: string[]; length: number } | 'incomplete' | 'invalid' {
  const limit = Math.min(bytes.length, CYL_MAX_HTTP_HEAD_BYTES);
  let end = -1;
  for (let i = 3; i < limit; i++) {
    if (bytes[i] === 10 && bytes[i - 1] === 13 && bytes[i - 2] === 10 && bytes[i - 3] === 13) {
      end = i + 1;
      break;
    }
  }
  if (end < 0) {
    return bytes.length >= CYL_MAX_HTTP_HEAD_BYTES ? 'invalid' : 'incomplete';
  }
  let text = '';
  for (let i = 0; i < end - 4; i++) {
    text += String.fromCharCode(bytes[i]);
  }
  const lines: string[] = text.split('\r\n');
  if (lines.some((line: string): boolean => /[\r\n\0]/.test(line))) {
    return 'invalid';
  }
  return { lines: lines, length: end };
}

// [EN] The header names (lower case), the ones not passed on, and the body's length; null when a header refuses the request.
// [CN] 请求头名称（小写）、不转发的名称以及请求体长度；某个头使请求被拒绝时为 null。
function cylHeaderFields(lines: string[]): { names: string[]; dropped: string[]; bodyLength: number } | null {
  const names: string[] = [];
  const values: string[] = [];
  for (let i = 1; i < lines.length; i++) {
    const header = /^([!#$%&'*+.^_`|~0-9A-Za-z-]+):(.*)$/.exec(lines[i]);
    if (header === null) {
      return null;
    }
    names.push(header[1].toLowerCase());
    values.push(header[2].trim());
  }
  // [EN] Headers of this hop only are not passed on; the ones that frame the request stay. [CN] 仅本跳有效的头不转发；决定请求边界的头保留。
  const dropped: string[] = ['host', 'connection', 'keep-alive', 'proxy-connection', 'proxy-authorization'];
  let bodyLength = 0;
  let lengths = 0;
  for (let i = 0; i < names.length; i++) {
    if (names[i] === 'transfer-encoding') {
      return null;
    }
    if (names[i] === 'content-length') {
      if (++lengths > 1 || !/^\d{1,15}$/.test(values[i])) {
        return null;
      }
      bodyLength = Number(values[i]);
    } else if (names[i] === 'connection') {
      values[i].toLowerCase().split(',').forEach((token: string): void => {
        if (token.trim() !== 'content-length') {
          dropped.push(token.trim());
        }
      });
    }
  }
  return { names: names, dropped: dropped, bodyLength: bodyLength };
}

function cylIPv4Bytes(text: string): number[] | null {
  const m = /^(\d{1,3})\.(\d{1,3})\.(\d{1,3})\.(\d{1,3})$/.exec(text);
  if (m === null) {
    return null;
  }
  const out = [Number(m[1]), Number(m[2]), Number(m[3]), Number(m[4])];
  return out.every((n: number): boolean => n <= 255) ? out : null;
}

// [EN] The eight 16-bit groups of an IPv6 text ("::" and a trailing IPv4 allowed), null when it is not one. [CN] IPv6 文本的八个 16 位段（允许 “::” 与结尾的 IPv4），不是时为 null。
function cylIPv6Groups(text: string): number[] | null {
  let s = text.split('%')[0];
  const dotted = /^(.*:)(\d+\.\d+\.\d+\.\d+)$/.exec(s);
  if (dotted !== null) {
    const v4 = cylIPv4Bytes(dotted[2]);
    if (v4 === null) {
      return null;
    }
    s = dotted[1] + (v4[0] * 256 + v4[1]).toString(16) + ':' + (v4[2] * 256 + v4[3]).toString(16);
  }
  const halves = s.split('::');
  if (halves.length > 2) {
    return null;
  }
  const head: string[] = halves[0] === '' ? [] : halves[0].split(':');
  const tail: string[] = halves.length < 2 || halves[1] === '' ? [] : halves[1].split(':');
  const missing = 8 - head.length - tail.length;
  if (halves.length === 1 ? missing !== 0 : missing < 1) {
    return null;
  }
  const all: string[] = head.slice();
  for (let i = 0; i < missing; i++) {
    all.push('0');
  }
  tail.forEach((part: string): void => { all.push(part); });
  if (!all.every((part: string): boolean => /^[0-9a-fA-F]{1,4}$/.test(part))) {
    return null;
  }
  return all.map((part: string): number => parseInt(part, 16));
}

function cylIsLocalIPv4(a: number, b: number): boolean {
  return a === 0 || a === 10 || a === 127 || (a === 100 && b >= 64 && b <= 127) || (a === 169 && b === 254) || (a === 172 && b >= 16 && b <= 31) || (a === 192 && b === 168);
}

/**
 * [EN] True for an address on the device or its local network: loopback, unspecified, private, carrier-grade NAT and
 *      link-local, IPv4, IPv6, and an IPv4 inside IPv4-mapped, NAT64 or 6to4 IPv6. A text that is no IP address is true
 *      (refused). [CN] 设备本机或本地网络的地址返回 true：回环、未指定、私有、运营商级 NAT 与链路本地地址（IPv4、IPv6，以及
 *      IPv4 映射、NAT64、6to4 IPv6 中嵌入的 IPv4）。不是 IP 地址的文本也返回 true（拒绝）。
 */
export function cylIsLocalAddress(ip: string): boolean {
  const v4 = cylIPv4Bytes(ip);
  if (v4 !== null) {
    return cylIsLocalIPv4(v4[0], v4[1]);
  }
  const g = cylIPv6Groups(ip);
  if (g === null) {
    return true;
  }
  if (g.slice(0, 5).every((n: number): boolean => n === 0) && (g[5] === 0xffff || g[5] === 0)) {
    // [EN] `::`, `::1` and the IPv4-mapped / compatible forms. [CN] `::`、`::1` 以及 IPv4 映射 / 兼容形式。
    return cylIsLocalIPv4(g[6] >> 8, g[6] & 255);
  }
  // [EN] The IPv4 inside NAT64 (64:ff9b::/96) and 6to4 (2002::/16). [CN] NAT64（64:ff9b::/96）与 6to4（2002::/16）中嵌入的 IPv4。
  if (g[0] === 0x64 && g[1] === 0xff9b && g.slice(2, 6).every((n: number): boolean => n === 0)) {
    return cylIsLocalIPv4(g[6] >> 8, g[6] & 255);
  }
  if (g[0] === 0x2002) {
    return cylIsLocalIPv4(g[1] >> 8, g[1] & 255);
  }
  return (g[0] & 0xfe00) === 0xfc00 || (g[0] & 0xffc0) === 0xfe80;
}

/** [EN] Bypass rules as the proxy gets them: trimmed, lower case, without blanks and repeats. [CN] 交给代理的绕过规则：去空白、转小写、去掉空项与重复项。 */
export function cylBypassRules(rules: string[]): string[] {
  const out: string[] = [];
  rules.forEach((rule: string): void => {
    const text = rule.trim().toLowerCase();
    if (text !== '' && out.indexOf(text) < 0) {
      out.push(text);
    }
  });
  return out;
}

/**
 * [EN] Bypass rules for private IPv4 literals (10/8, 172.16/12, 192.168/16), always set: such pages connect directly, as before http used the proxy,
 *      which refuses a local target without a mapping. Wildcards, the documented form of a rule.
 * [CN] 私有 IPv4 字面量（10/8、172.16/12、192.168/16）的绕过规则，始终设置：这类页面直接连接，与 http 走代理之前一致（代理拒绝没有映射的本地目标）。
 *      使用规则文档给出的通配符形式。
 */
export function cylPrivateBypassRules(): string[] {
  const rules: string[] = ['10.*', '192.168.*'];
  for (let second = 16; second <= 31; second++) {
    rules.push('172.' + second.toString() + '.*');
  }
  return rules;
}

export function cylSameRules(a: string[], b: string[]): boolean {
  return a.length === b.length && a.every((rule: string, index: number): boolean => rule === b[index]);
}

/**
 * [EN] Waits for a call that answers through a callback, at most `limitMs`; then `late` is the reason, so the queue goes on.
 * [CN] 等待通过回调应答的调用，最长 `limitMs`；超时以 `late` 作为原因返回，使队列继续。
 */
export function cylAnswerWithin(call: (done: (reason: string | null) => void) => void, limitMs: number, late: string): Promise<string | null> {
  return new Promise<string | null>((resolve: (value: string | null) => void, reject: (error: Error) => void): void => {
    const timer: number = setTimeout((): void => resolve(late), limitMs) as number;
    try {
      call((reason: string | null): void => {
        clearTimeout(timer);
        resolve(reason);
      });
    } catch (error) {
      clearTimeout(timer);
      reject(error as Error);
    }
  });
}

/** [EN] Runs asynchronous works one after another, in the order they were asked; a failure does not stop the next. [CN] 按请求顺序依次执行异步任务；某个失败不影响下一个。 */
export class CYLSerialQueue {
  private tail: Promise<void> = Promise.resolve();

  run<T>(work: () => Promise<T>): Promise<T> {
    const result: Promise<T> = this.tail.then((): Promise<T> => work());
    this.tail = result.then((): void => {}, (): void => {});
    return result;
  }
}

/**
 * [EN] Closes a server and never throws or waits. `TCPSocketServer.close` is API 20: below it the method is missing, or (OpenHarmony 5.1.0) exists
 *      and returns no promise. [CN] 关闭服务器，从不抛错也不等待。`TCPSocketServer.close` 为 API 20：低版本上该方法不存在，
 *      或（OpenHarmony 5.1.0）存在但不返回 Promise。
 */
export function cylCloseQuietly(close: () => Promise<void>): void {
  try {
    close().catch((): void => {});
  } catch (error) {
    // [EN] No `close` on this system. [CN] 本系统没有 `close`。
  }
}

/** [EN] The order of stopping the proxy: the open tunnels first, then the server. [CN] 停止代理的顺序：先结束已打开的隧道，再关闭服务器。 */
export function cylStopProxyServer(sessions: Set<CYLConnectSession>, close: (() => Promise<void>) | null): void {
  Array.from(sessions).forEach((session: CYLConnectSession): void => session.clientClosed());
  sessions.clear();
  if (close !== null) {
    cylCloseQuietly(close);
  }
}

/** [EN] One listening socket of the proxy. `close` is null where the system has none. [CN] 代理的一个监听套接字；系统没有 `close` 时为 null。 */
export interface CYLListening<C> {
  port: number;
  onConnect: (handler: (client: C) => void) => void;
  close: (() => Promise<void>) | null;
}

/**
 * [EN] The port of the proxy. After `shut` a client that still reaches a listening socket is handed to `refuse`: below API 20
 *      `TCPSocketServer.close` is missing, so the socket stays open, and it must not go on serving as a proxy for any app on the
 *      phone. Such a socket is used again by the next `open`, instead of one more port each time.
 * [CN] 代理的端口。`shut` 之后仍连到监听套接字的客户端交给 `refuse`：API 20 以下没有 `TCPSocketServer.close`，套接字保持打开，
 *      但不能继续为手机上任意应用充当代理。下一次 `open` 复用该套接字，而不是每次再开一个端口。
 */
export class CYLProxyPort<C> {
  private current: CYLListening<C> | null = null;
  private accept: ((client: C) => void) | null = null;
  private refuse: (client: C) => void;

  constructor(refuse: (client: C) => void) {
    this.refuse = refuse;
  }

  /** [EN] Serves clients with `accept` and returns the port; `listen` is called only when no socket is open. [CN] 用 `accept` 处理客户端并返回端口；只有没有打开的套接字时才调用 `listen`。 */
  async open(listen: () => Promise<CYLListening<C>>, accept: (client: C) => void): Promise<number> {
    let listening = this.current;
    if (listening === null) {
      const made: CYLListening<C> = await listen();
      made.onConnect((client: C): void => {
        const serve = this.accept;
        if (this.current === made && serve !== null) {
          serve(client);
        } else {
          this.refuse(client);
        }
      });
      this.current = made;
      listening = made;
    }
    this.accept = accept;
    return listening.port;
  }

  shut(): void {
    this.accept = null;
    const listening = this.current;
    if (listening !== null && listening.close !== null) {
      this.current = null;
      cylCloseQuietly(listening.close);
    }
  }
}

/**
 * [EN] `enable` / `disable` of the proxy, one after another. `enabled` is true from an `enable` call until `disable`, or until the latest `enable` fails;
 *      a start that throws is a reason, not a rejected promise. [CN] 代理的 `enable` / `disable`，依次执行。`enabled` 从调用 `enable` 起为 true，
 *      直到 `disable` 或最近一次 `enable` 失败；启动时抛出的异常作为原因返回，而不是让 Promise 拒绝。
 */
export class CYLProxyLifecycle {
  private queue: CYLSerialQueue = new CYLSerialQueue();
  private wanted: boolean = false;
  private calls: number = 0;
  private start: () => Promise<string | null>;
  private stop: () => Promise<void>;

  constructor(start: () => Promise<string | null>, stop: () => Promise<void>) {
    this.start = start;
    this.stop = stop;
  }

  get enabled(): boolean {
    return this.wanted;
  }

  async enable(): Promise<string | null> {
    this.wanted = true;
    const call = ++this.calls;
    let reason: string | null = null;
    try {
      reason = await this.queue.run(this.start);
    } catch (error) {
      reason = 'enable failed: ' + (error as Error).message;
    }
    if (reason !== null && call === this.calls) {
      this.wanted = false;
    }
    return reason;
  }

  disable(): Promise<void> {
    this.wanted = false;
    this.calls++;
    return this.queue.run(this.stop);
  }
}

export interface CYLProxyClient {
  write(bytes: Uint8Array): void;
  /** [EN] Set by the session; called when a send toward the client failed. [CN] 由会话设置；向客户端发送失败时调用。 */
  onSendFailed?: (() => void) | null;
  /** [EN] Calls `done` once the socket is closed, which may be after `close` while queued bytes are sent. [CN] socket 关闭后调用 `done`；发送排队字节时可能晚于 `close`。 */
  whenClosed?(done: () => void): void;
  /** [EN] `now`: the client is gone or the proxy stops, so what is still queued is dropped; else the queued bytes are sent first. [CN] `now`：客户端已离开或代理停止，丢弃排队字节；否则先发送完排队字节。 */
  close(now?: boolean): void;
}

// [EN] How long a close waits for the queued sends toward the server. Toward a client there is no limit (0): a page that reads slowly gets the
//      whole response. [CN] 关闭时等待发往服务器的排队数据的最长时间。发往客户端没有时限（0）：读得慢的页面也能拿到完整响应。
export const CYL_FLUSH_LIMIT_MS = 5000;

// [EN] A socket cannot be paused here, so the bytes waiting for a slower side are limited: per connection and per direction, and over all
//      connections. A connection that would go over is ended, so an upload or download of more than this over a slow side fails.
// [CN] 这里的 socket 无法暂停，因此等待较慢一端的字节数设上限：每个连接每个方向一个，所有连接合计一个。将超限的连接会被结束，
//      所以经由较慢一端、超过该大小的上传或下载会失败。
export const CYL_MAX_QUEUED_BYTES = 64 * 1024 * 1024;
export const CYL_MAX_HELD_BYTES = 128 * 1024 * 1024;
// [EN] The first bytes a connection holds are outside that total, so connections that fill it do not end all the others. All those first bytes
//      together have a room of their own, so the bytes held never go over the total plus that room, however many connections there are.
// [CN] 每个连接最初持有的字节不计入该总量，占满总量的连接不会使其他连接全部结束。这些最初字节合计另有上限空间，因此无论有多少连接，持有的
//      字节都不会超过总量加上该空间。
export const CYL_FREE_HELD_BYTES = 64 * 1024;
export const CYL_RESERVE_HELD_BYTES = 32 * 1024 * 1024;

/**
 * [EN] The bytes all connections may hold together, not counting the first `free` of each; with those counted, never over `limit + reserve`.
 * [CN] 所有连接合计可持有的字节数，各连接最初的 `free` 字节不计；计入它们时也绝不超过 `limit + reserve`。
 */
export class CYLByteBudget {
  used: number = 0;
  private limit: number;
  private free: number;
  private reserve: number;
  // [EN] Every byte held, the free ones too. [CN] 持有的全部字节，含不计入总量的部分。
  private total: number = 0;

  constructor(limit: number, free: number = 0, reserve: number = 0) {
    this.limit = limit;
    this.free = free;
    this.reserve = reserve;
  }

  /** [EN] `count` more bytes for a connection that holds `held`. [CN] 已持有 `held` 字节的连接再持有 `count` 字节。 */
  take(count: number, held: number = 0): boolean {
    const charged: number = this.charged(count, held);
    if (this.used + charged > this.limit || this.total + count > this.limit + this.reserve) {
      return false;
    }
    this.used += charged;
    this.total += count;
    return true;
  }

  /** [EN] `count` bytes back from a connection that holds `held` afterwards. [CN] 连接归还 `count` 字节后持有 `held` 字节。 */
  give(count: number, held: number = 0): void {
    this.used -= this.charged(count, held);
    this.total -= count;
  }

  private charged(count: number, held: number): number {
    return Math.max(0, held + count - this.free) - Math.max(0, held - this.free);
  }
}

const CYL_PROXY_BUDGET = new CYLByteBudget(CYL_MAX_HELD_BYTES, CYL_FREE_HELD_BYTES, CYL_RESERVE_HELD_BYTES);

/**
 * [EN] Sends one after another: a socket `send` is asynchronous, so two un-awaited calls can overlap and a close can cut the last one off.
 * [CN] 逐个发送：socket 的 `send` 是异步的，两个不等待的调用可能交叠，关闭也可能截断最后一个。
 */
export class CYLOrderedWriter {
  /** [EN] Called once when a send failed or the queue went over a limit; the socket is closed already and the queue dropped. [CN] 发送失败或队列超限时调用一次；此时 socket 已关闭、队列已丢弃。 */
  onFail: (() => void) | null = null;
  private shutDone: (() => void) | null = null;

  private tail: Promise<void> = Promise.resolve();
  private closing: boolean = false;
  private shut: boolean = false;
  private send: (bytes: Uint8Array) => Promise<void>;
  private closeSocket: () => void;
  private limitMs: number;
  private budget: CYLByteBudget;
  private maxQueued: number;
  private queued: number = 0;

  constructor(send: (bytes: Uint8Array) => Promise<void>, closeSocket: () => void, limitMs: number = CYL_FLUSH_LIMIT_MS,
    budget: CYLByteBudget = CYL_PROXY_BUDGET, maxQueued: number = CYL_MAX_QUEUED_BYTES) {
    this.send = send;
    this.closeSocket = closeSocket;
    this.limitMs = limitMs;
    this.budget = budget;
    this.maxQueued = maxQueued;
  }

  /** [EN] Calls `done` once the socket is closed, at once when it already is. [CN] socket 关闭后调用 `done`，已关闭则立即调用。 */
  whenShut(done: () => void): void {
    if (this.shut) {
      done();
    } else {
      this.shutDone = done;
    }
  }

  write(bytes: Uint8Array): void {
    if (this.closing) {
      return;
    }
    const count: number = bytes.length;
    if (this.queued + count > this.maxQueued || !this.budget.take(count, this.queued)) {
      this.fail();
      return;
    }
    this.queued += count;
    this.tail = this.tail.then((): Promise<void> => this.shut ? Promise.resolve() : this.send(bytes).then((): void => this.sent(count)))
      .catch((): void => this.fail());
  }

  private sent(count: number): void {
    if (!this.shut) {
      this.queued -= count;
      this.budget.give(count, this.queued);
    }
  }

  // [EN] The next bytes must not follow a gap, so nothing more is sent. [CN] 缺口之后的字节不能再发，因此不再发送任何内容。
  private fail(): void {
    if (this.shut) {
      return;
    }
    this.closing = true;
    this.finish();
    if (this.onFail !== null) {
      this.onFail();
    }
  }

  close(now: boolean): void {
    this.closing = true;
    if (now) {
      this.finish();
      return;
    }
    const timer: number = this.limitMs > 0 ? setTimeout((): void => this.finish(), this.limitMs) as number : -1;
    this.tail.then((): void => {
      clearTimeout(timer);
      this.finish();
    });
  }

  private finish(): void {
    if (!this.shut) {
      this.shut = true;
      this.budget.give(this.queued);
      this.queued = 0;
      this.closeSocket();
      if (this.shutDone !== null) {
        this.shutDone();
      }
    }
  }
}

/**
 * [EN] The server side: sends go one after another and `close` waits for the last one (at most `limitMs`), so bytes the client sent are not lost;
 *      `close(true)` drops them.
 * [CN] 服务器一侧：逐个发送，`close` 等最后一个发送结束（最长 `limitMs`），客户端已发的字节不会丢失；`close(true)` 则丢弃。
 */
export function cylOrderedUpstream(send: (bytes: Uint8Array) => Promise<void>, closeSocket: () => void, limitMs: number = CYL_FLUSH_LIMIT_MS,
  budget: CYLByteBudget = CYL_PROXY_BUDGET): CYLProxyUpstream {
  const writer = new CYLOrderedWriter(send, closeSocket, limitMs, budget);
  const upstream: CYLProxyUpstream = {
    write: (bytes: Uint8Array): void => writer.write(bytes),
    close: (now?: boolean): void => writer.close(now === true),
    onSendFailed: null
  };
  writer.onFail = (): void => {
    if (upstream.onSendFailed !== null && upstream.onSendFailed !== undefined) {
      upstream.onSendFailed();
    }
  };
  return upstream;
}

/** [EN] A socket ends on `close` or on `error`; some failures report only `error`. [CN] socket 以 `close` 或 `error` 结束；有些故障只报告 `error`。 */
export function cylOnSocketEnd(onClose: (handler: () => void) => void, onError: (handler: () => void) => void, ended: () => void): void {
  onClose(ended);
  onError(ended);
}

export interface CYLProxyUpstream {
  write(bytes: Uint8Array): void;
  /** [EN] `now`: what is still queued is dropped. [CN] `now`：丢弃排队字节。 */
  close(now?: boolean): void;
  /** [EN] Set by the session; called when a send toward the server failed. [CN] 由会话设置；向服务器发送失败时调用。 */
  onSendFailed?: (() => void) | null;
}

/**
 * [EN] What the session needs from the platform: the IP (or IPs, tried in order) of a host (the app's mapping first, then the system's resolver),
 *      and a TCP connection to an IP. `connect` rejects when it cannot connect.
 * [CN] 会话需要平台提供的能力：主机的 IP（先用 App 的映射，再用系统解析）以及到某个 IP 的 TCP 连接。`connect` 无法连接时拒绝。
 */
export interface CYLProxyNetwork {
  resolve(host: string): Promise<string | string[] | null>;
  /** [EN] Asked when every address of `resolve` failed: a lookup of more addresses, or null when there is no fallback for the host. [CN] `resolve` 的地址全部失败时询问：查询更多地址的方法；该主机没有回退时返回 null。 */
  fallback?(host: string): (() => Promise<string | string[] | null>) | null;
  connect(ip: string, port: number, onData: (bytes: Uint8Array) => void, onClose: () => void): Promise<CYLProxyUpstream>;
}

// [EN] Bytes a client may send before its tunnel is up (the head is capped at 8 KiB by the parser): more closes the session. [CN] 隧道建立前客户端最多可发送的字节数（请求头由解析器限制为 8 KiB）：超过则关闭会话。
export const CYL_MAX_PENDING_BYTES = 1024 * 1024;
// [EN] The same for a plain http request, whose body a browser sends at once. [CN] 明文 http 请求的同类上限：浏览器会立即发送请求体。
export const CYL_MAX_PENDING_HTTP_BYTES = 16 * 1024 * 1024;

// [EN] How long a tunnel may take to come up (resolve and connect together) before the client gets a 502. With several addresses each one but the last has
//      two thirds of it (10 s, as on Android and iOS), the last has what is left, and the total grows, up to four times this.
// [CN] 隧道建立（解析加连接）允许的最长时间，超过则客户端收到 502。有多个地址时除最后一个外每个地址得到它的三分之二（10 秒，与 Android、iOS 一致），最后一个使用剩余时间，
//      总时间随之增长，最多为它的四倍。
export const CYL_CONNECT_TIMEOUT_MS = 15000;

const ENCODER_OK = 'HTTP/1.1 200 Connection Established\r\n\r\n';
const ENCODER_BAD_REQUEST = 'HTTP/1.1 400 Bad Request\r\nConnection: close\r\n\r\n';
const ENCODER_BAD_GATEWAY = 'HTTP/1.1 502 Bad Gateway\r\nConnection: close\r\n\r\n';
const ENCODER_TOO_LARGE = 'HTTP/1.1 413 Payload Too Large\r\nConnection: close\r\n\r\n';

function ascii(text: string): Uint8Array {
  const out = new Uint8Array(text.length);
  for (let i = 0; i < text.length; i++) {
    out[i] = text.charCodeAt(i) & 255;
  }
  return out;
}

function join(a: Uint8Array, b: Uint8Array): Uint8Array {
  const out = new Uint8Array(a.length + b.length);
  out.set(a, 0);
  out.set(b, a.length);
  return out;
}

/**
 * [EN] One client of the local proxy. Bytes of the client go to `feed`. A plain http request is forwarded to its server with a rewritten head, one request
 *      per connection (`cylParseHttpHead`). Else the session reads the CONNECT head, asks for the IP
 *      (the mapping makes the host name go to the IP the app chose), connects, answers 200 and then copies bytes both ways
 *      without looking at them (TLS stays end to end). Bytes that arrived with the head or before the connection is up are
 *      kept and sent first (up to 1 MiB for a tunnel, else 400; up to 16 MiB of a plain request's body, else 413). Any failure answers 400 or 502 and closes.
 *      A plain request whose client leaves before the answer ended is aborted: what is queued for the server is dropped, so a cancelled
 *      POST is not completed by the proxy. A tunnel sends what it has first (5 s at most). Upload progress in a page measures the way to the proxy.
 * [CN] 本地代理的一个客户端。客户端的字节交给 `feed`。明文 http 请求改写请求头后转发给服务器，一个连接一个请求（`cylParseHttpHead`）。
 *      否则会话读取 CONNECT 请求头，查询 IP（映射使主机名走向 App 选定的 IP），
 *      建立连接，应答 200，然后双向拷贝字节且不查看内容（TLS 保持端到端）。与请求头一起到达或连接建立前到达的字节会被保留并先发送
 *      （隧道最多 1 MiB，否则 400；明文请求体最多 16 MiB，否则 413）。任何失败都应答 400 或 502 并关闭。明文请求的客户端在响应结束前离开即为中止：
 *      发往服务器的排队数据被丢弃，因此代理不会替已取消的 POST 把它发完。隧道则先发完已有数据（最长 5 秒）。页面里的上传进度量的是到代理这一段。
 */
export class CYLConnectSession {
  /** [EN] Called once for every tunnel and plain http request: host, port and the IP connected to (null: none connected), for an event log. [CN] 每条隧道与每个明文 http 请求调用一次：主机、端口与连上的 IP（null 表示没有连上），用于事件日志。 */
  onTunnel: ((host: string, port: number, ip: string | null) => void) | null = null;
  /** [EN] Called once when the session has closed, whoever closed it, and its client socket too. [CN] 会话关闭（无论由谁关闭）且客户端 socket 也已关闭时调用一次。 */
  onClosed: (() => void) | null = null;

  private client: CYLProxyClient;
  private network: CYLProxyNetwork;
  private buffer: Uint8Array = new Uint8Array(0);
  private upstream: CYLProxyUpstream | null = null;
  private state: 'head' | 'connecting' | 'open' | 'closed' = 'head';
  private timeoutMs: number;
  private timer: number = -1;
  private addressMs: number;
  private budget: CYLByteBudget;
  // [EN] Body pieces that arrived while connecting; joined once, when the connection is up. [CN] 连接期间到达的请求体分块；连接建立后一次性拼接。
  private pending: Uint8Array[] = [];
  private pendingBytes: number = 0;
  private abandonAttempt: (() => void) | null = null;
  private gone: boolean = false;
  // [EN] A plain http request: the head for the server, and the body bytes still to pass. Both null for a tunnel. [CN] 明文 http 请求：发给服务器的请求头与尚需转发的请求体字节数；隧道时均为 null。
  private forward: string | null = null;
  private remaining: number | null = null;

  constructor(client: CYLProxyClient, network: CYLProxyNetwork, timeoutMs: number = CYL_CONNECT_TIMEOUT_MS, budget: CYLByteBudget = CYL_PROXY_BUDGET) {
    this.client = client;
    this.network = network;
    this.timeoutMs = timeoutMs;
    this.addressMs = Math.floor(timeoutMs * 2 / 3);
    this.budget = budget;
    this.client.onSendFailed = (): void => this.close(true, true);
  }

  feed(bytes: Uint8Array): void {
    if (this.state === 'closed') {
      return;
    }
    if (this.state === 'open' && this.upstream !== null) {
      this.pass(this.upstream, bytes);
      return;
    }
    if (this.state !== 'head') {
      this.hold(bytes);
      return;
    }
    this.buffer = join(this.buffer, bytes);
    let tunnel = true;
    for (let i = 0; i < this.buffer.length && i < 8; i++) {
      tunnel = tunnel && this.buffer[i] === 'CONNECT '.charCodeAt(i);
    }
    const head: CYLConnectHead | CYLHttpHead | 'incomplete' | 'invalid' = tunnel ? cylParseConnectHead(this.buffer) : cylParseHttpHead(this.buffer);
    if (head === 'incomplete') {
      return;
    }
    if (head === 'invalid') {
      this.fail(ENCODER_BAD_REQUEST);
      return;
    }
    if (!tunnel) {
      this.forward = (head as CYLHttpHead).forward;
      this.remaining = (head as CYLHttpHead).bodyLength;
    }
    this.state = 'connecting';
    const rest: Uint8Array = this.buffer.slice(head.length);
    this.buffer = new Uint8Array(0);
    this.open(head.host, head.port);
    if (rest.length > 0) {
      this.hold(rest);
    }
  }

  private hold(bytes: Uint8Array): void {
    if (this.state === 'closed') {
      return;
    }
    const limit: number = this.forward === null ? CYL_MAX_PENDING_BYTES : CYL_MAX_PENDING_HTTP_BYTES;
    if (this.pendingBytes + bytes.length > limit || !this.budget.take(bytes.length, this.pendingBytes)) {
      this.fail(this.forward === null ? ENCODER_BAD_REQUEST : ENCODER_TOO_LARGE);
      return;
    }
    this.pendingBytes += bytes.length;
    this.pending.push(bytes);
  }

  private takePending(): Uint8Array {
    const out = new Uint8Array(this.pendingBytes);
    let at = 0;
    this.pending.forEach((piece: Uint8Array): void => {
      out.set(piece, at);
      at += piece.length;
    });
    this.dropPending();
    return out;
  }

  private dropPending(): void {
    this.budget.give(this.pendingBytes);
    this.pendingBytes = 0;
    this.pending = [];
  }

  // [EN] Bytes of the client to the server. For a plain request only its own body passes: more would be a second request, maybe for another host, so
  //      the connection closes instead. [CN] 客户端字节发往服务器。明文请求只转发它自己的请求体：多出的字节是第二个请求（可能发往其他主机），因此关闭连接。
  private pass(upstream: CYLProxyUpstream, bytes: Uint8Array): void {
    if (this.remaining === null) {
      upstream.write(bytes);
      return;
    }
    const own = bytes.length > this.remaining ? bytes.slice(0, this.remaining) : bytes;
    this.remaining -= own.length;
    if (own.length > 0) {
      upstream.write(own);
    }
    if (own.length < bytes.length) {
      this.close();
    }
  }

  /** [EN] The client went away. [CN] 客户端已断开。 */
  clientClosed(): void {
    if (this.gone) {
      return;
    }
    this.gone = true;
    if (this.state === 'closed') {
      // [EN] Still sending the end of the response: nobody reads it now. [CN] 仍在发送响应的末尾：现在已无人接收。
      this.client.close(true);
      return;
    }
    this.close(true, this.forward !== null);
  }

  private open(host: string, port: number): void {
    // [EN] A resolve or connect that never answers ends with a 502 after the timeout; a late connection is closed (see below). [CN] 一直不应答的解析或连接在超时后以 502 结束；晚到的连接会被关闭（见下）。
    this.timer = setTimeout((): void => {
      this.fail(ENCODER_BAD_GATEWAY);
    }, this.timeoutMs) as number;
    this.network.resolve(host).then((answer: string | string[] | null): Promise<CYLProxyUpstream | null> => {
      const ips: string[] = answer === null ? [] : (typeof answer === 'string' ? [answer] : answer);
      return this.connectFirst(host, port, ips);
    }).then((upstream: CYLProxyUpstream | null): void => {
      if (upstream === null) {
        this.fail(ENCODER_BAD_GATEWAY);
        return;
      }
      if (this.state === 'closed') {
        upstream.close();
        return;
      }
      this.stopTimer();
      this.upstream = upstream;
      this.state = 'open';
      upstream.onSendFailed = (): void => this.close();
      if (this.forward === null) {
        this.client.write(ascii(ENCODER_OK));
      } else {
        upstream.write(ascii(this.forward));
      }
      const waiting = this.takePending();
      if (waiting.length > 0) {
        this.pass(upstream, waiting);
      }
    }, (): void => {
      this.fail(ENCODER_BAD_GATEWAY);
    });
  }

  // [EN] The IPs in order until one connects (failover). Each address but the last has its own time, so a silent one cannot use up the time of the next;
  //      the last one has what is left of the overall limit, which grows with their number.
  // [CN] 按顺序尝试各 IP，直到某个连接成功（故障切换）。除最后一个外每个地址单独限时，无应答的地址不会耗尽后续地址的时间；
  //      最后一个地址使用总时限的剩余部分，总时限随地址数增长。
  private async connectFirst(host: string, port: number, ips: string[]): Promise<CYLProxyUpstream | null> {
    const fallback: (() => Promise<string | string[] | null>) | null = ips.length > 0 && this.network.fallback !== undefined ? this.network.fallback(host) : null;
    const attempts: number = ips.length + (fallback === null ? 0 : 1);
    const startedAt: number = Date.now();
    if (attempts > 1) {
      this.allowFor(attempts, startedAt);
    }
    // [EN] The system DNS is asked once, when it is first needed. [CN] 系统 DNS 只在首次需要时询问一次。
    let looked: Promise<string[]> | null = null;
    const more = (): Promise<string[]> => {
      if (looked === null) {
        looked = fallback === null ? Promise.resolve([] as string[]) : this.otherAddresses(fallback, ips);
      }
      return looked;
    };
    for (let i = 0; i < ips.length && this.state !== 'closed'; i++) {
      const last: boolean = i === ips.length - 1;
      // [EN] The last mapped address is given up only when the system DNS has another one to try. [CN] 最后一个映射地址仅在系统 DNS 有其他地址可试时才放弃。
      const another: (() => Promise<boolean>) | null = last && fallback !== null ? async (): Promise<boolean> => {
        const found: string[] = await more();
        if (found.length === 0) {
          // [EN] Nothing follows: the overall limit is the one of the mapped addresses alone. [CN] 后面没有地址：总时限只按映射地址计算。
          this.allowFor(ips.length, startedAt);
        }
        return found.length > 0;
      } : null;
      try {
        const upstream = await this.attempt(ips[i], port, last && fallback === null ? 0 : this.addressMs, another);
        this.report(host, port, ips[i]);
        return upstream;
      } catch (error) {
        // [EN] The next address. [CN] 换下一个地址。
      }
    }
    if (fallback !== null && !this.isClosed()) {
      const found: string[] = await more();
      if (found.length > 1) {
        this.allowFor(ips.length + found.length, startedAt);
      }
      for (let i = 0; i < found.length && !this.isClosed(); i++) {
        try {
          const upstream = await this.attempt(found[i], port, i < found.length - 1 ? this.addressMs : 0, null);
          this.report(host, port, found[i]);
          return upstream;
        } catch {
          // [EN] The next address. [CN] 换下一个地址。
        }
      }
    }
    this.report(host, port, null);
    return null;
  }

  // [EN] The addresses of the system answer that are not among the tried ones; none when the lookup failed. [CN] 系统应答中尚未尝试过的地址；查询失败时为空。
  private async otherAddresses(fallback: () => Promise<string | string[] | null>, tried: string[]): Promise<string[]> {
    try {
      const answer = await fallback();
      return cylAddressList(answer).filter((ip: string): boolean => tried.indexOf(ip) < 0);
    } catch {
      // [EN] A failed lookup adds no address. [CN] 查询失败不增加任何地址。
      return [];
    }
  }

  // [EN] A question of its own: `state` can change while an `await` waits, and the compiler does not see that.
  // [CN] 单独的判断：`await` 等待期间 `state` 可能改变，而编译器不会考虑这一点。
  private isClosed(): boolean {
    return this.state === 'closed';
  }

  // [EN] The overall limit for that many attempts, counted from `startedAt`. [CN] 按尝试次数设置总时限，从 `startedAt` 起计算。
  private allowFor(attempts: number, startedAt: number): void {
    // [EN] A tunnel that is up, or closed, has no limit: a late system answer must not arm one. [CN] 已建立或已关闭的隧道没有时限：迟到的系统应答不得重新设置。
    if (this.state !== 'connecting') {
      return;
    }
    this.stopTimer();
    const limit: number = Math.min(this.timeoutMs * 4, this.timeoutMs + (attempts - 1) * this.addressMs);
    this.timer = setTimeout((): void => {
      this.fail(ENCODER_BAD_GATEWAY);
    }, Math.max(0, limit - (Date.now() - startedAt))) as number;
  }

  private report(host: string, port: number, ip: string | null): void {
    if (this.onTunnel !== null) {
      try {
        this.onTunnel(host, port, ip);
      } catch (error) {
        // [EN] The app's callback: its error says nothing about the address. [CN] App 的回调：它的异常与地址无关。
        console.warn('CYLWebHostMapping.onTunnel threw: ' + (error as Error).message);
      }
    }
  }

  // [EN] One connection attempt (`limitMs` 0: no limit of its own). With `another`, the attempt is given up at its limit only if that answers true. The data and close callbacks of an abandoned or failed attempt do nothing to the session. [CN] 一次连接尝试。被放弃或失败的尝试，其数据与关闭回调对会话不起作用。`limitMs` 为 0 表示不单独限时；提供 `another` 时，到时限后仅当其返回 true 才放弃。
  private attempt(ip: string, port: number, limitMs: number, another: (() => Promise<boolean>) | null): Promise<CYLProxyUpstream> {
    return new Promise<CYLProxyUpstream>((resolve: (upstream: CYLProxyUpstream) => void, reject: (error: Error) => void): void => {
      let connected = false;
      let abandoned = false;
      let closedEarly = false;
      const abandon = (): void => {
        abandoned = true;
        reject(new Error('connect abandoned'));
      };
      let timer: number = -1;
      if (limitMs > 0) {
        timer = setTimeout((): void => {
          if (another === null) {
            abandon();
            return;
          }
          another().then((yes: boolean): void => {
            if (yes && !connected) {
              abandon();
            }
          });
        }, limitMs) as number;
      }
      this.abandonAttempt = (): void => {
        clearTimeout(timer);
        abandon();
      };
      this.network.connect(ip, port, (data: Uint8Array): void => {
        if (!abandoned && this.state !== 'closed') {
          this.client.write(data);
        }
      }, (): void => {
        if (connected) {
          this.close();
        } else {
          closedEarly = true;
        }
      }).then((upstream: CYLProxyUpstream): void => {
        clearTimeout(timer);
        if (abandoned) {
          upstream.close();
          return;
        }
        connected = true;
        resolve(upstream);
        if (closedEarly) {
          this.close();
        }
      }, (error: Error): void => {
        clearTimeout(timer);
        abandoned = true;
        reject(error);
      });
    });
  }

  private stopTimer(): void {
    if (this.timer !== -1) {
      clearTimeout(this.timer);
      this.timer = -1;
    }
  }

  private fail(answer: string): void {
    if (this.state === 'closed') {
      return;
    }
    this.client.write(ascii(answer));
    this.close();
  }

  // [EN] `now` is about the client side, `abort` about the server side. [CN] `now` 针对客户端一侧，`abort` 针对服务器一侧。
  private close(now: boolean = false, abort: boolean = false): void {
    if (this.state === 'closed') {
      return;
    }
    this.state = 'closed';
    this.stopTimer();
    if (this.abandonAttempt !== null) {
      this.abandonAttempt();
      this.abandonAttempt = null;
    }
    this.dropPending();
    if (this.upstream !== null) {
      this.upstream.close(abort);
      this.upstream = null;
    }
    this.client.close(now);
    const done = (): void => {
      if (this.onClosed !== null) {
        this.onClosed();
      }
    };
    if (this.client.whenClosed !== undefined) {
      this.client.whenClosed(done);
    } else {
      done();
    }
  }
}

// [EN] A system answer as a list. [CN] 把系统应答转为列表。
function cylAddressList(answer: string | string[] | null): string[] {
  if (answer === null) {
    return [];
  }
  return typeof answer === 'string' ? [answer] : answer;
}

// [EN] A system answer as a list, without local addresses unless they are allowed; null when nothing is left. [CN] 系统应答转为列表，除非允许否则去掉本地地址；没有剩余时返回 null。
function cylUsableAddresses(answer: string | string[] | null, localAllowed: boolean): string[] | null {
  const all: string[] = cylAddressList(answer);
  const usable: string[] = all.filter((ip: string): boolean => localAllowed || !cylIsLocalAddress(ip));
  return usable.length > 0 ? usable : null;
}

/**
 * [EN] The mapping the proxy answers from: an entry wins, any other host is left to the system resolver. The mapping is also the
 *      allow-list for local targets: any app on the phone can reach the proxy, so an unmapped host that resolves to a loopback,
 *      private or link-local address gets no address (the client gets a 502). Map an intranet host ("host=ip") to reach it.
 * [CN] 代理据以应答的映射：有条目则使用，其他主机交给系统解析。映射同时是本地目标的白名单：手机上任何 App 都能连到代理，
 *      因此解析到回环、私有或链路本地地址的未映射主机得不到地址（客户端收到 502）。内网主机需用“host=ip”映射后才能访问。
 */
export class CYLHostMappingTable {
  private entries: Map<string, string[]> = new Map<string, string[]>();
  /** [EN] Whether a mapped host whose addresses all fail is looked up with the system DNS afterwards. Default true, as on Android and iOS. [CN] 映射地址全部失败的主机之后是否改用系统 DNS。默认 true，与 Android、iOS 一致。 */
  fallbackToSystemDns: boolean = true;

  set(mappings: Map<string, string[]>): void {
    this.entries = new Map<string, string[]>(mappings);
  }

  get size(): number {
    return this.entries.size;
  }

  /**
   * [EN] The system lookup for a mapped host whose addresses all failed; null when off or the host is not mapped. A local answer is used only for a host
   *      mapped to a local address: a public host that resolves into the local network stays refused.
   * [CN] 映射地址全部失败后的系统解析；关闭或主机未映射时返回 null。只有映射到本地地址的主机才接受本地解析结果：解析到内网的公网主机仍然拒绝。
   */
  fallback(host: string, systemResolve: (host: string) => Promise<string | string[] | null>): (() => Promise<string[] | null>) | null {
    const mapped = this.entries.get(host.toLowerCase());
    if (!this.fallbackToSystemDns || mapped === undefined) {
      return null;
    }
    const local: boolean = mapped.some((ip: string): boolean => cylIsLocalAddress(ip));
    return async (): Promise<string[] | null> => cylUsableAddresses(await systemResolve(host), local);
  }

  // [EN] A mapped host with one IP answers that IP, with several the list; the system resolver is not asked here (`fallback` asks it after a failure). [CN] 映射到一个 IP 的主机返回该 IP，多个则返回列表；此处不询问系统解析器（失败后由 `fallback` 询问）。
  async resolve(host: string, systemResolve: (host: string) => Promise<string | string[] | null>): Promise<string | string[] | null> {
    const mapped = this.entries.get(host.toLowerCase());
    if (mapped !== undefined) {
      return mapped.length === 1 ? mapped[0] : mapped.slice();
    }
    const usable = cylUsableAddresses(await systemResolve(host), false);
    return usable !== null && usable.length === 1 ? usable[0] : usable;
  }
}
