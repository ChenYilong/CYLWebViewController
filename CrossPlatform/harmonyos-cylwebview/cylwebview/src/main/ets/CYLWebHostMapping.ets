// [EN] HTTPDNS for ArkWeb pages: starts a local CONNECT proxy on 127.0.0.1 (`TCPSocketServer`), points all https requests of
//      the app's web pages at it (`ProxyController.applyProxyOverride`, API 15+) and lets http go direct. The proxy connects
//      a mapped host name to the IP the app chose and copies TLS bytes both ways (`CYLHostMappingProxy.ts`), so the page
//      still checks the certificate against the host name. Same design as Android's `CYLWebViewHttpDns`.
//      The proxy override is for ALL web pages of the app, as the reference says; `disable()` removes it.
//      UNVERIFIED: static code from the ArkWeb and Network Kit references, compiled (`hvigorw assembleHap`, 2026-12-19) but not run on a device. Points to check
//      first: the `ohos.permission.INTERNET` permission, the proxy rule format `http://127.0.0.1:<port>`, whether the proxy
//      is used right after the callback (the reference says to wait for it before loading), and how ArkWeb treats a proxy that
//      refuses (docs/HarmonyOS-Pool-HostMapping.md).
// [CN] ArkWeb 页面的 HTTPDNS：在 127.0.0.1 上启动本地 CONNECT 代理（`TCPSocketServer`），把应用内网页的所有 https 请求指向它
//      （`ProxyController.applyProxyOverride`，API 15+），http 直连。代理把映射的主机名连接到 App 选定的 IP 并双向拷贝 TLS 字节
//      （`CYLHostMappingProxy.ts`），页面仍按主机名校验证书。与 Android 的 `CYLWebViewHttpDns` 同一设计。
//      代理覆盖作用于应用内所有网页（参考文档如此说明）；`disable()` 将其移除。
//      未验证：依据 ArkWeb 与 Network Kit 参考文档的静态代码，已编译（`hvigorw assembleHap`，2026-12-19），未在设备上运行。需优先核对：`ohos.permission.INTERNET` 权限、
//      代理规则格式 `http://127.0.0.1:<port>`、回调之后是否立即使用代理（文档要求加载页面前等待回调）、
//      以及代理拒绝时 ArkWeb 的行为（docs/HarmonyOS-Pool-HostMapping.md）。
import { webview } from '@kit.ArkWeb';
import { socket, connection } from '@kit.NetworkKit';
import { BusinessError } from '@kit.BasicServicesKit';
import {
  CYLConnectSession, CYLHostMappingTable, CYLProxyClient, CYLProxyNetwork, CYLProxyUpstream, CYLSerialQueue,
  cylParseHostMappings
} from './CYLHostMappingProxy';

class CYLTcpClient implements CYLProxyClient {
  private connection: socket.TCPSocketConnection;

  constructor(connection: socket.TCPSocketConnection) {
    this.connection = connection;
  }

  write(bytes: Uint8Array): void {
    this.connection.send({ data: bytes.buffer.slice(bytes.byteOffset, bytes.byteOffset + bytes.byteLength) as ArrayBuffer }).catch((): void => {});
  }

  close(): void {
    this.connection.close().catch((): void => {});
  }
}

class CYLTcpNetwork implements CYLProxyNetwork {
  table: CYLHostMappingTable;

  constructor(table: CYLHostMappingTable) {
    this.table = table;
  }

  resolve(host: string): Promise<string | string[] | null> {
    return this.table.resolve(host, async (name: string): Promise<string | null> => {
      try {
        const addresses = await connection.getAddressesByName(name);
        return addresses.length > 0 ? addresses[0].address : null;
      } catch (error) {
        return null;
      }
    });
  }

  async connect(ip: string, port: number, onData: (bytes: Uint8Array) => void, onClose: () => void): Promise<CYLProxyUpstream> {
    const tcp = socket.constructTCPSocketInstance();
    tcp.on('message', (value: socket.SocketMessageInfo): void => {
      onData(new Uint8Array(value.message));
    });
    tcp.on('close', (): void => {
      onClose();
    });
    const address: socket.NetAddress = { address: ip, port: port, family: ip.includes(':') ? 2 : 1 };
    try {
      await tcp.connect({ address: address, timeout: 15000 });
    } catch (error) {
      tcp.close().catch((): void => {});
      throw error as Error;
    }
    return {
      write: (bytes: Uint8Array): void => {
        tcp.send({ data: bytes.buffer.slice(bytes.byteOffset, bytes.byteOffset + bytes.byteLength) as ArrayBuffer }).catch((): void => {});
      },
      close: (): void => {
        tcp.close().catch((): void => {});
      }
    };
  }
}

export class CYLWebHostMapping {
  /** [EN] Called for every tunnel: host, port, the IP used (null: none). For an event log. [CN] 每条隧道调用一次：主机、端口、所用 IP（null 为无）。用于事件日志。 */
  static onTunnel: ((host: string, port: number, ip: string | null) => void) | null = null;
  private static table: CYLHostMappingTable = new CYLHostMappingTable();
  private static server: socket.TCPSocketServer | null = null;
  private static port: number = 0;
  private static sessions: Set<CYLConnectSession> = new Set<CYLConnectSession>();
  // [EN] `enable` and `disable` run one after another, so two calls cannot make two proxies and a late `disable` cannot stop a newer one. [CN] `enable` 与 `disable` 依次执行，两次调用不会创建两个代理，迟到的 `disable` 也不会停掉更新的代理。
  private static queue: CYLSerialQueue = new CYLSerialQueue();
  private static wanted: boolean = false;
  private static calls: number = 0;

  /** [EN] The port of the local proxy while enabled, else 0. [CN] 启用期间本地代理的端口，否则为 0。 */
  static get proxyPort(): number {
    return CYLWebHostMapping.port;
  }

  /** [EN] True from the `enable` call until `disable` is called or `enable` fails. [CN] 从调用 `enable` 起为 true，直到调用 `disable` 或 `enable` 失败。 */
  static get isEnabled(): boolean {
    return CYLWebHostMapping.wanted;
  }

  /**
   * [EN] Starts the proxy (the first call) and sets the mapping. `mappings`: "host=ip" lines or a record; several IPs ("host=ip1,ip2") are tried in order. Resolves with null
   *      when the proxy override is in place (load pages after this), else with the reason.
   * [CN] 启动代理（首次调用）并设置映射。`mappings`：“host=ip” 行或对象；多个 IP（“host=ip1,ip2”）按顺序尝试。代理覆盖生效后以 null 完成（此后再加载页面），否则以原因完成。
   */
  static async enable(mappings: string | Record<string, string>): Promise<string | null> {
    CYLWebHostMapping.table.set(cylParseHostMappings(mappings));
    CYLWebHostMapping.wanted = true;
    const call = ++CYLWebHostMapping.calls;
    const reason: string | null = await CYLWebHostMapping.queue.run((): Promise<string | null> => CYLWebHostMapping.startProxy());
    if (reason !== null && call === CYLWebHostMapping.calls) {
      CYLWebHostMapping.wanted = false;
    }
    return reason;
  }

  private static async startProxy(): Promise<string | null> {
    if (CYLWebHostMapping.server !== null) {
      return null;
    }
    const server = socket.constructTCPSocketServerInstance();
    try {
      await server.listen({ address: '127.0.0.1', port: 0, family: 1 });
      CYLWebHostMapping.port = (await server.getLocalAddress()).port ?? 0;
    } catch (error) {
      server.close().catch((): void => {});
      CYLWebHostMapping.port = 0;
      return 'listen failed: ' + (error as BusinessError).message;
    }
    if (CYLWebHostMapping.port === 0) {
      server.close().catch((): void => {});
      return 'the proxy has no port';
    }
    server.on('connect', (client: socket.TCPSocketConnection): void => {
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
      client.on('close', (): void => {
        session.clientClosed();
      });
    });
    CYLWebHostMapping.server = server;
    return new Promise<string | null>((resolve: (value: string | null) => void): void => {
      try {
        const config = new webview.ProxyConfig();
        config.insertProxyRule('http://127.0.0.1:' + CYLWebHostMapping.port.toString(), webview.ProxySchemeFilter.MATCH_HTTPS);
        config.insertDirectRule(webview.ProxySchemeFilter.MATCH_HTTP);
        webview.ProxyController.applyProxyOverride(config, (): void => {
          resolve(null);
        });
      } catch (error) {
        CYLWebHostMapping.stopServer();
        resolve('applyProxyOverride failed: ' + (error as BusinessError).message);
      }
    });
  }

  /** [EN] Changes the mapping while enabled. [CN] 启用期间更换映射。 */
  static setHostMappings(mappings: string | Record<string, string>): void {
    CYLWebHostMapping.table.set(cylParseHostMappings(mappings));
  }

  /** [EN] Removes the proxy override and stops the proxy. [CN] 移除代理覆盖并停止代理。 */
  static disable(): Promise<void> {
    CYLWebHostMapping.wanted = false;
    CYLWebHostMapping.calls++;
    return CYLWebHostMapping.queue.run((): Promise<void> => CYLWebHostMapping.stopProxy());
  }

  private static stopProxy(): Promise<void> {
    return new Promise<void>((resolve: () => void): void => {
      try {
        webview.ProxyController.removeProxyOverride((): void => {
          CYLWebHostMapping.stopServer();
          resolve();
        });
      } catch (error) {
        CYLWebHostMapping.stopServer();
        resolve();
      }
    });
  }

  private static stopServer(): void {
    const server = CYLWebHostMapping.server;
    CYLWebHostMapping.server = null;
    CYLWebHostMapping.port = 0;
    if (server !== null) {
      server.off('connect');
      server.close().catch((): void => {});
    }
    // [EN] Open tunnels end with the proxy (a copy: closing removes from the set). [CN] 已打开的隧道随代理一起结束（用副本遍历：关闭会从集合中移除）。
    Array.from(CYLWebHostMapping.sessions).forEach((session: CYLConnectSession): void => session.clientClosed());
    CYLWebHostMapping.sessions.clear();
  }
}
