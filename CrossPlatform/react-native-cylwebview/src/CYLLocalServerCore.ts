/**
 * [EN] The native side of `CYLLocalServer` (`NativeModules.CYLLocalServer`, Android only).
 * [CN] `CYLLocalServer` 的原生侧（`NativeModules.CYLLocalServer`，仅 Android）。
 */
export type CYLLocalServerNative = {
  start(options: { token: string | null; exampleRoutes: boolean }): Promise<number>;
  stop(): Promise<void>;
  isRunning(): Promise<boolean>;
};

/** [EN] A running server. [CN] 运行中的服务。 */
export type CYLLocalServerHandle = {
  /** [EN] The port the server listens on. [CN] 服务监听的端口。 */
  port: number;
  /** [EN] `http://<host>:<port>`; `127.0.0.1` (default) and `localhost` are two origins of one server. [CN] `http://<host>:<port>`；`127.0.0.1`（默认）与 `localhost` 是同一服务的两个来源。 */
  origin(host?: string): string;
};

/**
 * [EN] The web server on the phone (Android: `CYLLocalServer` of the Android library, see docs/Local-Server.md): loopback only, on a port the
 *      system picks. One server per React instance; it stops with it. Without a native side (other platforms) there is none: `start` resolves
 *      to null. The app needs a Network Security Config that allows cleartext to `127.0.0.1` / `localhost`.
 * [CN] 手机上的 Web 服务（Android：Android 库的 `CYLLocalServer`，见 docs/Local-Server.md）：只绑回环，端口由系统分配。每个 React 实例一个服务，
 *      随实例停止。没有原生侧（其他平台）时没有服务：`start` resolve 为 null。App 需要 Network Security Config 允许对 `127.0.0.1` / `localhost`
 *      的明文流量。
 */
export type CYLLocalServer = {
  /**
   * [EN] Starts the server, or resolves to the running one when `token` and `exampleRoutes` are the same; with other ones it rejects. With a
   *      `token` every request must carry it (`?token=` or the `x-cyl-token` header); without one every app on the phone can read what is
   *      served. `exampleRoutes` (default true): the built-in endpoints (`/echo`, `/sso/*`, `/status/<n>`, `/slow`, `/cookie`, `/dns`) and,
   *      under `/web/`, the app's Android assets folder `web`. Without them every path answers 404.
   * [CN] 启动服务；`token` 与 `exampleRoutes` 相同时 resolve 为正在运行的服务，不同时 reject。设置 `token` 后每个请求都必须带上它（`?token=` 或
   *      `x-cyl-token` 头）；不设置时手机上任何 App 都能读取所提供的内容。`exampleRoutes`（默认 true）：内置接口（`/echo`、`/sso/*`、
   *      `/status/<n>`、`/slow`、`/cookie`、`/dns`），以及在 `/web/` 下提供 App 的 Android assets 目录 `web`。不启用时任何路径都返回 404。
   */
  start(options?: { token?: string; exampleRoutes?: boolean }): Promise<CYLLocalServerHandle | null>;
  /** [EN] Stops the server; also one whose `start` has not resolved yet. [CN] 停止服务；也包括 `start` 尚未 resolve 的服务。 */
  stop(): Promise<void>;
  /** [EN] True while the server listens. [CN] 服务监听中时为 true。 */
  isRunning(): Promise<boolean>;
};

export function createCYLLocalServer(native: CYLLocalServerNative | null | undefined): CYLLocalServer {
  return {
    async start(options) {
      if (!native) {
        return null;
      }
      const port = await native.start({ token: options?.token ?? null, exampleRoutes: options?.exampleRoutes ?? true });
      return { port, origin: (host = '127.0.0.1') => `http://${host}:${port}` };
    },
    async stop() {
      await native?.stop();
    },
    async isRunning() {
      return native ? native.isRunning() : false;
    },
  };
}
