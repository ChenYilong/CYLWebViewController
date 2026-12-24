/// <reference path="../../types/index.d.ts" />
import { _CYLJSBridgeFormData } from "../hook/CYLJSBridgeFormDataHook"

/**
 * CYLJSBridge 工具
 */
export class CYLJSBridgeUtil {
	/**
	 * FIX: issue #82
	 * [EN] A typed array or DataView body (reCAPTCHA sends a Uint8Array) is binary too: copy the bytes it shows.
	 * [CN] 类型化数组或 DataView 的 body（reCAPTCHA 发送 Uint8Array）同样是二进制：复制它所表示的字节。
	 */
	public static convertArrayBufferViewToArrayBuffer(view: ArrayBufferView): ArrayBuffer {
		return view.buffer.slice(view.byteOffset, view.byteOffset + view.byteLength) as ArrayBuffer;
	}

    
	/**
	 * 把 arraybuffer 转成 base64
	 * @param arraybuffer 
	 */
	public static convertArrayBufferToBase64(arraybuffer: ArrayBuffer) {
		let uint8Array: Uint8Array = new Uint8Array(arraybuffer);
		let charCode: string = "";
		let length = uint8Array.byteLength;
		for (let i = 0; i < length; i++) {
			charCode += String.fromCharCode(uint8Array[i]);
		}
		// 字符串转成base64
		return window.btoa(charCode);
	}

	/**
	 * 转换 form 表单到 json 对象
	 * @param formData 
	 * @param callback 
	 */
	public static convertFormDataToJson(formData: any, callback: (json: any) => void, onError?: (error: Error) => void) {
		let allPromise: Array<Promise<Array<any>>> = [];
		
		_CYLJSBridgeFormData.traversalEntries(formData, (key: string, value: any, fileName?: string) => {
			allPromise.push(CYLJSBridgeUtil.convertSingleFormDataRecordToArray(key, value, fileName));
		});

		Promise.all(allPromise).then((formDatas: Array<Array<any>>) => {
			let formDataJson: any = {};
			let formDataFileKeys = [];
			for (let i = 0; i < formDatas.length; i++) {
				let singleKeyValue: Array<any> = formDatas[i];
				// 只要不是字符串，那就是一个类文件对象，需要加入到 formDataFileKeys 里，方便 native 做编码转换
				if (singleKeyValue.length > 1 && !(typeof singleKeyValue[1] == "string")) {
					formDataFileKeys.push(singleKeyValue[0]);
				}
			}
			formDataJson['fileKeys'] = formDataFileKeys;
			formDataJson['formData'] = formDatas;
			callback(formDataJson);
		}).catch(function (error: Error) {
			console.log(error);
			// [EN] The caller has already taken the submission over; let it fall back instead of sending nothing.
			// [CN] 调用方已经接管了本次提交；让它回退到原始发送，而不是什么都不发。
			if (onError) {
				onError(error);
			}
		});
	}

	/**
	 * 转换表单单条记录到一个数组对象
	 * @param key 
	 * @param value 
	 * @param fileName 
	 */
	public static convertSingleFormDataRecordToArray(key: string, value: any, fileName?: string): Promise<Array<any>> {
		return new Promise<Array<any>>((resolve, reject) => {
			let singleKeyValue: Array<any> = [];
			singleKeyValue.push(key);
			if (value instanceof File || value instanceof Blob) { // 针对文件特殊处理
				let reader: FileReader = new FileReader();
				reader.readAsDataURL(value);
				reader.onload = function(this: FileReader, ev: ProgressEvent) {
					let base64: string = (ev.target as any).result;
					let formDataFile: CYL.FormDataFile = {
						name: fileName ? fileName : (value instanceof File ? (value as File).name : ''),
						lastModified: value instanceof File ? (value as File).lastModified : 0,
						size: value.size,
						type: value.type,
						data: base64
					};
					singleKeyValue.push(formDataFile);
					resolve(singleKeyValue);
					return null;
				};
				reader.onerror = function(this: FileReader, ev: ProgressEvent) {
					reject(Error("formdata 表单读取文件数据失败"));
					return null;
				};
			} else {
				singleKeyValue.push(value);
				resolve(singleKeyValue);
			}
		});
	}

	/**
	 * 读取单个文件数据，并转成 base64，最后返回 json 对象
	 * @param file 
	 */
	public static convertFileToJson(file: File | Blob): Promise<CYL.FormDataFile> {
		return new Promise<CYL.FormDataFile>((resolve, reject) => {
			let reader: FileReader = new FileReader();
			reader.readAsDataURL(file);
			reader.onload = function(this: FileReader, ev: ProgressEvent) {
				let base64: string = (ev.target as any).result;
				let formDataFile: CYL.FormDataFile = {
					name: file instanceof File ? (file as File).name : '',
					lastModified: file instanceof File ? (file as File).lastModified : 0,
					size: file.size,
					type: file.type,
					data: base64
				};
				resolve(formDataFile);
				return null;
			};
			reader.onerror = function(this: FileReader, ev: ProgressEvent) {
				reject(Error("formdata 表单读取文件数据失败"));
				return null;
			};
		});
	}
}

/**
 * 处理 iframe 相关
 */
export class CYLJSBridgeIframe {
  /**
   * [EN] Whether this frame applies a native answer whose id it knows. The top page takes only answers of its own origin
   *      (`frameOrigin`): a frame can use the same id. Without a usable origin of its own it takes them.
   * [CN] 本 frame 是否处理其认识 id 的原生应答。顶层页面只处理自身源（`frameOrigin`）的应答：frame 可能使用相同的 id。
   *      自身没有可用的源时照常处理。
   *      [EN] A custom scheme page may report its origin without a host (`myapp://`): it takes that scheme's answers.
   *      [CN] 自定义 scheme 页面给出的源可能不含主机（`myapp://`）：处理同一 scheme 的应答。
   */
  public static isForThisFrame(message: any): boolean {
    let frameOrigin: any = message ? message.frameOrigin : null;
    if (window !== window.top || typeof frameOrigin != "string") {
      return true;
    }
    let own: string = window.location.origin;
    // [EN] "about:" is a frame without an address of its own. [CN] "about:" 表示没有自身地址的 frame。
    if (frameOrigin === 'about:') {
      return !own || own === 'null';
    }
    if (!own || own === 'null' || own.indexOf('file:') === 0) {
      return true;
    }
    own = own.toLowerCase();
    frameOrigin = frameOrigin.toLowerCase();
    let customScheme: boolean = /^[a-z][a-z0-9+.-]*:\/\/$/.test(own) && !/^https?:/.test(own);
    return customScheme ? frameOrigin.indexOf(own) === 0 : own === frameOrigin;
  }

  /**
   * 分发消息
   * [EN] Only the top page passes a native message on, directly to every frame below it, so no frame passes on what is
   *      not its own. An answer goes only to frames of `frameOrigin` (the origin native code got from the web view for
   *      the calling frame; without the field, and for "about:" frames, the top page's own origin); an opaque origin gets nothing. `toAll` is
   *      for native events, which every frame receives.
   * [CN] 只有顶层页面转发原生消息，直接发给其下的每个 frame，因此任何 frame 都不会转交不属于自己的内容。应答只发给
   *      `frameOrigin`（原生从 WebView 得到的调用 frame 的源；没有该字段时为顶层页面自身的源）的 frame；不透明源收不到。
   *      `toAll` 用于原生事件，所有 frame 都会收到。
   * @param messageString
   */
  public static dispatchMessage(messageString: any, toAll?: boolean) {
    if (window !== window.top) {
      return;
    }
    let targetOrigin: string = '*';
    if (!toAll) {
      let message: any = null;
      try {
        message = typeof messageString == "string" ? JSON.parse(messageString) : messageString;
      } catch (e) {
        return;
      }
      let frameOrigin: any = message ? message.frameOrigin : null;
      targetOrigin = typeof frameOrigin == "string" && frameOrigin !== 'about:' ? frameOrigin : window.location.origin;
      if (!targetOrigin || targetOrigin === 'null' || targetOrigin.indexOf('file:') === 0) {
        return;
      }
    }
    // [EN] `parent[i]` on the window itself: a page global named `frames` or `length` replaces the browser's.
    // [CN] 直接读窗口的 `parent[i]`：页面名为 `frames` 或 `length` 的全局变量会覆盖浏览器的值。
    let post = function (parent: any) {
      for (let i = 0; ; i++) {
        let frame: any;
        try {
          // [EN] `parent[i]` also finds a frame or element whose name or id is the number. [CN] `parent[i]` 也会找到以该数字为 name 或 id 的 frame 或元素。
          if (!Object.prototype.hasOwnProperty.call(parent, i)) {
            return;
          }
          frame = parent[i];
        } catch (e) {
          return;
        }
        if (!frame) {
          return;
        }
        try {
          frame.postMessage(messageString, targetOrigin);
        } catch (e) {
          console.log('CYLJSBridge: a message could not be passed to a frame', e);
        }
        try {
          post(frame);
        } catch (e) {
          console.log('CYLJSBridge: the frames of a frame could not be read', e);
        }
      }
    };
    post(window);
  }

  /**
   * 添加消息监听处理
   * [EN] A frame takes a message only from the top page; the top page takes none (native code calls it directly).
   * [CN] frame 只接受顶层页面的消息；顶层页面不接受任何消息（原生直接调用它）。
   */
  public static addMessageListener() {
    // iframe 内处理来自父 window 的消息
    window.addEventListener('message', e => {
      if (window === window.top || e.source !== window.top) {
        return;
      }
      let data: any = e.data;
      if (typeof data == "string") {
        let str: string = data as string;
        if (str.indexOf("messageType") != -1) {
          window.CYLJSBridge._handleMessageFromNative(str);
        }
      }
    });
	}
	
	/**
	 * 添加 ajax 消息监听处理
	 */
	public static addAjaxMessageListener() {
		// iframe 内处理来自父 window ajax 回调消息
		window.addEventListener('message', e => {
			if (window === window.top || e.source !== window.top) {
				return;
			}
			let data: any = e.data;
			if (typeof data == "string") {
				let str: string = data as string;
				if (str.indexOf("ajaxType") != -1) {
					window._CYLJSBridgeXHR.setProperties(str);
				}
			}
		});
	}

  /**
   * 让 iframe 能够注入 app 里面的脚本
   */
  public static setupHook() {
    // 设置 iframe 标签 的 sandbox 属性
    document.addEventListener('DOMContentLoaded',function(){
      let iframes : NodeListOf<HTMLIFrameElement> = document.querySelectorAll("iframe");
      if (iframes) {
        let len: number = iframes.length;
        for (let i = 0; i < len; i++) {
          let iframe: HTMLIFrameElement = iframes[i];
          if (iframe.getAttribute('sandbox') && iframe.getAttribute('sandbox').indexOf('allow-scripts') == -1) {
            iframe.setAttribute('sandbox', iframe.getAttribute('sandbox') + ' allow-scripts');
          }
        }
      }
    });

    // 设置 iframe 动态创建的 sandbox 属性
    let originalCreateElement = document.createElement;
    document.createElement = function (tag: string) {
      var element = originalCreateElement.call(document, tag);
      if (tag.toLowerCase() === 'iframe') {
        try {
          var iframeSandbox = Object.getOwnPropertyDescriptor(window.HTMLIFrameElement, 'sandbox') ||
                        Object.getOwnPropertyDescriptor(HTMLIFrameElement.prototype, 'sandbox');
          if (iframeSandbox && iframeSandbox.configurable) {
						Object.defineProperty(element, 'sandbox', {
							configurable: true,
							enumerable: true,
							get: function () {
								return iframeSandbox.get.call(element);
							},
							set: function (val) {
								if (val.indexOf('allow-scripts') == -1) {
									val = val + ' allow-scripts';
								}
								iframeSandbox.set.call(element, val);
							}
						});
          }
        } catch(e) {
          console.log('this browser does not support reconfigure iframe sandbox property', e);
        }
      }
      return element;
    };
  }
}