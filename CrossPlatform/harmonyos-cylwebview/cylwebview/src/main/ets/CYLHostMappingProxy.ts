// [EN] HTTPDNS for ArkWeb pages: a local CONNECT proxy that connects a host name to the IP the app resolved, with TLS kept
//      end to end (the page still talks TLS to the real host name, so SNI and the certificate check use the host name).
//      The same design as Android (a local proxy) and iOS (`CYLWebHostMapping`). This file is plain TypeScript with no ArkUI
//      import: the sockets are interfaces, so `node --test` runs it with fakes. The ArkTS side (`TCPSocketServer`,
//      `ProxyController.applyProxyOverride`) is `CYLWebHostMapping.ets`.
//      UNVERIFIED: static code, compiled (`hvigorw assembleHap`, 2026-12-19) but not run on a device (docs/HarmonyOS-Pool-HostMapping.md).
// [CN] ArkWeb 页面的 HTTPDNS：本地 CONNECT 代理，把主机名连接到 App 解析出的 IP，TLS 保持端到端（页面仍用真实主机名做 TLS，
//      因此 SNI 与证书校验使用主机名）。与 Android（本地代理）、iOS（`CYLWebHostMapping`）同一设计。本文件为纯 TypeScript，
//      不导入 ArkUI：socket 是接口，`node --test` 可用替身运行。ArkTS 部分（`TCPSocketServer`、
//      `ProxyController.applyProxyOverride`）在 `CYLWebHostMapping.ets`。
//      未验证：静态代码，已编译（`hvigorw assembleHap`，2026-12-19），未在设备上运行（docs/HarmonyOS-Pool-HostMapping.md）。

/** [EN] "host=ip" lines or a record to a lower-case map; a line without "=", an empty side or a blank is ignored. [CN] 把 “host=ip” 行转为小写映射；无 “=”、一侧为空或空白的行被忽略。 */
export function cylParseHostMappings(input: string | Record<string, string>): Map<string, string> {
  const out = new Map<string, string>();
  const pairs: Array<Array<string>> = [];
  if (typeof input === 'string') {
    input.split(/[\n,;]/).forEach((line: string): void => {
      const i = line.indexOf('=');
      if (i > 0) {
        pairs.push([line.slice(0, i), line.slice(i + 1)]);
      }
    });
  } else {
    Object.keys(input).forEach((k: string): void => { pairs.push([k, input[k]]); });
  }
  for (const pair of pairs) {
    const host = pair[0].trim().toLowerCase();
    const ip = pair[1].trim();
    if (host !== '' && ip !== '') {
      out.set(host, ip);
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

export interface CYLProxyClient {
  write(bytes: Uint8Array): void;
  close(): void;
}

export interface CYLProxyUpstream {
  write(bytes: Uint8Array): void;
  close(): void;
}

/**
 * [EN] What the session needs from the platform: the IP of a host (the app's mapping first, then the system's resolver),
 *      and a TCP connection to an IP. `connect` rejects when it cannot connect.
 * [CN] 会话需要平台提供的能力：主机的 IP（先用 App 的映射，再用系统解析）以及到某个 IP 的 TCP 连接。`connect` 无法连接时拒绝。
 */
export interface CYLProxyNetwork {
  resolve(host: string): Promise<string | null>;
  connect(ip: string, port: number, onData: (bytes: Uint8Array) => void, onClose: () => void): Promise<CYLProxyUpstream>;
}

// [EN] Bytes a client may send before its tunnel is up (the head is capped at 8 KiB by the parser): more closes the session. [CN] 隧道建立前客户端最多可发送的字节数（请求头由解析器限制为 8 KiB）：超过则关闭会话。
export const CYL_MAX_PENDING_BYTES = 1024 * 1024;

// [EN] How long a tunnel may take to come up (resolve and connect together) before the client gets a 502. [CN] 隧道建立（解析加连接）允许的最长时间，超过则客户端收到 502。
export const CYL_CONNECT_TIMEOUT_MS = 15000;

const ENCODER_OK = 'HTTP/1.1 200 Connection Established\r\n\r\n';
const ENCODER_BAD_REQUEST = 'HTTP/1.1 400 Bad Request\r\nConnection: close\r\n\r\n';
const ENCODER_BAD_GATEWAY = 'HTTP/1.1 502 Bad Gateway\r\nConnection: close\r\n\r\n';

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
 * [EN] One client of the local proxy. Bytes of the client go to `feed`; the session reads the CONNECT head, asks for the IP
 *      (the mapping makes the host name go to the IP the app chose), connects, answers 200 and then copies bytes both ways
 *      without looking at them (TLS stays end to end). Bytes that arrived with the head or before the connection is up are
 *      kept and sent first. Any failure answers 400 or 502 and closes.
 * [CN] 本地代理的一个客户端。客户端的字节交给 `feed`；会话读取 CONNECT 请求头，查询 IP（映射使主机名走向 App 选定的 IP），
 *      建立连接，应答 200，然后双向拷贝字节且不查看内容（TLS 保持端到端）。与请求头一起到达或连接建立前到达的字节会被保留并先发送。
 *      任何失败都应答 400 或 502 并关闭。
 */
export class CYLConnectSession {
  /** [EN] Called once with host, port and the IP used (null: none found), for an event log. [CN] 以主机、端口与所用 IP 调用一次（null 表示未找到），用于事件日志。 */
  onTunnel: ((host: string, port: number, ip: string | null) => void) | null = null;

  private client: CYLProxyClient;
  private network: CYLProxyNetwork;
  private buffer: Uint8Array = new Uint8Array(0);
  private upstream: CYLProxyUpstream | null = null;
  private state: 'head' | 'connecting' | 'open' | 'closed' = 'head';
  private timeoutMs: number;
  private timer: number = -1;

  constructor(client: CYLProxyClient, network: CYLProxyNetwork, timeoutMs: number = CYL_CONNECT_TIMEOUT_MS) {
    this.client = client;
    this.network = network;
    this.timeoutMs = timeoutMs;
  }

  feed(bytes: Uint8Array): void {
    if (this.state === 'closed') {
      return;
    }
    if (this.state === 'open' && this.upstream !== null) {
      this.upstream.write(bytes);
      return;
    }
    this.buffer = join(this.buffer, bytes);
    if (this.state !== 'head') {
      if (this.buffer.length > CYL_MAX_PENDING_BYTES) {
        this.fail(ENCODER_BAD_REQUEST);
      }
      return;
    }
    const head = cylParseConnectHead(this.buffer);
    if (head === 'incomplete') {
      return;
    }
    if (head === 'invalid') {
      this.fail(ENCODER_BAD_REQUEST);
      return;
    }
    this.state = 'connecting';
    this.buffer = this.buffer.slice(head.length);
    this.open(head.host, head.port);
  }

  /** [EN] The client went away. [CN] 客户端已断开。 */
  clientClosed(): void {
    this.close();
  }

  private open(host: string, port: number): void {
    // [EN] A resolve or connect that never answers ends with a 502 after the timeout; a late connection is closed (see below). [CN] 一直不应答的解析或连接在超时后以 502 结束；晚到的连接会被关闭（见下）。
    this.timer = setTimeout((): void => {
      this.fail(ENCODER_BAD_GATEWAY);
    }, this.timeoutMs) as number;
    this.network.resolve(host).then((ip: string | null): Promise<CYLProxyUpstream | null> => {
      if (this.onTunnel !== null) {
        this.onTunnel(host, port, ip);
      }
      if (ip === null) {
        return Promise.resolve(null);
      }
      return this.network.connect(ip, port, (data: Uint8Array): void => {
        if (this.state !== 'closed') {
          this.client.write(data);
        }
      }, (): void => {
        this.close();
      });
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
      this.client.write(ascii(ENCODER_OK));
      if (this.buffer.length > 0) {
        upstream.write(this.buffer);
        this.buffer = new Uint8Array(0);
      }
    }, (): void => {
      this.fail(ENCODER_BAD_GATEWAY);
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

  private close(): void {
    if (this.state === 'closed') {
      return;
    }
    this.state = 'closed';
    this.stopTimer();
    if (this.upstream !== null) {
      this.upstream.close();
      this.upstream = null;
    }
    this.client.close();
  }
}

/**
 * [EN] The mapping the proxy answers from: an entry wins, any other host is left to the system resolver.
 * [CN] 代理据以应答的映射：有条目则使用，其他主机交给系统解析。
 */
export class CYLHostMappingTable {
  private entries: Map<string, string> = new Map<string, string>();

  set(mappings: Map<string, string>): void {
    this.entries = new Map<string, string>(mappings);
  }

  get size(): number {
    return this.entries.size;
  }

  async resolve(host: string, systemResolve: (host: string) => Promise<string | null>): Promise<string | null> {
    const mapped = this.entries.get(host.toLowerCase());
    return mapped !== undefined ? mapped : systemResolve(host);
  }
}
