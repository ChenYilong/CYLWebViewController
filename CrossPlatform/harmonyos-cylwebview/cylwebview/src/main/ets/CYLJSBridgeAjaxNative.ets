// [EN] The ArkTS side of the `ajax` module: the network (Remote Communication Kit), the cookie store of ArkWeb and the codecs.
//      Automatic redirects are off (`autoRedirect: false`), so the module's own redirect loop reads and saves cookies at every hop, changes the method as
//      a browser does and checks CORS against the URL that really answered. `@ohos.net.http` was used before: it follows redirects itself, has no option
//      to stop and does not report the final URL.
// [CN] `ajax` 模块的 ArkTS 部分：网络（Remote Communication Kit）、ArkWeb 的 Cookie 存储与编解码。自动重定向已关闭（`autoRedirect: false`），
//      因此由模块自己的重定向循环逐跳读写 Cookie、按浏览器规则改变方法，并按实际应答的 URL 做 CORS 检查。此前使用 `@ohos.net.http`：
//      它自行跟随重定向、无法关闭，也不报告最终 URL。
import { rcp } from '@kit.RemoteCommunicationKit';
import { webview } from '@kit.ArkWeb';
import { util } from '@kit.ArkTS';
import { hidebug } from '@kit.PerformanceAnalysisKit';
import { CYLAjaxBodyCollector } from './CYLAjaxSizeLimit';
import { CYLAjaxCodec, CYLAjaxCookieStore, CYLAjaxRequest, CYLAjaxResponse, CYLAjaxTransport } from './CYLJSBridgeAjaxModule';
import { CYLAbortRegistrar, CYLAjaxPools } from './CYLAjaxSlots';

/**
 * [EN] The default transport. Replace it (`CYLJSBridgeConfig.ajaxTransport`) to send through HTTPDNS or an own network library.
 * [CN] 默认传输层。通过 `CYLJSBridgeConfig.ajaxTransport` 替换，可接入 HTTPDNS 或自有网络库。
 */
export class CYLNetHttpAjaxTransport implements CYLAjaxTransport {
  // [EN] At most `maxConcurrent` sessions live at once for usual requests and `maxKeepalive` for keepalive ones; later calls wait in order, and `abort` reaches both (CYLAjaxSlots, test/CYLAjaxSlots.test.mjs).
  // [CN] 普通请求最多同时存在 `maxConcurrent` 个会话，keepalive 请求最多 `maxKeepalive` 个，其余调用按顺序等待，`abort` 对两者都有效（CYLAjaxSlots，测试见 test/CYLAjaxSlots.test.mjs）。
  static readonly maxConcurrent: number = 6;
  // [EN] Keepalive requests have their own slots; 2 is chosen, not measured. [CN] keepalive 请求使用单独的名额；2 是选定值，未经测量。
  static readonly maxKeepalive: number = 2;
  private slots: CYLAjaxPools = new CYLAjaxPools(CYLNetHttpAjaxTransport.maxConcurrent, CYLNetHttpAjaxTransport.maxKeepalive);

  send(request: CYLAjaxRequest): Promise<CYLAjaxResponse> {
    return this.slots.run<CYLAjaxResponse>(request.token, request.keepalive === true,
      (onAbort: CYLAbortRegistrar): Promise<CYLAjaxResponse> => this.fetch(request, onAbort));
  }

  private async fetch(request: CYLAjaxRequest, onAbort: CYLAbortRegistrar): Promise<CYLAjaxResponse> {
    let session: rcp.Session | null = null;
    // [EN] The body part by part, and the headers for an answer stopped at the size limit. [CN] 逐段收集的 body；以及因超限而停止时使用的响应头。
    const collector = new CYLAjaxBodyCollector(request.method, request.maxResponseBytes);
    let headers = new Map<string, string[]>();
    try {
      const opened: rcp.Session = rcp.createSession();
      session = opened;
      onAbort((): void => opened.cancel());
      const header: Record<string, string> = {};
      request.headers.forEach((value: string, name: string): void => {
        header[name] = value;
      });
      // [EN] Headers and bytes as they come: the session is cancelled as soon as the answer is known to be too large. With
      //      `onDataReceive` registered the response has no `body`. [CN] 逐步接收响应头与字节：一旦确认应答过大就取消会话。
      //      注册 `onDataReceive` 后应答没有 `body`。
      const configuration: rcp.Configuration = {
        transfer: { autoRedirect: false, timeout: { connectMs: request.timeoutMs, transferMs: request.timeoutMs } },
        tracing: {
          httpEventsHandler: {
            onHeaderReceive: (incoming: rcp.ResponseHeaders): void => {
              headers = CYLNetHttpAjaxTransport.headerMap(incoming);
              if (collector.headers(headers)) {
                opened.cancel();
              }
            },
            onDataReceive: (data: ArrayBuffer): void => {
              if (collector.add(new Uint8Array(data))) {
                opened.cancel();
              }
            }
          }
        }
      };
      const outgoing = new rcp.Request(request.url, request.method, header as rcp.RequestHeaders,
        request.body === null ? undefined : CYLNetHttpAjaxTransport.exactBuffer(request.body), undefined, undefined, configuration);
      const answer = await session.fetch(outgoing);
      // [EN] Also when `fetch` resolves after `cancel`: a cut body is never an answer. A redirect's body is not read.
      // [CN] `cancel` 之后 `fetch` 仍成功时也一样：被截断的 body 绝不作为应答。重定向的 body 不读取。
      if (collector.cut(answer.statusCode)) {
        return CYLNetHttpAjaxTransport.stopped(request.url, headers);
      }
      return {
        status: answer.statusCode,
        statusText: '',
        headers: CYLNetHttpAjaxTransport.headerMap(answer.headers),
        body: collector.body(),
        // [EN] Redirects are off, so without an `effectiveUrl` the requested URL answered. [CN] 重定向已关闭，因此没有 `effectiveUrl` 时应答者就是请求的 URL。
        url: answer.effectiveUrl === undefined ? request.url : answer.effectiveUrl.toString()
      };
    } catch (error) {
      if (!collector.over) {
        throw error as Error;
      }
      return CYLNetHttpAjaxTransport.stopped(request.url, headers);
    } finally {
      if (session !== null) {
        session.close();
      }
    }
  }

  abort(token: string): void {
    this.slots.abort(token);
  }

  private static stopped(url: string, headers: Map<string, string[]>): CYLAjaxResponse {
    return { status: 0, statusText: '', headers: headers, body: new Uint8Array(0), url: url, tooLarge: true };
  }

  // [EN] Lower-case names to values. [CN] 小写名称到值。
  private static headerMap(received: rcp.ResponseHeaders | undefined): Map<string, string[]> {
    const headers = new Map<string, string[]>();
    const raw = (received ?? {}) as Record<string, string | string[] | undefined>;
    Object.keys(raw).forEach((name: string): void => {
      const value = raw[name];
      if (value !== undefined) {
        headers.set(name.toLowerCase(), Array.isArray(value) ? value : [value]);
      }
    });
    return headers;
  }

  // [EN] The bytes of the view only: `bytes.buffer` alone would include the rest of a larger buffer.
  // [CN] 只取视图范围内的字节：直接用 `bytes.buffer` 会带上更大缓冲区的其余部分。
  private static exactBuffer(bytes: Uint8Array): ArrayBuffer {
    return bytes.buffer.slice(bytes.byteOffset, bytes.byteOffset + bytes.byteLength) as ArrayBuffer;
  }
}

/**
 * [EN] The bytes of memory the app can still use: what is left of its limit, no more than the system has available;
 *      null when the system does not say. [CN] 应用还可使用的内存字节数：其上限的剩余部分，且不超过系统可用内存；系统未提供时为 null。
 */
export function cylAjaxFreeBytes(): number | null {
  try {
    const left = Number(hidebug.getAppMemoryLimit().rssLimit) - Number(hidebug.getPss());
    const system = Number(hidebug.getSystemMemInfo().availableMem);
    const known = [left, system].filter((value: number): boolean => value > 0);
    // [EN] Both are in KB. [CN] 两者单位均为 KB。
    return known.length === 0 ? null : Math.min(...known) * 1024;
  } catch (error) {
    return null;
  }
}

/** [EN] ArkWeb has one cookie store for the page and for native code. [CN] ArkWeb 的页面与原生代码共用一个 Cookie 存储。 */
export class CYLWebCookieStore implements CYLAjaxCookieStore {
  cookieHeader(url: string): string | null {
    try {
      const value = webview.WebCookieManager.fetchCookieSync(url);
      return value === '' ? null : value;
    } catch (error) {
      return null;
    }
  }

  setCookie(url: string, setCookieValue: string): void {
    try {
      webview.WebCookieManager.configCookieSync(url, setCookieValue);
    } catch (error) {
      // [EN] A refused cookie (wrong domain, bad value) is dropped, as a browser does. [CN] 被拒绝的 Cookie（域错误、值非法）与浏览器一样被丢弃。
    }
  }
}

export class CYLAjaxNativeCodec implements CYLAjaxCodec {
  // [EN] `Base64Helper` is a class with instance methods (API 21). [CN] `Base64Helper` 是带实例方法的类（API 21）。
  private base64: util.Base64Helper = new util.Base64Helper();

  base64Decode(text: string): Uint8Array {
    return this.base64.decodeSync(text);
  }

  base64Encode(bytes: Uint8Array): string {
    return this.base64.encodeToStringSync(bytes);
  }

  utf8Encode(text: string): Uint8Array {
    return new util.TextEncoder().encodeInto(text);
  }

  decode(bytes: Uint8Array, charset: string | null): string {
    try {
      return util.TextDecoder.create(charset === null ? 'utf-8' : charset.toLowerCase()).decodeToString(bytes);
    } catch (error) {
      return util.TextDecoder.create('utf-8').decodeToString(bytes);
    }
  }
}
