/// <reference path="../../types/index.d.ts" />
import { CYLJSBridgeUtil } from "../util/CYLJSBridgeUtil"
import { _CYLJSBridgeXHR } from "./CYLJSBridgeAjaxProtocolHook"

/**
 * [EN] Hook navigator.sendBeacon so its body survives NSURLProtocol interception, like XMLHttpRequest.
 * [EN] Ported from upstream KKJSBridge pull request #72 (sendBeacon hook).
 * [CN] hook navigator.sendBeacon，使其 body 与 XMLHttpRequest 一样在 NSURLProtocol 拦截后不丢失。
 * [CN] 移植自上游 KKJSBridge PR #72。
 */
export class _CYLJSBridgeSendBeaconHook {
  public static setupHook() {
    if (typeof window.navigator.sendBeacon !== 'function') {
      return;
    }
    const originalBeacon = window.navigator.sendBeacon;
    window.navigator.sendBeacon = function (url: string, data?: any): boolean {
      if (!data || !window.CYLJSBridgeConfig.ajaxHook) {
        return originalBeacon.call(window.navigator, url, data);
      }
      // [EN] Keep the browser's contract: a payload over the 64 KiB beacon quota is refused with false, so the
      // [EN] caller can fall back to fetch(..., {keepalive: true}).
      // [CN] 保持浏览器的约定：超过 64 KiB beacon 配额的数据返回 false，调用方可以改用 fetch(..., {keepalive: true})。
      const size: number = data instanceof Blob ? data.size
        : (data instanceof ArrayBuffer || ArrayBuffer.isView(data)) ? data.byteLength
        : typeof data === "string" ? data.length : 0;
      if (size > 65536) {
        return false;
      }
      const target: any = { requestId: _CYLJSBridgeXHR.generateXHRRequestId() };
      const requestUrl: string = _CYLJSBridgeXHR.generateNewUrlWithRequestId(url, target.requestId);
      const request: CYL.AJAXBodyCacheRequest = {
        requestId: target.requestId,
        requestHref: document.location.href,
        requestUrl: url,
        bodyType: "String",
        value: null
      };
      const send = function () {
        _CYLJSBridgeXHR.sendBodyToNativeForCache("AJAX", target, function () {
          return originalBeacon.call(window.navigator, requestUrl, data);
        }, [], request);
      };
      if (data instanceof ArrayBuffer) {
        request.bodyType = "ArrayBuffer";
        request.value = CYLJSBridgeUtil.convertArrayBufferToBase64(data);
        send();
      } else if (ArrayBuffer.isView(data)) {
        // [EN] A typed array or DataView: only its own bytes (String(view) would send "1,2,3").
        // [CN] 类型化数组或 DataView：只取它自己的字节（String(view) 会发送 "1,2,3"）。
        request.bodyType = "ArrayBuffer";
        request.value = CYLJSBridgeUtil.convertArrayBufferToBase64(data.buffer.slice(data.byteOffset, data.byteOffset + data.byteLength));
        send();
      } else if (data instanceof Blob) {
        request.bodyType = "Blob";
        const fileReader: FileReader = new FileReader();
        fileReader.onload = function (ev: ProgressEvent) {
          request.value = (ev.target as any).result;
          send();
        };
        fileReader.readAsDataURL(data);
      } else if (data instanceof FormData) {
        request.bodyType = "FormData";
        request.formEnctype = "multipart/form-data";
        CYLJSBridgeUtil.convertFormDataToJson(data, (json: any) => {
          request.value = json;
          send();
        }, () => {
          originalBeacon.call(window.navigator, url, data);
        });
      } else if (data instanceof URLSearchParams) {
        request.formEnctype = "application/x-www-form-urlencoded";
        request.value = data.toString();
        send();
      } else {
        request.value = String(data);
        send();
      }
      // [EN] The beacon is queued; report success like the browser does.
      return true;
    };
  }
}
