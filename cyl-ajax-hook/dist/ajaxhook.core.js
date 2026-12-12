(function(e, a) { for(var i in a) e[i] = a[i]; }(window, /******/ (function(modules) { // webpackBootstrap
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
/* 2 */,
/* 3 */
/***/ (function(module, exports, __webpack_require__) {

"use strict";


Object.defineProperty(exports, "__esModule", {
  value: true
});
exports.ah = undefined;

var _xhrHook = __webpack_require__(0);

var _version = __webpack_require__(1);

/*
 * author: wendux
 * email: 824783146@qq.com
 * source code: https://github.com/wendux/Ajax-hook
 */

var ah = exports.ah = { hook: _xhrHook.hook, version: _version.version };

/***/ })
/******/ ])));