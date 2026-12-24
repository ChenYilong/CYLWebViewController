(function webpackUniversalModuleDefinition(root, factory) {
	if(typeof exports === 'object' && typeof module === 'object')
		module.exports = factory();
	else if(typeof define === 'function' && define.amd)
		define([], factory);
	else {
		var a = factory();
		for(var i in a) (typeof exports === 'object' ? exports : root)[i] = a[i];
	}
})(this, function() {
return /******/ (function(modules) { // webpackBootstrap
/******/ 	// The module cache
/******/ 	var installedModules = {};
/******/
/******/ 	// The require function
/******/ 	function __webpack_require__(moduleId) {
/******/
/******/ 		// Check if module is in cache
/******/ 		if(installedModules[moduleId]) {
/******/ 			return installedModules[moduleId].exports;
/******/ 		}
/******/ 		// Create a new module (and put it into the cache)
/******/ 		var module = installedModules[moduleId] = {
/******/ 			i: moduleId,
/******/ 			l: false,
/******/ 			exports: {}
/******/ 		};
/******/
/******/ 		// Execute the module function
/******/ 		modules[moduleId].call(module.exports, module, module.exports, __webpack_require__);
/******/
/******/ 		// Flag the module as loaded
/******/ 		module.l = true;
/******/
/******/ 		// Return the exports of the module
/******/ 		return module.exports;
/******/ 	}
/******/
/******/
/******/ 	// expose the modules object (__webpack_modules__)
/******/ 	__webpack_require__.m = modules;
/******/
/******/ 	// expose the module cache
/******/ 	__webpack_require__.c = installedModules;
/******/
/******/ 	// identity function for calling harmony imports with the correct context
/******/ 	__webpack_require__.i = function(value) { return value; };
/******/
/******/ 	// define getter function for harmony exports
/******/ 	__webpack_require__.d = function(exports, name, getter) {
/******/ 		if(!__webpack_require__.o(exports, name)) {
/******/ 			Object.defineProperty(exports, name, {
/******/ 				configurable: false,
/******/ 				enumerable: true,
/******/ 				get: getter
/******/ 			});
/******/ 		}
/******/ 	};
/******/
/******/ 	// getDefaultExport function for compatibility with non-harmony modules
/******/ 	__webpack_require__.n = function(module) {
/******/ 		var getter = module && module.__esModule ?
/******/ 			function getDefault() { return module['default']; } :
/******/ 			function getModuleExports() { return module; };
/******/ 		__webpack_require__.d(getter, 'a', getter);
/******/ 		return getter;
/******/ 	};
/******/
/******/ 	// Object.prototype.hasOwnProperty.call
/******/ 	__webpack_require__.o = function(object, property) { return Object.prototype.hasOwnProperty.call(object, property); };
/******/
/******/ 	// __webpack_public_path__
/******/ 	__webpack_require__.p = "";
/******/
/******/ 	// Load entry module and return exports
/******/ 	return __webpack_require__(__webpack_require__.s = 3);
/******/ })
/************************************************************************/
/******/ ([
/* 0 */
/***/ (function(module, exports, __webpack_require__) {

"use strict";


Object.defineProperty(exports, "__esModule", {
  value: true
});

var _typeof = typeof Symbol === "function" && typeof Symbol.iterator === "symbol" ? function (obj) { return typeof obj; } : function (obj) { return obj && typeof Symbol === "function" && obj.constructor === Symbol && obj !== Symbol.prototype ? "symbol" : typeof obj; };

exports.configEvent = configEvent;
exports.hook = hook;
/*
 * author: wendux
 * email: 824783146@qq.com
 * source code: https://github.com/wendux/Ajax-hook
 */

var events = exports.events = ['load', 'loadend', 'timeout', 'error', 'readystatechange', 'abort'];

var OriginXhr = '__origin_xhr';

// Standard attributes of XMLHttpRequest. `for...in` does not list them when the
// page has already wrapped XMLHttpRequest with non-enumerable accessors
// (see #98, #105), so they are checked by name as well.
var standardAttrs = ['readyState', 'status', 'statusText', 'response', 'responseText', 'responseType', 'responseURL', 'responseXML', 'timeout', 'upload', 'withCredentials', 'onloadstart', 'onprogress'];
for (var n = 0; n < events.length; ++n) {
  standardAttrs.push('on' + events[n]);
}function isEventHandlerName(attr) {
  return attr.substring(0, 2) === 'on';
}

function configEvent(event, xhrProxy) {
  var e = {};
  for (var attr in event) {
    e[attr] = event[attr];
  } // xhrProxy instead
  e.target = e.currentTarget = xhrProxy;
  return e;
}

function hook(proxy, win) {
  win = win || window;
  var originXhr = win.XMLHttpRequest;
  // `originXhr` is cleared by unHook, the hooked class still needs the real one.
  var RealXhr = originXhr;

  var hooking = true;

  var HookXMLHttpRequest = function HookXMLHttpRequest() {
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
        if (xhr[key] === undefined) xhr[key] = null;
      } catch (e) {}
    }

    function define(attr) {
      if (attr === OriginXhr || defined[attr]) return;
      defined[attr] = true;
      var type = "";
      try {
        type = _typeof(xhr[attr]); // May cause exception on some browser
      } catch (e) {}
      // Event handlers are told apart by name: when the wrapped object already
      // holds a callback, `typeof` says "function" for them too (#130).
      if (type === "function" && !isEventHandlerName(attr)) {
        // Methods of the prototype are inherited from the hooked prototype,
        // so that a patch put on `XMLHttpRequest.prototype` later (monitoring
        // libraries do so) is not shadowed by a copy on the instance.
        if (prototypeMethods[attr]) return;
        // hookAjax methods of xhr, such as `open`、`send` ...
        // Defined, not assigned: an assignment may reach an accessor of the
        // native prototype and throw "Illegal invocation" (#130).
        Object.defineProperty(that, attr, {
          value: hookFunction(attr),
          writable: true,
          enumerable: true,
          configurable: true
        });
      } else {
        Object.defineProperty(that, attr, {
          get: getterFactory(attr),
          set: setterFactory(attr),
          enumerable: true,
          configurable: true
        });
      }
    }

    for (var attr in xhr) {
      define(attr);
    }for (var j = 0; j < standardAttrs.length; ++j) {
      if (standardAttrs[j] in xhr) define(standardAttrs[j]);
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
      type = _typeof(originPrototype[name]); // accessors throw on the prototype
    } catch (e) {}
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
      value: function value(obj) {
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
      if (hooking) {
        var v = this.hasOwnProperty(attr + "_") ? this[attr + "_"] : originValue;
        var attrGetterHook = (proxy[attr] || {})["getter"];
        return attrGetterHook && attrGetterHook(v, this) || v;
      } else {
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
            ret || typeof v === 'function' && v.call(that, e);
          };
        } else {
          //If the attribute isn't writable, generate proxy attribute
          var attrSetterHook = (hook || {})["setter"];
          v = attrSetterHook && attrSetterHook(v, that) || v;
          this[attr + "_"] = v;
          try {
            // Not all attributes of xhr are writable(setter may undefined).
            xhr[attr] = v;
          } catch (e) {}
        }
      } else {
        try {
          // A request still in flight after unHook may write a readonly
          // attribute such as `readyState` (#132).
          xhr[attr] = v;
        } catch (e) {}
      }
    };
  }

  // Hook methods of xhr.
  function hookFunction(fun) {
    return function () {
      var xhr = this && this[OriginXhr];
      if (!xhr) throw new TypeError('Illegal invocation');
      var args = [].slice.call(arguments);
      if (proxy[fun] && hooking) {
        var ret = proxy[fun].call(this, args, xhr);
        // If the proxy return value exists, return it directly,
        // otherwise call the function of xhr.
        if (ret) return ret;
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

/***/ }),
/* 1 */
/***/ (function(module, exports, __webpack_require__) {

"use strict";


Object.defineProperty(exports, "__esModule", {
  value: true
});
// Keep in sync with "version" in package.json (checked by test/unit.js).
var version = exports.version = '3.1.0';

/***/ }),
/* 2 */
/***/ (function(module, exports, __webpack_require__) {

"use strict";


Object.defineProperty(exports, "__esModule", {
  value: true
});

var _typeof = typeof Symbol === "function" && typeof Symbol.iterator === "symbol" ? function (obj) { return typeof obj; } : function (obj) { return obj && typeof Symbol === "function" && obj.constructor === Symbol && obj !== Symbol.prototype ? "symbol" : typeof obj; }; /*
                                                                                                                                                                                                                                                                               * author: wendux
                                                                                                                                                                                                                                                                               * email: 824783146@qq.com
                                                                                                                                                                                                                                                                               * source code: https://github.com/wendux/Ajax-hook
                                                                                                                                                                                                                                                                               */

exports.proxy = proxy;

var _xhrHook = __webpack_require__(0);

var eventLoad = _xhrHook.events[0],
    eventLoadEnd = _xhrHook.events[1],
    eventTimeout = _xhrHook.events[2],
    eventError = _xhrHook.events[3],
    eventReadyStateChange = _xhrHook.events[4],
    eventAbort = _xhrHook.events[5];

var prototype = 'prototype';

// Response state kept on the proxy xhr, cleared when the xhr is opened again.
var responseAttrs = ['readyState', 'status', 'statusText', 'response', 'responseText'];

function proxy(proxy, win) {
  win = win || window;
  return proxyAjax(proxy, win);
}

function trim(str) {
  return str.replace(/^\s+|\s+$/g, '');
}

function getEventTarget(xhr) {
  // A DocumentFragment is an EventTarget which is cheaper than an element.
  return xhr.watcher || (xhr.watcher = typeof document.createDocumentFragment === 'function' ? document.createDocumentFragment() : document.createElement('a'));
}

// Listeners added by `addEventListener`, by event type: [{listener, wrapper}]
function getListeners(xhr, type) {
  var all = xhr.listeners || (xhr.listeners = {});
  return all[type] || (all[type] = []);
}

function indexOfListener(list, listener) {
  for (var i = 0; i < list.length; ++i) {
    if (list[i].listener === listener) return i;
  }
  return -1;
}

function triggerListener(xhr, name) {
  var xhrProxy = xhr.getProxy();
  var callback = 'on' + name + '_';
  var event = (0, _xhrHook.configEvent)({ type: name }, xhrProxy);
  typeof xhrProxy[callback] === 'function' && xhrProxy[callback](event);
  var evt;
  if (typeof Event === 'function') {
    evt = new Event(name, { bubbles: false });
  } else {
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
    xhrProxy.statusText = response.statusText;
    xhrProxy.status = response.status;
    triggerListener(xhr, eventReadyStateChange);
    triggerListener(xhr, eventLoad);
    triggerListener(xhr, eventLoadEnd);
  },
  reject: function reject(error) {
    var xhrProxy = this.xhrProxy;
    var xhr = this.xhr;
    xhrProxy.readyState = 4;
    xhrProxy.status = 0;
    // Same order as the browser: readystatechange(4), then the error event.
    // Callers which only listen to `onreadystatechange` (eg. SockJS) would
    // wait forever otherwise (#88, #112, #134).
    triggerListener(xhr, eventReadyStateChange);
    triggerListener(xhr, error && error.type || eventError);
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
  var onFilter = proxy.onFilter,
      onRequest = proxy.onRequest,
      onResponse = proxy.onResponse,
      onError = proxy.onError;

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
      } catch (e) {
        console.warn(e);
      }
    }
    return response;
  };

  function handleResponse(xhr, xhrProxy) {
    var ret = {
      response: getResponseData(xhrProxy),
      status: xhrProxy.status,
      statusText: xhrProxy.statusText,
      config: xhr.config,
      headers: xhr.resHeader || xhr.getAllResponseHeaders().split('\r\n').reduce(function (ob, str) {
        if (str === "") return ob;
        var m = str.split(":");
        ob[m.shift()] = trim(m.join(':'));
        return ob;
      }, {})
    };
    var handler = new ResponseHandler(xhr, ret);
    if (!onResponse || xhr.bypass) return handler.resolve(ret);
    onResponse(ret, handler);
  }

  function onerror(xhr, xhrProxy, error, errorType) {
    error = { config: xhr.config, error: error, type: errorType };
    var handler = new ErrorHandler(xhr, error);
    if (onError && !xhr.bypass) {
      onError(error, handler);
    } else {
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
    } else if (xhr.readyState !== 4) {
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

  var _hook = (0, _xhrHook.hook)({
    onload: preventXhrProxyCallback,
    onloadend: preventXhrProxyCallback,
    onerror: errorCallback(eventError),
    ontimeout: errorCallback(eventTimeout),
    onabort: errorCallback(eventAbort),
    onreadystatechange: function onreadystatechange(xhr) {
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
        return true;
      }
    },
    send: function send(args, xhr) {
      var config = xhr.config;
      if (!config) return;
      // Read from the proxy xhr: a value set while the origin xhr could not
      // take it (not opened yet, or done) is only kept there (#97).
      config.withCredentials = this.withCredentials;
      config.body = args[0];
      if (intercepted(xhr)) {
        // In 'onRequest', we may call XHR's event handler, such as `xhr.onload`.
        // However, XHR's event handler may not be set until xhr.send is called in
        // the user's code, so we use `setTimeout` to avoid this situation
        var req = function req() {
          onRequest(config, new RequestHandler(xhr, config));
        };
        // `sendNow` on the xhr: its callbacks are set already, and the page may be left before a timer runs.
        config.async === false || this.sendNow ? req() : setTimeout(req);
        return true;
      }
    },
    setRequestHeader: function setRequestHeader(args, xhr) {
      if (!xhr.config) return;
      // Collect request headers
      xhr.config.headers[args[0].toLowerCase()] = args[1];
      if (intercepted(xhr)) return true;
    },
    addEventListener: function addEventListener(args, xhr) {
      // args = (type: string, listener: EventListener, options?: any)
      var _this = this;
      var type = args[0];
      if (_xhrHook.events.indexOf(type) !== -1) {
        var listener = args[1];
        var options = args[2];
        if (!listener) return true;
        var list = getListeners(xhr, type);
        // The same listener is only added once, as the browser does.
        if (indexOfListener(list, listener) !== -1) return true;
        var target = getEventTarget(xhr);
        var wrapper = function wrapper(e) {
          var event = (0, _xhrHook.configEvent)(e, _this);
          event.type = type;
          event.isTrusted = true;
          if (options && (typeof options === 'undefined' ? 'undefined' : _typeof(options)) === 'object' && options.once) {
            var index = indexOfListener(list, listener);
            if (index !== -1) list.splice(index, 1);
            target.removeEventListener(type, wrapper, false);
          }
          if (typeof listener === 'function') {
            listener.call(_this, event);
          } else if (typeof listener.handleEvent === 'function') {
            listener.handleEvent(event);
          }
        };
        list.push({ listener: listener, wrapper: wrapper });
        target.addEventListener(type, wrapper, false);
        return true;
      }
    },
    removeEventListener: function removeEventListener(args, xhr) {
      // args = (type: string, listener: EventListener, options?: any)
      var type = args[0];
      if (_xhrHook.events.indexOf(type) !== -1) {
        var list = getListeners(xhr, type);
        var index = indexOfListener(list, args[1]);
        if (index !== -1) {
          getEventTarget(xhr).removeEventListener(type, list[index].wrapper, false);
          list.splice(index, 1);
        }
        return true;
      }
    },
    getAllResponseHeaders: function getAllResponseHeaders(_, xhr) {
      var headers = xhr.resHeader;
      if (headers) {
        var header = "";
        for (var key in headers) {
          header += key + ': ' + headers[key] + '\r\n';
        }
        return header;
      }
    },
    getResponseHeader: function getResponseHeader(args, xhr) {
      var headers = xhr.resHeader;
      if (headers) {
        return headers[(args[0] || '').toLowerCase()];
      }
    }
  }, win),
      originXhr = _hook.originXhr,
      unHook = _hook.unHook;

  return {
    originXhr: originXhr,
    unProxy: unHook
  };
}

/***/ }),
/* 3 */
/***/ (function(module, exports, __webpack_require__) {

"use strict";


Object.defineProperty(exports, "__esModule", {
  value: true
});

var _xhrHook = __webpack_require__(0);

Object.defineProperty(exports, "hook", {
  enumerable: true,
  get: function get() {
    return _xhrHook.hook;
  }
});

var _xhrProxy = __webpack_require__(2);

Object.defineProperty(exports, "proxy", {
  enumerable: true,
  get: function get() {
    return _xhrProxy.proxy;
  }
});

var _version = __webpack_require__(1);

Object.defineProperty(exports, "version", {
  enumerable: true,
  get: function get() {
    return _version.version;
  }
});

/***/ })
/******/ ]);
});