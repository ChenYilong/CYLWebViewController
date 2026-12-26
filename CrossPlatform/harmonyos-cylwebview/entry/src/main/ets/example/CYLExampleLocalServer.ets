import { common } from '@kit.AbilityKit';
import { cryptoFramework } from '@kit.CryptoArchitectureKit';
import { CYLLocalRequest, CYLLocalResponse, cylAssetResponse } from './CYLLocalHttp';
import { CYLLocalServer } from './CYLLocalServer';
import { CYLRestartPorts, CYLSingleFlight, cylRestartServer } from './CYLSingleFlight';
import { CYL_LOCAL_HOSTS, cylRegisterExampleRoutes, cylResolveLocalAddress } from './CYLExampleLocalRoutes';

/** [EN] 16 random bytes as hex. [CN] 16 个随机字节的十六进制。 */
function cylRandomToken(): string {
  const data: Uint8Array = cryptoFramework.createRandom().generateRandomSync(16).data;
  let token = '';
  data.forEach((byte: number): void => {
    token += (byte < 16 ? '0' : '') + byte.toString(16);
  });
  return token;
}

/**
 * [EN] The example's own web server on the phone (docs/Local-Server.md), started the first time a "Local server" card of
 *      the Test panel runs, as on Android. `/web/` serves the pages of Example-Shared/web from the app's rawfile folder
 *      (entry/hvigorfile.ts copies them there at build time, git-ignored, so no second copy is kept by hand); the
 *      endpoints (`/echo`, `/sso/start` -> `/sso/hop` -> `/sso/final`, `/status/<n>`, `/slow?ms=`, `/cookie`, `/dns`) are
 *      `CYLExampleLocalRoutes.ts`. The server dies with the process; `start` starts it again.
 * [CN] 示例自己的手机端 Web 服务（docs/Local-Server.md），与 Android 一样在测试面板的“Local server”卡片第一次运行时启动。
 *      `/web/` 从应用的 rawfile 目录提供 Example-Shared/web 的页面（entry/hvigorfile.ts 在构建时把它们拷贝过去，已被 git
 *      忽略，因此没有手工维护的第二份拷贝）；接口（`/echo`、`/sso/start` -> `/sso/hop` -> `/sso/final`、`/status/<n>`、
 *      `/slow?ms=`、`/cookie`、`/dns`）见 `CYLExampleLocalRoutes.ts`。服务随进程消失；`start` 可再次启动。
 */
export class CYLExampleLocalServer {
  // [EN] Loopback is open to every app on the phone, so every request needs this run's token, as on Android. [CN] 回环地址对手机上所有 App 开放，因此与 Android 相同，每个请求都需要本次运行的令牌。
  private static token: string = cylRandomToken();
  private static server: CYLLocalServer = new CYLLocalServer(CYLExampleLocalServer.token, 16, CYL_LOCAL_HOSTS);
  private static ready: boolean = false;
  private static restarting: CYLSingleFlight<CYLRestartPorts> = new CYLSingleFlight<CYLRestartPorts>();

  static get port(): number {
    return CYLExampleLocalServer.server.port;
  }

  static get isRunning(): boolean {
    return CYLExampleLocalServer.server.isRunning;
  }

  /** [EN] Starts the server if it is not running and resolves its port. [CN] 未运行则启动，并返回端口。 */
  static async start(context: common.Context): Promise<number> {
    const server = CYLExampleLocalServer.server;
    if (!CYLExampleLocalServer.ready) {
      server.route('/web/', (request: CYLLocalRequest): CYLLocalResponse =>
        cylAssetResponse(request, '/web/', 'web', (file: string): Uint8Array | undefined => {
          try {
            return context.resourceManager.getRawFileContentSync(file);
          } catch (error) {
            return undefined;
          }
        }));
      cylRegisterExampleRoutes(server.router, (host: string): string => server.origin(host));
      CYLExampleLocalServer.ready = true;
    }
    return server.start();
  }

  /** [EN] Stops the server (API 20 and above frees the port). [CN] 停止服务（API 20 及以上才会释放端口）。 */
  static async stop(): Promise<void> {
    await CYLExampleLocalServer.server.stop();
  }

  /** [EN] Stops and starts the server once, however often it is asked while that runs; resolves the old and the new port. [CN] 停止并启动服务一次（执行期间重复请求不再重启），返回旧端口与新端口。 */
  static restart(context: common.Context): Promise<CYLRestartPorts> {
    return cylRestartServer(CYLExampleLocalServer.restarting, (): number => CYLExampleLocalServer.port,
      (): Promise<void> => CYLExampleLocalServer.stop(), (): Promise<number> => CYLExampleLocalServer.start(context));
  }

  /** [EN] Replaces `{port}` and `{token}` of a catalog address with the running port and this run's token. [CN] 把目录地址中的 `{port}`、`{token}` 换成运行中的端口和本次的令牌。 */
  static resolve(address: string): string {
    return cylResolveLocalAddress(address, CYLExampleLocalServer.port, CYLExampleLocalServer.token);
  }
}
