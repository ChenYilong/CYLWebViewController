import { CYLSingleFlight } from './CYLSingleFlight';
import { socket } from '@kit.NetworkKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import {
  CYL_PARSE_DONE, CYL_PARSE_ERROR, CYLConnectionDeadline, CYLLocalHandler, CYLLocalResponse, CYLLocalRouter, CYLRequestParser,
  cylErrorResponse, cylSerializeResponse
} from './CYLLocalHttp';

const CYL_LOCAL_SERVER_TAG: string = 'CYLLocalServer';
const CYL_LOOPBACK: string = '127.0.0.1';
const CYL_LISTEN_ATTEMPTS: number = 20;

/**
 * [EN] One connection being served: its parser and its deadline.
 * [CN] 一个正在处理的连接：它的解析器与时限。
 */
class CYLLocalConnection {
  connection: socket.TCPSocketConnection;
  parser: CYLRequestParser = new CYLRequestParser();
  deadline: CYLConnectionDeadline | undefined = undefined;
  answered: boolean = false;

  constructor(connection: socket.TCPSocketConnection) {
    this.connection = connection;
  }
}

/**
 * [EN] A small HTTP/1.1 server on the loopback address, for the example's test pages and scenarios (docs/Local-Server.md,
 *      H2): the sockets are NetworkKit's `TCPSocketServer`, the HTTP part is `CYLLocalHttp.ts` (tested with node). It binds
 *      `127.0.0.1` only, asks for port 0 and reads the real port with `getLocalAddress()` (when the system hands back no port,
 *      it tries random ports of the dynamic range). One request per connection (`Connection: close`). Requests are handled
 *      one after another on the UI thread (a handler is synchronous; the `/slow` wait is a timer, not a block); at most
 *      `maxConnections` connections are open, the next one gets a 503 and is closed; a connection that has not sent its whole request 15 s after it
 *      opened is closed (`CYLConnectionDeadline`).
 *      `stop()` calls `TCPSocketServer.close()` (API 20 and above; on an older system the listener stays until the process
 *      ends) and `start()` makes a new `TCPSocketServer` and subscribes `connect` after `listen` succeeded, which is what
 *      a community report says a re-listen needs. The server dies with the process. An app that loads it needs the
 *      `INTERNET` permission; ArkWeb loads `http://127.0.0.1` without a cleartext setting (docs/Local-Server.md, spike).
 * [CN] 回环地址上的小型 HTTP/1.1 服务，供示例的测试页面与场景使用（docs/Local-Server.md，H2）：socket 是 NetworkKit 的
 *      `TCPSocketServer`，HTTP 部分是 `CYLLocalHttp.ts`（用 node 测试）。只绑定 `127.0.0.1`，请求端口 0，并用
 *      `getLocalAddress()` 读取真实端口（系统没有返回端口时，在动态端口段内随机重试）。每个连接一个请求（`Connection: close`）。
 *      请求在 UI 线程上依次处理（处理器是同步的；`/slow` 的等待是计时器而不是阻塞）；最多 `maxConnections` 个连接同时打开，
 *      再来的连接得到 503 并被关闭；打开 15 秒后仍未发完请求的连接被关闭（`CYLConnectionDeadline`）。`stop()` 调用 `TCPSocketServer.close()`（API 20 及以上；更旧的系统上
 *      监听会保留到进程结束），`start()` 新建一个 `TCPSocketServer`，并在 `listen` 成功之后才订阅 `connect`（社区报告指出重新监听需要如此）。
 *      服务随进程消失。加载它的 App 需要 `INTERNET` 权限；ArkWeb 加载 `http://127.0.0.1` 不需要明文设置（见 docs/Local-Server.md 的探针）。
 */
export class CYLLocalServer {
  readonly router: CYLLocalRouter;
  private starting: CYLSingleFlight<number>;
  private maxConnections: number;
  private server: socket.TCPSocketServer | undefined = undefined;
  private listenPort: number = 0;
  private open: Map<number, CYLLocalConnection> = new Map<number, CYLLocalConnection>();

  constructor(token: string | undefined = undefined, maxConnections: number = 16, allowedHosts: string[] | undefined = undefined) {
    this.router = new CYLLocalRouter(token, allowedHosts);
    this.starting = new CYLSingleFlight<number>();
    this.maxConnections = maxConnections;
  }

  get isRunning(): boolean {
    return this.server !== undefined;
  }

  /** [EN] The port, 0 while stopped. [CN] 端口；停止时为 0。 */
  get port(): number {
    return this.server === undefined ? 0 : this.listenPort;
  }

  /** [EN] "http://<host>:<port>"; `127.0.0.1` and `localhost` are two origins of one server. [CN] "http://<host>:<port>"；`127.0.0.1` 与 `localhost` 是同一服务的两个来源。 */
  origin(host: string = CYL_LOOPBACK): string {
    return 'http://' + host + ':' + this.port;
  }

  /** [EN] Answers `prefix` and the paths below it (whole path parts). [CN] 处理 `prefix` 及其下的路径（按完整路径段）。 */
  route(prefix: string, handler: CYLLocalHandler): void {
    this.router.route(prefix, handler);
  }

  /**
   * [EN] Starts listening on 127.0.0.1 and resolves the port; a running server resolves its port. Rejects when no port
   *      could be bound.
   * [CN] 开始监听 127.0.0.1 并返回端口；已运行则直接返回端口。无法绑定端口时 reject。
   */
  async start(): Promise<number> {
    if (this.server !== undefined) {
      return this.listenPort;
    }
    // [EN] A second call while the first still binds gets its port, not a second server. [CN] 第一次调用仍在绑定时的再次调用得到同一端口，而不是第二个服务器。
    return this.starting.run((): Promise<number> => this.listen());
  }

  private async listen(): Promise<number> {
    let lastError = '';
    for (let attempt = 0; attempt < CYL_LISTEN_ATTEMPTS; attempt++) {
      // [EN] First the system's own choice (port 0); then random ports of the dynamic range. [CN] 先让系统选择（端口 0），之后在动态端口段随机选择。
      const wanted = attempt === 0 ? 0 : 49152 + Math.floor(Math.random() * 16000);
      const server = socket.constructTCPSocketServerInstance();
      try {
        const address: socket.NetAddress = { address: CYL_LOOPBACK, port: wanted, family: 1 };
        await server.listen(address);
        const bound = await server.getLocalAddress();
        const real = bound.port !== undefined && bound.port > 0 ? bound.port : wanted;
        if (real === 0) {
          lastError = 'listen succeeded but the system reported no port';
          await this.closeServer(server);
          continue;
        }
        this.listenPort = real;
        this.server = server;
        // [EN] Subscribe only now: `connect` works after `listen` succeeded. [CN] 此时才订阅：`connect` 在 `listen` 成功之后才有效。
        server.on('connect', (connection: socket.TCPSocketConnection): void => this.accept(connection));
        server.on('error', (error: Error): void => {
          hilog.warn(0x0000, CYL_LOCAL_SERVER_TAG, 'server error %{public}s', error.message);
        });
        hilog.info(0x0000, CYL_LOCAL_SERVER_TAG, 'listening on %{public}s', this.origin());
        return real;
      } catch (error) {
        lastError = (error as Error).message;
        await this.closeServer(server);
      }
    }
    throw new Error('CYLLocalServer could not listen: ' + lastError);
  }

  /** [EN] Stops listening, closes the open connections and frees the port. [CN] 停止监听，关闭打开的连接并释放端口。 */
  async stop(): Promise<void> {
    const server = this.server;
    this.server = undefined;
    this.listenPort = 0;
    this.open.forEach((entry: CYLLocalConnection): void => this.finish(entry));
    if (server !== undefined) {
      await this.closeServer(server);
    }
  }

  // [EN] `close()` is API 20; on an older system the call fails and the listener stays until the process ends. [CN] `close()` 为 API 20；更旧的系统上调用会失败，监听保留到进程结束。
  private async closeServer(server: socket.TCPSocketServer): Promise<void> {
    try {
      server.off('connect');
      await server.close();
    } catch (error) {
      hilog.info(0x0000, CYL_LOCAL_SERVER_TAG, 'close: %{public}s', (error as Error).message);
    }
  }

  private accept(connection: socket.TCPSocketConnection): void {
    const entry = new CYLLocalConnection(connection);
    if (this.open.size >= this.maxConnections) {
      this.write(entry, CYLLocalResponse.text('busy', 503, 'text/plain; charset=utf-8'), 'GET', 0);
      return;
    }
    this.open.set(connection.clientId, entry);
    entry.deadline = new CYLConnectionDeadline((): void => this.finish(entry));
    entry.deadline.start();
    connection.on('message', (info: socket.SocketMessageInfo): void => this.received(entry, new Uint8Array(info.message)));
    connection.on('close', (): void => this.forget(entry));
    connection.on('error', (): void => this.finish(entry));
  }

  private received(entry: CYLLocalConnection, chunk: Uint8Array): void {
    if (entry.answered) {
      return;
    }
    const state = entry.parser.feed(chunk);
    if (state === CYL_PARSE_ERROR) {
      this.write(entry, cylErrorResponse(entry.parser), 'GET', 0);
    } else if (state === CYL_PARSE_DONE) {
      const request = entry.parser.request;
      if (request !== undefined) {
        const response = this.router.handle(request);
        this.write(entry, response, request.method, response.delayMs);
      }
    }
  }

  private write(entry: CYLLocalConnection, response: CYLLocalResponse, method: string, delayMs: number): void {
    entry.answered = true;
    if (entry.deadline === undefined) {
      entry.deadline = new CYLConnectionDeadline((): void => this.finish(entry));
    }
    entry.deadline.answering(delayMs);
    const bytes = cylSerializeResponse(response, method);
    const send = (): void => {
      const data = bytes.buffer.slice(bytes.byteOffset, bytes.byteOffset + bytes.length) as ArrayBuffer;
      const options: socket.TCPSendOptions = { data: data };
      entry.connection.send(options).then((): void => this.finish(entry)).catch((): void => this.finish(entry));
    };
    if (delayMs > 0) {
      setTimeout(send, delayMs);
    } else {
      send();
    }
  }

  private forget(entry: CYLLocalConnection): void {
    entry.deadline?.stop();
    this.open.delete(entry.connection.clientId);
  }

  private finish(entry: CYLLocalConnection): void {
    this.forget(entry);
    entry.connection.close().catch((): void => {});
  }
}
