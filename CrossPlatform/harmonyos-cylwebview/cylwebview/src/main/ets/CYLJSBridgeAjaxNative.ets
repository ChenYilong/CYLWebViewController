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
import { CYLAjaxCodec, CYLAjaxCookieStore, CYLAjaxRequest, CYLAjaxResponse, CYLAjaxTransport } from './CYLJSBridgeAjaxModule';
import { CYLAbortRegistrar, CYLAjaxSlots } from './CYLAjaxSlots';

/**
 * [EN] The default transport. Replace it (`CYLJSBridgeConfig.ajaxTransport`) to send through HTTPDNS or an own network library.
 * [CN] 默认传输层。通过 `CYLJSBridgeConfig.ajaxTransport` 替换，可接入 HTTPDNS 或自有网络库。
 */
export class CYLNetHttpAjaxTransport implements CYLAjaxTransport {
  // [EN] At most `maxConcurrent` sessions live at once; later calls wait in order, and `abort` reaches both (CYLAjaxSlots, test/CYLAjaxSlots.test.mjs).
  // [CN] 同时最多存在 `maxConcurrent` 个会话，其余调用按顺序等待，`abort` 对两者都有效（CYLAjaxSlots，测试见 test/CYLAjaxSlots.test.mjs）。
  static readonly maxConcurrent: number = 6;
  private slots: CYLAjaxSlots = new CYLAjaxSlots(CYLNetHttpAjaxTransport.maxConcurrent);

  send(request: CYLAjaxRequest): Promise<CYLAjaxResponse> {
    return this.slots.run<CYLAjaxResponse>(request.token,
      (onAbort: CYLAbortRegistrar): Promise<CYLAjaxResponse> => this.fetch(request, onAbort));
  }

  private async fetch(request: CYLAjaxRequest, onAbort: CYLAbortRegistrar): Promise<CYLAjaxResponse> {
    let session: rcp.Session | null = null;
    try {
      const opened: rcp.Session = rcp.createSession();
      session = opened;
      onAbort((): void => opened.cancel());
      const header: Record<string, string> = {};
      request.headers.forEach((value: string, name: string): void => {
        header[name] = value;
      });
      const configuration: rcp.Configuration = {
        transfer: { autoRedirect: false, timeout: { connectMs: request.timeoutMs, transferMs: request.timeoutMs } }
      };
      const outgoing = new rcp.Request(request.url, request.method, header as rcp.RequestHeaders,
        request.body === null ? undefined : CYLNetHttpAjaxTransport.exactBuffer(request.body), undefined, undefined, configuration);
      const answer = await session.fetch(outgoing);
      const headers = new Map<string, string[]>();
      const raw = (answer.headers ?? {}) as Record<string, string | string[] | undefined>;
      Object.keys(raw).forEach((name: string): void => {
        const value = raw[name];
        if (value !== undefined) {
          headers.set(name.toLowerCase(), Array.isArray(value) ? value : [value]);
        }
      });
      return {
        status: answer.statusCode,
        statusText: '',
        headers: headers,
        body: answer.body === undefined ? new Uint8Array(0) : new Uint8Array(answer.body),
        // [EN] Redirects are off, so without an `effectiveUrl` the requested URL answered. [CN] 重定向已关闭，因此没有 `effectiveUrl` 时应答者就是请求的 URL。
        url: answer.effectiveUrl === undefined ? request.url : answer.effectiveUrl.toString()
      };
    } finally {
      if (session !== null) {
        session.close();
      }
    }
  }

  abort(token: string): void {
    this.slots.abort(token);
  }

  // [EN] The bytes of the view only: `bytes.buffer` alone would include the rest of a larger buffer.
  // [CN] 只取视图范围内的字节：直接用 `bytes.buffer` 会带上更大缓冲区的其余部分。
  private static exactBuffer(bytes: Uint8Array): ArrayBuffer {
    return bytes.buffer.slice(bytes.byteOffset, bytes.byteOffset + bytes.byteLength) as ArrayBuffer;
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
