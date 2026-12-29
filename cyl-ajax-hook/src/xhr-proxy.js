/*
 * author: wendux
 * email: 824783146@qq.com
 * source code: https://github.com/wendux/Ajax-hook
 */

import {hook, configEvent, events} from "./xhr-hook";

var eventLoad = events[0],
  eventLoadEnd = events[1],
  eventTimeout = events[2],
  eventError = events[3],
  eventReadyStateChange = events[4],
  eventAbort = events[5];


var prototype = 'prototype';

// Response state kept on the proxy xhr, cleared when the xhr is opened again.
var responseAttrs = ['readyState', 'status', 'statusText', 'response', 'responseText'];


export function proxy(proxy, win) {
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
    if (list[i].listener === listener) return i;
  }
  return -1;
}

function triggerListener(xhr, name) {
  var xhrProxy = xhr.getProxy();
  var callback = 'on' + name + '_';
  var event = configEvent({type: name}, xhrProxy);
  typeof xhrProxy[callback] === 'function' && xhrProxy[callback](event);
  var evt;
  if (typeof(Event) === 'function') {
    evt = new Event(name, {bubbles: false});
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
    triggerListener(xhr, (error && error.type) || eventError);
    triggerListener(xhr, eventLoadEnd);
  }
});

function makeHandler(next) {
  function sub(xhr, arg) {
    Handler.call(this, xhr, arg);
  }

  sub[prototype] = Object.create(Handler[prototype]);
  sub[prototype].next = next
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
    error = {config: xhr.config, error: error, type: errorType};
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
    }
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


  var { originXhr, unHook } =  hook({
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
      var config = xhr.config = {headers: {}};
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
    send: function (args, xhr) {
      var config = xhr.config
      if (!config) return;
      // Read from the proxy xhr: a value set while the origin xhr could not
      // take it (not opened yet, or done) is only kept there (#97).
      config.withCredentials = this.withCredentials
      config.body = args[0];
      if (intercepted(xhr)) {
        // In 'onRequest', we may call XHR's event handler, such as `xhr.onload`.
        // However, XHR's event handler may not be set until xhr.send is called in
        // the user's code, so we use `setTimeout` to avoid this situation
        var req = function () {
          onRequest(config, new RequestHandler(xhr, config));
        }
        // `sendNow` on the xhr: its callbacks are set already, and the page may be left before a timer runs.
        if (config.async === false || this.sendNow) {
          req()
        } else {
          setTimeout(req)
        }
        return true;
      }
    },
    setRequestHeader: function (args, xhr) {
      if (!xhr.config) return;
      // Collect request headers
      xhr.config.headers[args[0].toLowerCase()] = args[1];
      if (intercepted(xhr)) return true;
    },
    addEventListener: function (args, xhr) {
      // args = (type: string, listener: EventListener, options?: any)
      var _this = this;
      var type = args[0];
      if (events.indexOf(type) !== -1) {
        var listener = args[1];
        var options = args[2];
        if (!listener) return true;
        var list = getListeners(xhr, type);
        // The same listener is only added once, as the browser does.
        if (indexOfListener(list, listener) !== -1) return true;
        var target = getEventTarget(xhr);
        var wrapper = function (e) {
          var event = configEvent(e, _this);
          event.type = type;
          event.isTrusted = true;
          if (options && typeof options === 'object' && options.once) {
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
        list.push({listener: listener, wrapper: wrapper});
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
      var headers = xhr.resHeader
      if (headers) {
        var header = "";
        for (var key in headers) {
          header += key + ': ' + headers[key] + '\r\n';
        }
        return header;
      }
    },
    getResponseHeader: function (args, xhr) {
      var headers = xhr.resHeader
      if (headers) {
        return headers[(args[0] || '').toLowerCase()];
      }
    }
  }, win);

  return {
    originXhr,
    unProxy: unHook
  }
}
