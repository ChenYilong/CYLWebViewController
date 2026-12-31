// [EN] The cap on the running requests of the Ajax transport: at most `max` jobs at once, later ones wait in order.
// [CN] Ajax 传输层的请求并发上限：同时最多 `max` 个任务，其余按顺序等待。

/** [EN] A job hands over how it is cancelled. [CN] 任务交出取消自身的方法。 */
export type CYLAbortRegistrar = (cancel: () => void) => void;

class CYLSlotEntry {
  token: string;
  aborted: boolean = false;
  cancel: (() => void) | null = null;
  wake: (() => void) | null = null;

  constructor(token: string) {
    this.token = token;
  }
}

export class CYLAjaxSlots {
  private max: number;
  private active: number = 0;
  private waiting: CYLSlotEntry[] = [];
  private running: Set<CYLSlotEntry> = new Set<CYLSlotEntry>();

  constructor(max: number) {
    this.max = max;
  }

  /** [EN] Rejects with `aborted` when [abort] comes while the job waits; then it never starts. [CN] 等待期间被 [abort] 时以 `aborted` 拒绝，任务不会启动。 */
  async run<T>(token: string, job: (onAbort: CYLAbortRegistrar) => Promise<T>): Promise<T> {
    const entry = new CYLSlotEntry(token);
    if (this.active < this.max) {
      this.active++;
    } else {
      await new Promise<void>((resolve: () => void): void => {
        entry.wake = resolve;
        this.waiting.push(entry);
      });
      // [EN] Aborted after the slot was handed over: it goes on below, which frees the slot. [CN] 名额转交之后被中止：继续向下执行，由下面释放名额。
      if (entry.aborted && !this.running.has(entry)) {
        throw new Error('aborted');
      }
    }
    this.running.add(entry);
    try {
      if (entry.aborted) {
        throw new Error('aborted');
      }
      return await job((cancel: () => void): void => {
        entry.cancel = cancel;
      });
    } finally {
      this.running.delete(entry);
      this.release();
    }
  }

  // [EN] Only what waits or runs now: nothing is remembered, so a later request with the same id is not hit.
  // [CN] 只作用于当前等待或运行中的任务：不做记录，之后相同 id 的请求不受影响。
  abort(token: string): void {
    const left: CYLSlotEntry[] = [];
    for (const entry of this.waiting) {
      if (entry.token !== token) {
        left.push(entry);
      } else {
        entry.aborted = true;
        entry.wake?.();
      }
    }
    this.waiting = left;
    this.running.forEach((entry: CYLSlotEntry): void => {
      if (entry.token === token) {
        entry.aborted = true;
        entry.cancel?.();
      }
    });
  }

  private release(): void {
    const next = this.waiting.shift();
    if (next === undefined) {
      this.active--;
      return;
    }
    // [EN] The slot passes on, `active` stays; `running` has it at once, so an `abort` before it resumes still reaches it. [CN] 名额直接转交，`active` 不变；立即记入 `running`，恢复执行前的 `abort` 也能命中。
    this.running.add(next);
    next.wake?.();
  }
}

/**
 * [EN] Two caps: keepalive requests outlive their page, and must not hold the slots of the next one.
 * [CN] 两个并发上限：keepalive 请求在页面离开后继续执行，不能占用下一个页面的名额。
 */
export class CYLAjaxPools {
  private usual: CYLAjaxSlots;
  private kept: CYLAjaxSlots;

  constructor(max: number, keptMax: number) {
    this.usual = new CYLAjaxSlots(max);
    this.kept = new CYLAjaxSlots(keptMax);
  }

  run<T>(token: string, keepalive: boolean, job: (onAbort: CYLAbortRegistrar) => Promise<T>): Promise<T> {
    return (keepalive ? this.kept : this.usual).run<T>(token, job);
  }

  abort(token: string): void {
    this.usual.abort(token);
    this.kept.abort(token);
  }
}
