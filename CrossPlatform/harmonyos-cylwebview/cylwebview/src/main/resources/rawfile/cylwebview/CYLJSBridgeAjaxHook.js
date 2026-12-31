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
  // ===========================================================================
  // [EN] Part 1: the hook engine. It is the code of the folder `cyl-ajax-hook` (`src/xhr-hook.js`, `src/xhr-proxy.js`,
  //      `src/version.js`): ajax-hook 3.1.0 by wendux (https://github.com/wendux/Ajax-hook, MIT) with its open issues and
  //      pull requests applied. Kept as the folder has it, with no bridge code inside, so that the folder's own
  //      `test/unit.js` runs against this file (`node TS/test/ajax-hook-engine.test.js`). A change of the folder is
  //      brought over here; the bridge code is in part 2. The differences from the folder: three `: any` annotations the
  //      TypeScript build needs; a value the proxy holds stays valid after `unHook`; `responseURL` in `responseAttrs` and
  //      `resolve`, cleared in `reject`; `responseXML` in `responseAttrs` and `resolve` (not cleared in `reject`, `open` drops it); `onSend` and `endUpload` for the upload events; `open` after `unHook` drops the values of the earlier request; no `load`, `error` or `loadend` after a `readystatechange` handler opened the xhr again; the first `readystatechange` of a synchronous request; the `cylPendingSends` count.
  // [CN] 第一部分：hook 引擎。即 `cyl-ajax-hook` 文件夹的代码（`src/xhr-hook.js`、`src/xhr-proxy.js`、`src/version.js`）：
  //      wendux 的 ajax-hook 3.1.0（https://github.com/wendux/Ajax-hook，MIT），并应用了其未关闭的 issue 与 PR。
  //      保持与文件夹一致，内部不含桥接代码，因此文件夹自带的 `test/unit.js` 可直接对本文件运行
  //      （`node TS/test/ajax-hook-engine.test.js`）。文件夹有改动时同步到这里；桥接代码在第二部分。
  //      与文件夹的差异：TypeScript 构建所需的三处 `: any` 标注；代理持有的值在 `unHook` 之后仍有效；`responseAttrs` 与 `resolve`
  //      中的 `responseURL`，并在 `reject` 中清除；`responseAttrs` 与 `resolve` 中的 `responseXML`（`reject` 不清除，由 `open` 丢弃）；上传事件用的 `onSend` 与 `endUpload`；`unHook` 之后的 `open` 丢弃上一个请求的值；`readystatechange` 处理函数重新 open 后不再触发 `load`、`error`、`loadend`；同步请求的第一个 `readystatechange`；`cylPendingSends` 计数。
  // ===========================================================================
  // ---- cyl-ajax-hook/src/version.js
  // Keep in sync with "version" in package.json (checked by test/unit.js).
  var version = '3.1.0';
  // ---- cyl-ajax-hook/src/xhr-hook.js
  var events = ['load', 'loadend', 'timeout', 'error', 'readystatechange', 'abort'];
  var OriginXhr = '__origin_xhr';
  // Standard attributes of XMLHttpRequest. `for...in` does not list them when the
  // page has already wrapped XMLHttpRequest with non-enumerable accessors
  // (see #98, #105), so they are checked by name as well.
  var standardAttrs = [
      'readyState', 'status', 'statusText', 'response', 'responseText', 'responseType',
      'responseURL', 'responseXML', 'timeout', 'upload', 'withCredentials',
      'onloadstart', 'onprogress'
  ];
  for (var n = 0; n < events.length; ++n)
      standardAttrs.push('on' + events[n]);
  function isEventHandlerName(attr) {
      return attr.substring(0, 2) === 'on';
  }
  function configEvent(event, xhrProxy) {
      var e = {};
      for (var attr in event)
          e[attr] = event[attr];
      // xhrProxy instead
      e.target = e.currentTarget = xhrProxy;
      return e;
  }
  function hook(proxy, win) {
      win = win || window;
      var originXhr = win.XMLHttpRequest;
      // `originXhr` is cleared by unHook, the hooked class still needs the real one.
      var RealXhr = originXhr;
      var hooking = true;
      var HookXMLHttpRequest = function () {
          // We shouldn't hookAjax XMLHttpRequest.prototype because we can't
          // guarantee that all attributes are on the prototype。
          // Instead, hooking XMLHttpRequest instance can avoid this problem.
          var xhr = new RealXhr();
          var that = this;
          var defined = Object.create(null);
          // Generate all callbacks(eg. onload) are enumerable (not undefined).
          for (var i = 0; i < events.length; ++i) {
              var key = 'on' + events[i];
              try {
                  if (xhr[key] === undefined)
                      xhr[key] = null;
              }
              catch (e) {
              }
          }
          function define(attr) {
              if (attr === OriginXhr || defined[attr])
                  return;
              defined[attr] = true;
              var type = "";
              try {
                  type = typeof xhr[attr]; // May cause exception on some browser
              }
              catch (e) {
              }
              // Event handlers are told apart by name: when the wrapped object already
              // holds a callback, `typeof` says "function" for them too (#130).
              if (type === "function" && !isEventHandlerName(attr)) {
                  // Methods of the prototype are inherited from the hooked prototype,
                  // so that a patch put on `XMLHttpRequest.prototype` later (monitoring
                  // libraries do so) is not shadowed by a copy on the instance.
                  if (prototypeMethods[attr])
                      return;
                  // hookAjax methods of xhr, such as `open`、`send` ...
                  // Defined, not assigned: an assignment may reach an accessor of the
                  // native prototype and throw "Illegal invocation" (#130).
                  Object.defineProperty(that, attr, {
                      value: hookFunction(attr),
                      writable: true,
                      enumerable: true,
                      configurable: true
                  });
              }
              else {
                  Object.defineProperty(that, attr, {
                      get: getterFactory(attr),
                      set: setterFactory(attr),
                      enumerable: true,
                      configurable: true
                  });
              }
          }
          for (var attr in xhr)
              define(attr);
          for (var j = 0; j < standardAttrs.length; ++j) {
              if (standardAttrs[j] in xhr)
                  define(standardAttrs[j]);
          }
          xhr.getProxy = function () {
              return that;
          };
          // Not enumerable, so that serializing the proxy xhr (eg. axios
          // `response.request`) does not walk into the origin xhr (#95).
          Object.defineProperty(this, OriginXhr, { value: xhr, writable: true, configurable: true });
          Object.defineProperty(this, 'xhr', { value: xhr, writable: true, configurable: true });
      };
      // The hooked class gets a prototype of its own. Methods read from
      // `XMLHttpRequest.prototype` (eg. `XMLHttpRequest.prototype.open`) and applied
      // to a proxy xhr are forwarded to the origin xhr (#133), and the native
      // prototype (its `constructor`) is left untouched.
      var originPrototype = RealXhr.prototype;
      var hookPrototype = Object.create(originPrototype);
      var prototypeMethods = Object.create(null);
      Object.defineProperty(hookPrototype, 'constructor', {
          value: HookXMLHttpRequest,
          writable: true,
          configurable: true
      });
      for (var name in originPrototype) {
          var type = "";
          try {
              type = typeof originPrototype[name]; // accessors throw on the prototype
          }
          catch (e) {
          }
          if (type === "function" && !isEventHandlerName(name)) {
              prototypeMethods[name] = true;
              Object.defineProperty(hookPrototype, name, {
                  value: hookFunction(name),
                  writable: true,
                  enumerable: true,
                  configurable: true
              });
          }
      }
      HookXMLHttpRequest.prototype = hookPrototype;
      // `new originXhr() instanceof XMLHttpRequest` stays true while hooking.
      if (typeof Symbol === 'function' && Symbol.hasInstance) {
          Object.defineProperty(HookXMLHttpRequest, Symbol.hasInstance, {
              value: function (obj) {
                  return obj instanceof RealXhr;
              },
              configurable: true
          });
      }
      win.XMLHttpRequest = HookXMLHttpRequest;
      Object.assign(win.XMLHttpRequest, { UNSENT: 0, OPENED: 1, HEADERS_RECEIVED: 2, LOADING: 3, DONE: 4 });
      // Generate getter for attributes of xhr
      function getterFactory(attr) {
          return function () {
              var originValue = this[OriginXhr][attr];
              // [EN] A value the proxy holds stays valid after `unHook`: a request that finished through native code is read
              //      from the proxy, the origin xhr was never opened. [CN] 代理持有的值在 `unHook` 之后仍然有效：由原生完成的请求
              //      从代理读取，原始 xhr 从未 open。
              if (hooking || this.hasOwnProperty(attr + "_")) {
                  var v = this.hasOwnProperty(attr + "_") ? this[attr + "_"] : originValue;
                  var attrGetterHook = (proxy[attr] || {})["getter"];
                  return attrGetterHook && attrGetterHook(v, this) || v;
              }
              else {
                  return originValue;
              }
          };
      }
      // Generate setter for attributes of xhr; by this we have an opportunity
      // to hookAjax event callbacks （eg: `onload`） of xhr;
      function setterFactory(attr) {
          return function (v) {
              var xhr = this[OriginXhr];
              if (hooking) {
                  var that = this;
                  var hook = proxy[attr];
                  // hookAjax  event callbacks such as `onload`、`onreadystatechange`...
                  if (isEventHandlerName(attr)) {
                      that[attr + "_"] = v;
                      xhr[attr] = function (e) {
                          e = configEvent(e, that);
                          var ret = proxy[attr] && proxy[attr].call(that, xhr, e);
                          // The callback may have been reset to null, jQuery does so
                          // when a request completes (#29, #40).
                          ret || (typeof v === 'function' && v.call(that, e));
                      };
                  }
                  else {
                      //If the attribute isn't writable, generate proxy attribute
                      var attrSetterHook = (hook || {})["setter"];
                      v = attrSetterHook && attrSetterHook(v, that) || v;
                      this[attr + "_"] = v;
                      try {
                          // Not all attributes of xhr are writable(setter may undefined).
                          xhr[attr] = v;
                      }
                      catch (e) {
                      }
                  }
              }
              else {
                  try {
                      // A request still in flight after unHook may write a readonly
                      // attribute such as `readyState` (#132). Its result is kept on the
                      // proxy: the origin xhr was never opened.
                      if (responseAttrs.indexOf(attr) >= 0) {
                          this[attr + "_"] = v;
                      }
                      xhr[attr] = v;
                  }
                  catch (e) {
                  }
              }
          };
      }
      // Hook methods of xhr.
      function hookFunction(fun) {
          return function () {
              var xhr = this && this[OriginXhr];
              if (!xhr)
                  throw new TypeError('Illegal invocation');
              var args = [].slice.call(arguments);
              // [EN] Without the hook the proxy `open` below does not run: the values of the earlier request are dropped here.
              //      [CN] 卸载 hook 后下面的代理 `open` 不再执行：在此丢弃上一个请求的值。
              if (!hooking && fun === 'open') {
                  for (var i = 0; i < responseAttrs.length; ++i)
                      delete this[responseAttrs[i] + '_'];
                  xhr.resHeader = null;
              }
              if (proxy[fun] && hooking) {
                  var ret = proxy[fun].call(this, args, xhr);
                  // If the proxy return value exists, return it directly,
                  // otherwise call the function of xhr.
                  if (ret)
                      return ret;
              }
              return xhr[fun].apply(xhr, args);
          };
      }
      function unHook() {
          hooking = false;
          if (win.XMLHttpRequest === HookXMLHttpRequest) {
              win.XMLHttpRequest = originXhr;
              originXhr = undefined;
          }
      }
      // Return the real XMLHttpRequest and unHook func
      return { originXhr: originXhr, unHook: unHook };
  }
  // ---- cyl-ajax-hook/src/xhr-proxy.js
  var eventLoad = events[0], eventLoadEnd = events[1], eventTimeout = events[2], eventError = events[3], eventReadyStateChange = events[4], eventAbort = events[5];
  var prototype = 'prototype';
  // Response state kept on the proxy xhr, cleared when the xhr is opened again.
  var responseAttrs = ['readyState', 'status', 'statusText', 'response', 'responseText', 'responseURL', 'responseXML'];
  function proxy(proxy, win) {
      win = win || window;
      return proxyAjax(proxy, win);
  }
  function trim(str) {
      return str.replace(/^\s+|\s+$/g, '');
  }
  function getEventTarget(xhr) {
      // A DocumentFragment is an EventTarget which is cheaper than an element.
      return xhr.watcher || (xhr.watcher = typeof document.createDocumentFragment === 'function' ?
          document.createDocumentFragment() : document.createElement('a'));
  }
  // Listeners added by `addEventListener`, by event type: [{listener, wrapper}]
  function getListeners(xhr, type) {
      var all = xhr.listeners || (xhr.listeners = {});
      return all[type] || (all[type] = []);
  }
  function indexOfListener(list, listener) {
      for (var i = 0; i < list.length; ++i) {
          if (list[i].listener === listener)
              return i;
      }
      return -1;
  }
  function triggerListener(xhr, name) {
      var xhrProxy = xhr.getProxy();
      var callback = 'on' + name + '_';
      var event = configEvent({ type: name }, xhrProxy);
      typeof xhrProxy[callback] === 'function' && xhrProxy[callback](event);
      var evt;
      if (typeof (Event) === 'function') {
          evt = new Event(name, { bubbles: false });
      }
      else {
          // https://stackoverflow.com/questions/27176983/dispatchevent-not-working-in-ie11
          evt = document.createEvent('Event');
          evt.initEvent(name, false, true);
      }
      getEventTarget(xhr).dispatchEvent(evt);
  }
  function Handler(xhr, arg) {
      this.xhr = xhr;
      this.xhrProxy = xhr.getProxy();
      // The value the hook was called with, `next()` falls back to it (#53).
      this.arg = arg;
  }
  Handler[prototype] = Object.create({
      resolve: function resolve(response) {
          var xhrProxy = this.xhrProxy;
          var xhr = this.xhr;
          response = response || {};
          xhrProxy.readyState = 4;
          xhr.resHeader = response.headers || {};
          xhrProxy.response = xhrProxy.responseText = response.response;
          if ('responseXML' in response) {
              xhrProxy.responseXML = response.responseXML;
          }
          xhrProxy.statusText = response.statusText;
          xhrProxy.status = response.status;
          // [EN] The URL after the redirects, as `responseURL` of a browser request. [CN] 重定向之后的 URL，即浏览器请求的 `responseURL`。
          if (typeof response.responseURL === 'string') {
              xhrProxy.responseURL = response.responseURL;
          }
          var config = xhr.config;
          triggerListener(xhr, eventReadyStateChange);
          // [EN] Opened again by that handler: this request has no further events. [CN] 被该处理函数重新 open：本请求不再有事件。
          if (xhr.config !== config)
              return;
          triggerListener(xhr, eventLoad);
          triggerListener(xhr, eventLoadEnd);
      },
      reject: function reject(error) {
          var xhrProxy = this.xhrProxy;
          var xhr = this.xhr;
          xhrProxy.readyState = 4;
          xhrProxy.status = 0;
          // [EN] A request that ends in an error names no address, also when its headers had arrived. [CN] 以错误结束的请求没有地址，即使已收到响应头。
          if (xhrProxy.responseURL) {
              xhrProxy.responseURL = '';
          }
          // Same order as the browser: readystatechange(4), then the error event.
          // Callers which only listen to `onreadystatechange` (eg. SockJS) would
          // wait forever otherwise (#88, #112, #134).
          var config = xhr.config;
          triggerListener(xhr, eventReadyStateChange);
          if (xhr.config !== config)
              return;
          // [EN] An upload that had not finished ends before the events of the xhr. [CN] 未完成的上传先于 xhr 的事件结束。
          endUpload(xhr, config, (error && error.type) || eventError);
          if (xhr.config !== config)
              return;
          triggerListener(xhr, (error && error.type) || eventError);
          triggerListener(xhr, eventLoadEnd);
      }
  });
  function makeHandler(next) {
      function sub(xhr, arg) {
          Handler.call(this, xhr, arg);
      }
      sub[prototype] = Object.create(Handler[prototype]);
      sub[prototype].next = next;
      return sub;
  }
  var RequestHandler = makeHandler(function (rq) {
      var xhr = this.xhr;
      rq = rq || xhr.config;
      // The origin xhr is opened now, its own readyState is valid from here on.
      delete this.xhrProxy['readyState_'];
      xhr.open(rq.method, rq.url, rq.async !== false, rq.user, rq.password);
      // After `open`: the state is OPENED again, so the assignment is also legal
      // when the xhr is reused or `next` is called a second time (#97).
      if (rq.withCredentials !== undefined && xhr.withCredentials !== rq.withCredentials) {
          xhr.withCredentials = rq.withCredentials;
      }
      for (var key in rq.headers) {
          xhr.setRequestHeader(key, rq.headers[key]);
      }
      xhr.send(rq.body);
  });
  var ResponseHandler = makeHandler(function (response) {
      this.resolve(response || this.arg);
  });
  var ErrorHandler = makeHandler(function (error) {
      this.reject(error || this.arg);
  });
  function proxyAjax(proxy, win) {
      var onFilter = proxy.onFilter, onRequest = proxy.onRequest, onResponse = proxy.onResponse, onError = proxy.onError;
      function getResponseData(xhrProxy) {
          var responseType = xhrProxy.responseType;
          if (!responseType || responseType === 'text') {
              return xhrProxy.responseText;
          }
          // reference: https://shanabrian.com/web/html-css-js-technics/js-ie10-ie11-xhr-json-string.php
          // reference: https://github.com/axios/axios/issues/2390
          // json - W3C standard - xhrProxy.response = JSON object; responseText is unobtainable
          // For details, see https://github.com/wendux/ajax-hook/issues/117
          // IE 9, 10 & 11 - only responseText
          var response = xhrProxy.response;
          if (responseType === 'json' && !response) {
              try {
                  return JSON.parse(xhrProxy.responseText);
              }
              catch (e) {
                  console.warn(e);
              }
          }
          return response;
      }
      function handleResponse(xhr, xhrProxy) {
          var ret = {
              response: getResponseData(xhrProxy),
              status: xhrProxy.status,
              statusText: xhrProxy.statusText,
              config: xhr.config,
              headers: xhr.resHeader || xhr.getAllResponseHeaders().split('\r\n').reduce(function (ob, str) {
                  if (str === "")
                      return ob;
                  var m = str.split(":");
                  ob[m.shift()] = trim(m.join(':'));
                  return ob;
              }, {})
          };
          var handler = new ResponseHandler(xhr, ret);
          if (!onResponse || xhr.bypass)
              return handler.resolve(ret);
          onResponse(ret, handler);
      }
      function onerror(xhr, xhrProxy, error, errorType) {
          error = { config: xhr.config, error: error, type: errorType };
          var handler = new ErrorHandler(xhr, error);
          if (onError && !xhr.bypass) {
              onError(error, handler);
          }
          else {
              handler.next(error);
          }
      }
      function preventXhrProxyCallback() {
          return true;
      }
      function errorCallback(errorType) {
          return function (xhr, e) {
              onerror(xhr, this, e, errorType);
              return true;
          };
      }
      function stateChangeCallback(xhr, xhrProxy) {
          if (xhr.readyState === 4 && xhr.status !== 0) {
              handleResponse(xhr, xhrProxy);
          }
          else if (xhr.readyState !== 4) {
              triggerListener(xhr, eventReadyStateChange);
          }
          return true;
      }
      // The hooks only see an event of the origin xhr when a callback is set for
      // it. Callbacks the page did not set are set here, otherwise a network
      // error, a timeout or an abort would never reach `onError` nor the page
      // (#33, #88, #112, #134).
      function watchOriginXhr(xhr, xhrProxy) {
          var evName = 'on' + eventReadyStateChange;
          if (!xhr[evName]) {
              xhr[evName] = function () {
                  return stateChangeCallback(xhr, xhrProxy);
              };
          }
          var errorEvents = [eventError, eventTimeout, eventAbort];
          for (var i = 0; i < errorEvents.length; ++i) {
              (function (errorType) {
                  if (!xhr['on' + errorType]) {
                      xhr['on' + errorType] = function (e) {
                          onerror(xhr, xhrProxy, e, errorType);
                      };
                  }
              })(errorEvents[i]);
          }
      }
      // Whether `onRequest` takes over this request.
      function intercepted(xhr) {
          return !!onRequest && !xhr.bypass;
      }
      var _a = hook({
          onload: preventXhrProxyCallback,
          onloadend: preventXhrProxyCallback,
          onerror: errorCallback(eventError),
          ontimeout: errorCallback(eventTimeout),
          onabort: errorCallback(eventAbort),
          onreadystatechange: function (xhr) {
              return stateChangeCallback(xhr, this);
          },
          open: function open(args, xhr) {
              var _this = this;
              var config = xhr.config = { headers: {} };
              config.method = args[0];
              config.url = args[1];
              config.async = args[2];
              config.user = args[3];
              config.password = args[4];
              // Not enumerable: `config` and `xhr` reference each other, which made
              // `JSON.stringify(config)` throw (#95, #116).
              Object.defineProperty(config, 'xhr', {
                  value: xhr,
                  writable: true,
                  enumerable: false,
                  configurable: true
              });
              // The xhr may be opened again, drop the result of the previous request.
              for (var i = 0; i < responseAttrs.length; ++i) {
                  delete _this[responseAttrs[i] + '_'];
              }
              xhr.resHeader = null;
              // `onFilter` returning false hands the request back untouched: none of
              // onRequest, onResponse, onError is called for it (#118).
              xhr.bypass = !!onFilter && onFilter(config) === false;
              watchOriginXhr(xhr, _this);
              // 如果有请求拦截器，则在调用onRequest后再打开链接。因为onRequest最佳调用时机是在send前，
              // 所以我们在send拦截函数中再手动调用open，因此返回true阻止xhr.open调用。
              //
              // 如果没有请求拦截器，则不用阻断xhr.open调用
              if (intercepted(xhr)) {
                  // The origin xhr is not opened before `handler.next`, the page
                  // nevertheless expects OPENED after calling `open`.
                  _this['readyState_'] = 1;
                  // [EN] A synchronous request gets no state from native code before its answer: the browser's first
                  //      `readystatechange` (readyState 1) is raised here. An asynchronous one gets it from native code.
                  // [CN] 同步请求在应答之前收不到原生状态：浏览器的第一个 `readystatechange`（readyState 1）在此触发；异步请求由原生触发。
                  if (config.async === false) {
                      triggerListener(xhr, eventReadyStateChange);
                  }
                  return true;
              }
          },
          send: function (args, xhr) {
              var config = xhr.config;
              if (!config)
                  return;
              // Read from the proxy xhr: a value set while the origin xhr could not
              // take it (not opened yet, or done) is only kept there (#97).
              config.withCredentials = this.withCredentials;
              config.body = args[0];
              if (intercepted(xhr)) {
                  // In 'onRequest', we may call XHR's event handler, such as `xhr.onload`.
                  // However, XHR's event handler may not be set until xhr.send is called in
                  // the user's code, so we use `setTimeout` to avoid this situation
                  // [EN] Counted until native code has the request, so a switch-off in between waits (see `enableAjaxHook`).
                  // [CN] 计数到原生拿到请求为止，这期间的关闭会等待（见 `enableAjaxHook`）。
                  var counter = window;
                  counter.cylPendingSends = (counter.cylPendingSends || 0) + 1;
                  // [EN] In `send` itself, as the browser raises `loadstart` of the upload; counted first, since page code runs here.
                  // [CN] 在 `send` 内部调用，与浏览器触发上传的 `loadstart` 时机一致；此处会运行页面代码，因此先计数。
                  if (proxy.onSend && config.async !== false) {
                      try {
                          proxy.onSend(config, this);
                      }
                      catch (e) {
                          counter.cylPendingSends--;
                          throw e;
                      }
                  }
                  var req = function () {
                      counter.cylPendingSends--;
                      onRequest(config, new RequestHandler(xhr, config));
                  };
                  // [EN] `sendNow` on the xhr: its callbacks are set already, and the page may be left before a timer runs.
                  // [CN] xhr 上的 `sendNow`：回调已经设置好，而页面可能在定时器执行前就已离开。
                  if (config.async === false || this.sendNow) {
                      req();
                  }
                  else {
                      setTimeout(req);
                  }
                  return true;
              }
          },
          setRequestHeader: function (args, xhr) {
              if (!xhr.config)
                  return;
              // Collect request headers
              xhr.config.headers[args[0].toLowerCase()] = args[1];
              if (intercepted(xhr))
                  return true;
          },
          addEventListener: function (args, xhr) {
              // args = (type: string, listener: EventListener, options?: any)
              var _this = this;
              var type = args[0];
              if (events.indexOf(type) !== -1) {
                  var listener = args[1];
                  var options = args[2];
                  if (!listener)
                      return true;
                  var list = getListeners(xhr, type);
                  // The same listener is only added once, as the browser does.
                  if (indexOfListener(list, listener) !== -1)
                      return true;
                  var target = getEventTarget(xhr);
                  var wrapper = function (e) {
                      var event = configEvent(e, _this);
                      event.type = type;
                      event.isTrusted = true;
                      if (options && typeof options === 'object' && options.once) {
                          var index = indexOfListener(list, listener);
                          if (index !== -1)
                              list.splice(index, 1);
                          target.removeEventListener(type, wrapper, false);
                      }
                      if (typeof listener === 'function') {
                          listener.call(_this, event);
                      }
                      else if (typeof listener.handleEvent === 'function') {
                          listener.handleEvent(event);
                      }
                  };
                  list.push({ listener: listener, wrapper: wrapper });
                  target.addEventListener(type, wrapper, false);
                  return true;
              }
          },
          removeEventListener: function (args, xhr) {
              // args = (type: string, listener: EventListener, options?: any)
              var type = args[0];
              if (events.indexOf(type) !== -1) {
                  var list = getListeners(xhr, type);
                  var index = indexOfListener(list, args[1]);
                  if (index !== -1) {
                      getEventTarget(xhr).removeEventListener(type, list[index].wrapper, false);
                      list.splice(index, 1);
                  }
                  return true;
              }
          },
          getAllResponseHeaders: function (_, xhr) {
              var headers = xhr.resHeader;
              if (headers) {
                  var header = "";
                  for (var key in headers) {
                      header += key + ': ' + headers[key] + '\r\n';
                  }
                  return header;
              }
          },
          getResponseHeader: function (args, xhr) {
              var headers = xhr.resHeader;
              if (headers) {
                  return headers[(args[0] || '').toLowerCase()];
              }
          }
      }, win), originXhr = _a.originXhr, unHook = _a.unHook;
      return {
          originXhr: originXhr,
          unProxy: unHook
      };
  }
  // ===========================================================================
  // [EN] Part 2: the bridge hook. It runs on the engine above (`proxy`): `onRequest` hands the request to the native
  //      `ajax` module instead of the origin xhr, and the answer of native code ends in `handler.resolve` or
  //      `handler.reject`, so the page sees the same events as with a browser request: readystatechange, load, error,
  //      timeout, abort and loadend, through `on…` callbacks and through `addEventListener`.
  // [CN] 第二部分：桥接 hook。它运行在上面的引擎（`proxy`）之上：`onRequest` 把请求交给原生 `ajax` 模块而不是原始 xhr，
  //      原生的结果通过 `handler.resolve` 或 `handler.reject` 结束，页面收到的事件与浏览器请求一致：readystatechange、load、
  //      error、timeout、abort、loadend，`on…` 回调与 `addEventListener` 都能收到。
  // ===========================================================================
  // [EN] What the bridge keeps for one request, on its `config` (a new `config` is made by every `open`). Not enumerable:
  //      `JSON.stringify(config)` stays what the engine promises.
  // [CN] 桥接为一次请求保存的状态，挂在 `config` 上（每次 `open` 都会新建 `config`）。不可枚举：`JSON.stringify(config)`
  //      的结果保持引擎承诺的样子。
  function requestState(config) {
      if (!config.cylRequest) {
          Object.defineProperty(config, 'cylRequest', { value: {}, writable: true, enumerable: false, configurable: true });
      }
      return config.cylRequest;
  }
  // [EN] Header names in lower case: the engine looks a response header up by its lower-case name.
  // [CN] 头名转为小写：引擎按小写名查找响应头。
  function lowerCaseHeaders(headers) {
      var result = {};
      for (var name in (headers || {})) {
          result[String(name).toLowerCase()] = headers[name];
      }
      return result;
  }
  // [EN] Ends a request with an error event (`error`, `timeout` or `abort`): readystatechange (4), the event, loadend.
  // [CN] 以错误事件（`error`、`timeout` 或 `abort`）结束请求：readystatechange (4)、该事件、loadend。
  function finishWithError(xhr, type, message) {
      var error = { config: xhr.config, error: message, type: type };
      new ErrorHandler(xhr, error).reject(error);
  }
  // [EN] The first request id of a document: up to 52 random bits, so ids stay exact numbers on both sides.
  // [CN] 文档的第一个请求 id：最多 52 个随机位，两端都能精确表示该数值。
  function firstRequestId() {
      var source = window.crypto;
      if (source && source.getRandomValues) {
          var parts = source.getRandomValues(new Uint32Array(2));
          return (parts[0] % 0x100000) * 0x100000000 + parts[1];
      }
      // [EN] Only without `crypto`; the id keys requests, it is no secret. [CN] 仅在没有 `crypto` 时；id 用于区分请求，并非机密。
      // eslint-disable-next-line sonarjs/pseudo-random
      return Math.floor(Math.random() * 0x10000000000000);
  }
  var REFERRER_POLICIES = ['no-referrer', 'no-referrer-when-downgrade', 'origin', 'origin-when-cross-origin',
      'same-origin', 'strict-origin', 'strict-origin-when-cross-origin', 'unsafe-url'];
  // [EN] The policy of the page's `<meta name="referrer">` elements, the last known value; '' without one. A policy of a
  //      response header cannot be read by a script. [CN] 页面 `<meta name="referrer">` 的策略，取最后一个可识别的值；没有则为 ''。
  //      响应头中的策略脚本无法读取。
  // [EN] Limit: `same-origin` is applied to the first address only; a redirect to another origin still carries the origin.
  // [CN] 限制：`same-origin` 只按首个地址判断；重定向到其他源时仍带有源。
  function referrerPolicy() {
      var policy = '';
      var metas = document.querySelectorAll ? document.querySelectorAll('meta[name]') : [];
      for (var i = 0; i < metas.length; i++) {
          if (String(metas[i].getAttribute('name')).toLowerCase() !== 'referrer') {
              continue;
          }
          var value = String(metas[i].getAttribute('content') || '').trim().toLowerCase();
          if (value === 'never') {
              value = 'no-referrer';
          }
          else if (value === 'always') {
              value = 'unsafe-url';
          }
          else if (value === 'origin-when-crossorigin') {
              value = 'origin-when-cross-origin';
          }
          if (REFERRER_POLICIES.indexOf(value) >= 0) {
              policy = value;
          }
      }
      return policy;
  }
  // [EN] The `referer` of a request to `url`, as a browser takes it from the page itself: its address without the
  //      fragment; '' for none. Native code reduces it to the origin for another origin, and drops it from https to http.
  // [CN] 发往 `url` 的请求的 `referer`，与浏览器一致取自页面本身：去掉片段的页面地址；'' 表示不发送。发往其他源时原生只发送源，
  //      https 到 http 时不发送。
  // [EN] A native side from before this change ignores '' and falls back to the frame address.
  // [CN] 本次改动之前的原生端会忽略 ''，并退回使用 frame 地址。
  function refererOfPage(url, own_policy, claim) {
      // [EN] The policy of the request itself (`fetch`) wins over the page's. [CN] 请求自身（`fetch`）的策略优先于页面的策略。
      var policy = REFERRER_POLICIES.indexOf(own_policy) >= 0 ? own_policy : referrerPolicy();
      if (policy === 'no-referrer') {
          return '';
      }
      // [EN] An about: document has no address of its own: a srcdoc one claims the one it was given, any other none. The rules below
      //      hold for that address too.
      // [CN] about: 文档没有自己的地址：srcdoc 使用它得到的地址，其他的不发送。下面的规则同样适用于该地址。
      var page = window.location.href.split('#')[0];
      if (window.location.protocol === 'about:') {
          page = page === 'about:srcdoc' ? document.referrer.split('#')[0] : '';
      }
      // [EN] `fetch(…, {referrer})`: an address of the page's own origin, checked by the fetch hook; native code checks the
      //      origin again. [CN] `fetch(…, {referrer})`：页面自身源的地址，已由 fetch hook 检查；原生端会再次检查源。
      if (claim) {
          page = claim.split('#')[0];
      }
      if (page === '') {
          return '';
      }
      try {
          var own = new URL(page);
          if (policy === 'origin' || policy === 'strict-origin') {
              return own.origin + '/';
          }
          if (policy === 'same-origin' && new URL(url, document.baseURI).origin !== own.origin) {
              return '';
          }
          // [EN] As a browser: an address over 4096 characters is cut to the origin. [CN] 与浏览器一致：超过 4096 个字符时只发送源。
          return page.length > 4096 ? own.origin + '/' : page;
      }
      catch (_a) {
          // [EN] A page address that does not parse sends no referer. [CN] 无法解析的页面地址不发送 referer。
          return '';
      }
  }
  // [EN] The size of a body in bytes, as the upload events report it; null (no upload events) for no body, FormData and any
  //      other value (number, boolean, plain object, array, `String` object): `String(body)` is not measured, since the
  //      platforms send objects in different ways.
  // [CN] 上传事件报告的 body 字节数；没有 body、FormData 以及其他值（数字、布尔、普通对象、数组、`String` 对象）返回 null（不触发
  //      上传事件）：各平台发送对象的方式不同，因此不按 `String(body)` 计算。
  function uploadSize(body) {
      if (typeof body === 'string') {
          return new Blob([body]).size;
      }
      if (body === undefined || body === null) {
          return null;
      }
      if (ArrayBuffer.isView(body) || body instanceof ArrayBuffer) {
          return body.byteLength;
      }
      if (typeof Blob !== 'undefined' && body instanceof Blob) {
          return body.size;
      }
      if (typeof URLSearchParams !== 'undefined' && body instanceof URLSearchParams) {
          return new Blob([body.toString()]).size;
      }
      if (typeof Document !== 'undefined' && body instanceof Document) {
          return new Blob([new XMLSerializer().serializeToString(body)]).size;
      }
      return null;
  }
  function fireUpload(xhr, type, size) {
      var upload = xhr.upload;
      if (!upload || !upload.dispatchEvent) {
          return;
      }
      var init = { lengthComputable: size > 0, loaded: size, total: size };
      if (type === 'loadstart') {
          init.loaded = 0;
      }
      var event;
      if (typeof ProgressEvent === 'function') {
          event = new ProgressEvent(type, init);
      }
      else {
          event = new Event(type);
          for (var key in init) {
              Object.defineProperty(event, key, { value: init[key] });
          }
      }
      upload.dispatchEvent(event);
  }
  // [EN] Ends the upload of the request of `config`, once: `progress`, `load`, `loadend` when an answer arrived, else the
  //      event of the failure and `loadend`. Native code reports no progress of an upload, so it is one step.
  // [CN] 结束 `config` 对应请求的上传，只执行一次：收到应答时触发 `progress`、`load`、`loadend`，否则触发失败事件与
  //      `loadend`。原生不上报上传进度，因此只有一步。
  function endUpload(xhr, config, type) {
      var state = config && config.cylRequest;
      if (!state || !state.upload) {
          return;
      }
      var size = type === 'load' ? state.upload.size : 0;
      state.upload = null;
      if (type === 'load') {
          fireUpload(xhr, 'progress', size);
      }
      fireUpload(xhr, type, size);
      fireUpload(xhr, 'loadend', size);
  }
  // [EN] The Trusted Types policy of the hook: undefined until the first document, null when the page refused it.
  // [CN] hook 的 Trusted Types 策略：第一个文档之前为 undefined，页面拒绝时为 null。
  var trustedPolicy;
  // [EN] `text` as `DOMParser` takes it on a page with `require-trusted-types-for 'script'`; the plain text when the page
  //      refuses the policy `cylwebview`: the browser takes it where Trusted Types are not enforced or a default policy exists,
  //      and throws elsewhere. The policy is made at the first document only: a page whose `trusted-types` list lacks the name
  //      reports a violation.
  // [CN] 在带 `require-trusted-types-for 'script'` 的页面上交给 `DOMParser` 的 `text`；页面拒绝 `cylwebview` 策略时为原文本：
  //      未强制 Trusted Types 或存在默认策略时浏览器接受它，否则抛出异常。只在第一个文档时创建策略：`trusted-types` 列表中
  //      没有该名称的页面会上报一次违规。
  function trustedText(text) {
      var factory = window.trustedTypes;
      if (!factory || !factory.createPolicy) {
          return text;
      }
      if (trustedPolicy === undefined) {
          try {
              trustedPolicy = factory.createPolicy('cylwebview', { createHTML: function (value) { return value; } });
          }
          catch (e) {
              trustedPolicy = null;
              console.warn('CYLWebView: the page refused the Trusted Types policy cylwebview, so responseType "document" is null where Trusted Types are enforced without a default policy: ' + (e && e.message));
          }
      }
      return trustedPolicy ? trustedPolicy.createHTML(text) : text;
  }
  // [EN] The document of a `responseType` of `document`: HTML and XML types, XML without a type; null for another type or
  //      for XML that does not parse. [CN] `responseType` 为 `document` 时的文档：支持 HTML 与 XML 类型，没有类型时按 XML；
  //      其他类型或无法解析的 XML 返回 null。
  function parseDocument(text, contentType) {
      if (typeof text !== 'string') {
          return null;
      }
      var mime = String(contentType || '').split(';')[0].trim().toLowerCase();
      var html = mime === 'text/html';
      if (!html && mime !== '' && mime !== 'text/xml' && mime !== 'application/xml' && !/\+xml$/.test(mime)) {
          return null;
      }
      var type = (html || mime === 'text/xml' || mime === 'application/xhtml+xml' || mime === 'image/svg+xml' ?
          mime : 'application/xml');
      try {
          var source = trustedText(text);
          var parsed = new DOMParser().parseFromString(source, type);
          // [EN] Browsers put their error element in the XHTML namespace; the answer may have its own `parsererror`.
          // [CN] 浏览器把错误元素放在 XHTML 命名空间中；应答自身可能也有 `parsererror` 元素。
          return !html && parsed.getElementsByTagNameNS('http://www.w3.org/1999/xhtml', 'parsererror').length ? null : parsed;
      }
      catch (_a) {
          // [EN] A document the parser refuses is null, as in a browser. [CN] 解析器拒绝的文档为 null，与浏览器一致。
          return null;
      }
  }
  /**
   * AJAX 相关方法
   */
  var _CYLJSBridgeXHR = /** @class */ (function () {
      function _CYLJSBridgeXHR() {
      }
      // 静态属性和方法
      _CYLJSBridgeXHR.moduleName = 'ajax';
      // [EN] A random start in a large range: every frame (and every page) counts from its own start, and native code
      //      keys requests by id, so two frames must not pick overlapping ranges (PR 4 review).
      // [CN] 在较大范围内随机起始：每个 frame（以及每个页面）从各自的起点计数，而原生按 id 存放请求，因此两个 frame
      //      不能选到重叠的区间（PR 4 评审）。
      _CYLJSBridgeXHR.globalId = firstRequestId();
      // [EN] The requests native code has not finished yet, by id: {id, xhr, handler, config}.
      // [CN] 原生尚未完成的请求，按 id 存放：{id, xhr, handler, config}。
      _CYLJSBridgeXHR.cache = {};
      // [EN] Takes the hook off again; set while the hook is installed.
      // [CN] 卸载 hook 的函数；hook 安装期间有值。
      _CYLJSBridgeXHR.unProxy = null;
      _CYLJSBridgeXHR.unProxyWhenIdle = false;
      /**
       * 用于处理来自 native 的异步回调
       */
      _CYLJSBridgeXHR.setProperties = function (response, direct) {
          var jsonObj;
          if (typeof response == "string") {
              jsonObj = JSON.parse(response);
          }
          else {
              jsonObj = response;
          }
          var record = jsonObj ? _CYLJSBridgeXHR.cache[jsonObj.id] : null;
          var own = !!record && CYLJSBridgeIframe.isForThisFrame(jsonObj);
          if (own) {
              _CYLJSBridgeXHR.applyNativeState(record, jsonObj);
          }
          // 处理有 iframe 的情况
          // [EN] A state of a request of this frame stays here. [CN] 本 frame 自己请求的状态不再转发。
          if (!own) {
              if (!direct) {
                  CYLJSBridgeIframe.dispatchMessage(response);
              }
          }
      };
      /**
       * [EN] One state of a request, as native code reports it: {id, readyState, status, statusText, headers,
       *      responseText, errorType}.
       * [CN] 原生上报的一次请求状态：{id, readyState, status, statusText, headers, responseText, errorType}。
       */
      _CYLJSBridgeXHR.applyNativeState = function (record, state) {
          var xhr = record.xhr;
          var xhrProxy = record.handler.xhrProxy;
          var readyState = state.readyState;
          // [EN] The xhr was opened again: this answer is for nobody. [CN] xhr 已被重新 open：该应答无人接收。
          if (record.config !== xhr.config) {
              if (readyState === 4) {
                  _CYLJSBridgeXHR.dropReplaced(record);
              }
              return;
          }
          // [EN] An answer ends the upload first, while the request can still be aborted by its handlers.
          // [CN] 收到应答时先结束上传，此时其处理函数仍可中止请求。
          var failed = readyState === 4 && !!(state.errorType || state.status === 0);
          if (readyState >= 2 && !failed) {
              endUpload(xhr, record.config, 'load');
              if (requestState(record.config).aborted) {
                  return;
              }
              if (record.config !== xhr.config) {
                  if (readyState === 4) {
                      _CYLJSBridgeXHR.dropReplaced(record);
                  }
                  return;
              }
          }
          if (readyState === 4) {
              _CYLJSBridgeXHR.forget(record);
              // [EN] `errorType` says which event the page gets; native code older than this field reports a failure as
              //      status 0.
              // [CN] `errorType` 决定页面收到哪个事件；没有该字段的旧原生代码以 status 0 表示失败。
              if (state.errorType || state.status === 0) {
                  var type = state.errorType || eventError;
                  // [EN] A page which set no `xhr.timeout` has no timeout: when native code gives up on its own, the page
                  //      gets `error`, as in a browser.
                  // [CN] 页面没有设置 `xhr.timeout` 时不存在超时：原生自行放弃时，页面收到 `error`，与浏览器一致。
                  if (type === eventTimeout && !requestState(record.config).timeout) {
                      type = eventError;
                  }
                  finishWithError(xhr, type, state.statusText);
                  return;
              }
              // [EN] A UTF-8 byte order mark is not part of the text, as in a browser. [CN] 与浏览器一致，UTF-8 BOM 不属于文本。
              var text = state.responseText;
              if (typeof text === 'string' && text.charCodeAt(0) === 0xFEFF) {
                  text = text.slice(1);
              }
              var body = text;
              if (typeof state.responseBase64 === 'string') {
                  // [EN] A binary answer (native code that knows `responseType`): bytes, not a decoded string.
                  // [CN] 二进制应答（支持 `responseType` 的原生代码）：字节，而不是解码后的字符串。
                  var binary = window.atob(state.responseBase64);
                  var bytes = new Uint8Array(binary.length);
                  for (var i = 0; i < binary.length; i++) {
                      bytes[i] = binary.charCodeAt(i);
                  }
                  var headers = lowerCaseHeaders(state.headers) || {};
                  body = xhrProxy.responseType === 'blob' ? new Blob([bytes], { type: headers['content-type'] || '' }) : bytes.buffer;
              }
              else if (xhrProxy.responseType === 'json') {
                  try {
                      body = JSON.parse(text);
                  }
                  catch (e) {
                      body = null;
                  }
              }
              var documentBody = null;
              if (xhrProxy.responseType === 'document') {
                  var contentType = requestState(record.config).mimeType || lowerCaseHeaders(state.headers)['content-type'];
                  body = documentBody = parseDocument(text, contentType);
              }
              record.handler.resolve({
                  config: record.config,
                  responseXML: documentBody,
                  response: body,
                  status: state.status,
                  statusText: state.statusText,
                  responseURL: state.responseURL,
                  headers: lowerCaseHeaders(state.headers)
              });
              return;
          }
          // [EN] OPENED, HEADERS_RECEIVED and LOADING: the engine has no step for them, because with a browser request
          //      the origin xhr reports them itself.
          // [CN] OPENED、HEADERS_RECEIVED、LOADING：引擎没有对应步骤，因为浏览器请求时由原始 xhr 自己上报。
          if (readyState >= 2) {
              xhrProxy.status = state.status;
              xhrProxy.statusText = state.statusText;
              if (typeof state.responseURL === 'string') {
                  xhrProxy.responseURL = state.responseURL;
              }
              if (state.headers) {
                  xhr.resHeader = lowerCaseHeaders(state.headers);
              }
          }
          xhrProxy.readyState = readyState;
          triggerListener(xhr, eventReadyStateChange);
          if (readyState === 3) {
              // [EN] `progress` is not one of the engine's events: its callbacks and listeners are on the origin xhr.
              // [CN] `progress` 不在引擎的事件列表里：它的回调与监听都在原始 xhr 上。
              var progress = void 0;
              if (typeof (Event) === 'function') {
                  progress = new Event('progress');
              }
              else {
                  progress = document.createEvent('Event');
                  progress.initEvent('progress', false, true);
              }
              xhr.dispatchEvent(progress);
          }
      };
      /**
       * [EN] The request is over for the page: no later message of native code reaches it.
       * [CN] 对页面而言请求已结束：之后原生的消息不再送达。
       */
      _CYLJSBridgeXHR.forget = function (record) {
          delete _CYLJSBridgeXHR.cache[record.id];
          if (_CYLJSBridgeXHR.unProxyWhenIdle && Object.keys(_CYLJSBridgeXHR.cache).length === 0) {
              _CYLJSBridgeXHR.enableAjaxHook(false);
          }
          var state = requestState(record.config);
          state.done = true;
          if (state.timer) {
              clearTimeout(state.timer);
              state.timer = null;
          }
      };
      /**
       * [EN] The answer of a request whose xhr was opened again: it is over, but not by `forget`, since with a switch-off waiting
       *      that would take the hook off between the page's `open` and its `send`.
       * [CN] xhr 已被重新 open 的请求的应答：该请求结束，但不用 `forget`，否则在有等待中的关闭时，会在页面的 `open` 与 `send` 之间卸载 hook。
       */
      _CYLJSBridgeXHR.dropReplaced = function (record) {
          var state = requestState(record.config);
          state.done = true;
          if (state.timer) {
              clearTimeout(state.timer);
              state.timer = null;
          }
          _CYLJSBridgeXHR.deleteObject(record.id);
      };
      /**
       * 删除已经已经处理过的请求
       */
      _CYLJSBridgeXHR.deleteObject = function (id) {
          if (_CYLJSBridgeXHR.cache[id]) {
              delete _CYLJSBridgeXHR.cache[id];
          }
      };
      /**
       * 安装 AJAX Proxy
       * [EN] The engine is ajax-hook 3.1.0 with its open issues and pull requests applied (the folder `cyl-ajax-hook`),
       *      also reachable for the page as `window._CYLJSBridgeAjaxProxy` ({hook, proxy, version}).
       * [CN] 引擎为 ajax-hook 3.1.0 并应用了其未关闭的 issue 与 PR（即 `cyl-ajax-hook` 文件夹），页面也可通过
       *      `window._CYLJSBridgeAjaxProxy`（{hook, proxy, version}）使用。
       */
      _CYLJSBridgeXHR.setupHook = function () {
          window._CYLJSBridgeAjaxProxy = {
              hook: hook,
              proxy: proxy,
              version: version
          };
          // [EN] Registered before the page's own listeners, in the capture phase: their requests are not among the old ones.
          // [CN] 在页面自己的监听器之前、于捕获阶段注册：它们发出的请求不会混入旧请求。
          if (typeof window.addEventListener === 'function') {
              window.addEventListener('pageshow', _CYLJSBridgeXHR.onPageShow, true);
          }
      };
      /**
       * [EN] A page shown again from the back/forward cache: each request still open ends with `error`, as in a browser.
       *      Native code cancels them where it knows that the page was left; elsewhere the `abort` sent here does (not for
       *      keepalive requests). An id it does not know does nothing.
       * [CN] 从后退/前进缓存中重新显示的页面：仍未结束的请求以 `error` 结束，与浏览器一致。原生在得知页面离开时会取消它们；
       *      否则由这里发送的 `abort` 取消（keepalive 请求除外）。原生不认识的 id 不产生任何动作。
       */
      _CYLJSBridgeXHR.onPageShow = function (event) {
          if (!event || event.persisted !== true) {
              return;
          }
          // [EN] All are forgotten before the first event: a request its handler sends is a new one.
          // [CN] 在第一个事件之前全部移除：事件处理函数里发出的请求是新请求。
          var left = Object.keys(_CYLJSBridgeXHR.cache).map(function (id) { return _CYLJSBridgeXHR.cache[id]; });
          left.forEach(function (record) { return _CYLJSBridgeXHR.forget(record); });
          left.forEach(function (record) {
              // [EN] Unless a handler opened this xhr again. [CN] 除非某个处理函数重新 open 了该 xhr。
              if (record.xhr.config !== record.config) {
                  return;
              }
              try {
                  finishWithError(record.xhr, eventError);
              }
              catch (error) {
                  // [EN] A throwing handler of the page must not leave the others waiting; the page still sees it.
                  // [CN] 页面处理函数抛出异常时不能让其他请求一直等待；页面仍能看到该异常。
                  setTimeout(function () { throw error; });
              }
          });
          // [EN] After the events: a bridge call that throws does not keep them from the page. [CN] 放在事件之后：桥调用抛出异常时页面仍收到事件。
          left.forEach(function (record) {
              if (!record.handler.xhrProxy.cylKeepalive) {
                  window.CYLJSBridge.call(_CYLJSBridgeXHR.moduleName, 'abort', { "id": record.id });
              }
          });
      };
      /**
       * [EN] A request the bridge leaves to the origin xhr (`onFilter`): native code cannot read a `blob:` URL of the
       *      page, and a `data:` URL needs no network.
       * [CN] 桥接交还给原始 xhr 的请求（`onFilter`）：原生无法读取页面的 `blob:` URL，`data:` URL 不需要网络。
       */
      _CYLJSBridgeXHR.isLeftToThePage = function (url) {
          if (/^\s*(blob|data):/i.test(String(url))) {
              return true;
          }
          if (_CYLJSBridgeXHR.isUnanswerableFrame()) {
              return true;
          }
          // [EN] Only http and https go to native code (a URLSession cannot answer another scheme): a page of a custom
          //      scheme such as an offline package (`cyl-offline://`) keeps its own requests. [CN] 只有 http 与 https
          //      交给原生（URLSession 无法应答其他 scheme）：自定义 scheme 的页面（例如离线包 `cyl-offline://`）自己发请求。
          try {
              return !/^https?:$/i.test(new URL(String(url), document.baseURI).protocol);
          }
          catch (e) {
              return false;
          }
      };
      /**
       * [EN] A frame whose requests native code cannot serve, where it cannot answer a frame directly (HarmonyOS): an opaque
       *      (sandboxed) frame gets no passed-on answer; where only the top page is served (`__CYLAjaxTopOnly`), neither does a
       *      frame of another origin.
       * [CN] 原生无法直接应答 frame 时（鸿蒙），原生服务不了其请求的 frame：不透明（沙箱）frame 收不到转发的应答；仅服务顶层
       *      页面时（`__CYLAjaxTopOnly`），其他源的 frame 同样如此。
       *      [EN] There an `about:` frame counts too: native code sees only that address, not whose origin it has.
       *      [CN] 此时 `about:` frame 同样算在内：原生只能看到该地址，无法得知它的源。
       */
      // [EN] Read once, at injection: a page global named `origin` replaces the browser's. [CN] 注入时读取一次：页面名为 `origin` 的全局变量会覆盖浏览器的值。
      _CYLJSBridgeXHR.pageOrigin = typeof window !== 'undefined' ? window.origin : undefined;
      _CYLJSBridgeXHR.isUnanswerableFrame = function () {
          var native = window.CYLJSBridgeNative;
          if (window === window.top || !native || typeof native.addEventListener === 'function') {
              return false;
          }
          if (_CYLJSBridgeXHR.pageOrigin === 'null' || window.location.protocol === 'about:') {
              return true;
          }
          if (!window.__CYLAjaxTopOnly) {
              return false;
          }
          try {
              return window.top.location.origin !== window.location.origin;
          }
          catch (e) {
              return true;
          }
      };
      /**
       * [EN] The address for native code: as the page wrote it, except one that is not ASCII, which the web view's parser
       *      turns into what a browser would request (a punycode host). One it cannot parse stays, for native to refuse.
       *      An `about:` frame has no address to resolve against natively: it sends the one its base address gives.
       * [CN] 交给原生的地址：保持页面原文；含非 ASCII 字符的由 WebView 的解析器转成浏览器实际请求的形式（punycode 主机）。
       *      无法解析的保持原样，由原生拒绝。`about:` frame 没有可供原生解析的地址：按其基址解析后发送。
       */
      _CYLJSBridgeXHR.addressToSend = function (url) {
          var text = String(url);
          // [EN] A `<base href>` changes what a relative address means, and native code only knows the page's address.
          // [CN] `<base href>` 改变相对地址的含义，而原生只知道页面地址。
          var based = document.querySelector && document.querySelector('base[href]');
          if (!based && window.location.protocol !== 'about:' && !/[\u0080-\uFFFF]/.test(text)) {
              return text;
          }
          try {
              // [EN] `document.baseURI` keeps a `user:password@` of the base. [CN] `document.baseURI` 保留 base 中的 `user:password@`。
              var base = new URL(document.baseURI);
              base.username = '';
              base.password = '';
              return new URL(text, base.href).href;
          }
          catch (e) {
              return text;
          }
      };
      /**
       * [EN] Called in `send` of an asynchronous request the bridge takes over: the upload of a body of a known size starts.
       * [CN] 在桥接接管的异步请求的 `send` 中调用：大小已知的 body 开始上传。
       */
      _CYLJSBridgeXHR.startUpload = function (config, xhrProxy) {
          var state = requestState(config);
          // [EN] Once: a `send` again without `open` starts nothing. [CN] 只一次：未重新 `open` 的再次 `send` 不开始任何上传。
          if (state.upload !== undefined || state.id !== undefined || state.done || /^(get|head)$/i.test(String(config.method))) {
              return;
          }
          var size = uploadSize(config.body);
          if (size === null) {
              return;
          }
          state.upload = { size: size };
          fireUpload(xhrProxy.xhr, 'loadstart', size);
      };
      /**
       * [EN] Hands one request to native code. Called by the engine after the page called `send`.
       * [CN] 把一次请求交给原生。页面调用 `send` 之后由引擎调用。
       */
      _CYLJSBridgeXHR.sendToNative = function (config, handler) {
          var xhr = handler.xhr;
          var xhrProxy = handler.xhrProxy;
          var state = requestState(config);
          // [EN] `send` again without `open`: the request is already with native code. [CN] 未重新 `open` 又 `send`：请求已交给原生。
          if (state.id !== undefined) {
              return;
          }
          if (state.aborted) { // [EN] aborted between `send` and now [CN] 在 `send` 之后、此刻之前已被中止
              return;
          }
          if (xhr.config !== config) { // [EN] opened again since [CN] 此后又被 open
              return;
          }
          var id = _CYLJSBridgeXHR.globalId++; // 请求 id 计数加 1；同一个 xhr 再次发送时使用新的 id
          var record = { id: id, xhr: xhr, handler: handler, config: config };
          state.id = id;
          _CYLJSBridgeXHR.cache[id] = record;
          // [EN] The earlier request of an xhr that was opened again is over. After the new record is in the cache, so that a
          //      waiting switch-off does not take the hook off here. [CN] 被重新 open 的 xhr 的旧请求到此结束。在新记录进入缓存之后处理，
          //      使等待中的关闭不会在此卸载 hook。
          Object.keys(_CYLJSBridgeXHR.cache).map(function (key) { return _CYLJSBridgeXHR.cache[key]; }).forEach(function (old) {
              if (old !== record && old.xhr === xhr) {
                  _CYLJSBridgeXHR.forget(old);
                  window.CYLJSBridge.call(_CYLJSBridgeXHR.moduleName, 'abort', { "id": old.id });
              }
          });
          // [EN] `open(method, url)` without the third argument is an asynchronous request.
          // [CN] `open(method, url)` 不传第三个参数时是异步请求。
          var requestAsync = config.async !== false;
          var timeout = requestAsync ? (Number(xhrProxy.timeout) || 0) : 0;
          state.timeout = timeout;
          var opened = {
              "id": id,
              "method": config.method,
              "url": state.url,
              "scheme": window.location.protocol,
              "host": window.location.hostname,
              "port": window.location.port,
              "href": state.href,
              "referer": refererOfPage(state.url, xhrProxy.cylReferrerPolicy, xhrProxy.cylReferrer),
              "useragent": navigator.userAgent,
              "async": requestAsync,
              "withCredentials": !!config.withCredentials
          };
          // [EN] `fetch(…, {keepalive: true})`: native code does not cancel it when the page is left.
          // [CN] `fetch(…, {keepalive: true})`：页面离开时原生不取消该请求。
          if (xhrProxy.cylKeepalive) {
              opened["keepalive"] = true;
          }
          window.CYLJSBridge.call(_CYLJSBridgeXHR.moduleName, 'open', opened);
          for (var headerName in config.headers) {
              window.CYLJSBridge.call(_CYLJSBridgeXHR.moduleName, 'setRequestHeader', {
                  "id": id,
                  "headerName": headerName,
                  "headerValue": config.headers[headerName]
              });
          }
          if (state.mimeType) {
              window.CYLJSBridge.call(_CYLJSBridgeXHR.moduleName, 'overrideMimeType', {
                  "id": id,
                  "mimetype": state.mimeType
              });
          }
          if (timeout > 0) {
              // [EN] `xhr.timeout` counts the whole request, so the timer runs here; native code gets the value too and
              //      does not give up earlier.
              // [CN] `xhr.timeout` 计的是整个请求的时间，因此计时器放在这里；该值也会传给原生，使其不会更早放弃。
              state.timer = setTimeout(function () {
                  state.timer = null;
                  if (state.done) {
                      return;
                  }
                  // [EN] Opened again: `forget` could take the hook off before the page's `send`. [CN] 已重新 open：`forget` 可能在页面 `send` 之前卸载 hook。
                  if (xhr.config === config) {
                      _CYLJSBridgeXHR.forget(record);
                  }
                  else {
                      _CYLJSBridgeXHR.dropReplaced(record);
                  }
                  // [EN] `timedOut`: to the app's handler this is a failure, not the page's abort. [CN] `timedOut`：对 App 的处理器而言这是失败，而不是页面中止。
                  window.CYLJSBridge.call(_CYLJSBridgeXHR.moduleName, 'abort', { "id": id, "timedOut": true });
                  if (xhr.config === config) {
                      finishWithError(xhr, eventTimeout);
                  }
              }, timeout);
          }
          var body = config.body;
          var bodyRequest = {
              id: id,
              bodyType: "String",
              value: null,
              timeout: timeout,
              responseType: xhrProxy.responseType || ""
          };
          function sendBody(bodyRequest, requestAsync) {
              if (requestAsync === void 0) { requestAsync = true; }
              /*
                  ajax 同步请求只支持纯文本数据，不支持 Blob 和 FormData 数据。
                  如果要支持的话，必须使用 FileReaderSync 对象，但是该对象只在 workers 里可用，
                  因为在主线程里进行同步 I/O 操作可能会阻塞用户界面。
                  https://developer.mozilla.org/zh-CN/docs/Web/API/FileReaderSync
              */
              // [EN] aborted, timed out or opened again while the body was read [CN] 读取 body 期间已中止、超时或被重新 open
              if (state.done) {
                  return;
              }
              if (xhr.config !== config) {
                  // [EN] Native code has an opened request that will not be sent. Not `forget`: with a switch-off waiting that would take
                  //      the hook off between the page's `open` and its `send`. [CN] 原生有一个已 open 而不会发送的请求。不用 `forget`：
                  //      若有等待中的关闭，会在页面的 `open` 与 `send` 之间卸载 hook。
                  state.done = true;
                  _CYLJSBridgeXHR.deleteObject(id);
                  window.CYLJSBridge.call(_CYLJSBridgeXHR.moduleName, 'abort', { "id": id });
                  return;
              }
              if (requestAsync) { // 异步 send 请求
                  window.CYLJSBridge.call(_CYLJSBridgeXHR.moduleName, 'send', bodyRequest);
                  return;
              }
              // 同步 send 请求
              var response = window.CYLJSBridge.syncCall(_CYLJSBridgeXHR.moduleName, 'send', bodyRequest);
              // 处理请求回来的结果
              // [EN] No answer (a refused prompt, a request native code no longer has) is an error, not silence.
              // [CN] 没有应答（prompt 被拒绝、原生已无此请求）按错误结束，而不是无声无息。
              _CYLJSBridgeXHR.setProperties(response || { id: bodyRequest.id, readyState: 4, status: 0, statusText: '', errorType: 'error' });
          }
          // [EN] A Blob or a file of the body cannot be read: the request is not sent and ends with `error`.
          // [CN] body 中的 Blob 或文件无法读取：不发送请求，以 `error` 结束。
          function bodyFailed() {
              if (state.done) {
                  return;
              }
              var reopened = xhr.config !== config;
              if (reopened) {
                  state.done = true;
                  _CYLJSBridgeXHR.deleteObject(id);
              }
              else {
                  _CYLJSBridgeXHR.forget(record);
              }
              window.CYLJSBridge.call(_CYLJSBridgeXHR.moduleName, 'abort', { "id": id });
              if (!reopened) {
                  finishWithError(xhr, eventError);
              }
          }
          if (body === undefined || body === null) {
              bodyRequest.value = null;
          }
          else if (typeof Document !== 'undefined' && body instanceof Document) {
              // [EN] A Document is sent as its serialised markup. [CN] Document 以序列化后的标记发送。
              bodyRequest.value = new XMLSerializer().serializeToString(body);
          }
          else if (ArrayBuffer.isView(body)) { // FIX: issue #82 [EN] typed array / DataView [CN] 类型化数组 / DataView
              bodyRequest.bodyType = "ArrayBuffer";
              bodyRequest.value = CYLJSBridgeUtil.convertArrayBufferToBase64(CYLJSBridgeUtil.convertArrayBufferViewToArrayBuffer(body));
          }
          else if (typeof URLSearchParams !== 'undefined' && body instanceof URLSearchParams) {
              // [EN] URLSearchParams: a form-urlencoded string. [CN] URLSearchParams：form-urlencoded 字符串。
              bodyRequest.formEnctype = "application/x-www-form-urlencoded";
              bodyRequest.value = body.toString();
          }
          else if (body instanceof ArrayBuffer) { // 说明是 ArrayBuffer，转成 base64
              bodyRequest.bodyType = "ArrayBuffer";
              bodyRequest.value = CYLJSBridgeUtil.convertArrayBufferToBase64(body);
          }
          else if (body instanceof Blob) { // 说明是 Blob，转成 base64
              bodyRequest.bodyType = "Blob";
              var fileReader = new FileReader();
              fileReader.onload = function (ev) {
                  var base64 = ev.target.result;
                  bodyRequest.value = base64;
                  sendBody(bodyRequest);
              };
              fileReader.onerror = bodyFailed;
              fileReader.readAsDataURL(body);
              return;
          }
          else if (body instanceof FormData) { // 说明是表单
              bodyRequest.bodyType = "FormData";
              bodyRequest.formEnctype = "multipart/form-data";
              CYLJSBridgeUtil.convertFormDataToJson(body, function (json) {
                  bodyRequest.value = json;
                  sendBody(bodyRequest);
              }, bodyFailed);
              return;
          }
          else { // 说明是字符串或者json
              bodyRequest.value = body;
          }
          sendBody(bodyRequest, requestAsync);
      };
      /**
       * [EN] `abort` and `overrideMimeType` of a request native code sends. The engine has no hook for them; its
       *      prototype is made so that a method put on `XMLHttpRequest.prototype` after hooking runs (#133).
       * [CN] 由原生发送的请求的 `abort` 与 `overrideMimeType`。引擎没有它们的 hook；引擎的原型保证 hook 之后放到
       *      `XMLHttpRequest.prototype` 上的方法会被执行（#133）。
       */
      _CYLJSBridgeXHR.patchPrototype = function () {
          var hookedPrototype = window.XMLHttpRequest.prototype;
          var engineAbort = hookedPrototype.abort;
          var engineOverrideMimeType = hookedPrototype.overrideMimeType;
          // [EN] The request of this proxy xhr when native code sends it, else null (not opened, or left to the page).
          // [CN] 该代理 xhr 由原生发送时返回其请求配置，否则返回 null（未 open，或交还给页面）。
          function nativeConfig(xhrProxy) {
              var xhr = xhrProxy && xhrProxy.xhr;
              return (_CYLJSBridgeXHR.unProxy && xhr && xhr.config && !xhr.bypass) ? xhr.config : null;
          }
          hookedPrototype.abort = function () {
              var config = nativeConfig(this);
              if (!config) {
                  return engineAbort.apply(this, arguments);
              }
              var state = requestState(config);
              // [EN] Only a request in flight has something to abort: `send` was called (the engine then sets
              //      `config.body`) and no result has reached the page.
              // [CN] 只有进行中的请求才需要中止：已调用 `send`（引擎此时会设置 `config.body`）且结果尚未到达页面。
              if (!('body' in config) || state.done || state.aborted) {
                  return;
              }
              state.aborted = true;
              var record = _CYLJSBridgeXHR.cache[state.id];
              if (record) {
                  _CYLJSBridgeXHR.forget(record);
                  window.CYLJSBridge.call(_CYLJSBridgeXHR.moduleName, 'abort', { "id": state.id });
              }
              state.done = true;
              finishWithError(this.xhr, eventAbort);
              // [EN] After the events of an abort the state is UNSENT. [CN] abort 的事件之后状态为 UNSENT。
              this.readyState = 0;
          };
          hookedPrototype.overrideMimeType = function (mime) {
              // [EN] It holds across `open`, so it is kept on the xhr for the requests opened later. [CN] 它在 `open` 之后仍然有效，因此保存在 xhr 上供之后打开的请求使用。
              this.cylMimeType = mime;
              var config = nativeConfig(this);
              if (!config) {
                  return engineOverrideMimeType.apply(this, arguments);
              }
              requestState(config).mimeType = mime;
          };
      };
      /**
       * 是否开启 ajax hook
       */
      _CYLJSBridgeXHR.enableAjaxHook = function (enable) {
          if (!enable) {
              // [EN] Requests in flight finish first: after `unProxy` the proxy xhr reads the (never opened) origin xhr, so
              //      a request sent just before the switch-off would end as status 0. [CN] 进行中的请求先完成：`unProxy` 之后
              //      代理 xhr 读取的是（从未 open 的）原始 xhr，紧挨关闭之前发出的请求会以 status 0 结束。
              if (Object.keys(_CYLJSBridgeXHR.cache).length > 0 || window.cylPendingSends > 0) {
                  _CYLJSBridgeXHR.unProxyWhenIdle = true;
                  return;
              }
              _CYLJSBridgeXHR.unProxyWhenIdle = false;
              if (_CYLJSBridgeXHR.unProxy) {
                  var unProxy = _CYLJSBridgeXHR.unProxy;
                  _CYLJSBridgeXHR.unProxy = null;
                  unProxy();
              }
              return;
          }
          _CYLJSBridgeXHR.unProxyWhenIdle = false;
          if (_CYLJSBridgeXHR.unProxy) { // Avoid double hook
              return;
          }
          /**
           * https://developer.mozilla.org/zh-CN/docs/Web/API/XMLHttpRequest
           *
           * 1、hook 之后，每个 XMLHttpRequest 代理对象里面都会对应一个真正的 XMLHttpRequest 对象。
           * 2、onFilter 返回 false 的请求交还给真正的 XMLHttpRequest，不经过原生。
           * 3、其余请求在 send 之后进入 onRequest：真正的 XMLHttpRequest 不会被 open，请求由原生发送，
           *    结果经 setProperties 回到 handler.resolve / handler.reject。
           **/
          var result = proxy({
              onFilter: function (config) {
                  if (_CYLJSBridgeXHR.isLeftToThePage(config.url)) {
                      return false;
                  }
                  // [EN] As a browser: the address is that of `open`, a later route change does not move it.
                  // [CN] 与浏览器一致：地址以 `open` 时为准，之后的路由变化不影响它。
                  var state = requestState(config);
                  state.href = window.location.href;
                  state.url = _CYLJSBridgeXHR.addressToSend(config.url);
                  var opened = config.xhr && config.xhr.getProxy && config.xhr.getProxy();
                  if (opened && opened.cylMimeType !== undefined) {
                      state.mimeType = opened.cylMimeType;
                  }
                  return true;
              },
              onSend: function (config, xhrProxy) {
                  _CYLJSBridgeXHR.startUpload(config, xhrProxy);
              },
              onRequest: function (config, handler) {
                  _CYLJSBridgeXHR.sendToNative(config, handler);
              }
          }, window);
          _CYLJSBridgeXHR.unProxy = result.unProxy;
          _CYLJSBridgeXHR.patchPrototype();
      };
      return _CYLJSBridgeXHR;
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
          CYLJSBridgeConfig.relaysPageSwitch = false;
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
              // [EN] Only a native side that has called with the second argument (iOS) takes part in this relay: another
              // [EN] platform (Android) calls with one argument and the hook is switched directly.
              // [CN] 只有调用过带第二个参数的原生端（iOS）才参与此转发：其他平台（Android）以一个参数调用，直接切换 hook。
              if (fromNative) {
                  CYLJSBridgeConfig.relaysPageSwitch = true;
              }
              else if (CYLJSBridgeConfig.relaysPageSwitch) {
                  window.CYLJSBridge.call(_CYLJSBridgeXHR.moduleName, 'setAjaxHookEnabled', { enable: enable ? 1 : 0 });
                  return;
              }
              if (enable) {
                  CYLJSBridgeConfig.ajaxHook = true;
                  window._CYLJSBridgeXHR.enableAjaxHook(true);
                  enableFetchHook(true);
              }
              else {
                  CYLJSBridgeConfig.ajaxHook = false;
                  window._CYLJSBridgeXHR.enableAjaxHook(false);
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
      CYLJSBridgeIframe.addAjaxMessageListener();
      // 安装 formData hook
      _CYLJSBridgeFormData.setupHook();
      // 安装 cookie hook
      _CYLJSBridgeCOOKIE.setupHook();
      // 安装 ajax hook
      _CYLJSBridgeXHR.setupHook();
      // JSBridge 安装完毕
      window.CYLJSBridgeConfig.bridgeReady();
  };
  init();
  var indexold = window.CYLJSBridge;

  return indexold;

}));

;
/*
 * [EN] Injected after the Ajax hook script (CYLJSBridgeAJAXHook.js of the iOS core) on a platform whose native side
 *      has the module "ajax": Android with CYLJSBridgeConfig(enableAjaxHook = true). The Cookie hooks stay off, as
 *      in CYLJSBridgeTail.js (the web view shares its cookie store with the app, and the native module reads and
 *      saves cookies there). The Ajax hook is turned on: XMLHttpRequest and fetch of the page are sent by native code.
 * [CN] 在原生端具备 "ajax" 模块的平台上（Android，CYLJSBridgeConfig(enableAjaxHook = true)），于 Ajax hook 脚本
 *      （iOS 核心的 CYLJSBridgeAJAXHook.js）之后注入。Cookie hook 与 CYLJSBridgeTail.js 一样保持关闭（WebView 与 App
 *      共用 Cookie 存储，原生模块在其中读写 Cookie）。Ajax hook 被开启：页面的 XMLHttpRequest 与 fetch 由原生代码发送。
 */
/*
 * [EN] Page rules (`ajaxHookIncludedPageRules` / `ajaxHookExcludedPageRules`): when they are not the default, native code
 *      puts `window.__CYLAjaxPageRules={included,excluded}` in front of this script. A frame outside them is not hooked and
 *      keeps its own XMLHttpRequest and fetch. Native code checks every request against the same rules again. The
 *      matching is that of `allowedOriginRules`, over the frame's origin (`window.origin`; a file: page: its address).
 * [CN] 页面规则（`ajaxHookIncludedPageRules` / `ajaxHookExcludedPageRules`）：非默认值时，原生在本脚本前放置
 *      `window.__CYLAjaxPageRules={included,excluded}`。规则之外的 frame 不安装 hook，保留自身的 XMLHttpRequest 与 fetch。
 *      原生端会用相同规则再次检查每个请求。匹配方式与 `allowedOriginRules` 相同，对象为 frame 的源（`window.origin`；file: 页面取其地址）。
 */
(function () {
  var rules = window.__CYLAjaxPageRules;
  if (rules !== undefined) {
    delete window.__CYLAjaxPageRules;
  }

  function parse(text) {
    var separator = text.indexOf('://');
    if (separator <= 0) return null;
    var scheme = text.slice(0, separator).toLowerCase();
    var authority = text.slice(separator + 3).split(/[/?#]/)[0];
    authority = authority.slice(authority.lastIndexOf('@') + 1);
    var host = authority;
    var port = -1;
    if (scheme === 'http' || scheme === 'ws') port = 80;
    else if (scheme === 'https' || scheme === 'wss') port = 443;
    var bracket = authority.indexOf(']:');
    var colon = authority.lastIndexOf(':');
    if (authority.charAt(0) === '[') colon = bracket < 0 ? -1 : bracket + 1;
    if (colon >= 0) {
      host = authority.slice(0, colon);
      var digits = authority.slice(colon + 1);
      if (!/^\d+$/.test(digits)) return null;
      port = Number(digits);
    }
    return { scheme: scheme, host: host.toLowerCase(), port: port };
  }

  function matches(list, origin) {
    if (list.indexOf('*') >= 0) return true;
    if (origin === null) return false;
    return list.some(function (rule) {
      var pattern = parse(rule);
      if (pattern === null || pattern.scheme !== origin.scheme) return false;
      if (pattern.host === '') return true;
      if (pattern.port !== origin.port) return false;
      if (pattern.host.indexOf('*.') !== 0) return pattern.host === origin.host;
      var suffix = pattern.host.slice(1);
      return origin.host.length > suffix.length && origin.host.slice(-suffix.length) === suffix;
    });
  }

  function hooked() {
    if (rules === undefined) return true;
    var address = window.location.protocol === 'file:' ? window.location.href : String(window.origin);
    // [EN] HarmonyOS native matches the frame's address; the origin here is "null" for a scheme of the app's own, and for a
    //      sandboxed page. A sandboxed http(s) frame stays unmatched: only the top page's address is surely its own.
    // [CN] 鸿蒙原生按 frame 地址匹配；对 App 自定义 scheme 与沙盒页面，这里的源为 "null"。沙盒的 http(s) frame 仍不匹配：
    //      只有顶层页面的地址一定是它自己的。
    var unmatched = window === window.top ? ['about:', 'data:', 'blob:'] : ['about:', 'data:', 'blob:', 'http:', 'https:'];
    if (address === 'null' && rules.matchOwnScheme && unmatched.indexOf(window.location.protocol) < 0) {
      address = window.location.href;
    }
    var origin = parse(address);
    return matches(rules.included, origin) && !(rules.excluded.length > 0 && matches(rules.excluded, origin));
  }

  if (window.CYLJSBridgeConfig) {
    window.CYLJSBridgeConfig.enableCookieSetHook(false);
    window.CYLJSBridgeConfig.enableCookieGetHook(false);
    if (hooked()) {
      var set = window.CYLJSBridgeConfig.enableAjaxHook;
      set(true);
      // [EN] A page's call switches this document at once; native is only told, for the app's `pageSwitchedHook`. A call with the second argument is the app's own.
      // [CN] 页面的调用立即切换本文档；原生端只被告知，用于 App 的 `pageSwitchedHook`。带第二个参数的调用来自 App。
      window.CYLJSBridgeConfig.enableAjaxHook = function (enable, fromNative) {
        set(enable);
        if (!fromNative) window.CYLJSBridge.call('ajax', 'setAjaxHookEnabled', { enable: enable ? 1 : 0 });
      };
    } else {
      // [EN] Native refuses this frame's requests: a page that turns the hook on itself would lose them all.
      // [CN] 原生会拒绝此 frame 的请求：页面若自行开启 hook，请求会全部失败。
      window.CYLJSBridgeConfig.enableAjaxHook = function () {};
    }
  }
})();
