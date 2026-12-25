/** [EN] The port before and after a restart. [CN] 重启前后的端口。 */
export class CYLRestartPorts {
  before: number;
  after: number;

  constructor(before: number, after: number) {
    this.before = before;
    this.after = after;
  }
}

/** [EN] Stops, then starts a server, once however often it is asked meanwhile; every caller gets the same two ports. [CN] 先停止再启动服务，执行期间无论请求几次都只做一次；每个调用方拿到同样的两个端口。 */
export function cylRestartServer(flight: CYLSingleFlight<CYLRestartPorts>, port: () => number, stop: () => Promise<void>,
  start: () => Promise<number>): Promise<CYLRestartPorts> {
  return flight.run(async (): Promise<CYLRestartPorts> => {
    const before: number = port();
    await stop();
    const after: number = await start();
    return new CYLRestartPorts(before, after);
  });
}

/**
 * [EN] Runs one work at a time: a call made while it runs gets the same result instead of starting it again (two quick taps on a button).
 * [CN] 同一时刻只执行一次：执行期间的调用得到同一结果，而不是再次启动（按钮的快速两次点击）。
 */
export class CYLSingleFlight<T> {
  private pending: Promise<T> | null = null;

  run(work: () => Promise<T>): Promise<T> {
    if (this.pending !== null) {
      return this.pending;
    }
    const done = (): void => {
      this.pending = null;
    };
    const result: Promise<T> = work();
    this.pending = result;
    result.then(done, done);
    return result;
  }
}
