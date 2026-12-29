/*
 * [EN] Transport shim for the platforms that are not iOS. The bridge script of the iOS core (built from TS/src) sends
 *      every message with window.webkit.messageHandlers.CYLJSBridgeMessage.postMessage(message). This file, injected
 *      before that script, gives the page such a handler and forwards the message, as a JSON string, to what the
 *      platform offers: window.CYLJSBridgeNative (Android, HarmonyOS, Flutter) or window.ReactNativeWebView.
 *      The wire names stay those of iOS (docs/CYLWebViewController-Port.md, decision 7), so one page runs everywhere.
 * [CN] 非 iOS 平台的传输垫片。iOS 核心的桥接脚本通过 window.webkit.messageHandlers.CYLJSBridgeMessage.postMessage 发送消息；
 *      本文件在其之前注入，为页面提供同名的 handler，并把消息以 JSON 字符串转发给平台提供的对象：
 *      window.CYLJSBridgeNative（Android、HarmonyOS、Flutter）或 window.ReactNativeWebView。
 */
(function () {
  // [EN] Android answers the calling frame on the object it posted to. [CN] Android 在发消息所用的对象上直接应答调用 frame。
  var native = window.CYLJSBridgeNative;
  if (native && typeof native.addEventListener === 'function' && !native.cylListening) {
    try { native.cylListening = true; } catch (e) {}
    native.addEventListener('message', function (event) {
      var message;
      try { message = JSON.parse(event.data); } catch (e) { return; }
      if (message && message.messageType) {
        if (window.CYLJSBridge) window.CYLJSBridge._handleMessageFromNative(event.data, true);
      } else if (message && message.ajaxType && window._CYLJSBridgeXHR) {
        window._CYLJSBridgeXHR.setProperties(event.data, true);
      }
    });
  }
  var handlers = (window.webkit = window.webkit || {}).messageHandlers = (window.webkit.messageHandlers || {});
  if (handlers.CYLJSBridgeMessage) return;
  handlers.CYLJSBridgeMessage = {
    postMessage: function (message) {
      var text = JSON.stringify(message);
      if (window.CYLJSBridgeNative && typeof window.CYLJSBridgeNative.postMessage === 'function') {
        window.CYLJSBridgeNative.postMessage(text);
      } else if (window.ReactNativeWebView && typeof window.ReactNativeWebView.postMessage === 'function') {
        window.ReactNativeWebView.postMessage(text);
      } else if (window.console) {
        console.log('CYLJSBridge: no native transport in this web view');
      }
    }
  };
})();

;
(function (global, factory) {
  typeof exports === 'object' && typeof module !== 'undefined' ? module.exports = factory() :
  typeof define === 'function' && define.amd ? define('lib/fetch.js', factory) :
  (global = typeof globalThis !== 'undefined' ? globalThis : global || self, global.CYLJSBridge = factory());
})(this, (function () { 'use strict';

  var support = {
    searchParams: 'URLSearchParams' in self,
    iterable: 'Symbol' in self && 'iterator' in Symbol,
    blob:
      'FileReader' in self &&
      'Blob' in self &&
      (function() {
        try {
          new Blob();
          return true
        } catch (e) {
          return false
        }
      })(),
    formData: 'FormData' in self,
    arrayBuffer: 'ArrayBuffer' in self
  };

  function isDataView(obj) {
    return obj && DataView.prototype.isPrototypeOf(obj)
  }

  if (support.arrayBuffer) {
    var viewClasses = [
      '[object Int8Array]',
      '[object Uint8Array]',
      '[object Uint8ClampedArray]',
      '[object Int16Array]',
      '[object Uint16Array]',
      '[object Int32Array]',
      '[object Uint32Array]',
      '[object Float32Array]',
      '[object Float64Array]'
    ];

    var isArrayBufferView =
      ArrayBuffer.isView ||
      function(obj) {
        return obj && viewClasses.indexOf(Object.prototype.toString.call(obj)) > -1
      };
  }

  function normalizeName(name) {
    if (typeof name !== 'string') {
      name = String(name);
    }
    if (/[^a-z0-9\-#$%&'*+.^_`|~!]/i.test(name) || name === '') {
      throw new TypeError('Invalid character in header field name')
    }
    return name.toLowerCase()
  }

  function normalizeValue(value) {
    if (typeof value !== 'string') {
      value = String(value);
    }
    return value
  }

  // Build a destructive iterator for the value list
  function iteratorFor(items) {
    var iterator = {
      next: function() {
        var value = items.shift();
        return {done: value === undefined, value: value}
      }
    };

    if (support.iterable) {
      iterator[Symbol.iterator] = function() {
        return iterator
      };
    }

    return iterator
  }

  function Headers(headers) {
    this.map = {};

    if (headers instanceof Headers) {
      headers.forEach(function(value, name) {
        this.append(name, value);
      }, this);
    } else if (Array.isArray(headers)) {
      headers.forEach(function(header) {
        this.append(header[0], header[1]);
      }, this);
    } else if (headers) {
      Object.getOwnPropertyNames(headers).forEach(function(name) {
        this.append(name, headers[name]);
      }, this);
    }
  }

  Headers.prototype.append = function(name, value) {
    name = normalizeName(name);
    value = normalizeValue(value);
    var oldValue = this.map[name];
    this.map[name] = oldValue ? oldValue + ', ' + value : value;
  };

  Headers.prototype['delete'] = function(name) {
    delete this.map[normalizeName(name)];
  };

  Headers.prototype.get = function(name) {
    name = normalizeName(name);
    return this.has(name) ? this.map[name] : null
  };

  Headers.prototype.has = function(name) {
    return this.map.hasOwnProperty(normalizeName(name))
  };

  Headers.prototype.set = function(name, value) {
    this.map[normalizeName(name)] = normalizeValue(value);
  };

  Headers.prototype.forEach = function(callback, thisArg) {
    for (var name in this.map) {
      if (this.map.hasOwnProperty(name)) {
        callback.call(thisArg, this.map[name], name, this);
      }
    }
  };

  Headers.prototype.keys = function() {
    var items = [];
    this.forEach(function(value, name) {
      items.push(name);
    });
    return iteratorFor(items)
  };

  Headers.prototype.values = function() {
    var items = [];
    this.forEach(function(value) {
      items.push(value);
    });
    return iteratorFor(items)
  };

  Headers.prototype.entries = function() {
    var items = [];
    this.forEach(function(value, name) {
      items.push([name, value]);
    });
    return iteratorFor(items)
  };

  if (support.iterable) {
    Headers.prototype[Symbol.iterator] = Headers.prototype.entries;
  }

  function consumed(body) {
    if (body.bodyUsed) {
      return Promise.reject(new TypeError('Already read'))
    }
    body.bodyUsed = true;
  }

  function fileReaderReady(reader) {
    return new Promise(function(resolve, reject) {
      reader.onload = function() {
        resolve(reader.result);
      };
      reader.onerror = function() {
        reject(reader.error);
      };
    })
  }

  function readBlobAsArrayBuffer(blob) {
    var reader = new FileReader();
    var promise = fileReaderReady(reader);
    reader.readAsArrayBuffer(blob);
    return promise
  }

  function readBlobAsText(blob) {
    var reader = new FileReader();
    var promise = fileReaderReady(reader);
    reader.readAsText(blob);
    return promise
  }

  function readArrayBufferAsText(buf) {
    var view = new Uint8Array(buf);
    var chars = new Array(view.length);

    for (var i = 0; i < view.length; i++) {
      chars[i] = String.fromCharCode(view[i]);
    }
    return chars.join('')
  }

  function bufferClone(buf) {
    if (buf.slice) {
      return buf.slice(0)
    } else {
      var view = new Uint8Array(buf.byteLength);
      view.set(new Uint8Array(buf));
      return view.buffer
    }
  }

  function Body() {
    this.bodyUsed = false;

    this._initBody = function(body) {
      /*
        fetch-mock wraps the Response object in an ES6 Proxy to
        provide useful test harness features such as flush. However, on
        ES5 browsers without fetch or Proxy support pollyfills must be used;
        the proxy-pollyfill is unable to proxy an attribute unless it exists
        on the object before the Proxy is created. This change ensures
        Response.bodyUsed exists on the instance, while maintaining the
        semantic of setting Request.bodyUsed in the constructor before
        _initBody is called.
      */
      this.bodyUsed = this.bodyUsed;
      this._bodyInit = body;
      if (!body) {
        this._bodyText = '';
      } else if (typeof body === 'string') {
        this._bodyText = body;
      } else if (support.blob && Blob.prototype.isPrototypeOf(body)) {
        this._bodyBlob = body;
      } else if (support.formData && FormData.prototype.isPrototypeOf(body)) {
        this._bodyFormData = body;
      } else if (support.searchParams && URLSearchParams.prototype.isPrototypeOf(body)) {
        this._bodyText = body.toString();
      } else if (support.arrayBuffer && support.blob && isDataView(body)) {
        this._bodyArrayBuffer = bufferClone(body.buffer);
        // IE 10-11 can't handle a DataView body.
        this._bodyInit = new Blob([this._bodyArrayBuffer]);
      } else if (support.arrayBuffer && (ArrayBuffer.prototype.isPrototypeOf(body) || isArrayBufferView(body))) {
        this._bodyArrayBuffer = bufferClone(body);
      } else {
        this._bodyText = body = Object.prototype.toString.call(body);
      }

      if (!this.headers.get('content-type')) {
        if (typeof body === 'string') {
          this.headers.set('content-type', 'text/plain;charset=UTF-8');
        } else if (this._bodyBlob && this._bodyBlob.type) {
          this.headers.set('content-type', this._bodyBlob.type);
        } else if (support.searchParams && URLSearchParams.prototype.isPrototypeOf(body)) {
          this.headers.set('content-type', 'application/x-www-form-urlencoded;charset=UTF-8');
        }
      }
    };

    if (support.blob) {
      this.blob = function() {
        var rejected = consumed(this);
        if (rejected) {
          return rejected
        }

        if (this._bodyBlob) {
          return Promise.resolve(this._bodyBlob)
        } else if (this._bodyArrayBuffer) {
          return Promise.resolve(new Blob([this._bodyArrayBuffer]))
        } else if (this._bodyFormData) {
          throw new Error('could not read FormData body as blob')
        } else {
          return Promise.resolve(new Blob([this._bodyText]))
        }
      };

      this.arrayBuffer = function() {
        if (this._bodyArrayBuffer) {
          return consumed(this) || Promise.resolve(this._bodyArrayBuffer)
        } else {
          return this.blob().then(readBlobAsArrayBuffer)
        }
      };
    }

    this.text = function() {
      var rejected = consumed(this);
      if (rejected) {
        return rejected
      }

      if (this._bodyBlob) {
        return readBlobAsText(this._bodyBlob)
      } else if (this._bodyArrayBuffer) {
        return Promise.resolve(readArrayBufferAsText(this._bodyArrayBuffer))
      } else if (this._bodyFormData) {
        throw new Error('could not read FormData body as text')
      } else {
        return Promise.resolve(this._bodyText)
      }
    };

    if (support.formData) {
      this.formData = function() {
        return this.text().then(decode)
      };
    }

    this.json = function() {
      return this.text().then(JSON.parse)
    };

    return this
  }

  // HTTP methods whose capitalization should be normalized
  var methods = ['DELETE', 'GET', 'HEAD', 'OPTIONS', 'POST', 'PUT'];

  function normalizeMethod(method) {
    var upcased = method.toUpperCase();
    return methods.indexOf(upcased) > -1 ? upcased : method
  }

  // The `referrer` of the options, as a browser takes it: '' sends none; an address of the page's own origin is the claim;
  // another origin or "about:client" means the page's own address (kept as "about:client"); an address that cannot be parsed is a TypeError.
  // 按浏览器的方式处理选项中的 `referrer`：'' 表示不发送；页面自身源的地址作为声明值；其他源或 "about:client" 表示页面自身的地址
  // （保留为 "about:client"）；无法解析的地址抛 TypeError。
  function parseReferrer(value) {
    value = String(value);
    if (value === '' || value === 'about:client') {
      return value
    }
    var parsed;
    try {
      parsed = new URL(value, (self.document && self.document.baseURI) || self.location.href);
    } catch (e) {
      throw new TypeError("Referrer '" + value + "' is not a valid URL", { cause: e })
    }
    if (pageOrigin === 'null' || parsed.origin !== pageOrigin) {
      return 'about:client'
    }
    parsed.username = '';
    parsed.password = '';
    return parsed.href
  }

  // The origin of the page, read once at load: a page variable named `origin` must not change it. In an about:srcdoc document
  // `self.origin` is the parent's origin.
  // 页面的源，加载时读取一次：页面中名为 `origin` 的变量不应改变它。about:srcdoc 文档中 `self.origin` 为父页面的源。
  var pageOrigin = (function() {
    try {
      return self.origin || new URL(self.location.href).origin
      // [EN] This file is not transpiled and runs on ES5 engines, which need the binding. [CN] 本文件不经转译并运行于 ES5 引擎，必须保留绑定。
      // eslint-disable-next-line @typescript-eslint/no-unused-vars
    } catch (e) {
      return 'null'
    }
  })();

  // A copy with options of its own starts again from the page's referrer and an empty policy, as in a browser.
  // 带有自身选项的副本重新从页面的 referrer 与空策略开始，与浏览器一致。
  // Only the members of RequestInit count, and only with a value: {signal: undefined} is no option.
  // 只有 RequestInit 的成员且带值时才算：{signal: undefined} 不是选项。
  var REQUEST_INIT_MEMBERS = ['body', 'cache', 'credentials', 'duplex', 'headers', 'integrity', 'keepalive', 'method', 'mode',
    'priority', 'redirect', 'referrer', 'referrerPolicy', 'signal', 'window'];

  function hasMembers(options) {
    for (var i = 0; i < REQUEST_INIT_MEMBERS.length; i++) {
      if (options[REQUEST_INIT_MEMBERS[i]] !== undefined) {
        return true
      }
    }
    return false
  }

  function Request(input, options) {
    options = options || {};
    var body = options.body;

    if (input instanceof Request) {
      if (input.bodyUsed) {
        throw new TypeError('Already read')
      }
      this.url = input.url;
      this.credentials = input.credentials;
      if (!options.headers) {
        this.headers = new Headers(input.headers);
      }
      this.method = input.method;
      this.mode = input.mode;
      this.signal = input.signal;
      this.keepalive = input.keepalive;
      this.referrer = hasMembers(options) ? 'about:client' : input.referrer;
      this.referrerPolicy = hasMembers(options) ? '' : input.referrerPolicy;
      if (!body && input._bodyInit != null) {
        body = input._bodyInit;
        input.bodyUsed = true;
      }
    } else {
      this.url = String(input);
    }

    this.credentials = options.credentials || this.credentials || 'same-origin';
    if (options.headers || !this.headers) {
      this.headers = new Headers(options.headers);
    }
    this.method = normalizeMethod(options.method || this.method || 'GET');
    this.mode = options.mode || this.mode || null;
    this.signal = options.signal || this.signal;
    this.keepalive = options.keepalive !== undefined ? !!options.keepalive : !!this.keepalive;
    if (options.referrer !== undefined) {
      this.referrer = parseReferrer(options.referrer);
    } else if (this.referrer === undefined) {
      this.referrer = 'about:client';
    }
    this.referrerPolicy = options.referrerPolicy !== undefined ? options.referrerPolicy : this.referrerPolicy || '';

    if ((this.method === 'GET' || this.method === 'HEAD') && body) {
      throw new TypeError('Body not allowed for GET or HEAD requests')
    }
    this._initBody(body);
  }

  Request.prototype.clone = function() {
    var copy = new Request(this, {body: this._bodyInit});
    copy.referrer = this.referrer;
    copy.referrerPolicy = this.referrerPolicy;
    return copy
  };

  function decode(body) {
    var form = new FormData();
    body
      .trim()
      .split('&')
      .forEach(function(bytes) {
        if (bytes) {
          var split = bytes.split('=');
          var name = split.shift().replace(/\+/g, ' ');
          var value = split.join('=').replace(/\+/g, ' ');
          form.append(decodeURIComponent(name), decodeURIComponent(value));
        }
      });
    return form
  }

  function parseHeaders(rawHeaders) {
    var headers = new Headers();
    // Replace instances of \r\n and \n followed by at least one space or horizontal tab with a space
    // https://tools.ietf.org/html/rfc7230#section-3.2
    var preProcessedHeaders = rawHeaders.replace(/\r?\n[\t ]+/g, ' ');
    preProcessedHeaders.split(/\r?\n/).forEach(function(line) {
      var parts = line.split(':');
      var key = parts.shift().trim();
      if (key) {
        var value = parts.join(':').trim();
        headers.append(key, value);
      }
    });
    return headers
  }

  Body.call(Request.prototype);

  function Response(bodyInit, options) {
    if (!options) {
      options = {};
    }

    this.type = 'default';
    this.status = options.status === undefined ? 200 : options.status;
    this.ok = this.status >= 200 && this.status < 300;
    this.statusText = 'statusText' in options ? options.statusText : '';
    this.headers = new Headers(options.headers);
    this.url = options.url || '';
    this._initBody(bodyInit);
  }

  Body.call(Response.prototype);

  Response.prototype.clone = function() {
    return new Response(this._bodyInit, {
      status: this.status,
      statusText: this.statusText,
      headers: new Headers(this.headers),
      url: this.url
    })
  };

  Response.error = function() {
    var response = new Response(null, {status: 0, statusText: ''});
    response.type = 'error';
    return response
  };

  var redirectStatuses = [301, 302, 303, 307, 308];

  Response.redirect = function(url, status) {
    if (redirectStatuses.indexOf(status) === -1) {
      throw new RangeError('Invalid status code')
    }

    return new Response(null, {status: status, headers: {location: url}})
  };

  var DOMException = self.DOMException;
  try {
    new DOMException();
  } catch (err) {
    DOMException = function(message, name) {
      this.message = message;
      this.name = name;
      var error = Error(message);
      this.stack = error.stack;
    };
    DOMException.prototype = Object.create(Error.prototype);
    DOMException.prototype.constructor = DOMException;
  }

  function fetch(input, init) {
    return new Promise(function(resolve, reject) {
      var request = new Request(input, init);

      if (request.signal && request.signal.aborted) {
        return reject(new DOMException('Aborted', 'AbortError'))
      }

      var xhr = new XMLHttpRequest();

      function abortXhr() {
        xhr.abort();
      }

      xhr.onload = function() {
        var options = {
          status: xhr.status,
          statusText: xhr.statusText,
          headers: parseHeaders(xhr.getAllResponseHeaders() || '')
        };
        options.url = 'responseURL' in xhr ? xhr.responseURL : options.headers.get('X-Request-URL');
        var body = 'response' in xhr ? xhr.response : xhr.responseText;
        setTimeout(function() {
          resolve(new Response(body, options));
        }, 0);
      };

      xhr.onerror = function() {
        setTimeout(function() {
          reject(new TypeError('Network request failed'));
        }, 0);
      };

      xhr.ontimeout = function() {
        setTimeout(function() {
          reject(new TypeError('Network request failed'));
        }, 0);
      };

      xhr.onabort = function() {
        setTimeout(function() {
          reject(new DOMException('Aborted', 'AbortError'));
        }, 0);
      };

      function fixUrl(url) {
        try {
          // In an about: document (srcdoc) the address of the page is not one a request can go to: the empty text
          // stays, and resolves against the base address.
          // A <base href> decides the same way.
          var based = self.document && self.document.querySelector && self.document.querySelector('base[href]');
          return url === '' && !based && self.location.protocol !== 'about:' && self.location.href ? self.location.href : url
        } catch (e) {
          return url
        }
      }

      xhr.open(request.method, fixUrl(request.url), true);

      var referrerPolicy = request.referrer === '' ? 'no-referrer' : request.referrerPolicy;
      if (referrerPolicy) {
        xhr.cylReferrerPolicy = referrerPolicy;
      }
      if (request.referrer && request.referrer !== 'about:client') {
        xhr.cylReferrer = request.referrer;
      }

      if (request.keepalive) {
        // The request outlives the page: native code does not cancel it. A page that is being left runs no more timers, so
        // the hook hands it over inside `send` when the body is text, URLSearchParams, ArrayBuffer or FormData without
        // files. A Blob or File is read first, and is lost when the page is left before that.
        // 页面离开后请求继续执行：原生不取消它。正在离开的页面不再执行定时器，因此 body 为文本、URLSearchParams、ArrayBuffer 或不含文件的
        // FormData 时，hook 在 `send` 内交出请求。Blob 或 File 需先读取，读取完成前离开页面则请求丢失。
        xhr.cylKeepalive = true;
        xhr.sendNow = true;
      }

      if (request.credentials === 'include') {
        xhr.withCredentials = true;
      } else if (request.credentials === 'omit') {
        xhr.withCredentials = false;
      }

      if ('responseType' in xhr) {
        if (support.blob) {
          xhr.responseType = 'blob';
        } else if (
          support.arrayBuffer &&
          request.headers.get('Content-Type').indexOf('application/octet-stream') !== -1
        ) {
          xhr.responseType = 'arraybuffer';
        }
      }

      request.headers.forEach(function(value, name) {
        xhr.setRequestHeader(name, value);
      });

      if (request.signal) {
        request.signal.addEventListener('abort', abortXhr);

        xhr.onreadystatechange = function() {
          // DONE (success or failure)
          if (xhr.readyState === 4) {
            request.signal.removeEventListener('abort', abortXhr);
          }
        };
      }

      xhr.send(typeof request._bodyInit === 'undefined' ? null : request._bodyInit);
    })
  }

  fetch.polyfill = true;

  // 先备份
  var originHeaders = self.Headers;
  var originRequest = self.Request;
  var originResponse = self.Response;
  var originFetch = self.fetch;

  if (!self.fetch) {
    self.fetch = fetch;
    self.Headers = Headers;
    self.Request = Request;
    self.Response = Response;
  }

  function enableFetchHook(enable) {
    if (originFetch) { // 如果当前系统支持 fetch，才需要 hook
      if (enable) {
        // 开启 fetch hook
        self.fetch = fetch;
        self.Headers = Headers;
        self.Request = Request;
        self.Response = Response;
      } else {
        // 关闭 fetch hook
        self.fetch = originFetch;
        self.Headers = originHeaders;
        self.Request = originRequest;
        self.Response = originResponse;
      }
    }
  }

  /******************************************************************************
  Copyright (c) Microsoft Corporation.

  Permission to use, copy, modify, and/or distribute this software for any
  purpose with or without fee is hereby granted.

  THE SOFTWARE IS PROVIDED "AS IS" AND THE AUTHOR DISCLAIMS ALL WARRANTIES WITH
  REGARD TO THIS SOFTWARE INCLUDING ALL IMPLIED WARRANTIES OF MERCHANTABILITY
  AND FITNESS. IN NO EVENT SHALL THE AUTHOR BE LIABLE FOR ANY SPECIAL, DIRECT,
  INDIRECT, OR CONSEQUENTIAL DAMAGES OR ANY DAMAGES WHATSOEVER RESULTING FROM
  LOSS OF USE, DATA OR PROFITS, WHETHER IN AN ACTION OF CONTRACT, NEGLIGENCE OR
  OTHER TORTIOUS ACTION, ARISING OUT OF OR IN CONNECTION WITH THE USE OR
  PERFORMANCE OF THIS SOFTWARE.
  ***************************************************************************** */

  function __values(o) {
      var s = typeof Symbol === "function" && Symbol.iterator, m = s && o[s], i = 0;
      if (m) return m.call(o);
      if (o && typeof o.length === "number") return {
          next: function () {
              if (o && i >= o.length) o = void 0;
              return { value: o && o[i++], done: !o };
          }
      };
      throw new TypeError(s ? "Object is not iterable." : "Symbol.iterator is not defined.");
  }

  typeof SuppressedError === "function" ? SuppressedError : function (error, suppressed, message) {
      var e = new Error(message);
      return e.name = "SuppressedError", e.error = error, e.suppressed = suppressed, e;
  };

  var _CYLJSBridgeFormData = /** @class */ (function () {
      function _CYLJSBridgeFormData() {
      }
      /**
       * Hook FormData，由于低版本的 FormData 没有支持 entries() 等遍历 api，所以只是在 ajax send 里遍历，是无法获取到具体的值的，
       * 所以针对低版本的 iOS 系统做 Hook FormData 处理。
       */
      _CYLJSBridgeFormData.setupHook = function () {
          var originAppend = window.FormData.prototype['append'];
          var originEntries = window.FormData.prototype['entries'];
          if (!originEntries) {
              window.FormData.prototype['append'] = function () {
                  if (!this._entries) {
                      this._entries = [];
                  }
                  this._entries.push(arguments);
                  return originAppend.apply(this, arguments);
              };
          }
      };
      /**
       * 遍历表单记录
       */
      _CYLJSBridgeFormData.traversalEntries = function (formData, traversal) {
          var e_1, _a;
          if (formData._entries) { // 低版本的 iOS 系统，并不支持 entries() 方法，所以这里做兼容处理
              for (var i = 0; i < formData._entries.length; i++) {
                  var pair = formData._entries[i];
                  var key = pair[0];
                  var value = pair[1];
                  var fileName = pair.length > 2 ? pair[2] : null;
                  if (traversal) {
                      traversal(key, value, fileName);
                  }
              }
          }
          else {
              try {
                  // JS 里 FormData 表单实际上也是一个键值对
                  for (var _b = __values(formData.entries()), _c = _b.next(); !_c.done; _c = _b.next()) {
                      var pair = _c.value;
                      var key = pair[0];
                      var value = pair[1];
                      if (traversal) {
                          traversal(key, value, null);
                      }
                  }
              }
              catch (e_1_1) { e_1 = { error: e_1_1 }; }
              finally {
                  try {
                      if (_c && !_c.done && (_a = _b.return)) _a.call(_b);
                  }
                  finally { if (e_1) throw e_1.error; }
              }
          }
      };
      return _CYLJSBridgeFormData;
  }());

  /// <reference path="../../types/index.d.ts" />
  /**
   * CYLJSBridge 工具
   */
  var CYLJSBridgeUtil = /** @class */ (function () {
      function CYLJSBridgeUtil() {
      }
      /**
       * FIX: issue #82
       * [EN] A typed array or DataView body (reCAPTCHA sends a Uint8Array) is binary too: copy the bytes it shows.
       * [CN] 类型化数组或 DataView 的 body（reCAPTCHA 发送 Uint8Array）同样是二进制：复制它所表示的字节。
       */
      CYLJSBridgeUtil.convertArrayBufferViewToArrayBuffer = function (view) {
          return view.buffer.slice(view.byteOffset, view.byteOffset + view.byteLength);
      };
      /**
       * 把 arraybuffer 转成 base64
       * @param arraybuffer
       */
      CYLJSBridgeUtil.convertArrayBufferToBase64 = function (arraybuffer) {
          var uint8Array = new Uint8Array(arraybuffer);
          var charCode = "";
          var length = uint8Array.byteLength;
          for (var i = 0; i < length; i++) {
              charCode += String.fromCharCode(uint8Array[i]);
          }
          // 字符串转成base64
          return window.btoa(charCode);
      };
      /**
       * 转换 form 表单到 json 对象
       * @param formData
       * @param callback
       */
      CYLJSBridgeUtil.convertFormDataToJson = function (formData, callback, onError) {
          var allPromise = [];
          _CYLJSBridgeFormData.traversalEntries(formData, function (key, value, fileName) {
              allPromise.push(CYLJSBridgeUtil.convertSingleFormDataRecordToArray(key, value, fileName));
          });
          Promise.all(allPromise).then(function (formDatas) {
              var formDataJson = {};
              var formDataFileKeys = [];
              for (var i = 0; i < formDatas.length; i++) {
                  var singleKeyValue = formDatas[i];
                  // 只要不是字符串，那就是一个类文件对象，需要加入到 formDataFileKeys 里，方便 native 做编码转换
                  if (singleKeyValue.length > 1 && !(typeof singleKeyValue[1] == "string")) {
                      formDataFileKeys.push(singleKeyValue[0]);
                  }
              }
              formDataJson['fileKeys'] = formDataFileKeys;
              formDataJson['formData'] = formDatas;
              callback(formDataJson);
          }).catch(function (error) {
              console.log(error);
              // [EN] The caller has already taken the submission over; let it fall back instead of sending nothing.
              // [CN] 调用方已经接管了本次提交；让它回退到原始发送，而不是什么都不发。
              if (onError) {
                  onError(error);
              }
          });
      };
      /**
       * 转换表单单条记录到一个数组对象
       * @param key
       * @param value
       * @param fileName
       */
      CYLJSBridgeUtil.convertSingleFormDataRecordToArray = function (key, value, fileName) {
          return new Promise(function (resolve, reject) {
              var singleKeyValue = [];
              singleKeyValue.push(key);
              if (value instanceof File || value instanceof Blob) { // 针对文件特殊处理
                  var reader = new FileReader();
                  reader.readAsDataURL(value);
                  reader.onload = function (ev) {
                      var base64 = ev.target.result;
                      var formDataFile = {
                          name: fileName ? fileName : (value instanceof File ? value.name : ''),
                          lastModified: value instanceof File ? value.lastModified : 0,
                          size: value.size,
                          type: value.type,
                          data: base64
                      };
                      singleKeyValue.push(formDataFile);
                      resolve(singleKeyValue);
                      return null;
                  };
                  reader.onerror = function (ev) {
                      reject(Error("formdata 表单读取文件数据失败"));
                      return null;
                  };
              }
              else {
                  singleKeyValue.push(value);
                  resolve(singleKeyValue);
              }
          });
      };
      /**
       * 读取单个文件数据，并转成 base64，最后返回 json 对象
       * @param file
       */
      CYLJSBridgeUtil.convertFileToJson = function (file) {
          return new Promise(function (resolve, reject) {
              var reader = new FileReader();
              reader.readAsDataURL(file);
              reader.onload = function (ev) {
                  var base64 = ev.target.result;
                  var formDataFile = {
                      name: file instanceof File ? file.name : '',
                      lastModified: file instanceof File ? file.lastModified : 0,
                      size: file.size,
                      type: file.type,
                      data: base64
                  };
                  resolve(formDataFile);
                  return null;
              };
              reader.onerror = function (ev) {
                  reject(Error("formdata 表单读取文件数据失败"));
                  return null;
              };
          });
      };
      return CYLJSBridgeUtil;
  }());
  /**
   * 处理 iframe 相关
   */
  var CYLJSBridgeIframe = /** @class */ (function () {
      function CYLJSBridgeIframe() {
      }
      /**
       * [EN] Whether this frame applies a native answer whose id it knows. The top page takes only answers of its own origin
       *      (`frameOrigin`): a frame can use the same id. Without a usable origin of its own it takes them.
       * [CN] 本 frame 是否处理其认识 id 的原生应答。顶层页面只处理自身源（`frameOrigin`）的应答：frame 可能使用相同的 id。
       *      自身没有可用的源时照常处理。
       *      [EN] A custom scheme page may report its origin without a host (`myapp://`): it takes that scheme's answers.
       *      [CN] 自定义 scheme 页面给出的源可能不含主机（`myapp://`）：处理同一 scheme 的应答。
       */
      CYLJSBridgeIframe.isForThisFrame = function (message) {
          var frameOrigin = message ? message.frameOrigin : null;
          if (window !== window.top || typeof frameOrigin != "string") {
              return true;
          }
          var own = window.location.origin;
          // [EN] "about:" is a frame without an address of its own. [CN] "about:" 表示没有自身地址的 frame。
          if (frameOrigin === 'about:') {
              return !own || own === 'null';
          }
          if (!own || own === 'null' || own.indexOf('file:') === 0) {
              return true;
          }
          own = own.toLowerCase();
          frameOrigin = frameOrigin.toLowerCase();
          var customScheme = /^[a-z][a-z0-9+.-]*:\/\/$/.test(own) && !/^https?:/.test(own);
          return customScheme ? frameOrigin.indexOf(own) === 0 : own === frameOrigin;
      };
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
      CYLJSBridgeIframe.dispatchMessage = function (messageString, toAll) {
          if (window !== window.top) {
              return;
          }
          var targetOrigin = '*';
          if (!toAll) {
              var message = null;
              try {
                  message = typeof messageString == "string" ? JSON.parse(messageString) : messageString;
              }
              catch (e) {
                  return;
              }
              var frameOrigin = message ? message.frameOrigin : null;
              targetOrigin = typeof frameOrigin == "string" && frameOrigin !== 'about:' ? frameOrigin : window.location.origin;
              if (!targetOrigin || targetOrigin === 'null' || targetOrigin.indexOf('file:') === 0) {
                  return;
              }
          }
          // [EN] `parent[i]` on the window itself: a page global named `frames` or `length` replaces the browser's.
          // [CN] 直接读窗口的 `parent[i]`：页面名为 `frames` 或 `length` 的全局变量会覆盖浏览器的值。
          var post = function (parent) {
              for (var i = 0;; i++) {
                  var frame = void 0;
                  try {
                      // [EN] `parent[i]` also finds a frame or element whose name or id is the number. [CN] `parent[i]` 也会找到以该数字为 name 或 id 的 frame 或元素。
                      if (!Object.prototype.hasOwnProperty.call(parent, i)) {
                          return;
                      }
                      frame = parent[i];
                  }
                  catch (e) {
                      return;
                  }
                  if (!frame) {
                      return;
                  }
                  try {
                      frame.postMessage(messageString, targetOrigin);
                  }
                  catch (e) {
                      console.log('CYLJSBridge: a message could not be passed to a frame', e);
                  }
                  try {
                      post(frame);
                  }
                  catch (e) {
                      console.log('CYLJSBridge: the frames of a frame could not be read', e);
                  }
              }
          };
          post(window);
      };
      /**
       * 添加消息监听处理
       * [EN] A frame takes a message only from the top page; the top page takes none (native code calls it directly).
       * [CN] frame 只接受顶层页面的消息；顶层页面不接受任何消息（原生直接调用它）。
       */
      CYLJSBridgeIframe.addMessageListener = function () {
          // iframe 内处理来自父 window 的消息
          window.addEventListener('message', function (e) {
              if (window === window.top || e.source !== window.top) {
                  return;
              }
              var data = e.data;
              if (typeof data == "string") {
                  var str = data;
                  if (str.indexOf("messageType") != -1) {
                      window.CYLJSBridge._handleMessageFromNative(str);
                  }
              }
          });
      };
      /**
       * 添加 ajax 消息监听处理
       */
      CYLJSBridgeIframe.addAjaxMessageListener = function () {
          // iframe 内处理来自父 window ajax 回调消息
          window.addEventListener('message', function (e) {
              if (window === window.top || e.source !== window.top) {
                  return;
              }
              var data = e.data;
              if (typeof data == "string") {
                  var str = data;
                  if (str.indexOf("ajaxType") != -1) {
                      window._CYLJSBridgeXHR.setProperties(str);
                  }
              }
          });
      };
      return CYLJSBridgeIframe;
  }());

  /// <reference path="../../types/index.d.ts" />
  /**
   * 建立与 native 的数据通信
   */
  var CYLJSBridge = /** @class */ (function () {
      function CYLJSBridge() {
          // [CN] 每个 frame 从随机值开始，避免主页面与 iframe 的 callbackId 相同而互相消费回调（issue #79）。
          // [EN] Start each frame at a random value so the main page and its iframes never share a callbackId and
          // [EN] consume each other's callbacks (issue #79).
          this.uniqueId = Math.floor(Math.random() * 1000000) + 1;
          // [EN] A random prefix per frame plus the counter makes the id unique, not only unlikely to collide.
          // [CN] 每个 frame 的随机前缀加上计数器，使 id 唯一，而不仅仅是不太可能冲突。
          this.framePrefix = Math.random().toString(36).slice(2, 10);
          this.callbackCache = {};
          this.eventCallbackCache = {};
      }
      /**
       * 调用 Natvie 方法
       * @param module 模块
       * @param method 方法
       * @param data 数据
       * @param callback 调用回调
       */
      CYLJSBridge.prototype.callNative = function (module, method, data, callback) {
          var message = {
              module: module || 'default',
              method: method,
              data: data,
              callbackId: null
          };
          if (callback) {
              // 拼装 callbackId
              var callbackId = 'cb_' + message.module + '_' + method + '_' + this.framePrefix + '_' + (this.uniqueId++) + '_' + new Date().getTime();
              // 缓存 callback，用于在 Native 处理完消息后，通知 H5
              this.callbackCache[callbackId] = callback;
              // 追加 callbackId 属性
              message.callbackId = callbackId;
          }
          // 发送消息给 Native
          window.webkit.messageHandlers.CYLJSBridgeMessage.postMessage(message);
      };
      /**
       * 用于处理来自 Native 的消息
       * @param callbackMessage 回调消息
       */
      CYLJSBridge.prototype._handleMessageFromNative = function (messageString, direct) {
          var callbackMessage = JSON.parse(messageString);
          // [EN] An answer to a call of this frame stays here. [CN] 本 frame 自己调用的应答不再转发。
          var own = false;
          if (callbackMessage.messageType === "callback" /* CYL.MessageType.Callback */) { // 回调消息
              var callback = this.callbackCache[callbackMessage.callbackId];
              if (callback && CYLJSBridgeIframe.isForThisFrame(callbackMessage)) { // 执行 callback 回调，并删除缓存的 callback
                  own = true;
                  callback(callbackMessage.data);
                  this.callbackCache[callbackMessage.callbackId] = null;
                  delete this.callbackCache[callbackMessage.callbackId];
              }
          }
          else if (callbackMessage.messageType === "event" /* CYL.MessageType.Event */) { // 事件消息
              // 支持批量事件调用
              var obsevers = this.eventCallbackCache[callbackMessage.eventName];
              if (obsevers) {
                  for (var i = 0; i < obsevers.length; i++) {
                      var eventCallback = obsevers[i];
                      if (eventCallback) {
                          eventCallback(callbackMessage.data);
                      }
                  }
              }
          }
          // 处理有 iframe 的情况
          // [EN] What arrived on the native object is already in its frame. [CN] 经原生对象到达的消息已经在它的 frame 中。
          if (!own && !direct) {
              CYLJSBridgeIframe.dispatchMessage(messageString, callbackMessage.messageType === "event" /* CYL.MessageType.Event */);
          }
      };
      /**
       * 异步调用方法
       * @param module 模块
       * @param method 方法
       * @param data 数据
       * @param callback 调用回调
       */
      CYLJSBridge.prototype.call = function (module, method, data, callback) {
          this.callNative(module, method, data, callback);
      };
      /**
       * 同步调用方法
       * @param module 模块
       * @param method 方法
       * @param data 数据
       */
      CYLJSBridge.prototype.syncCall = function (module, method, data) {
          function call() {
              var message = {
                  module: module || 'default',
                  method: method,
                  data: data,
              };
              var messageString = JSON.stringify(message);
              var response = window.prompt("CYLJSBridge", messageString);
              return response ? JSON.parse(response) : null;
          }
          try {
              return call();
          }
          catch (e) {
              // https://developer.mozilla.org/en-US/docs/Web/API/WindowEventHandlers/onbeforeunload
              console.log('window.prompt will happen error when beforeunload event triggered', e);
              return null;
          }
      };
      /**
       * 监听事件
       * @param eventName 事件名字
       * @param callback 事件回调
       */
      CYLJSBridge.prototype.on = function (eventName, callback) {
          // 使用数组，支持多个观察者
          var obsevers = this.eventCallbackCache[eventName];
          if (obsevers) {
              obsevers.push(callback);
          }
          else {
              obsevers = [callback];
              this.eventCallbackCache[eventName] = obsevers;
          }
      };
      /**
       * 取消监听事件
       * @param eventName 事件名字
       */
      CYLJSBridge.prototype.off = function (eventName) {
          var obsevers = this.eventCallbackCache[eventName];
          if (obsevers && obsevers.length > 0) {
              obsevers.splice(0, obsevers.length);
          }
      };
      return CYLJSBridge;
  }());

  /// <reference path="../../types/index.d.ts" />
  /**
   * hook document.cookie
   */
  var _CYLJSBridgeCOOKIE = /** @class */ (function () {
      function _CYLJSBridgeCOOKIE() {
      }
      _CYLJSBridgeCOOKIE.ready = function () {
          window.CYLJSBridge.call(_CYLJSBridgeCOOKIE.moduleName, 'bridgeReady', {});
      };
      // 静态属性和方法
      _CYLJSBridgeCOOKIE.moduleName = 'cookie';
      /**
       * 通过重新定义 cookie 属性来进行 cookie hook
       */
      _CYLJSBridgeCOOKIE.setupHook = function () {
          try {
              var cookieDesc = Object.getOwnPropertyDescriptor(Document.prototype, 'cookie') ||
                  Object.getOwnPropertyDescriptor(HTMLDocument.prototype, 'cookie');
              if (cookieDesc && cookieDesc.configurable) {
                  Object.defineProperty(document, 'cookie', {
                      configurable: true,
                      enumerable: true,
                      get: function () {
                          // console.log('getCookie');
                          // 当同时开启了 ajax hook 和 cookie get hook，才需要把 document.cookie 的读取通过同步 JSBridge 调用从 NSHTTPCookieStorage 中读取 cookie。
                          // 因为当非 ajax hook 情况下，说明是纯 WKWebView 的场景，那么 ajax 响应头里 Set-Cookie 只会存储在 WKCookie 里，所以此时是只能直接从 WKCookie 里读取 cookie 的。
                          if (window.CYLJSBridgeConfig.ajaxHook && window.CYLJSBridgeConfig.cookieGetHook) {
                              var cookieJson = window.CYLJSBridge.syncCall(_CYLJSBridgeCOOKIE.moduleName, 'cookie', {
                                  "url": window.location.href
                              });
                              // [EN] No answer (a refused prompt, a page being unloaded): the browser's own value below.
                              // [CN] 没有应答（prompt 被拒绝、页面正在卸载）时，返回下面浏览器自身的值。
                              if (cookieJson && typeof cookieJson.cookie === 'string') {
                                  return cookieJson.cookie;
                              }
                          }
                          return cookieDesc.get.call(document);
                      },
                      set: function (val) {
                          // console.log('setCookie');
                          if (window.CYLJSBridgeConfig.cookieSetHook) { // 如果开启 cookie set hook，则需要把 cookie 同步给 Native
                              window.CYLJSBridge.call(_CYLJSBridgeCOOKIE.moduleName, 'setCookie', {
                                  "cookie": val
                              });
                          }
                          cookieDesc.set.call(document, val);
                      }
                  });
              }
          }
          catch (e) {
              console.log('this browser does not support reconfigure document.cookie property', e);
          }
      };
      return _CYLJSBridgeCOOKIE;
  }());

  /// <reference path="../../types/index.d.ts" />
  /**
   * AJAX 相关方法
   */
  var _CYLJSBridgeXHR = /** @class */ (function () {
      function _CYLJSBridgeXHR() {
      }
      // 静态属性和方法
      _CYLJSBridgeXHR.moduleName = 'ajax';
      _CYLJSBridgeXHR.globalId = Math.floor(Math.random() * 100000);
      _CYLJSBridgeXHR.callbackCache = [];
      /**
       * 生成 ajax 请求唯一id
       */
      _CYLJSBridgeXHR.generateXHRRequestId = function () {
          return (new Date).getTime() + "" + _CYLJSBridgeXHR.globalId++; // 时间戳 + 当前上下文唯一id，生成请求id
      };
      /**
       * 给表单生成新的 action
       */
      _CYLJSBridgeXHR.generateNewActionForForm = function (form, requestId) {
          var orignAction = _CYLJSBridgeXHR.formProperty(form, "action");
          // [EN] setAttribute, not `form.action =`: an <input name="action"> shadows the property (DOM clobbering).
          // [CN] 用 setAttribute 而不是 `form.action =`：<input name="action"> 会遮盖该属性（DOM clobbering）。
          form.setAttribute("action", _CYLJSBridgeXHR.generateNewUrlWithRequestId(orignAction, requestId));
      };
      /**
       * [EN] Reads `action`, `method` or `enctype` through the HTMLFormElement getter, so an <input name="action"> or
       * [EN] <input name="method"> in the form (DOM clobbering, common in older PHP forms) cannot replace the value.
       * [CN] 通过 HTMLFormElement 的 getter 读取 `action`、`method` 或 `enctype`，表单中的 <input name="action"> 或
       * [CN] <input name="method">（DOM clobbering，旧 PHP 表单常见）无法替换这些值。
       */
      _CYLJSBridgeXHR.formProperty = function (form, name) {
          var descriptor = Object.getOwnPropertyDescriptor(HTMLFormElement.prototype, name);
          var value = descriptor && descriptor.get ? descriptor.get.call(form) : form[name];
          return typeof value === "string" ? value : "";
      };
      /**
       * 利用 requestId 生成新的 url
       */
      _CYLJSBridgeXHR.generateNewUrlWithRequestId = function (url, requestId) {
          var orignAction = url;
          // 通过 a 标签来辅助拼接新的 action
          var aTag = document.createElement("a");
          aTag.href = orignAction;
          aTag.search ? aTag.search : "";
          aTag.hash ? aTag.hash : "";
          if (/CYLJSBridge-RequestId/.test(orignAction)) { // 防止重复追加 requestId
              aTag.search = aTag.search.replace(/CYLJSBridge-RequestId=(\d+)/, "CYLJSBridge-RequestId=" + requestId);
          }
          else if (aTag.search && aTag.search.length > 0) {
              var s = aTag.search;
              if (/CYLJSBridge-RequestId/.test(s)) { // 防止重复追加 requestId
                  aTag.search = s.replace(/CYLJSBridge-RequestId=(\d+)/, "CYLJSBridge-RequestId=" + requestId);
              }
              else {
                  aTag.search = s + "&CYLJSBridge-RequestId=" + requestId;
              }
          }
          else {
              aTag.search = "?CYLJSBridge-RequestId=" + requestId;
          }
          // FIX: issue #65
          // [CN] aTag.search 是编码后的值，原 url 含中文时 replace 找不到它，结果 url 里出现两份参数。直接使用 a 标签序列化后的地址。
          // [EN] aTag.search is percent-encoded, so with Chinese characters in the url the old replace() found nothing and
          // [EN] the query was appended twice. Use the anchor's serialized address instead.
          return aTag.href;
      };
      /**
       * 给 open url 生成带请求 id 的新 url
       */
      _CYLJSBridgeXHR.generateNewOpenUrlWithRequestId = function (url, requestId) {
          var getOpenUrlReuestId = function (requestId) {
              return "^^^^" + requestId + "^^^^";
          };
          var openUrlReuestReg = /\^\^\^\^(\d+)\^\^\^\^/;
          // 通过 a 标签来辅助拼接新的 action
          var aTag = document.createElement("a");
          aTag.href = url;
          aTag.hash ? aTag.hash : "";
          if (openUrlReuestReg.test(aTag.hash)) {
              aTag.hash = aTag.hash.replace(openUrlReuestReg, getOpenUrlReuestId(requestId));
          }
          else if (aTag.hash && aTag.hash.length > 0) {
              aTag.hash = aTag.hash + getOpenUrlReuestId(requestId);
          }
          else {
              aTag.hash = getOpenUrlReuestId(requestId);
          }
          // FIX: issue #65 (same encoding problem for the hash)
          return aTag.href;
      };
      /**
       * 是否是非正常的 http 请求。比如 url: blob:https:// 场景下，去发送 XMLHTTPRequest，会导致请求失败
       */
      _CYLJSBridgeXHR.isNonNormalHttpRequest = function (url, httpMethod) {
          var pattern = /^((http|https):\/\/)/;
          var isNonNormalRequest = !pattern.test(url) && httpMethod === "GET";
          return isNonNormalRequest;
      };
      /**
       * 发送 body 到 native 侧缓存起来
       * @param xhr
       * @param originMethod
       * @param originArguments
       * @param body
       */
      _CYLJSBridgeXHR.sendBodyToNativeForCache = function (targetType, target, originMethod, originArguments, request, requestAsync) {
          /*
              ajax 同步请求只支持纯文本数据，不支持 Blob 和 FormData 数据。
              如果要支持的话，必须使用 FileReaderSync 对象，但是该对象只在 workers 里可用，
              因为在主线程里进行同步 I/O 操作可能会阻塞用户界面。
              https://developer.mozilla.org/zh-CN/docs/Web/API/FileReaderSync
          */
          if (requestAsync === void 0) { requestAsync = true; }
          var requestId = target.requestId;
          var cacheCallback = {
              requestId: requestId,
              callback: function () {
                  // if (targetType === "AJAX") {// ajax
                  //   // 发送之前设置自定义请求头，好让 native 拦截并从缓存里获取 body
                  //   target.setRequestHeader("CYLJSBridge-RequestId", requestId);
                  // }
                  if (targetType === "FORM") { // 表单 submit
                      // 发送之前修改 action，让 action 带上 requestId
                      _CYLJSBridgeXHR.generateNewActionForForm(target, requestId);
                  }
                  // 调用原始 send 方法 
                  return originMethod.apply(target, originArguments);
              }
          };
          if (requestAsync) { // 异步请求
              // 缓存 callbcak
              _CYLJSBridgeXHR.callbackCache[requestId] = cacheCallback;
              // 发送 body 请求到 native
              window.CYLJSBridge.call(_CYLJSBridgeXHR.moduleName, 'cacheAJAXBody', request, function (message) {
                  // 处理 native 侧缓存完毕后的消息
                  var callbackFromNative = message;
                  var requestId = callbackFromNative.requestId;
                  // 通过请求 id，找到原始 send 方法并调用
                  if (_CYLJSBridgeXHR.callbackCache[requestId]) {
                      var callbackFromNative_1 = _CYLJSBridgeXHR.callbackCache[requestId];
                      if (callbackFromNative_1 && callbackFromNative_1.callback && typeof callbackFromNative_1.callback == "function") {
                          callbackFromNative_1.callback();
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
      };
      // [EN] The native `open` and `send`, kept by `setupHook`. [CN] 原生的 `open` 与 `send`，由 `setupHook` 保存。
      _CYLJSBridgeXHR.originOpen = null;
      _CYLJSBridgeXHR.originSend = null;
      // [EN] The two strings below are also in CYLJSBridgeAjaxURLProtocol.swift: change both sides together.
      // [CN] 下面两个字符串在 CYLJSBridgeAjaxURLProtocol.swift 中也有：两端必须同时修改。
      _CYLJSBridgeXHR.bodyCachePath = "/CYLJSBridgeBodyCache";
      _CYLJSBridgeXHR.bodyCacheHeader = "CYLJSBridge-Body";
      _CYLJSBridgeXHR.bodyCacheAnswer = "CYLJSBridgeBodyCached";
      // [EN] Longer bodies (after encoding) go through `prompt`. [CN] 更长的 body（编码后）走 `prompt`。
      _CYLJSBridgeXHR.maximumSyncBodyHeaderLength = 512 * 1024;
      // [EN] A longer body is handed over in several carrier requests, at most this many (64 x 512 KB).
      // [CN] 更长的 body 分多个载体请求传递，最多这么多个（64 x 512 KB）。
      _CYLJSBridgeXHR.bodyCachePartHeader = "CYLJSBridge-Body-Part";
      _CYLJSBridgeXHR.maximumSyncBodyParts = 64;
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
      _CYLJSBridgeXHR.cacheBodyWithSyncRequest = function (request) {
          try {
              if (!_CYLJSBridgeXHR.originOpen || !_CYLJSBridgeXHR.originSend || !/^https?:$/.test(document.location.protocol)) {
                  return false;
              }
              var payload = encodeURIComponent(JSON.stringify(request));
              var size = _CYLJSBridgeXHR.maximumSyncBodyHeaderLength;
              var count = Math.ceil(payload.length / size) || 1;
              if (count > _CYLJSBridgeXHR.maximumSyncBodyParts) {
                  return false;
              }
              var url = document.location.protocol + "//" + document.location.host + _CYLJSBridgeXHR.bodyCachePath;
              for (var index = 0; index < count; index++) {
                  var carrier = new XMLHttpRequest();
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
          }
          catch (e) {
              return false;
          }
      };
      /**
       * 安装 AJAX Proxy
       */
      _CYLJSBridgeXHR.setupHook = function () {
          /**
           * 只 hook open/send 方法
           */
          var originOpen = XMLHttpRequest.prototype.open;
          _CYLJSBridgeXHR.originOpen = originOpen;
          XMLHttpRequest.prototype.open = function (method, url, async, username, password) {
              var args = [].slice.call(arguments);
              var xhr = this;
              // 生成唯一请求id
              xhr.requestId = _CYLJSBridgeXHR.generateXHRRequestId();
              xhr.requestUrl = url;
              xhr.requestHref = document.location.href;
              xhr.requestMethod = method;
              xhr.requestAsync = async;
              if (_CYLJSBridgeXHR.isNonNormalHttpRequest(url, method)) { // 如果是非正常请求，则调用原始 open
                  return originOpen.apply(xhr, args);
              }
              if (!window.CYLJSBridgeConfig.ajaxHook) { // 如果没有开启 ajax hook，则调用原始 open
                  return originOpen.apply(xhr, args);
              }
              // 生成新的 url
              args[1] = _CYLJSBridgeXHR.generateNewUrlWithRequestId(url, xhr.requestId);
              originOpen.apply(xhr, args);
          };
          var originSend = XMLHttpRequest.prototype.send;
          _CYLJSBridgeXHR.originSend = originSend;
          XMLHttpRequest.prototype.send = function (body) {
              var args = [].slice.call(arguments);
              var xhr = this;
              var request = {
                  requestId: xhr.requestId,
                  requestHref: xhr.requestHref,
                  requestUrl: xhr.requestUrl,
                  bodyType: "String",
                  value: null
              };
              if (_CYLJSBridgeXHR.isNonNormalHttpRequest(xhr.requestUrl, xhr.requestMethod)) { // 如果是非正常请求，则调用原始 send
                  return originSend.apply(xhr, args);
              }
              if (!window.CYLJSBridgeConfig.ajaxHook) { // 如果没有开启 ajax hook，则调用原始 send
                  return originSend.apply(xhr, args);
              }
              if (!body) { // 没有 body，调用原始 send（来自上游 PR #72）
                  return originSend.apply(xhr, args);
              }
              else if (body instanceof Document) {
                  // [EN] A Document is sent as its serialised markup; without the cache NSURLProtocol would drop it.
                  // [CN] Document 以序列化后的标记发送；不缓存的话 NSURLProtocol 会丢掉它。
                  request.bodyType = "String";
                  request.value = new XMLSerializer().serializeToString(body);
              }
              else if (ArrayBuffer.isView(body)) { // FIX: issue #82
                  // [EN] A typed array or DataView: only its own bytes, as an ArrayBuffer.
                  // [CN] 类型化数组或 DataView：只取它自己的字节，按 ArrayBuffer 处理。
                  request.bodyType = "ArrayBuffer";
                  request.value = CYLJSBridgeUtil.convertArrayBufferToBase64(body.buffer.slice(body.byteOffset, body.byteOffset + body.byteLength));
              }
              else if (body instanceof URLSearchParams) { // [EN] URLSearchParams: send as a form-urlencoded string (upstream PR #72)
                  request.bodyType = "String";
                  request.formEnctype = "application/x-www-form-urlencoded";
                  request.value = body.toString();
              }
              else if (body instanceof ArrayBuffer) { // 说明是 ArrayBuffer，转成 base64
                  request.bodyType = "ArrayBuffer";
                  request.value = CYLJSBridgeUtil.convertArrayBufferToBase64(body);
              }
              else if (body instanceof Blob) { // 说明是 Blob，转成 base64
                  request.bodyType = "Blob";
                  var fileReader = new FileReader();
                  fileReader.onload = function (ev) {
                      var base64 = ev.target.result;
                      request.value = base64;
                      _CYLJSBridgeXHR.sendBodyToNativeForCache("AJAX", xhr, originSend, args, request);
                  };
                  fileReader.readAsDataURL(body);
                  return;
              }
              else if (body instanceof FormData) { // 说明是表单
                  request.bodyType = "FormData";
                  request.formEnctype = "multipart/form-data";
                  CYLJSBridgeUtil.convertFormDataToJson(body, function (json) {
                      request.value = json;
                      _CYLJSBridgeXHR.sendBodyToNativeForCache("AJAX", xhr, originSend, args, request);
                  }, function () {
                      originSend.apply(xhr, args);
                  });
                  return;
              }
              else { // 说明是字符串或者json
                  request.bodyType = "String";
                  request.value = body;
              }
              // 发送到 native 缓存起来
              _CYLJSBridgeXHR.sendBodyToNativeForCache("AJAX", xhr, originSend, args, request, xhr.requestAsync);
          };
          /**
           * hook form submit 方法
           */
          var originSubmit = HTMLFormElement.prototype.submit;
          var submitAction = function (form, args, submitter) {
              form.requestId = _CYLJSBridgeXHR.generateXHRRequestId();
              form.requestUrl = _CYLJSBridgeXHR.formProperty(form, "action");
              form.requestHref = document.location.href;
              var request = {
                  requestId: form.requestId,
                  requestHref: form.requestHref,
                  requestUrl: form.requestUrl,
                  bodyType: "FormData",
                  formEnctype: _CYLJSBridgeXHR.formProperty(form, "enctype"),
                  value: null
              };
              if (!window.CYLJSBridgeConfig.ajaxHook) { // 如果没有开启 ajax hook，则调用原始 submit
                  return originSubmit.apply(form, args);
              }
              var action = _CYLJSBridgeXHR.formProperty(form, "action");
              if (!action) { // 如果 action 本身是空，则调用原始 submit
                  return originSubmit.apply(form, args);
              }
              var formData = new FormData(form);
              if (submitter && submitter.name) {
                  // [EN] A native submit includes the clicked button's name and value; FormData(form) does not.
                  // [CN] 原生提交会带上被点击按钮的 name / value，FormData(form) 不会，这里补上。
                  formData.append(submitter.name, submitter.value || "");
              }
              CYLJSBridgeUtil.convertFormDataToJson(formData, function (json) {
                  request.value = json;
                  _CYLJSBridgeXHR.sendBodyToNativeForCache("FORM", form, originSubmit, args, request);
              }, function () {
                  // [EN] The body could not be read (a file input failed): submit natively rather than not at all.
                  // [CN] 无法读取 body（例如文件读取失败）：使用原生提交，而不是不提交。
                  originSubmit.apply(form, args);
              });
          };
          HTMLFormElement.prototype.submit = function () {
              var args = [].slice.call(arguments);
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
          window.addEventListener('submit', function (e) {
              var form = e.target;
              if (e.defaultPrevented || !window.CYLJSBridgeConfig.ajaxHook || !(form instanceof HTMLFormElement)) {
                  return;
              }
              var submitter = e.submitter;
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
      };
      return _CYLJSBridgeXHR;
  }());

  /// <reference path="../../types/index.d.ts" />
  /**
   * [EN] Hook navigator.sendBeacon so its body survives NSURLProtocol interception, like XMLHttpRequest.
   * [EN] Ported from upstream pull request #72 (sendBeacon hook).
   * [CN] hook navigator.sendBeacon，使其 body 与 XMLHttpRequest 一样在 NSURLProtocol 拦截后不丢失。
   * [CN] 移植自上游 PR #72。
   */
  var _CYLJSBridgeSendBeaconHook = /** @class */ (function () {
      function _CYLJSBridgeSendBeaconHook() {
      }
      _CYLJSBridgeSendBeaconHook.setupHook = function () {
          if (typeof window.navigator.sendBeacon !== 'function') {
              return;
          }
          var originalBeacon = window.navigator.sendBeacon;
          window.navigator.sendBeacon = function (url, data) {
              if (!data || !window.CYLJSBridgeConfig.ajaxHook) {
                  return originalBeacon.call(window.navigator, url, data);
              }
              // [EN] Keep the browser's contract: a payload over the 64 KiB beacon quota is refused with false, so the
              // [EN] caller can fall back to fetch(..., {keepalive: true}).
              // [CN] 保持浏览器的约定：超过 64 KiB beacon 配额的数据返回 false，调用方可以改用 fetch(..., {keepalive: true})。
              var size = data instanceof Blob ? data.size
                  : (data instanceof ArrayBuffer || ArrayBuffer.isView(data)) ? data.byteLength
                      : typeof data === "string" ? data.length : 0;
              if (size > 65536) {
                  return false;
              }
              var target = { requestId: _CYLJSBridgeXHR.generateXHRRequestId() };
              var requestUrl = _CYLJSBridgeXHR.generateNewUrlWithRequestId(url, target.requestId);
              var request = {
                  requestId: target.requestId,
                  requestHref: document.location.href,
                  requestUrl: url,
                  bodyType: "String",
                  value: null
              };
              var send = function () {
                  _CYLJSBridgeXHR.sendBodyToNativeForCache("AJAX", target, function () {
                      return originalBeacon.call(window.navigator, requestUrl, data);
                  }, [], request);
              };
              if (ArrayBuffer.isView(data)) { // FIX: issue #82 [EN] typed array / DataView [CN] 类型化数组 / DataView
                  request.bodyType = "ArrayBuffer";
                  request.value = CYLJSBridgeUtil.convertArrayBufferToBase64(CYLJSBridgeUtil.convertArrayBufferViewToArrayBuffer(data));
                  send();
              }
              else if (data instanceof ArrayBuffer) {
                  request.bodyType = "ArrayBuffer";
                  request.value = CYLJSBridgeUtil.convertArrayBufferToBase64(data);
                  send();
              }
              else if (data instanceof Blob) {
                  request.bodyType = "Blob";
                  var fileReader = new FileReader();
                  fileReader.onload = function (ev) {
                      request.value = ev.target.result;
                      send();
                  };
                  fileReader.readAsDataURL(data);
              }
              else if (data instanceof FormData) {
                  request.bodyType = "FormData";
                  request.formEnctype = "multipart/form-data";
                  CYLJSBridgeUtil.convertFormDataToJson(data, function (json) {
                      request.value = json;
                      send();
                  }, function () {
                      originalBeacon.call(window.navigator, url, data);
                  });
              }
              else if (data instanceof URLSearchParams) {
                  request.formEnctype = "application/x-www-form-urlencoded";
                  request.value = data.toString();
                  send();
              }
              else {
                  request.value = String(data);
                  send();
              }
              // [EN] The beacon is queued; report success like the browser does.
              return true;
          };
      };
      return _CYLJSBridgeSendBeaconHook;
  }());

  /// <reference path="../types/index.d.ts" />
  var init = function () {
      if (window.CYLJSBridge) {
          return;
      }
      /**
       * CYLJSBridge 配置
       */
      var CYLJSBridgeConfig = /** @class */ (function () {
          function CYLJSBridgeConfig() {
          }
          CYLJSBridgeConfig.ajaxHook = false;
          CYLJSBridgeConfig.cookieSetHook = true;
          CYLJSBridgeConfig.cookieGetHook = true;
          /**
           * 开启 ajax hook
           */
          CYLJSBridgeConfig.enableAjaxHook = function (enable, fromNative) {
              // [EN] A call made by the page (one argument) goes to the app first: the app stops or restarts the
              // [EN] interception of this web view and then calls back with the second argument set. Until then the page
              // [EN] keeps its hook, so a request sent in between keeps its body. (Before, the flag changed in the page only,
              // [EN] the app went on intercepting, and every POST after it lost its body.)
              // [CN] 页面自己的调用（一个参数）先发给 App：App 停止或恢复对本 WebView 的拦截，然后带着第二个参数回调。
              // [CN] 在此之前页面保持 hook，期间发出的请求仍保留 body。（此前只有页面内的标志改变，App 继续拦截，
              // [CN] 之后的每个 POST 都丢失 body。）
              if (!fromNative) {
                  window.CYLJSBridge.call(_CYLJSBridgeXHR.moduleName, 'setAjaxHookEnabled', { enable: enable ? 1 : 0 });
                  return;
              }
              if (enable) {
                  CYLJSBridgeConfig.ajaxHook = true;
                  enableFetchHook(true);
              }
              else {
                  CYLJSBridgeConfig.ajaxHook = false;
                  enableFetchHook(false);
              }
          };
          /**
           * 开启 cookie set hook
           */
          CYLJSBridgeConfig.enableCookieSetHook = function (enable) {
              CYLJSBridgeConfig.cookieSetHook = enable;
          };
          /**
           * 开启 cookie get hook
           */
          CYLJSBridgeConfig.enableCookieGetHook = function (enable) {
              CYLJSBridgeConfig.cookieGetHook = enable;
          };
          /**
           * bridge Ready
           */
          CYLJSBridgeConfig.bridgeReady = function () {
              _CYLJSBridgeCOOKIE.ready();
              // 告诉 H5 新的 CYLJSBridge 已经 ready
              var CYLJSBridgeReadyEvent = document.createEvent("Events");
              CYLJSBridgeReadyEvent.initEvent("CYLJSBridgeReady");
              document.dispatchEvent(CYLJSBridgeReadyEvent);
          };
          return CYLJSBridgeConfig;
      }());
      // 初始化 CYLJSBridge 并设为全局对象
      window.CYLJSBridge = new CYLJSBridge();
      // 设置 CYLJSBridgeConfig 为全局对象
      window.CYLJSBridgeConfig = CYLJSBridgeConfig;
      // 设置 _CYLJSBridgeXHR 为全局对象
      window._CYLJSBridgeXHR = _CYLJSBridgeXHR;
      // iframe 内处理来自父 window 的消息
      CYLJSBridgeIframe.addMessageListener();
      // 安装 formData hook
      _CYLJSBridgeFormData.setupHook();
      // 安装 cookie hook
      _CYLJSBridgeCOOKIE.setupHook();
      // 安装 sendBeacon hook（上游 PR #72）
      _CYLJSBridgeSendBeaconHook.setupHook();
      // 安装 ajax hook
      _CYLJSBridgeXHR.setupHook();
      // JSBridge 安装完毕
      window.CYLJSBridgeConfig.bridgeReady();
  };
  init();
  var index = window.CYLJSBridge;

  return index;

}));

;
/*
 * [EN] Injected after the bridge script on the platforms that are not iOS. The Cookie hooks exist because WKWebView
 *      keeps its cookies in another process; the other web views share one cookie store with the app, so the hooks
 *      are switched off.
 *      The Ajax hook is switched off for good: it sends every XHR, fetch, form and beacon body to the native module
 *      "ajax" first and sends the request only when that module has answered. This script's native side has no such
 *      module (nor the request interception the cached body is for), so a page that turned the hook on would never
 *      send its requests. enableAjaxHook is therefore a function that does nothing here; requests go out as the web
 *      view sends them. Android has the other variant of the hook, where native code sends the request: a script of
 *      its own with CYLJSBridgeAjaxHookTail.js, injected with CYLJSBridgeConfig(enableAjaxHook = true).
 * [CN] 非 iOS 平台在桥接脚本之后注入。Cookie hook 是为 WKWebView 的跨进程 Cookie 而设；其他 WebView 与 App 共用 Cookie 存储，故关闭。
 *      Ajax hook 被永久关闭：它会先把每个 XHR、fetch、表单与 beacon 的 body 交给原生模块 "ajax"，待其应答后才发送请求。
 *      只有 iOS 核心有该模块（以及缓存 body 所服务的请求拦截），在这些平台上开启 hook 的页面将永远发不出请求。
 *      因此这里的 enableAjaxHook 是空函数；请求按 WebView 原本的方式发出。Android 另有由原生发送请求的 hook 方案：
 *      使用独立的脚本与 CYLJSBridgeAjaxHookTail.js，通过 CYLJSBridgeConfig(enableAjaxHook = true) 注入。
 */
(function () {
  if (window.CYLJSBridgeConfig) {
    window.CYLJSBridgeConfig.enableCookieSetHook(false);
    window.CYLJSBridgeConfig.enableCookieGetHook(false);
    // [EN] The second argument marks the call as made by the app: a call with one argument is sent to native first.
    // [CN] 第二个参数表示该调用来自 App：只有一个参数的调用会先发给原生。
    window.CYLJSBridgeConfig.enableAjaxHook(false, true);
    window.CYLJSBridgeConfig.enableAjaxHook = function (enable) {
      if (enable && window.console) console.log('CYLJSBridge: the Ajax hook is off in this web view; enableAjaxHook(true) is ignored (Android: CYLJSBridgeConfig(enableAjaxHook = true))');
    };
  }
})();
