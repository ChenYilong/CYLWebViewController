import { common } from '@kit.AbilityKit';
import { CYLLocalRequest, CYLLocalResponse, cylAssetResponse } from './CYLLocalHttp';
import { CYLLocalServer } from './CYLLocalServer';
import { cylRegisterExampleRoutes, cylResolveLocalAddress } from './CYLExampleLocalRoutes';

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
  private static server: CYLLocalServer = new CYLLocalServer();
  private static ready: boolean = false;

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

  /** [EN] Replaces `{port}` of a catalog address with the running port. [CN] 把目录地址中的 `{port}` 换成运行中的端口。 */
  static resolve(address: string): string {
    return cylResolveLocalAddress(address, CYLExampleLocalServer.port);
  }
}
