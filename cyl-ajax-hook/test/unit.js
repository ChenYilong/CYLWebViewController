/*
 * Unit tests which run in Node with a mock XMLHttpRequest:
 *
 *   node test/unit.js            // tests ./src
 *   node test/unit.js <srcDir>   // tests another copy of the sources
 *
 * The mock keeps the traits of the browser object the issues depend on:
 * attributes are accessors on the prototype, they throw "Illegal invocation"
 * for a foreign \`this\`, and the response attributes have no setter.
 */
'use strict';
var fs = require('fs');
var path = require('path');

var srcDir = path.resolve(process.argv[2] || path.join(__dirname, '..', 'src'));

function loadLibrary() {
  var code = ['xhr-hook.js', 'xhr-proxy.js', 'version.js'].map(function (name) {
    var file = path.join(srcDir, name);
    if (!fs.existsSync(file)) return '';
    return fs.readFileSync(file, 'utf8')
      .replace(/^import .*$/gm, '')
      .replace(/^export /gm, '');
  }).join('\n');
  code = '"use strict";\n' + code +
    '\nreturn {hook: hook, proxy: proxy, version: typeof version === "undefined" ? undefined : version};';
  var fakeDocument = {
    createDocumentFragment: function () { return new EventTarget(); },
    createElement: function () { return new EventTarget(); }
  };
  return new Function('window', 'document', code)({}, fakeDocument);
}

var lib = loadLibrary();

// ---------------------------------------------------------------- mock xhr

// url -> {status, body, headers} | 'error' | 'timeout' | 'pending'
var routes = {};

function createMockXhr() {
  var states = new WeakMap();

  function state(self) {
    var s = states.get(self);
    if (!s) throw new TypeError('Illegal invocation');
    return s;
  }

  function MockXhr() {
    states.set(this, {
      readyState: 0, status: 0, statusText: '', responseText: '', responseType: '',
      timeout: 0, withCredentials: false, headers: {}, resHeaders: {}, handlers: {},
      listeners: {}, sent: false, log: []
    });
  }

  function fire(self, type) {
    var s = state(self);
    var event = {type: type, target: self, currentTarget: self};
    var handler = s.handlers['on' + type];
    if (typeof handler === 'function') handler.call(self, event);
    (s.listeners[type] || []).slice().forEach(function (fn) { fn.call(self, event); });
  }

  function complete(self) {
    var s = state(self);
    if (!s.sent) return;
    var route = routes[s.url];
    if (route === 'pending') return;
    s.sent = false;
    if (route === 'error' || route === 'timeout' || !route) {
      s.readyState = 4;
      s.status = 0;
      fire(self, 'readystatechange');
      fire(self, route === 'timeout' ? 'timeout' : 'error');
      fire(self, 'loadend');
      return;
    }
    s.status = route.status;
    s.statusText = route.statusText || 'OK';
    s.resHeaders = route.headers || {'content-type': 'text/plain'};
    s.readyState = 2;
    fire(self, 'readystatechange');
    s.readyState = 3;
    fire(self, 'readystatechange');
    s.responseText = route.body;
    s.readyState = 4;
    fire(self, 'readystatechange');
    fire(self, 'load');
    fire(self, 'loadend');
  }

  var proto = MockXhr.prototype;

  function readonly(name, get) {
    Object.defineProperty(proto, name, {get: get, enumerable: true, configurable: true});
  }

  ['readyState', 'status', 'statusText', 'responseText'].forEach(function (name) {
    readonly(name, function () { return state(this)[name]; });
  });
  readonly('response', function () {
    var s = state(this);
    if (s.responseType === 'json') {
      try { return JSON.parse(s.responseText); } catch (e) { return null; }
    }
    return s.responseText;
  });
  readonly('responseURL', function () { return state(this).url || ''; });
  readonly('responseXML', function () { state(this); return null; });
  readonly('upload', function () { state(this); return null; });

  ['responseType', 'timeout'].forEach(function (name) {
    Object.defineProperty(proto, name, {
      get: function () { return state(this)[name]; },
      set: function (v) { state(this)[name] = v; },
      enumerable: true, configurable: true
    });
  });
  Object.defineProperty(proto, 'withCredentials', {
    get: function () { return state(this).withCredentials; },
    set: function (v) {
      var s = state(this);
      if (s.readyState !== 0 && s.readyState !== 1) {
        throw new Error("Failed to set the 'withCredentials' property on 'XMLHttpRequest': " +
          "The value may only be set if the object's state is UNSENT or OPENED.");
      }
      s.withCredentials = v;
    },
    enumerable: true, configurable: true
  });
  ['onreadystatechange', 'onload', 'onloadend', 'onerror', 'ontimeout', 'onabort',
    'onloadstart', 'onprogress'].forEach(function (name) {
    Object.defineProperty(proto, name, {
      get: function () { return state(this).handlers[name] || null; },
      set: function (v) { state(this).handlers[name] = typeof v === 'function' ? v : null; },
      enumerable: true, configurable: true
    });
  });

  var methods = {
    open: function (method, url, async) {
      var s = state(this);
      s.method = method; s.url = url; s.async = async !== false;
      s.headers = {}; s.sent = false; s.status = 0; s.responseText = '';
      s.log.push('open ' + url);
      s.readyState = 1;
      fire(this, 'readystatechange');
    },
    setRequestHeader: function (key, value) {
      var s = state(this);
      if (s.readyState !== 1) throw new Error('InvalidStateError');
      s.headers[key.toLowerCase()] = value;
    },
    send: function (body) {
      var s = state(this), self = this;
      if (s.readyState !== 1 || s.sent) throw new Error('InvalidStateError');
      s.sent = true; s.body = body;
      MockXhr.requests.push({url: s.url, method: s.method, headers: s.headers, body: body,
        withCredentials: s.withCredentials});
      if (s.async) setTimeout(function () { complete(self); }, 0); else complete(self);
    },
    abort: function () {
      var s = state(this);
      if (s.sent) {
        s.sent = false;
        s.readyState = 4;
        s.status = 0;
        fire(this, 'readystatechange');
        fire(this, 'abort');
        fire(this, 'loadend');
      }
      s.readyState = 0;
    },
    getAllResponseHeaders: function () {
      var h = state(this).resHeaders;
      return Object.keys(h).map(function (k) { return k + ': ' + h[k] + '\r\n'; }).join('');
    },
    getResponseHeader: function (name) {
      var h = state(this).resHeaders;
      name = String(name).toLowerCase();
      return name in h ? h[name] : null;
    },
    overrideMimeType: function () { state(this); },
    addEventListener: function (type, fn) {
      var s = state(this);
      var list = s.listeners[type] || (s.listeners[type] = []);
      if (fn && list.indexOf(fn) === -1) list.push(fn);
    },
    removeEventListener: function (type, fn) {
      var list = state(this).listeners[type] || [];
      var i = list.indexOf(fn);
      if (i !== -1) list.splice(i, 1);
    },
    dispatchEvent: function () { state(this); return true; }
  };
  Object.keys(methods).forEach(function (name) { proto[name] = methods[name]; });

  MockXhr.requests = [];
  return MockXhr;
}

function createWindow() {
  return {XMLHttpRequest: createMockXhr()};
}

// ------------------------------------------------------------------ helpers

function assert(cond, message) {
  if (!cond) throw new Error('assertion failed: ' + message);
}

function equal(actual, expected, message) {
  var a = JSON.stringify(actual), e = JSON.stringify(expected);
  if (a !== e) throw new Error('assertion failed: ' + message + '\n      expected ' + e + '\n      actual   ' + a);
}

// [EN] Waits for turns of the timer queue, not for milliseconds: the engine and the mock chain zero-delay timers, which run
//      in the order they were set, so this cannot overtake them on a slow machine (a fixed 20 ms wait could). 10 is well
//      above the longest chain.
// [CN] 按定时器队列的轮次等待，而不是按毫秒：引擎与模拟对象串联零延时定时器，它们按设置顺序执行，因此慢机器上本等待
//      也不会超过它们（固定等待 20 毫秒会）。10 轮远大于最长的链。
function wait() {
  var turns = 10;
  return new Promise(function (resolve) {
    (function turn() { if (turns-- === 0) resolve(); else setTimeout(turn, 0); })();
  });
}

var tests = [];

function test(name, fn) {
  tests.push({name: name, fn: fn});
}

routes['/ok'] = {status: 200, body: 'hello', headers: {'content-type': 'text/plain'}};
routes['/json'] = {status: 200, body: '{"a":1}', headers: {'content-type': 'application/json'}};
routes['/fail'] = 'error';
routes['/timeout'] = 'timeout';
routes['/pending'] = 'pending';

// -------------------------------------------------------------------- tests

test('proxy: onRequest, onResponse and the page callbacks all run', async function () {
  var win = createWindow();
  var calls = [];
  lib.proxy({
    onRequest: function (config, handler) {
      calls.push('request ' + config.url);
      config.headers.token = 'abc';
      handler.next(config);
    },
    onResponse: function (response, handler) {
      calls.push('response ' + response.status);
      response.response = response.response + ' world';
      handler.next(response);
    }
  }, win);
  var xhr = new win.XMLHttpRequest();
  var got = [];
  xhr.open('GET', '/ok');
  xhr.setRequestHeader('X-A', '1');
  xhr.onload = function (e) { got.push('onload ' + this.responseText + ' ' + (e.target === xhr)); };
  xhr.addEventListener('load', function (e) { got.push('listener ' + xhr.response + ' ' + e.type); });
  xhr.onloadend = function () { got.push('loadend ' + xhr.readyState + ' ' + xhr.status); };
  xhr.send();
  await wait();
  equal(calls, ['request /ok', 'response 200'], 'hooks');
  equal(got, ['onload hello world true', 'listener hello world load', 'loadend 4 200'], 'page callbacks');
  equal(win.XMLHttpRequest.prototype.constructor === win.XMLHttpRequest, true, 'constructor');
  var sent = lib.proxy({}, createWindow()).originXhr.requests;
  equal(sent.length, 0, 'fresh window has no requests');
});

test('#134 #88 #112 #33: a network error reaches onError and a readystatechange-only caller', async function () {
  var win = createWindow();
  var errors = [];
  lib.proxy({
    onError: function (err, handler) {
      errors.push(err.type + ' ' + err.config.url + ' ' + (err.error ? err.error.type : 'no event'));
      handler.next(err);
    }
  }, win);
  // SockJS style: only onreadystatechange is set.
  var xhr = new win.XMLHttpRequest();
  var seen = [];
  xhr.open('GET', '/fail');
  xhr.onreadystatechange = function () { seen.push(xhr.readyState + ':' + xhr.status); };
  xhr.send();
  await wait();
  equal(errors, ['error /fail error'], 'onError called once');
  equal(seen[seen.length - 1], '4:0', 'caller is told the request is done');
});

test('#88 #112: a network error reaches addEventListener callers when proxy has no onError', async function () {
  var win = createWindow();
  lib.proxy({onResponse: function (response, handler) { handler.next(response); }}, win);
  var xhr = new win.XMLHttpRequest();
  var seen = [];
  xhr.open('GET', '/fail');
  xhr.addEventListener('error', function (e) { seen.push(e.type); });
  xhr.addEventListener('loadend', function (e) { seen.push(e.type); });
  xhr.send();
  await wait();
  equal(seen, ['error', 'loadend'], 'error then loadend');
});

test('timeout reaches onError with type "timeout" without the page setting ontimeout', async function () {
  var win = createWindow();
  var errors = [];
  lib.proxy({onError: function (err, handler) { errors.push(err.type); handler.next(err); }}, win);
  var xhr = new win.XMLHttpRequest();
  var seen = [];
  xhr.open('GET', '/timeout');
  xhr.onloadend = function () { seen.push('loadend'); };
  xhr.send();
  await wait();
  equal(errors, ['timeout'], 'onError');
  equal(seen, ['loadend'], 'loadend');
});

test('#40 #29: a callback reset to null does not throw when the event fires', async function () {
  var win = createWindow();
  var hooked = [];
  lib.hook({onabort: function () { hooked.push('abort'); }}, win);
  var xhr = new win.XMLHttpRequest();
  xhr.open('GET', '/pending');
  xhr.onabort = function () {};
  xhr.onload = function () {};
  xhr.send();
  // jQuery resets its callbacks, then aborts.
  xhr.onabort = xhr.onload = null;
  xhr.abort();
  equal(hooked, ['abort'], 'hook still called');
});

test('#132: finishing a request after unProxy does not throw', async function () {
  var win = createWindow();
  var pending;
  var ret = lib.proxy({
    onResponse: function (response, handler) { pending = function () { handler.next(response); }; }
  }, win);
  var xhr = new win.XMLHttpRequest();
  xhr.open('GET', '/ok');
  xhr.send();
  await wait();
  assert(typeof pending === 'function', 'onResponse was called');
  ret.unProxy();
  pending();
});

test('#98 #105: a page which already wraps XMLHttpRequest with hidden accessors', async function () {
  var win = createWindow();
  var Native = win.XMLHttpRequest;
  // What ajax-hook 1.x (bundled by the page) does: non-enumerable accessors.
  win.XMLHttpRequest = function () {
    var real = this.xhr = new Native();
    var self = this;
    for (var attr in real) {
      (function (attr) {
        var type = '';
        try { type = typeof real[attr]; } catch (e) {}
        if (type === 'function') {
          self[attr] = function () { return real[attr].apply(real, arguments); };
        } else {
          Object.defineProperty(self, attr, {
            get: function () { return real[attr]; },
            set: function (v) {
              if (attr.indexOf('on') === 0 && typeof v === 'function') {
                real[attr] = function (e) { v.call(self, e); };
              } else {
                try { real[attr] = v; } catch (e) {}
              }
            }
          });
        }
      })(attr);
    }
  };
  var calls = [];
  lib.proxy({
    onRequest: function (config, handler) { calls.push('request'); handler.next(config); },
    onResponse: function (response, handler) {
      calls.push('response');
      response.response = 'changed';
      handler.next(response);
    }
  }, win);
  var xhr = new win.XMLHttpRequest();
  var got = [];
  xhr.open('GET', '/ok');
  xhr.onreadystatechange = function () {
    if (xhr.readyState === 4) got.push(xhr.status + ' ' + xhr.responseText);
  };
  xhr.send();
  await wait();
  equal(calls, ['request', 'response'], 'hooks');
  equal(got, ['200 changed'], 'page sees the changed response');
});

test('#130: a wrapped xhr which already holds callbacks does not throw "Illegal invocation"', async function () {
  var win = createWindow();
  var Native = win.XMLHttpRequest;
  var Wrapped = function () {
    var real = new Native();
    var cb = function () {};
    Object.defineProperty(this, 'onload', {get: function () { return cb; }, set: function (v) { cb = v; }, enumerable: true});
    Object.defineProperty(this, 'readyState', {get: function () { return real.readyState; }, enumerable: true});
    this.open = function () { return real.open.apply(real, arguments); };
  };
  Wrapped.prototype = Native.prototype;
  win.XMLHttpRequest = Wrapped;
  lib.hook({}, win);
  var xhr = new win.XMLHttpRequest();
  equal(typeof xhr.onload, 'function', 'callback is still readable');
  xhr.onload = function () {};
});

test('#133: XMLHttpRequest.prototype.open applied to a proxy xhr (skywalking-client-js)', async function () {
  var win = createWindow();
  var Native = win.XMLHttpRequest;
  var ret = lib.proxy({onRequest: function (config, handler) { handler.next(config); }}, win);
  // skywalking-client-js
  var C = win.XMLHttpRequest;
  var send = win.XMLHttpRequest.prototype.send;
  var open = win.XMLHttpRequest.prototype.open;
  win.XMLHttpRequest = function () {
    var t = new C();
    t.open = function () { return open.apply(this, arguments); };
    t.send = function () { return send.apply(this, arguments); };
    return t;
  };
  var xhr = new win.XMLHttpRequest();
  var got = [];
  xhr.open('GET', '/ok');
  xhr.onload = function () { got.push(xhr.responseText); };
  xhr.send();
  await wait();
  equal(got, ['hello'], 'request completes');
  equal(Native.prototype.constructor === Native, true, 'native prototype.constructor untouched');
  equal(new ret.originXhr() instanceof C, true, 'origin xhr instanceof hooked class');
  equal(new C() instanceof Native, true, 'proxy xhr instanceof native class');
});

test('a patch put on XMLHttpRequest.prototype after hooking still runs (monitoring libraries)', async function () {
  var win = createWindow();
  lib.proxy({onRequest: function (config, handler) { handler.next(config); }}, win);
  var seen = [];
  var proto = win.XMLHttpRequest.prototype;
  var open = proto.open, send = proto.send;
  proto.open = function (method, url) { seen.push('open ' + url); return open.apply(this, arguments); };
  proto.send = function () { seen.push('send'); return send.apply(this, arguments); };
  var xhr = new win.XMLHttpRequest();
  var got = [];
  xhr.open('GET', '/ok');
  xhr.onload = function () { got.push(xhr.responseText); };
  xhr.send();
  await wait();
  equal(got, ['hello'], 'request completes');
  assert(seen.indexOf('open /ok') !== -1 && seen.indexOf('send') !== -1, 'patch ran: ' + JSON.stringify(seen));
});

test('#95 #116: config and the proxy xhr can be serialized', async function () {
  var win = createWindow();
  var text = [];
  lib.proxy({
    onRequest: function (config, handler) {
      text.push(JSON.stringify(config));
      assert(config.xhr && typeof config.xhr.getProxy === 'function', 'config.xhr still available');
      handler.next(config);
    },
    onResponse: function (response, handler) {
      text.push(JSON.stringify(response));
      handler.next(response);
    }
  }, win);
  var xhr = new win.XMLHttpRequest();
  xhr.open('GET', '/ok');
  xhr.send();
  await wait();
  equal(JSON.parse(text[0]).url, '/ok', 'config');
  equal(JSON.parse(text[1]).status, 200, 'response');
  // axios keeps the xhr in response.request
  JSON.stringify({data: xhr.response, request: xhr});
});

test('#118: onFilter returning false bypasses one request only', async function () {
  var win = createWindow();
  var calls = [];
  lib.proxy({
    onFilter: function (config) { return config.url !== '/ok'; },
    onRequest: function (config, handler) { calls.push('request ' + config.url); handler.next(config); },
    onResponse: function (response, handler) { calls.push('response ' + response.config.url); handler.next(response); },
    onError: function (err, handler) { calls.push('error ' + err.config.url); handler.next(err); }
  }, win);
  var a = new win.XMLHttpRequest();
  var b = new win.XMLHttpRequest();
  var got = [];
  // interleaved: the decision is kept per request
  a.open('GET', '/ok');
  b.open('GET', '/json');
  a.onload = function () { got.push('a ' + a.responseText); };
  b.onload = function () { got.push('b ' + b.responseText); };
  a.send();
  b.send();
  await wait();
  equal(calls, ['request /json', 'response /json'], 'only /json is intercepted');
  equal(got.sort(), ['a hello', 'b {"a":1}'], 'both complete');
});

test('removeEventListener, duplicate listeners and {once}', async function () {
  var win = createWindow();
  lib.proxy({onResponse: function (response, handler) { handler.next(response); }}, win);
  var xhr = new win.XMLHttpRequest();
  var got = [];
  var removed = function () { got.push('removed'); };
  var twice = function (e) { got.push('twice ' + e.type); };
  var once = function () { got.push('once'); };
  xhr.open('GET', '/ok');
  xhr.addEventListener('load', removed);
  xhr.addEventListener('load', twice);
  xhr.addEventListener('load', twice);
  xhr.addEventListener('loadend', twice);
  xhr.addEventListener('load', once, {once: true});
  xhr.addEventListener('load', {handleEvent: function () { got.push('object'); }});
  xhr.addEventListener('load', null);
  xhr.removeEventListener('load', removed);
  xhr.send();
  await wait();
  equal(got, ['twice load', 'once', 'object', 'twice loadend'], 'first request');
  got.length = 0;
  xhr.open('GET', '/ok');
  xhr.send();
  await wait();
  equal(got, ['twice load', 'object', 'twice loadend'], 'second request: "once" is gone');
});

test('#53: handler.next() without an argument', async function () {
  var win = createWindow();
  lib.proxy({
    onResponse: function (response, handler) { handler.next(); },
    onError: function (err, handler) { handler.next(); }
  }, win);
  var got = [];
  var a = new win.XMLHttpRequest();
  a.open('GET', '/ok');
  a.onload = function () { got.push('load ' + a.status + ' ' + a.responseText + ' ' + a.getResponseHeader('content-type')); };
  a.send();
  var b = new win.XMLHttpRequest();
  b.open('GET', '/fail');
  b.onerror = function () { got.push('error'); };
  b.send();
  await wait();
  equal(got.sort(), ['error', 'load 200 hello text/plain'], 'both complete');
});

test('#97: an xhr which is used again (withCredentials, readyState)', async function () {
  var win = createWindow();
  var ret = lib.proxy({onRequest: function (config, handler) { handler.next(config); }}, win);
  var xhr = new win.XMLHttpRequest();
  var got = [];
  xhr.withCredentials = true;
  xhr.open('GET', '/ok');
  xhr.onload = function () { got.push(xhr.responseText); };
  xhr.send();
  await wait();
  xhr.open('GET', '/json');
  equal(xhr.readyState, 1, 'readyState of the first request is dropped');
  xhr.withCredentials = false;
  xhr.send();
  await wait();
  equal(got, ['hello', '{"a":1}'], 'both requests complete');
  equal(ret.originXhr.requests.map(function (r) { return r.withCredentials; }), [true, false], 'withCredentials sent');
});

test('#91: two proxy() calls both run', async function () {
  var win = createWindow();
  var Native = win.XMLHttpRequest;
  var calls = [];
  [1, 2].forEach(function (id) {
    lib.proxy({
      onRequest: function (config, handler) {
        calls.push('request' + id);
        config.headers['x-' + id] = String(id);
        handler.next(config);
      },
      onResponse: function (response, handler) {
        calls.push('response' + id);
        response.response += id;
        handler.next(response);
      }
    }, win);
  });
  var xhr = new win.XMLHttpRequest();
  var got = [];
  xhr.open('GET', '/ok');
  xhr.onload = function () { got.push(xhr.responseText); };
  xhr.send();
  await wait();
  equal(calls, ['request2', 'request1', 'response1', 'response2'], 'hooks of both');
  equal(got, ['hello12'], 'both changed the response');
  equal(Native.requests[0].headers, {'x-2': '2', 'x-1': '1'}, 'both added a header');
});

test('hook: attribute getter and setter hooks, unHook', async function () {
  var win = createWindow();
  var Native = win.XMLHttpRequest;
  var ret = lib.hook({
    timeout: {setter: function (v) { return Math.max(v, 1000); }},
    responseText: {getter: function (v) { return v + '!'; }},
    open: function (args) { args[1] = '/ok'; }
  }, win);
  var xhr = new win.XMLHttpRequest();
  var got = [];
  xhr.timeout = 30;
  equal(xhr.timeout, 1000, 'setter hook');
  xhr.open('GET', '/other');
  xhr.onload = function () { got.push(xhr.responseText); };
  xhr.send();
  await wait();
  equal(got, ['hello!'], 'getter hook and open hook');
  ret.unHook();
  equal(win.XMLHttpRequest === Native, true, 'unHook restores the class');
});

test('#137: version is exported and matches package.json', async function () {
  var pkg = JSON.parse(fs.readFileSync(path.join(__dirname, '..', 'package.json'), 'utf8'));
  equal(lib.version, pkg.version, 'version');
});

// ------------------------------------------------------------------- runner

(async function () {
  var failed = 0;
  var uncaught = null;
  // An exception thrown from a timer (inside a hook) fails the running test.
  process.on('uncaughtException', function (e) { uncaught = e; });
  for (var i = 0; i < tests.length; ++i) {
    try {
      uncaught = null;
      await tests[i].fn();
      await wait();
      if (uncaught) throw uncaught;
      console.log('ok   - ' + tests[i].name);
    } catch (e) {
      failed++;
      console.log('FAIL - ' + tests[i].name + '\n      ' + (e && e.message));
    }
  }
  console.log('\n' + (tests.length - failed) + '/' + tests.length + ' passed (' + srcDir + ')');
  process.exit(failed ? 1 : 0);
})();
