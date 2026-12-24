// [EN] The size limit of a hooked answer (`CYLJSBridgeConfig.ajaxMaxResponseBytes`): plain decisions, so `node --test`
//      covers them. [CN] 经 hook 的应答大小上限（`CYLJSBridgeConfig.ajaxMaxResponseBytes`）：纯判断函数，由 `node --test` 覆盖。

/** [EN] The statuses the module follows when the answer has a `location`. [CN] 应答带 `location` 时模块会跟随的状态码。 */
export const CYL_AJAX_REDIRECTS: Array<number> = [301, 302, 303, 307, 308];

/** [EN] The default when the free memory is unknown; chosen, not measured. [CN] 可用内存未知时的默认值；该值是选定的，未经测量。 */
export const CYL_AJAX_FALLBACK_MAX_BYTES = 32 * 1024 * 1024;

/**
 * [EN] The limit in bytes: `setting` when above 0, else a sixteenth of the memory the app can still use.
 * [CN] 上限字节数：`setting` 大于 0 时取其值，否则取应用还可使用内存的十六分之一。
 */
export function cylAjaxResponseLimit(setting: number, freeBytes: number | null): number {
  if (setting > 0) {
    return setting;
  }
  return freeBytes !== null && freeBytes >= 16 ? Math.floor(freeBytes / 16) : CYL_AJAX_FALLBACK_MAX_BYTES;
}

/**
 * [EN] True when the headers alone say the body is over `limit`. `headers`: lower-case names. Not for an answer without
 *      a body (HEAD, a redirect). A compressed length is below the length after decompression, or nearly so: such an
 *      answer is left to the count of the bytes.
 * [CN] 仅凭响应头即可断定 body 超过 `limit` 时返回 true。`headers` 的名称为小写。不用于没有 body 的应答（HEAD、重定向）。
 *      压缩长度不等于解压后长度：此类应答留给字节计数判断。
 */
export function cylAjaxDeclaredTooLarge(method: string, headers: Map<string, string[]>, limit: number): boolean {
  const encoding = (headers.get('content-encoding') ?? [''])[0].trim().toLowerCase();
  if (method === 'HEAD' || headers.has('location') || (encoding !== '' && encoding !== 'identity')) {
    return false;
  }
  const length = (headers.get('content-length') ?? [''])[0].trim();
  return /^[0-9]+$/.test(length) && Number(length) > limit;
}

/**
 * [EN] The body of one answer, collected part by part: rcp leaves `Response.body` empty once `onDataReceive` is
 *      registered. `headers` and `add` return true when the request is to be cancelled. An answer with `location` may be
 *      a redirect, whose body nobody reads: it is not cancelled, only no longer kept.
 * [CN] 逐段收集一个应答的 body：注册 `onDataReceive` 后 rcp 的 `Response.body` 为空。`headers` 与 `add` 返回 true 时应取消请求。
 *      带 `location` 的应答可能是重定向（其 body 无人读取）：不取消，只是不再保存。
 */
export class CYLAjaxBodyCollector {
  /** [EN] The body went over the limit, or the headers say it will. [CN] body 超过上限，或响应头表明将超过。 */
  over: boolean = false;
  private parts: Array<Uint8Array> = [];
  private length: number = 0;
  private redirect: boolean = false;
  private method: string;
  private limit: number | undefined;

  constructor(method: string, limit: number | undefined) {
    this.method = method;
    this.limit = limit;
  }

  headers(headers: Map<string, string[]>): boolean {
    this.redirect = headers.has('location');
    if (this.limit !== undefined && cylAjaxDeclaredTooLarge(this.method, headers, this.limit)) {
      this.over = true;
    }
    return this.over;
  }

  add(part: Uint8Array): boolean {
    this.length += part.byteLength;
    if (this.over || (this.limit !== undefined && this.length > this.limit)) {
      this.over = true;
      this.parts = [];
      return !this.redirect;
    }
    this.parts.push(part.slice());
    return false;
  }

  /**
   * [EN] True when the answer of `status` misses a body that somebody would read: everything over the limit but a
   *      redirect that is followed. [CN] `status` 应答缺少本应被读取的 body 时返回 true：超限的应答中，只有会被跟随的重定向除外。
   */
  cut(status: number): boolean {
    return this.over && !(this.redirect && CYL_AJAX_REDIRECTS.indexOf(status) >= 0);
  }

  body(): Uint8Array {
    const body = new Uint8Array(this.over ? 0 : this.length);
    let offset = 0;
    this.parts.forEach((part: Uint8Array): void => {
      body.set(part, offset);
      offset += part.byteLength;
    });
    return body;
  }
}
