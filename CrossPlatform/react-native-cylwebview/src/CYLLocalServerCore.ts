/**
 * [EN] The native side of `CYLLocalServer` (`NativeModules.CYLLocalServer`, Android and iOS).
 * [CN] `CYLLocalServer` 的原生侧（`NativeModules.CYLLocalServer`，Android 与 iOS）。
 */
export type CYLLocalServerNative = {
  start(options: { token: string | null; exampleRoutes: boolean; allowedHosts: string[] }): Promise<{ port: number; token: string | null }>;
  stop(): Promise<void>;
  isRunning(): Promise<boolean>;
};

/** [EN] A running server. [CN] 运行中的服务。 */
export type CYLLocalServerHandle = {
  /** [EN] The port the server listens on. [CN] 服务监听的端口。 */
  port: number;
  /** [EN] The token every request must carry (`?token=` or the `x-cyl-token` header); null for a server without one. [CN] 每个请求必须带上的令牌；没有令牌的服务为 null。 */
  token: string | null;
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
   * [EN] Starts the server, or resolves to the running one when `token`, `exampleRoutes` and `allowedHosts` are the same; with other ones it
   *      rejects. `exampleRoutes` (default false): the built-in endpoints (`/echo`, `/sso/*`, `/status/<n>`, `/slow`, `/cookie`, `/dns`) and,
   *      under `/web/`, the app's Android assets folder `web`; without them every path answers 404. They always want a token: without a `token`
   *      one is made and resolved as `token`. An empty token is refused. Only the Host names `127.0.0.1`, `localhost`, `[::1]` and
   *      `allowedHosts` are answered. After a hot restart the old server still runs; call `stop()` first when the token is made anew.
   * [CN] 启动服务；`token`、`exampleRoutes` 与 `allowedHosts` 相同时 resolve 为正在运行的服务，不同时 reject。`exampleRoutes`（默认 false）：
   *      内置接口（`/echo`、`/sso/*`、`/status/<n>`、`/slow`、`/cookie`、`/dns`），以及在 `/web/` 下提供 App 的 Android assets 目录 `web`；
   *      不启用时任何路径都返回 404。这些接口总是需要令牌：未给 `token` 时生成一个并在 `token` 中返回。空令牌会被拒绝。只应答 Host 为
   *      `127.0.0.1`、`localhost`、`[::1]` 与 `allowedHosts` 的请求。热重启后旧服务仍在运行；重新生成令牌时请先调用 `stop()`。
   */
  start(options?: { token?: string; exampleRoutes?: boolean; allowedHosts?: string[] }): Promise<CYLLocalServerHandle | null>;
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
      const { port, token } = await native.start({
        token: options?.token ?? null,
        exampleRoutes: options?.exampleRoutes ?? false,
        allowedHosts: options?.allowedHosts ?? [],
      });
      return { port, token, origin: (host = '127.0.0.1') => `http://${host}:${port}` };
    },
    async stop() {
      await native?.stop();
    },
    async isRunning() {
      return native ? native.isRunning() : false;
    },
  };
}
