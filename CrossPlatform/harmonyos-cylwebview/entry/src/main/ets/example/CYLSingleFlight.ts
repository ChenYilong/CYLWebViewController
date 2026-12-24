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
