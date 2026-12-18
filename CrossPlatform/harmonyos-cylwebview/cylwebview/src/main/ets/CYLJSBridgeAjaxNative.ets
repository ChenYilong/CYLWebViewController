// [EN] The ArkTS side of the `ajax` module: the network (`@ohos.net.http`), the cookie store of ArkWeb and the codecs.
//      UNVERIFIED: written statically from the API reference, not compiled with hvigor, not run on a device. Points to
//      check first: (1) that `net.http` does not follow redirects itself (the module follows them to keep cookies and
//      the method right); (2) that `set-cookie` arrives as several values; (3) the `WebCookieManager` signatures.
//      See docs/HarmonyOS-Parity.md.
// [CN] `ajax` 模块的 ArkTS 部分：网络（`@ohos.net.http`）、ArkWeb 的 Cookie 存储与编解码。
//      未验证：依据 API 参考静态编写，未用 hvigor 编译，未在设备上运行。需优先核对：（1）`net.http` 不自行跟随重定向
//      （模块自己跟随，以保证 Cookie 与方法正确）；（2）`set-cookie` 是否以多个值到达；（3）`WebCookieManager` 的签名。
//      见 docs/HarmonyOS-Parity.md。
import { http } from '@kit.NetworkKit';
import { webview } from '@kit.ArkWeb';
import { util } from '@kit.ArkTS';
import { CYLAjaxCodec, CYLAjaxCookieStore, CYLAjaxRequest, CYLAjaxResponse, CYLAjaxTransport } from './CYLJSBridgeAjaxModule';

/**
 * [EN] The default transport. Replace it (`CYLJSBridgeConfig.ajaxTransport`) to send through HTTPDNS or an own network library.
 * [CN] 默认传输层。通过 `CYLJSBridgeConfig.ajaxTransport` 替换，可接入 HTTPDNS 或自有网络库。
 */
export class CYLNetHttpAjaxTransport implements CYLAjaxTransport {
  private running: Map<string, http.HttpRequest[]> = new Map<string, http.HttpRequest[]>();

  async send(request: CYLAjaxRequest): Promise<CYLAjaxResponse> {
    const client = http.createHttp();
    const calls = this.running.get(request.token) ?? [];
    calls.push(client);
    this.running.set(request.token, calls);
    try {
      const header: Record<string, string> = {};
      request.headers.forEach((value: string, name: string): void => {
        header[name] = value;
      });
      let data: ArrayBuffer | undefined = undefined;
      if (request.body !== null) {
        // [EN] A copy of exactly the bytes of the view: `.buffer` alone ignores the view's offset and length. [CN] 精确复制视图的字节：单用 `.buffer` 会忽略偏移与长度。
        data = request.body.buffer.slice(request.body.byteOffset, request.body.byteOffset + request.body.byteLength) as ArrayBuffer;
      }
      const options: http.HttpRequestOptions = {
        method: CYLNetHttpAjaxTransport.methodOf(request.method),
        header: header,
        extraData: data,
        expectDataType: http.HttpDataType.ARRAY_BUFFER,
        usingCache: false,
        connectTimeout: request.timeoutMs,
        readTimeout: request.timeoutMs
      };
      const answer = await client.request(request.url, options);
      const headers = new Map<string, string[]>();
      const raw = answer.header as Record<string, string | string[]>;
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
      const rest = (this.running.get(request.token) ?? []).filter((c: http.HttpRequest): boolean => c !== client);
      if (rest.length === 0) {
        this.running.delete(request.token);
      } else {
        this.running.set(request.token, rest);
      }
      client.destroy();
    }
  }

  abort(token: string): void {
    // [EN] Ends the calls of this page request only (the request and its preflight). [CN] 只结束该页面请求的调用（请求及其预检）。
    (this.running.get(token) ?? []).forEach((client: http.HttpRequest): void => {
      client.destroy();
    });
  }

  private static methodOf(method: string): http.RequestMethod {
    switch (method) {
      case 'POST': return http.RequestMethod.POST;
      case 'PUT': return http.RequestMethod.PUT;
      case 'DELETE': return http.RequestMethod.DELETE;
      case 'HEAD': return http.RequestMethod.HEAD;
      case 'OPTIONS': return http.RequestMethod.OPTIONS;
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
  base64Decode(text: string): Uint8Array {
    return util.Base64Helper.decodeSync(text);
  }

  base64Encode(bytes: Uint8Array): string {
    return util.Base64Helper.encodeToStringSync(bytes);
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
