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
      if (ArrayBuffer.isView(data)) {// FIX: issue #82 [EN] typed array / DataView [CN] 类型化数组 / DataView
        request.bodyType = "ArrayBuffer";
        request.value = CYLJSBridgeUtil.convertArrayBufferToBase64(CYLJSBridgeUtil.convertArrayBufferViewToArrayBuffer(data));
        send();
      } else if (data instanceof ArrayBuffer) {
        request.bodyType = "ArrayBuffer";
        request.value = CYLJSBridgeUtil.convertArrayBufferToBase64(data);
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
