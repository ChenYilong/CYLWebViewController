// [EN] HTTPDNS for ArkWeb pages: starts a local proxy on 127.0.0.1 (`TCPSocketServer`) and points all http and https requests of
//      the app's web pages at it (`ProxyController.applyProxyOverride`, API 15+; localhost, link-local and private IPv4 addresses stay direct).
//      The proxy connects a mapped host name to the IP the app chose. Plain http is forwarded one request per connection; for
//      https it copies TLS bytes both ways (`CYLHostMappingProxy.ts`), so the page
//      still checks the certificate against the host name. Same design as Android's `CYLWebViewHttpDns`.
//      The proxy override is for ALL web pages of the app, as the reference says; `disable()` removes it.
//      Run on the emulator (API 21, 2026-12-19): the proxy started, `applyProxyOverride` with `http://127.0.0.1:<port>` took
//      effect, a mapped host loaded, and a mapping to an address that does not serve it failed the page
//      (`ERR_TUNNEL_CONNECTION_FAILED`). Several IPs per host have node tests only, and no run was on a physical
//      device (docs/HarmonyOS-Pool-HostMapping.md). The system DNS fallback, `bypassRules`, plain http and the ordered writes
//      toward the server came after that run: node tests only.
// [CN] ArkWeb 页面的 HTTPDNS：在 127.0.0.1 上启动本地代理（`TCPSocketServer`），把应用内网页的所有 http 与 https 请求指向它
//      （`ProxyController.applyProxyOverride`，API 15+；localhost、链路本地与私有 IPv4 地址仍直连）。代理把映射的主机名连接到 App 选定的 IP。明文 http
//      按一个连接一个请求转发；https 则双向拷贝 TLS 字节
//      （`CYLHostMappingProxy.ts`），页面仍按主机名校验证书。与 Android 的 `CYLWebViewHttpDns` 同一设计。
//      代理覆盖作用于应用内所有网页（参考文档如此说明）；`disable()` 将其移除。
//      已在模拟器上运行（API 21，2026-12-19）：代理启动，使用 `http://127.0.0.1:<port>` 的 `applyProxyOverride` 生效，映射的主机加载成功，
//      映射到不提供该站点的地址时页面失败（`ERR_TUNNEL_CONNECTION_FAILED`）。每个主机多个 IP 只有 node 测试，且未在真机上运行过
//      （docs/HarmonyOS-Pool-HostMapping.md）。系统 DNS 回退、`bypassRules`、明文 http 与发往服务器的顺序写入在那次运行之后加入，只有 node 测试。
import { webview } from '@kit.ArkWeb';
import { socket, connection } from '@kit.NetworkKit';
import { BusinessError } from '@kit.BasicServicesKit';
import {
  CYLConnectSession, CYLHostMappingTable, CYLProxyClient, CYLProxyNetwork, CYLProxyUpstream, CYLProxyLifecycle,
  cylCloseQuietly, cylStopProxyServer, cylBypassRules, cylSameRules, cylPrivateBypassRules,
  CYLOrderedWriter, cylOrderedUpstream, cylOnSocketEnd, cylAnswerWithin,
  cylParseHostMappings, CYLListening, CYLProxyPort
} from './CYLHostMappingProxy';

// [EN] How long a proxy override call may take to call back. [CN] 代理覆盖调用回调的最长等待时间。
const CYL_PROXY_CALL_MS = 10000;
// [EN] For the accepted sockets: the system ends a blocked send after 20 s by default, too short for a page that reads slowly. [CN] 针对已接受的 socket：系统默认在发送阻塞 20 秒后结束它，对读得慢的页面太短。
const CYL_SOCKET_TIMEOUT_MS = 600000;

class CYLTcpClient implements CYLProxyClient {
  onSendFailed: (() => void) | null = null;
  private writer: CYLOrderedWriter;

  constructor(connection: socket.TCPSocketConnection) {
    this.writer = new CYLOrderedWriter(
      (bytes: Uint8Array): Promise<void> => connection.send({ data: bytes.buffer.slice(bytes.byteOffset, bytes.byteOffset + bytes.byteLength) as ArrayBuffer }),
      (): void => cylCloseQuietly((): Promise<void> => connection.close()),
      0);
    this.writer.onFail = (): void => {
      if (this.onSendFailed !== null) {
        this.onSendFailed();
      }
    };
  }

  write(bytes: Uint8Array): void {
    this.writer.write(bytes);
  }

  whenClosed(done: () => void): void {
    this.writer.whenShut(done);
  }

  close(now?: boolean): void {
    this.writer.close(now === true);
  }
}

class CYLTcpNetwork implements CYLProxyNetwork {
  table: CYLHostMappingTable;

  constructor(table: CYLHostMappingTable) {
    this.table = table;
  }

  resolve(host: string): Promise<string | string[] | null> {
    return this.table.resolve(host, (name: string): Promise<string[] | null> => this.systemResolve(name));
  }

  fallback(host: string): (() => Promise<string[] | null>) | null {
    return this.table.fallback(host, (name: string): Promise<string[] | null> => this.systemResolve(name));
  }

  private async systemResolve(name: string): Promise<string[] | null> {
    try {
      const addresses = await connection.getAddressesByName(name);
      return addresses.map((found: connection.NetAddress): string => found.address);
    } catch (error) {
      return null;
    }
  }

  async connect(ip: string, port: number, onData: (bytes: Uint8Array) => void, onClose: () => void): Promise<CYLProxyUpstream> {
    const tcp = socket.constructTCPSocketInstance();
    tcp.on('message', (value: socket.SocketMessageInfo): void => {
      onData(new Uint8Array(value.message));
    });
    cylOnSocketEnd(
      (ended: () => void): void => {
        tcp.on('close', (): void => ended());
      },
      (ended: () => void): void => {
        tcp.on('error', (): void => ended());
      },
      onClose);
    const address: socket.NetAddress = { address: ip, port: port, family: ip.includes(':') ? 2 : 1 };
    try {
      await tcp.connect({ address: address, timeout: 15000 });
    } catch (error) {
      tcp.close().catch((): void => {});
      throw error as Error;
    }
    return cylOrderedUpstream(
      (bytes: Uint8Array): Promise<void> => tcp.send({ data: bytes.buffer.slice(bytes.byteOffset, bytes.byteOffset + bytes.byteLength) as ArrayBuffer }),
      (): void => {
        tcp.close().catch((): void => {});
      });
  }
}

export class CYLWebHostMapping {
  /** [EN] Called for every tunnel and plain http request: host, port, the IP connected to (null: none connected). For an event log. [CN] 每条隧道与每个明文 http 请求调用一次：主机、端口、连上的 IP（null 表示没有连上）。用于事件日志。 */
  static onTunnel: ((host: string, port: number, ip: string | null) => void) | null = null;
  private static table: CYLHostMappingTable = new CYLHostMappingTable();
  private static serving: boolean = false;
  private static listener: CYLProxyPort<socket.TCPSocketConnection> =
    new CYLProxyPort<socket.TCPSocketConnection>((client: socket.TCPSocketConnection): void => {
      cylCloseQuietly((): Promise<void> => client.close());
    });
  private static port: number = 0;
  private static bypass: string[] = [];
  // [EN] The bypass rules of the proxy override in place. [CN] 当前代理覆盖所用的绕过规则。
  private static applied: string[] = [];
  private static sessions: Set<CYLConnectSession> = new Set<CYLConnectSession>();
  private static lifecycle: CYLProxyLifecycle = new CYLProxyLifecycle(
    (): Promise<string | null> => CYLWebHostMapping.startProxy(), (): Promise<void> => CYLWebHostMapping.stopProxy());

  /**
   * [EN] Whether a host whose mapped addresses all fail is looked up with the system DNS afterwards. Default true, as `fallbackToSystemDns` on Android and iOS.
   *      Set false to let a polluted or wrong answer fail visibly. A host without a mapping always uses the system DNS.
   * [CN] 映射地址全部失败的主机之后是否改用系统 DNS。默认 true，与 Android、iOS 的 `fallbackToSystemDns` 一致。设为 false 可让被污染或错误的答案明确失败。
   *      没有映射的主机总是使用系统 DNS。
   */
  static get fallbackToSystemDns(): boolean {
    return CYLWebHostMapping.table.fallbackToSystemDns;
  }

  static set fallbackToSystemDns(value: boolean) {
    CYLWebHostMapping.table.fallbackToSystemDns = value;
  }

  /**
   * [EN] Hosts the proxy leaves out: pages reach them directly and the mapping does not apply to them. The rule syntax of `ProxyConfig.insertBypassRule`
   *      (API 15+): a host name or IP, with wildcards, for example "*.example.com". Read by `enable`; call it again to apply a change while enabled.
   * [CN] 不经代理的主机：页面直接连接，映射对它们不生效。规则语法同 `ProxyConfig.insertBypassRule`（API 15+）：主机名或 IP，可用通配符，
   *      例如 "*.example.com"。由 `enable` 读取；启用期间修改后需再次调用 `enable` 生效。
   */
  static get bypassRules(): string[] {
    return CYLWebHostMapping.bypass.slice();
  }

  static set bypassRules(rules: string[]) {
    CYLWebHostMapping.bypass = cylBypassRules(rules);
  }

  /** [EN] The port of the local proxy while enabled, else 0. [CN] 启用期间本地代理的端口，否则为 0。 */
  static get proxyPort(): number {
    return CYLWebHostMapping.port;
  }

  /** [EN] True from the `enable` call until `disable` is called or `enable` fails. [CN] 从调用 `enable` 起为 true，直到调用 `disable` 或 `enable` 失败。 */
  static get isEnabled(): boolean {
    return CYLWebHostMapping.lifecycle.enabled;
  }

  /**
   * [EN] Starts the proxy (the first call) and sets the mapping. `mappings`: "host=ip" lines or a record; several IPs ("host=ip1,ip2") are tried in order. Resolves with null
   *      when the proxy override is in place (load pages after this), else with the reason.
   * [CN] 启动代理（首次调用）并设置映射。`mappings`：“host=ip” 行或对象；多个 IP（“host=ip1,ip2”）按顺序尝试。代理覆盖生效后以 null 完成（此后再加载页面），否则以原因完成。
   */
  static async enable(mappings: string | Record<string, string>): Promise<string | null> {
    CYLWebHostMapping.table.set(cylParseHostMappings(mappings));
    return CYLWebHostMapping.lifecycle.enable();
  }

  private static async startProxy(): Promise<string | null> {
    if (CYLWebHostMapping.serving) {
      if (cylSameRules(CYLWebHostMapping.applied, CYLWebHostMapping.bypass)) {
        return null;
      }
      const reason: string | null = await CYLWebHostMapping.applyOverride();
      if (reason !== null) {
        await CYLWebHostMapping.stopProxy();
      }
      return reason;
    }
    // [EN] A late override would point every page at a closed port, so a failed start removes it too. [CN] 迟到的覆盖会让所有页面指向已关闭的端口，因此启动失败时也移除它。
    try {
      CYLWebHostMapping.port = await CYLWebHostMapping.listener.open(CYLWebHostMapping.listen,
        (client: socket.TCPSocketConnection): void => CYLWebHostMapping.serve(client));
    } catch (error) {
      CYLWebHostMapping.port = 0;
      return 'listen failed: ' + (error as BusinessError).message;
    }
    CYLWebHostMapping.serving = true;
    const reason: string | null = await CYLWebHostMapping.applyOverride();
    if (reason !== null) {
      await CYLWebHostMapping.stopProxy();
    }
    return reason;
  }

  private static async listen(): Promise<CYLListening<socket.TCPSocketConnection>> {
    const server = socket.constructTCPSocketServerInstance();
    let port: number = 0;
    try {
      await server.listen({ address: '127.0.0.1', port: 0, family: 1 });
      port = (await server.getLocalAddress()).port ?? 0;
    } catch (error) {
      cylCloseQuietly((): Promise<void> => server.close());
      throw error as Error;
    }
    if (port === 0) {
      cylCloseQuietly((): Promise<void> => server.close());
      throw new Error('the proxy has no port');
    }
    try {
      await server.setExtraOptions({ socketTimeout: CYL_SOCKET_TIMEOUT_MS });
    } catch (error) {
      // [EN] The system's own limit stays. [CN] 保留系统自己的时限。
    }
    const listening: CYLListening<socket.TCPSocketConnection> = {
      port: port,
      onConnect: (handler: (client: socket.TCPSocketConnection) => void): void => {
        server.on('connect', (client: socket.TCPSocketConnection): void => handler(client));
      },
      // [EN] API 20; below it the method is missing. [CN] API 20；低版本没有该方法。
      close: typeof server.close === 'function' ? (): Promise<void> => server.close() : null
    };
    return listening;
  }

  private static serve(client: socket.TCPSocketConnection): void {
    const session = new CYLConnectSession(new CYLTcpClient(client), new CYLTcpNetwork(CYLWebHostMapping.table));
    session.onTunnel = (host: string, port: number, ip: string | null): void => {
      if (CYLWebHostMapping.onTunnel !== null) {
        CYLWebHostMapping.onTunnel(host, port, ip);
      }
    };
    CYLWebHostMapping.sessions.add(session);
    session.onClosed = (): void => {
      CYLWebHostMapping.sessions.delete(session);
    };
    client.on('message', (value: socket.SocketMessageInfo): void => {
      session.feed(new Uint8Array(value.message));
    });
    cylOnSocketEnd(
      (ended: () => void): void => {
        client.on('close', (): void => ended());
      },
      (ended: () => void): void => {
        client.on('error', (): void => ended());
      },
      (): void => session.clientClosed());
  }

  private static applyOverride(): Promise<string | null> {
    return cylAnswerWithin((resolve: (value: string | null) => void): void => {
      try {
        const rules: string[] = CYLWebHostMapping.bypass.slice();
        const config = new webview.ProxyConfig();
        const proxy: string = 'http://127.0.0.1:' + CYLWebHostMapping.port.toString();
        config.insertProxyRule(proxy, webview.ProxySchemeFilter.MATCH_HTTPS);
        config.insertProxyRule(proxy, webview.ProxySchemeFilter.MATCH_HTTP);
        cylPrivateBypassRules().concat(rules).forEach((rule: string): void => {
          config.insertBypassRule(rule);
        });
        webview.ProxyController.applyProxyOverride(config, (): void => {
          CYLWebHostMapping.applied = rules;
          resolve(null);
        });
      } catch (error) {
        resolve('applyProxyOverride failed: ' + (error as BusinessError).message);
      }
    }, CYL_PROXY_CALL_MS, 'applyProxyOverride did not answer');
  }

  /** [EN] Changes the mapping while enabled. [CN] 启用期间更换映射。 */
  static setHostMappings(mappings: string | Record<string, string>): void {
    CYLWebHostMapping.table.set(cylParseHostMappings(mappings));
  }

  /** [EN] Removes the proxy override and stops the proxy. [CN] 移除代理覆盖并停止代理。 */
  static disable(): Promise<void> {
    return CYLWebHostMapping.lifecycle.disable();
  }

  private static async stopProxy(): Promise<void> {
    try {
      await cylAnswerWithin((done: (value: string | null) => void): void => {
        webview.ProxyController.removeProxyOverride((): void => done(null));
      }, CYL_PROXY_CALL_MS, 'removeProxyOverride did not answer');
    } catch (error) {
      // [EN] The server is stopped either way. [CN] 无论如何都停止服务器。
    }
    CYLWebHostMapping.stopServer();
  }

  private static stopServer(): void {
    CYLWebHostMapping.serving = false;
    CYLWebHostMapping.port = 0;
    cylStopProxyServer(CYLWebHostMapping.sessions, null);
    CYLWebHostMapping.listener.shut();
  }
}
