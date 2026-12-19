// [EN] The ArkTS side of the `ajax` module: the network (`@ohos.net.http`), the cookie store of ArkWeb and the codecs.
//      Compiled and run on the emulator (docs/HarmonyOS-Parity.md). Seen there: `net.http` follows redirects itself and has no
//      option to stop it, so the module's own redirect loop is not reached with this transport (a POST stays a POST after a
//      302; the cookie of the 302 still reaches the page); several `set-cookie` values arrive; API 21 has no PATCH.
//      Another transport (`CYLJSBridgeConfig.ajaxTransport`) can give the browser's redirect rules.
// [CN] `ajax` 模块的 ArkTS 部分：网络（`@ohos.net.http`）、ArkWeb 的 Cookie 存储与编解码。
//      已编译并在模拟器上运行（docs/HarmonyOS-Parity.md）。所见：`net.http` 自行跟随重定向且无法关闭，因此用此传输层时模块自己的
//      重定向循环不会被执行（POST 遇 302 仍为 POST；302 设置的 Cookie 仍能到达页面）；多个 `set-cookie` 值都会到达；API 21 没有 PATCH。
//      其他传输层（`CYLJSBridgeConfig.ajaxTransport`）可提供浏览器的重定向规则。
import { http } from '@kit.NetworkKit';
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
  private running: Map<string, http.HttpRequest> = new Map<string, http.HttpRequest>();
  // [EN] At most `CYLNetHttpAjaxTransport.maxConcurrent` `http` clients live at once; later calls wait here, in order (UNVERIFIED: written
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
    const client = http.createHttp();
    this.running.set(token, client);
    try {
      const header: Record<string, string> = {};
      request.headers.forEach((value: string, name: string): void => {
        header[name] = value;
      });
      const options: http.HttpRequestOptions = {
        method: CYLNetHttpAjaxTransport.methodOf(request.method),
        header: header,
        extraData: request.body === null ? undefined : CYLNetHttpAjaxTransport.exactBuffer(request.body),
        expectDataType: http.HttpDataType.ARRAY_BUFFER,
        usingCache: false,
        connectTimeout: request.timeoutMs,
        readTimeout: request.timeoutMs
      };
      const answer = await client.request(request.url, options);
      const headers = new Map<string, string[]>();
      // [EN] No header object (a refused call, HEAD): an empty map, not a throw. [CN] 没有头对象（被拒绝的调用、HEAD）：空表，而不是抛错。
      const raw = (answer.header ?? {}) as Record<string, string | string[]>;
      Object.keys(raw).forEach((name: string): void => {
        const value = raw[name];
        headers.set(name.toLowerCase(), Array.isArray(value) ? value : [value]);
      });
      return {
        status: answer.responseCode,
        statusText: '',
        headers: headers,
        body: new Uint8Array(answer.result as ArrayBuffer)
      };
    } finally {
      if (this.running.get(token) === client) {
        this.running.delete(token);
      }
      client.destroy();
      this.release();
    }
  }

  abort(token: string): void {
    const client = this.running.get(token);
    if (client !== undefined) {
      this.running.delete(token);
      client.destroy();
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

  private static methodOf(method: string): http.RequestMethod {
    switch (method) {
      case 'POST': return http.RequestMethod.POST;
      case 'PUT': return http.RequestMethod.PUT;
      case 'DELETE': return http.RequestMethod.DELETE;
      case 'HEAD': return http.RequestMethod.HEAD;
      case 'OPTIONS': return http.RequestMethod.OPTIONS;
      // [EN] API 21's `http.RequestMethod` has no PATCH member and the native layer refuses the string (seen on the emulator:
      //      the request never reaches the server), so PATCH ends with an error instead of being sent as another method.
      // [CN] API 21 的 `http.RequestMethod` 没有 PATCH 成员，且原生层拒绝该字符串（模拟器上所见：请求根本没到服务器），
      //      因此 PATCH 以错误结束，而不是被当作其他方法发送。
      case 'PATCH': throw new Error('PATCH is not supported by @ohos.net.http (API 21)');
      default: return http.RequestMethod.GET;
    }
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
