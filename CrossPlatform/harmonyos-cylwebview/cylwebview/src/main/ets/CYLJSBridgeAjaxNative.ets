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

/**
 * [EN] The default transport. Replace it (`CYLJSBridgeConfig.ajaxTransport`) to send through HTTPDNS or an own network library.
 * [CN] 默认传输层。通过 `CYLJSBridgeConfig.ajaxTransport` 替换，可接入 HTTPDNS 或自有网络库。
 */
export class CYLNetHttpAjaxTransport implements CYLAjaxTransport {
  // [EN] The running call of every page request, by `CYLAjaxRequest.token`: `abort` ends that one and no other.
  // [CN] 每个页面请求正在进行的调用，键为 `CYLAjaxRequest.token`：`abort` 只结束该请求。
  private running: Map<string, rcp.Session> = new Map<string, rcp.Session>();
  // [EN] At most `CYLNetHttpAjaxTransport.maxConcurrent` sessions live at once; later calls wait here, in order (UNVERIFIED: written
  //      without a compiler, see docs/HarmonyOS-Parity.md). [CN] 同时最多存在 `maxConcurrent` 个 `http` 客户端，其余调用按顺序在此等待（未验证：无编译器编写）。
  static readonly maxConcurrent: number = 6;
  private active: number = 0;
  private waiting: Array<() => void> = [];
  // [EN] Tokens aborted while still waiting: their `send` ends with an error before a client is made. [CN] 仍在等待时被中止的 token：其 `send` 在创建客户端前以错误结束。
  private cancelled: Set<string> = new Set<string>();

  private acquire(): Promise<void> {
    if (this.active < CYLNetHttpAjaxTransport.maxConcurrent) {
      this.active++;
      return Promise.resolve();
    }
    return new Promise<void>((resolve: () => void): void => {
      this.waiting.push(resolve);
    });
  }

  private release(): void {
    const next = this.waiting.shift();
    if (next !== undefined) {
      next(); // [EN] the slot passes on, `active` stays. [CN] 名额直接转交，`active` 不变。
    } else {
      this.active--;
    }
  }

  async send(request: CYLAjaxRequest): Promise<CYLAjaxResponse> {
    const token = request.token;
    await this.acquire();
    if (this.cancelled.delete(token)) {
      this.release();
      throw new Error('aborted');
    }
    let session: rcp.Session | null = null;
    try {
      session = rcp.createSession();
      this.running.set(token, session);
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
        if (this.running.get(token) === session) {
          this.running.delete(token);
        }
        session.close();
      }
      this.release();
    }
  }

  abort(token: string): void {
    const session = this.running.get(token);
    if (session !== undefined) {
      this.running.delete(token);
      session.cancel();
    } else {
      // [EN] Not started yet (waiting for a slot): remember it. A token that already finished leaves one stale entry, cleared with the transport.
      // [CN] 尚未开始（等待名额）：记下。已结束的 token 会留下一条无害记录，随传输层释放。
      this.cancelled.add(token);
    }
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
