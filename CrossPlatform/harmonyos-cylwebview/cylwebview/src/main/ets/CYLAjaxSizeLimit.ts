// [EN] The size limit of a hooked answer (`CYLJSBridgeConfig.ajaxMaxResponseBytes`): plain decisions, so `node --test`
//      covers them. [CN] 经 hook 的应答大小上限（`CYLJSBridgeConfig.ajaxMaxResponseBytes`）：纯判断函数，由 `node --test` 覆盖。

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
