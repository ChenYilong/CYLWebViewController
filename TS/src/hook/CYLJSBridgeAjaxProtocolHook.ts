/// <reference path="../../types/index.d.ts" />
import { CYLJSBridgeUtil } from "../util/CYLJSBridgeUtil"

/**
 * AJAX 相关方法
 */
export class _CYLJSBridgeXHR {
	// 静态属性和方法
	public static readonly moduleName: string = 'ajax';
	public static globalId: number = Math.floor(Math.random() * 100000);
	public static callbackCache: any[] = [];

	/**
	 * 生成 ajax 请求唯一id
	 */
	public static generateXHRRequestId: Function = () => {
		return (new Date).getTime() + "" + _CYLJSBridgeXHR.globalId++; // 时间戳 + 当前上下文唯一id，生成请求id
	}

	/**
	 * 给表单生成新的 action
	 */
	public static generateNewActionForForm: Function = (form: HTMLFormElement, requestId: string) => {
		let orignAction: string = _CYLJSBridgeXHR.formProperty(form, "action");
		// [EN] setAttribute, not `form.action =`: an <input name="action"> shadows the property (DOM clobbering).
		// [CN] 用 setAttribute 而不是 `form.action =`：<input name="action"> 会遮盖该属性（DOM clobbering）。
		form.setAttribute("action", _CYLJSBridgeXHR.generateNewUrlWithRequestId(orignAction, requestId));
	}

	/**
	 * [EN] Reads `action`, `method` or `enctype` through the HTMLFormElement getter, so an <input name="action"> or
	 * [EN] <input name="method"> in the form (DOM clobbering, common in older PHP forms) cannot replace the value.
	 * [CN] 通过 HTMLFormElement 的 getter 读取 `action`、`method` 或 `enctype`，表单中的 <input name="action"> 或
	 * [CN] <input name="method">（DOM clobbering，旧 PHP 表单常见）无法替换这些值。
	 */
	public static formProperty: Function = (form: HTMLFormElement, name: "action" | "method" | "enctype"): string => {
		let descriptor: any = Object.getOwnPropertyDescriptor(HTMLFormElement.prototype, name);
		let value: any = descriptor && descriptor.get ? descriptor.get.call(form) : (form as any)[name];
		return typeof value === "string" ? value : "";
	}

	/**
	 * 利用 requestId 生成新的 url
	 */
	public static generateNewUrlWithRequestId: Function = (url: string, requestId: string) => {
		let orignAction: string = url;

		// 通过 a 标签来辅助拼接新的 action
		let aTag: HTMLAnchorElement = document.createElement("a");
		aTag.href = orignAction;
		let search: string = aTag.search ? aTag.search : "";
		let hash: string = aTag.hash ? aTag.hash : "";

		if (/CYLJSBridge-RequestId/.test(orignAction)) {// 防止重复追加 requestId
			aTag.search = aTag.search.replace(/CYLJSBridge-RequestId=(\d+)/, "CYLJSBridge-RequestId=" + requestId);
		} else if (aTag.search && aTag.search.length > 0) {
			let s: string = aTag.search;
			if (/CYLJSBridge-RequestId/.test(s)) {// 防止重复追加 requestId
				aTag.search = s.replace(/CYLJSBridge-RequestId=(\d+)/, "CYLJSBridge-RequestId=" + requestId);
			} else {
				aTag.search = s + "&CYLJSBridge-RequestId=" + requestId;
			}
		} else {
			aTag.search = "?CYLJSBridge-RequestId=" + requestId;
		}

		// FIX: issue #65
		// [CN] aTag.search 是编码后的值，原 url 含中文时 replace 找不到它，结果 url 里出现两份参数。直接使用 a 标签序列化后的地址。
		// [EN] aTag.search is percent-encoded, so with Chinese characters in the url the old replace() found nothing and
		// [EN] the query was appended twice. Use the anchor's serialized address instead.
		return aTag.href;
	}

	/**
	 * 给 open url 生成带请求 id 的新 url
	 */
	public static generateNewOpenUrlWithRequestId: Function = (url: string, requestId: string) => {
		let getOpenUrlReuestId: Function = function(requestId: string) {
			return "^^^^" + requestId + "^^^^"
		}
		let openUrlReuestReg: any = /\^\^\^\^(\d+)\^\^\^\^/;
		// 通过 a 标签来辅助拼接新的 action
		let aTag: HTMLAnchorElement = document.createElement("a");
		aTag.href = url;
		let hash: string = aTag.hash ? aTag.hash : "";
		
		if (openUrlReuestReg.test(aTag.hash)) {
			aTag.hash = aTag.hash.replace(openUrlReuestReg, getOpenUrlReuestId(requestId));
		} else if (aTag.hash && aTag.hash.length > 0) {
			aTag.hash = aTag.hash + getOpenUrlReuestId(requestId);
		} else {
			aTag.hash = getOpenUrlReuestId(requestId);
		}

		// FIX: issue #65 (same encoding problem for the hash)
		return aTag.href;
	}

	/**
	 * 是否是非正常的 http 请求。比如 url: blob:https:// 场景下，去发送 XMLHTTPRequest，会导致请求失败
	 */
	public static isNonNormalHttpRequest: Function = (url: string, httpMethod: string) => {
		let pattern: any = /^((http|https):\/\/)/;
		let isNonNormalRequest: Boolean = !pattern.test(url) && httpMethod === "GET";
		return isNonNormalRequest;
	}

	/**
	 * 发送 body 到 native 侧缓存起来
	 * @param xhr 
	 * @param originMethod 
	 * @param originArguments 
	 * @param body 
	 */
	public static sendBodyToNativeForCache: Function = (targetType: "AJAX" | "FORM", target: XMLHttpRequest | HTMLFormElement, 
		originMethod: any, 
		originArguments: any, 
		request: CYL.AJAXBodyCacheRequest,
		requestAsync: boolean = true) => {

		/* 
			ajax 同步请求只支持纯文本数据，不支持 Blob 和 FormData 数据。
			如果要支持的话，必须使用 FileReaderSync 对象，但是该对象只在 workers 里可用，
			因为在主线程里进行同步 I/O 操作可能会阻塞用户界面。
			https://developer.mozilla.org/zh-CN/docs/Web/API/FileReaderSync
		*/
		
		let requestId: string = target.requestId;
		let cacheCallback: CYL.AJAXBodyCacheCallback = {
			requestId: requestId,
			callback: ()=> {
				// if (targetType === "AJAX") {// ajax
				//   // 发送之前设置自定义请求头，好让 native 拦截并从缓存里获取 body
				//   target.setRequestHeader("CYLJSBridge-RequestId", requestId);
				// }
				
				if (targetType === "FORM") {// 表单 submit
					// 发送之前修改 action，让 action 带上 requestId
					_CYLJSBridgeXHR.generateNewActionForForm(target, requestId);
				}
				
				// 调用原始 send 方法 
				return originMethod.apply(target, originArguments);
			}
		};

		if (requestAsync) {// 异步请求
			// 缓存 callbcak
			_CYLJSBridgeXHR.callbackCache[requestId] = cacheCallback;
			// 发送 body 请求到 native
			window.CYLJSBridge.call(_CYLJSBridgeXHR.moduleName, 'cacheAJAXBody', request, (message: any) => {
				// 处理 native 侧缓存完毕后的消息
				let callbackFromNative: CYL.AJAXBodyCacheCallback = message;
				let requestId: string = callbackFromNative.requestId;
				// 通过请求 id，找到原始 send 方法并调用
				if (_CYLJSBridgeXHR.callbackCache[requestId]) {
					let callbackFromNative: CYL.AJAXBodyCacheCallback = _CYLJSBridgeXHR.callbackCache[requestId];
					if (callbackFromNative && callbackFromNative.callback && typeof callbackFromNative.callback == "function") {
						callbackFromNative.callback();
					}
					delete _CYLJSBridgeXHR.callbackCache[requestId];
				}
			});
			return;
		}

		// 同步请求
		// 发送 body 请求到 native
		// [EN] First through a second synchronous request (see `cacheBodyWithSyncRequest`); `prompt` only when that
		// [EN] is not possible.
		// [CN] 优先通过第二个同步请求（见 `cacheBodyWithSyncRequest`）；不可行时才用 `prompt`。
		if (!_CYLJSBridgeXHR.cacheBodyWithSyncRequest(request)) {
			window.CYLJSBridge.syncCall(_CYLJSBridgeXHR.moduleName, 'cacheAJAXBody', request);
		}
		// 发送完成后继续请求原始 send 方法
		cacheCallback.callback();
	}

	// [EN] The native `open` and `send`, kept by `setupHook`. [CN] 原生的 `open` 与 `send`，由 `setupHook` 保存。
	public static originOpen: any = null;
	public static originSend: any = null;
	// [EN] The two strings below are also in CYLJSBridgeAjaxURLProtocol.swift: change both sides together.
	// [CN] 下面两个字符串在 CYLJSBridgeAjaxURLProtocol.swift 中也有：两端必须同时修改。
	public static readonly bodyCachePath: string = "/CYLJSBridgeBodyCache";
	public static readonly bodyCacheHeader: string = "CYLJSBridge-Body";
	public static readonly bodyCacheAnswer: string = "CYLJSBridgeBodyCached";
	// [EN] Longer bodies (after encoding) go through `prompt`. [CN] 更长的 body（编码后）走 `prompt`。
	public static maximumSyncBodyHeaderLength: number = 512 * 1024;
	// [EN] A longer body is handed over in several carrier requests, at most this many (64 x 512 KB).
	// [CN] 更长的 body 分多个载体请求传递，最多这么多个（64 x 512 KB）。
	public static readonly bodyCachePartHeader: string = "CYLJSBridge-Body-Part";
	public static maximumSyncBodyParts: number = 64;

	/**
	 * [EN] Hands the body of a synchronous request to native code in a header of a second synchronous request, which
	 * [EN] URLProtocol answers itself (it never reaches a server). FIX: a body sent through `window.prompt` made WebKit
	 * [EN] hold back the events of every XMLHttpRequest that existed during the prompt, so `onreadystatechange` of the
	 * [EN] page's synchronous request ran after the code that follows `send` (order 2, 3, 1 instead of 1, 2, 3).
	 * [EN] Returns false when it could not be done; the caller then uses `prompt`.
	 * [CN] 把同步请求的 body 放在第二个同步请求的请求头里交给原生，该请求由 URLProtocol 直接应答（不会到达服务器）。
	 * [CN] FIX：通过 `window.prompt` 传 body 时，WebKit 会推迟 prompt 期间已存在的所有 XMLHttpRequest 的事件，导致页面同步请求的
	 * [CN] `onreadystatechange` 在 `send` 之后的代码之后才执行（顺序为 2、3、1，而不是 1、2、3）。
	 * [CN] 无法完成时返回 false，调用方改用 `prompt`。
	 */
	public static cacheBodyWithSyncRequest: Function = (request: CYL.AJAXBodyCacheRequest) => {
		try {
			if (!_CYLJSBridgeXHR.originOpen || !_CYLJSBridgeXHR.originSend || !/^https?:$/.test(document.location.protocol)) {
				return false;
			}
			let payload: string = encodeURIComponent(JSON.stringify(request));
			let size: number = _CYLJSBridgeXHR.maximumSyncBodyHeaderLength;
			let count: number = Math.ceil(payload.length / size) || 1;
			if (count > _CYLJSBridgeXHR.maximumSyncBodyParts) {
				return false;
			}
			let url: string = document.location.protocol + "//" + document.location.host + _CYLJSBridgeXHR.bodyCachePath;
			for (let index = 0; index < count; index++) {
				let carrier: XMLHttpRequest = new XMLHttpRequest();
				_CYLJSBridgeXHR.originOpen.call(carrier, "GET", url, false);
				carrier.setRequestHeader(_CYLJSBridgeXHR.bodyCacheHeader, payload.substr(index * size, size));
				if (count > 1) {
					carrier.setRequestHeader(_CYLJSBridgeXHR.bodyCachePartHeader, request.requestId + ":" + index + ":" + count);
				}
				_CYLJSBridgeXHR.originSend.call(carrier);
				if (!(carrier.status === 200 && carrier.responseText === _CYLJSBridgeXHR.bodyCacheAnswer)) {
					return false;
				}
			}
			return true;
		} catch (e) {
			return false;
		}
	}

	/**
	 * 安装 AJAX Proxy
	 */
	public static setupHook: Function = () => {
    /**
     * 只 hook open/send 方法
     */
    let originOpen = XMLHttpRequest.prototype.open;
    _CYLJSBridgeXHR.originOpen = originOpen;
    XMLHttpRequest.prototype.open = function(method: string, url: string, async: boolean, username?: string | null, password?: string | null) {
      let args: any = [].slice.call(arguments);
      let xhr: XMLHttpRequest = this;
      // 生成唯一请求id
      xhr.requestId = _CYLJSBridgeXHR.generateXHRRequestId();
      xhr.requestUrl = url;
      xhr.requestHref = document.location.href;
      xhr.requestMethod = method;
			xhr.requestAsync = async;
			
			if (_CYLJSBridgeXHR.isNonNormalHttpRequest(url, method)) {// 如果是非正常请求，则调用原始 open
				return originOpen.apply(xhr, args);
			}

      if (!window.CYLJSBridgeConfig.ajaxHook) {// 如果没有开启 ajax hook，则调用原始 open
        return originOpen.apply(xhr, args);
      }
      
      // 生成新的 url
      args[1] = _CYLJSBridgeXHR.generateNewUrlWithRequestId(url, xhr.requestId);
      originOpen.apply(xhr, args);
    } as any;

    let originSend = XMLHttpRequest.prototype.send;
    _CYLJSBridgeXHR.originSend = originSend;
    XMLHttpRequest.prototype.send = function(body?: string | Document | Blob | ArrayBufferView | ArrayBuffer | FormData | URLSearchParams | ReadableStream<Uint8Array>) {
      let args: any = [].slice.call(arguments);
      let xhr: XMLHttpRequest = this;
      let request: CYL.AJAXBodyCacheRequest = {
        requestId: xhr.requestId,
        requestHref: xhr.requestHref,
        requestUrl: xhr.requestUrl,
        bodyType: "String",
        value: null
			};
			
			if (_CYLJSBridgeXHR.isNonNormalHttpRequest(xhr.requestUrl, xhr.requestMethod)) {// 如果是非正常请求，则调用原始 send
				return originSend.apply(xhr, args);
			}
      
      if (!window.CYLJSBridgeConfig.ajaxHook) {// 如果没有开启 ajax hook，则调用原始 send
        return originSend.apply(xhr, args);
      }

      if (!body) {// 没有 body，调用原始 send（来自上游 PR #72）
        return originSend.apply(xhr, args);
      } else if (body instanceof Document) {
        // [EN] A Document is sent as its serialised markup; without the cache NSURLProtocol would drop it.
        // [CN] Document 以序列化后的标记发送；不缓存的话 NSURLProtocol 会丢掉它。
        request.bodyType = "String";
        request.value = new XMLSerializer().serializeToString(body);
      } else if (ArrayBuffer.isView(body)) {// FIX: issue #82
        // [EN] A typed array or DataView: only its own bytes, as an ArrayBuffer.
        // [CN] 类型化数组或 DataView：只取它自己的字节，按 ArrayBuffer 处理。
        request.bodyType = "ArrayBuffer";
        request.value = CYLJSBridgeUtil.convertArrayBufferToBase64(body.buffer.slice(body.byteOffset, body.byteOffset + body.byteLength));
      } else if (body instanceof URLSearchParams) {// [EN] URLSearchParams: send as a form-urlencoded string (upstream PR #72)
        request.bodyType = "String";
        request.formEnctype = "application/x-www-form-urlencoded";
        request.value = body.toString();
      } else if (body instanceof ArrayBuffer) {// 说明是 ArrayBuffer，转成 base64
        request.bodyType = "ArrayBuffer";
        request.value = CYLJSBridgeUtil.convertArrayBufferToBase64(body);
      } else if (body instanceof Blob) {// 说明是 Blob，转成 base64
        request.bodyType = "Blob";
        let fileReader: FileReader = new FileReader();
        fileReader.onload = function(this: FileReader, ev: ProgressEvent) {
          let base64: string = (ev.target as any).result;
          request.value = base64;
          _CYLJSBridgeXHR.sendBodyToNativeForCache("AJAX", xhr, originSend, args, request);
        };

        fileReader.readAsDataURL(body);
        return;
      } else if (body instanceof FormData) {// 说明是表单
        request.bodyType = "FormData";
        request.formEnctype = "multipart/form-data";
        CYLJSBridgeUtil.convertFormDataToJson(body, (json: any) => {
          request.value = json; 
          _CYLJSBridgeXHR.sendBodyToNativeForCache("AJAX", xhr, originSend, args, request);
        }, () => {
          originSend.apply(xhr, args);
        });
        return;
      } else {// 说明是字符串或者json
        request.bodyType = "String";
        request.value = body;
      } 
      
      // 发送到 native 缓存起来
      _CYLJSBridgeXHR.sendBodyToNativeForCache("AJAX", xhr, originSend, args, request, xhr.requestAsync);
    } as any;

    /**
     * hook form submit 方法
     */
    let originSubmit = HTMLFormElement.prototype.submit;
    let submitAction = function(form: HTMLFormElement, args: any, submitter?: any) {
      form.requestId = _CYLJSBridgeXHR.generateXHRRequestId();
      form.requestUrl = _CYLJSBridgeXHR.formProperty(form, "action");
      form.requestHref = document.location.href;

      let request: CYL.AJAXBodyCacheRequest = {
        requestId: form.requestId,
        requestHref: form.requestHref,
        requestUrl: form.requestUrl,
        bodyType: "FormData",
        formEnctype: _CYLJSBridgeXHR.formProperty(form, "enctype"),
        value: null
      };

      if (!window.CYLJSBridgeConfig.ajaxHook) {// 如果没有开启 ajax hook，则调用原始 submit
        return originSubmit.apply(form, args);
      }

      let action: string = _CYLJSBridgeXHR.formProperty(form, "action");
      if (!action) {// 如果 action 本身是空，则调用原始 submit
        return originSubmit.apply(form, args);
      }

      let formData: any = new FormData(form);
      if (submitter && submitter.name) {
        // [EN] A native submit includes the clicked button's name and value; FormData(form) does not.
        // [CN] 原生提交会带上被点击按钮的 name / value，FormData(form) 不会，这里补上。
        formData.append(submitter.name, submitter.value || "");
      }
      CYLJSBridgeUtil.convertFormDataToJson(formData, (json: any) => {
        request.value = json;
        _CYLJSBridgeXHR.sendBodyToNativeForCache("FORM", form, originSubmit, args, request);
      }, () => {
        // [EN] The body could not be read (a file input failed): submit natively rather than not at all.
        // [CN] 无法读取 body（例如文件读取失败）：使用原生提交，而不是不提交。
        originSubmit.apply(form, args);
      });
    };
    HTMLFormElement.prototype.submit = function() {
      let args: any = [].slice.call(arguments);
      return submitAction(this, args);
    };

    /**
     * [EN] A form sent by <input type="submit"> (or a submit button, Enter, requestSubmit) never calls form.submit(),
     * [EN] so the hook above missed it and the POST body was lost. Listen for the submit event on window, the last
     * [EN] stop of the bubble phase, so the page's own listeners run first: when none of them prevented the default,
     * [EN] take the submission over and send it through the hooked submit. (issues/enhancement, "Ajax hook" notes)
     * [CN] 通过 <input type="submit">（或提交按钮、回车、requestSubmit）提交的表单不会调用 form.submit()，原 hook 拦截不到，
     * [CN] POST body 会丢失。在冒泡阶段的最后一站 window 上监听 submit 事件，让页面自己的监听先执行；都没有阻止默认行为时，
     * [CN] 接管本次提交并走已 hook 的 submit。
     * [EN] Limit: a submit listener the page adds to window after this script runs comes after this one, so its
     * [EN] preventDefault() is too late and the form is still sent. Listeners on the form or its ancestors are fine.
     * [CN] 限制：页面在本脚本之后添加到 window 上的 submit 监听在本监听之后执行，其 preventDefault() 已来不及，
     * [CN] 表单仍会提交。添加在表单或其祖先元素上的监听不受影响。
     */
    window.addEventListener('submit', function(e: any) {
      let form: any = e.target;
      if (e.defaultPrevented || !window.CYLJSBridgeConfig.ajaxHook || !(form instanceof HTMLFormElement)) {
        return;
      }
      let submitter: any = e.submitter;
      // [EN] Only POST forms carry a body (GET has none, and method="dialog" closes a <dialog>). A button with its
      // [EN] own formaction / formmethod / formenctype / formtarget is left to the browser, which honours them.
      // [CN] 只有 POST 表单带 body（GET 没有，method="dialog" 用于关闭 <dialog>）。带 formaction / formmethod /
      // [CN] formenctype / formtarget 的按钮交给浏览器处理，由浏览器使用这些属性。
      if (_CYLJSBridgeXHR.formProperty(form, "method").toLowerCase() !== "post" || !_CYLJSBridgeXHR.formProperty(form, "action")
        || (submitter && (submitter.hasAttribute("formaction") || submitter.hasAttribute("formmethod")
          || submitter.hasAttribute("formenctype") || submitter.hasAttribute("formtarget")))) {
        return;
      }
      e.preventDefault();
      submitAction(form, [], submitter);
    }, false);
	}
}
