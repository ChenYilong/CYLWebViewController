// [EN] The local CONNECT proxy with fake sockets. The mapping has run on an emulator, not on a physical device. [CN] 用替身 socket 测试本地 CONNECT 代理；主机映射在模拟器上运行过，未在真机上运行。
import test from 'node:test';
import assert from 'node:assert/strict';
import './cyl-ts-import.mjs';

const m = await import('../src/main/ets/CYLHostMappingProxy.ts');
const bytes = (s) => new Uint8Array(Buffer.from(s, 'latin1'));
const text = (b) => Buffer.from(b).toString('latin1');
const tick = async () => { for (let i = 0; i < 10; i++) await new Promise((r) => setImmediate(r)); };
// [EN] Waits for `done()` with a generous upper limit: a fixed wait fails on a busy machine. [CN] 带宽松上限地等待 `done()`：固定时长在繁忙的机器上会失败。
const until = async (done, limitMs = 10000) => { const end = Date.now() + limitMs; while (!done() && Date.now() < end) await new Promise((r) => setTimeout(r, 5)); };

function make(table, { failConnect = false } = {}) {
  const clientOut = [], upstreamOut = [], log = { closedClient: 0, closedUp: 0, connected: null };
  let push = null;
  const client = { write: (b) => clientOut.push(text(b)), close: () => { log.closedClient++; } };
  const network = {
    resolve: (h) => table.resolve(h, async () => null),
    connect: async (ip, port, onData, onClose) => {
      if (failConnect) throw new Error('refused');
      log.connected = [ip, port];
      push = onData;
      return { write: (b) => upstreamOut.push(text(b)), close: () => { log.closedUp++; } };
    },
  };
  const s = new m.CYLConnectSession(client, network);
  return { s, clientOut, upstreamOut, log, fromUpstream: (t) => push(bytes(t)) };
}
const table = (o) => { const t = new m.CYLHostMappingTable(); t.set(m.cylParseHostMappings(o)); return t; };

test('mapping text and records', () => {
  // eslint-disable-next-line sonarjs/no-hardcoded-ip -- [EN] the address form is the case under test. [CN] 该地址写法就是被测用例。
  assert.deepEqual([...m.cylParseHostMappings('GitHub.com = 140.82.1.1\nbad\n=192.0.2.1\nx=')], [['github.com', ['140.82.1.1']]]);
  assert.equal(m.cylParseHostMappings({ 'A.Test': '192.0.2.4' }).get('a.test').join(), '192.0.2.4');
});

// [EN] An address written with brackets goes to `connect` without them. [CN] 带方括号写的地址去掉方括号后交给 `connect`。
test('mapping: an IPv6 address loses its brackets', () => {
  const read = (input) => [...m.cylParseHostMappings(input)];
  assert.deepEqual(read('GitHub.com=[2001:db8::1]'), [['github.com', ['2001:db8::1']]]);
  assert.deepEqual(read({ 'A.Test': ' [::1] ' }), [['a.test', ['::1']]]);
  assert.deepEqual(read('a.test=[2001:db8::1],[2001:db8::2]'), [['a.test', ['2001:db8::1', '2001:db8::2']]]);
  assert.deepEqual(read('a.test=[2001:db8::1];[2001:db8::2]'), [['a.test', ['2001:db8::1', '2001:db8::2']]]);
  assert.deepEqual(read('a.test=192.0.2.4\na.test=[::1]'), [['a.test', ['192.0.2.4', '::1']]]);
});

test('head parsing: complete, incomplete, invalid, ipv6', () => {
  const ok = m.cylParseConnectHead(bytes('CONNECT github.com:443 HTTP/1.1\r\nHost: github.com:443\r\n\r\nEXTRA'));
  assert.equal(ok.host, 'github.com'); assert.equal(ok.port, 443); assert.equal(ok.length, 'CONNECT github.com:443 HTTP/1.1\r\nHost: github.com:443\r\n\r\n'.length);
  assert.equal(m.cylParseConnectHead(bytes('CONNECT a.test:443 HTTP/1.1\r\n')), 'incomplete');
  assert.equal(m.cylParseConnectHead(bytes('GET http://a.test/ HTTP/1.1\r\n\r\n')), 'invalid');
  assert.equal(m.cylParseConnectHead(bytes('CONNECT a.test:0 HTTP/1.1\r\n\r\n')), 'invalid');
  assert.equal(m.cylParseConnectHead(bytes('CONNECT [::1]:8443 HTTP/1.1\r\n\r\n')).host, '::1');
  assert.equal(m.cylParseConnectHead(new Uint8Array(9000).fill(65)), 'invalid');
});

test('a mapped host connects to the mapped IP, the port stays, bytes flow both ways', async () => {
  const t = make(table('github.com=140.82.113.4'));
  let tunnel = null;
  t.s.onTunnel = (h, p, ip) => { tunnel = [h, p, ip]; };
  t.s.feed(bytes('CONNECT github.com:443 HTTP/1.1\r\n\r\n\x16\x03\x01'));
  await tick();
  assert.deepEqual(t.log.connected, ['140.82.113.4', 443]);
  assert.deepEqual(tunnel, ['github.com', 443, '140.82.113.4']);
  assert.equal(t.clientOut[0], 'HTTP/1.1 200 Connection Established\r\n\r\n');
  assert.deepEqual(t.upstreamOut, ['\x16\x03\x01']);
  t.s.feed(bytes('more'));
  t.fromUpstream('server hello');
  assert.deepEqual(t.upstreamOut, ['\x16\x03\x01', 'more']);
  assert.equal(t.clientOut[1], 'server hello');
});

test('a head split over several chunks, and bytes before the connection is up, are kept in order', async () => {
  const t = make(table('a.test=192.0.2.1'));
  t.s.feed(bytes('CONNECT a.te'));
  t.s.feed(bytes('st:443 HTTP/1.1\r\n\r'));
  t.s.feed(bytes('\nA'));
  t.s.feed(bytes('B'));
  await tick();
  assert.deepEqual(t.upstreamOut, ['AB']);
});

test('an unknown host with no system answer, a refused connection and a bad request end with 502 / 400 and close', async () => {
  const a = make(table('')); a.s.feed(bytes('CONNECT x.test:443 HTTP/1.1\r\n\r\n')); await tick();
  assert.match(a.clientOut[0], /^HTTP\/1\.1 502/); assert.equal(a.log.closedClient, 1);
  const b = make(table('x.test=198.51.100.9'), { failConnect: true }); b.s.feed(bytes('CONNECT x.test:443 HTTP/1.1\r\n\r\n')); await tick();
  assert.match(b.clientOut[0], /^HTTP\/1\.1 502/);
  const c = make(table('')); c.s.feed(bytes('GET / HTTP/1.1\r\n\r\n')); await tick();
  assert.match(c.clientOut[0], /^HTTP\/1\.1 400/);
});

test('the client closing closes the upstream once; a client that left during the lookup gets no connection', async () => {
  const t = make(table('a.test=192.0.2.1'));
  t.s.feed(bytes('CONNECT a.test:443 HTTP/1.1\r\n\r\n')); await tick();
  t.s.clientClosed(); t.s.clientClosed();
  assert.equal(t.log.closedUp, 1);
  const u = make(table('a.test=192.0.2.1'));
  u.s.feed(bytes('CONNECT a.test:443 HTTP/1.1\r\n\r\n')); u.s.clientClosed(); await tick();
  assert.equal(u.log.connected, null, 'nothing is connected for a client that left during the lookup');
  assert.deepEqual(u.clientOut, []);
});

test('an unmapped host falls back to the system resolver', async () => {
  const t = new m.CYLHostMappingTable();
  assert.equal(await t.resolve('b.test', async () => '198.51.100.8'), '198.51.100.8');
});

// [EN] Review of #66 (DNS case B on HarmonyOS): a mapped host whose IP refuses the connection ends with 502 and the system resolver is NEVER asked,
//      so a polluted answer fails visibly (no hidden fallback). An unmapped host does reach the system resolver. This is the behaviour behind
//      case B, which switches `fallbackToSystemDns` off (the default is on, tested below).
// [CN] #66 评审（鸿蒙的 DNS 用例 B）：已映射主机的 IP 拒绝连接时以 502 结束，且系统解析器从不被询问，被污染的答案因此明确失败（没有隐藏的回退）。
//      未映射的主机才会走系统解析。即关闭 `fallbackToSystemDns` 的用例 B（默认开启，见下方测试）。
test('a mapped IP that refuses ends with 502 and the system resolver is never asked', async () => {
  const asked = [];
  const t = new m.CYLHostMappingTable();
  t.set(m.cylParseHostMappings('x.test=127.0.0.1'));
  t.fallbackToSystemDns = false;
  const closed = { client: 0 };
  const written = [];
  const client = { write: (b) => written.push(text(b)), close: () => { closed.client++; } };
  const network = {
    resolve: (h) => t.resolve(h, async (host) => { asked.push(host); return '198.51.100.8'; }),
    fallback: (h) => t.fallback(h, async (host) => { asked.push(host); return '198.51.100.8'; }),
    connect: async () => { throw new Error('ECONNREFUSED'); },
  };
  const s = new m.CYLConnectSession(client, network);
  s.feed(bytes('CONNECT x.test:443 HTTP/1.1\r\n\r\n'));
  await tick();
  assert.match(written[0], /^HTTP\/1\.1 502/);
  assert.equal(closed.client, 1);
  assert.deepEqual(asked, [], 'a mapped host never reaches the system resolver');
  const u = new m.CYLConnectSession(client, network);
  u.feed(bytes('CONNECT other.test:443 HTTP/1.1\r\n\r\n'));
  await tick();
  assert.deepEqual(asked, ['other.test'], 'an unmapped host does');
});

// [EN] Review of #70 (buffer cap): a client that keeps sending while the tunnel is still connecting cannot grow the buffer without a limit;
//      past 1 MiB the session answers 400, closes, and a connection that comes up late is closed.
// [CN] #70 评审（缓冲上限）：隧道仍在连接时客户端持续发送，缓冲不会无限增长；超过 1 MiB 会话应答 400 并关闭，晚到的连接被关闭。
test('bytes sent while the tunnel is connecting are capped', async () => {
  let release;
  const gate = new Promise((r) => { release = r; });
  const clientOut = [];
  const log = { closedClient: 0, closedUp: 0 };
  const client = { write: (b) => clientOut.push(text(b)), close: () => { log.closedClient++; } };
  const network = {
    resolve: async () => '192.0.2.1',
    connect: async () => { await gate; return { write: () => {}, close: () => { log.closedUp++; } }; },
  };
  const s = new m.CYLConnectSession(client, network);
  s.feed(bytes('CONNECT a.test:443 HTTP/1.1\r\n\r\n'));
  await tick();
  s.feed(new Uint8Array(m.CYL_MAX_PENDING_BYTES).fill(1));
  assert.deepEqual(clientOut, [], 'exactly the cap is still kept');
  s.feed(new Uint8Array(1));
  assert.match(clientOut[0], /^HTTP\/1\.1 400/);
  assert.equal(log.closedClient, 1);
  release();
  await tick();
  assert.equal(log.closedUp, 1, 'a connection that comes up late is closed');
  assert.equal(clientOut.length, 1, 'no 200 after the 400');
});

// [EN] Review of #70 (timeouts and failures while connecting): a resolve or connect that never answers ends with 502 after the timeout and a
//      connection that comes up late is closed; a rejecting resolve is a 502; a refusing upstream with bytes already buffered is a 502 and
//      the bytes are dropped; the timer does not fire once the tunnel is open.
// [CN] #70 评审（连接中的超时与失败）：一直不应答的解析或连接在超时后以 502 结束，晚到的连接被关闭；解析被拒绝是 502；上游拒绝且已缓冲字节时是 502，字节被丢弃；
//      隧道建立后定时器不再触发。
test('a connect that never answers is a 502 after the timeout, and a late connection is closed', async () => {
  let release;
  const gate = new Promise((r) => { release = r; });
  const out = [], log = { closedClient: 0, closedUp: 0 };
  const client = { write: (b) => out.push(text(b)), close: () => { log.closedClient++; } };
  const network = { resolve: async () => '192.0.2.1', connect: async () => { await gate; return { write: () => {}, close: () => { log.closedUp++; } }; } };
  const s = new m.CYLConnectSession(client, network, 30);
  s.feed(bytes('CONNECT a.test:443 HTTP/1.1\r\n\r\n'));
  await new Promise((r) => setTimeout(r, 80));
  assert.match(out[0], /^HTTP\/1\.1 502/);
  assert.equal(log.closedClient, 1);
  release();
  await tick();
  assert.equal(log.closedUp, 1);
  assert.equal(out.length, 1, 'no 200 after the 502');
});

test('a resolve that never answers is a 502 after the timeout', async () => {
  const out = [], log = { closedClient: 0 };
  const client = { write: (b) => out.push(text(b)), close: () => { log.closedClient++; } };
  const network = { resolve: () => new Promise(() => {}), connect: async () => { throw new Error('never asked'); } };
  const s = new m.CYLConnectSession(client, network, 30);
  s.feed(bytes('CONNECT a.test:443 HTTP/1.1\r\n\r\n'));
  await new Promise((r) => setTimeout(r, 80));
  assert.match(out[0], /^HTTP\/1\.1 502/);
  assert.equal(log.closedClient, 1);
});

test('a rejecting resolve is a 502, and a refusing upstream drops the bytes already buffered', async () => {
  const out = [], log = { closedClient: 0 };
  const client = { write: (b) => out.push(text(b)), close: () => { log.closedClient++; } };
  const rejecting = new m.CYLConnectSession(client, { resolve: async () => { throw new Error('resolver down'); }, connect: async () => null }, 1000);
  rejecting.feed(bytes('CONNECT a.test:443 HTTP/1.1\r\n\r\n'));
  await tick();
  assert.match(out[0], /^HTTP\/1\.1 502/);
  assert.equal(log.closedClient, 1);
  const b = make(table('x.test=198.51.100.9'), { failConnect: true });
  b.s.feed(bytes('CONNECT x.test:443 HTTP/1.1\r\n\r\nbuffered bytes'));
  await tick();
  assert.match(b.clientOut[0], /^HTTP\/1\.1 502/);
  assert.deepEqual(b.upstreamOut, [], 'the buffered bytes never reach an upstream');
});

test('the timer does not fire once the tunnel is open', async () => {
  const out = [];
  const client = { write: (b) => out.push(text(b)), close: () => {} };
  const network = { resolve: async () => '192.0.2.1', connect: async () => ({ write: () => {}, close: () => {} }) };
  const s = new m.CYLConnectSession(client, network, 30);
  s.feed(bytes('CONNECT a.test:443 HTTP/1.1\r\n\r\n'));
  await new Promise((r) => setTimeout(r, 80));
  assert.equal(out.length, 1, 'only the 200');
  assert.match(out[0], /^HTTP\/1\.1 200/);
});

test('loopback, private and link-local addresses are local; public ones are not', () => {
  for (const ip of ['127.0.0.1', '127.9.9.9', '0.0.0.0', '10.1.2.3', '172.16.0.1', '172.31.255.255', '192.168.1.1', '169.254.1.1',
    '::', '::1', '0:0:0:0:0:0:0:1', 'fc00::1', 'fd12:3456::1', 'fe80::1%wlan0', '::ffff:127.0.0.1', '::ffff:7f00:1', '::ffff:10.0.0.1',
    'not an ip']) {
    assert.equal(m.cylIsLocalAddress(ip), true, ip);
  }
  // eslint-disable-next-line sonarjs/no-hardcoded-ip -- [EN] the address form is the case under test. [CN] 该地址写法就是被测用例。
  for (const ip of ['198.51.100.8', '172.15.0.1', '172.32.0.1', '192.169.0.1', '2606:4700::1111', '::ffff:198.51.100.8']) {
    assert.equal(m.cylIsLocalAddress(ip), false, ip);
  }
});

test('an unmapped host that resolves to a local address gets none; the mapping is the allow-list', async () => {
  const t = table('api.cyl.test=127.0.0.1');
  assert.equal(await t.resolve('api.cyl.test', async () => '198.51.100.8'), '127.0.0.1');
  assert.equal(await t.resolve('localhost', async () => '127.0.0.1'), null);
  assert.equal(await t.resolve('router.lan', async () => '192.168.0.1'), null);
  const s = make(table(''));
  s.s.feed(bytes('CONNECT 127.0.0.1:443 HTTP/1.1\r\n\r\n'));
  await tick();
  assert.match(s.clientOut[0], /^HTTP\/1\.1 502/);
});

test('onClosed is called once, whoever closes', async () => {
  const t = make(table('a.test=192.0.2.1'));
  let closed = 0;
  t.s.onClosed = () => closed++;
  t.s.feed(bytes('CONNECT a.test:443 HTTP/1.1\r\n\r\n'));
  await tick();
  t.s.clientClosed();
  t.s.clientClosed();
  assert.equal(closed, 1);
});

test('the serial queue runs works in order, a failure does not stop the next', async () => {
  const q = new m.CYLSerialQueue();
  const log = [];
  let release;
  const first = q.run(async () => { await new Promise((r) => { release = r; }); log.push(1); throw new Error('x'); });
  const second = q.run(async () => { log.push(2); return 'ok'; });
  await tick();
  assert.deepEqual(log, []);
  release();
  await assert.rejects(first);
  assert.equal(await second, 'ok');
  assert.deepEqual(log, [1, 2]);
});

// [EN] #70 failover: a mapped host with several IPs. [CN] #70 故障切换：一个映射主机有多个 IP。
test('several IPs: "a=1,2", repeated lines and record values keep their order; "a=1,b=2" stays two hosts', () => {
  const all = (input) => [...m.cylParseHostMappings(input)];
  // eslint-disable-next-line sonarjs/no-hardcoded-ip -- [EN] the address form is the case under test. [CN] 该地址写法就是被测用例。
  assert.deepEqual(all('a.test=10.0.0.1, 10.0.0.2,b.test=192.0.2.1;a.test=::1'), [['a.test', ['10.0.0.1', '10.0.0.2', '::1']], ['b.test', ['192.0.2.1']]]);
  assert.deepEqual(all({ 'A.test': '192.0.2.1,192.0.2.2' }), [['a.test', ['192.0.2.1', '192.0.2.2']]]);
  assert.deepEqual(all('192.0.2.1,a.test=192.0.2.2,junk'), [['a.test', ['192.0.2.2']]]);
});

function failover(behaviour, timeoutMs = 90) {
  const out = [], tried = [], tunnels = [], log = { closedClient: 0, closedUp: 0 }, late = {};
  const client = { write: (b) => out.push(text(b)), close: () => { log.closedClient++; } };
  const t = table('x.test=' + Object.keys(behaviour).join(','));
  const network = {
    resolve: (h) => t.resolve(h, async () => { throw new Error('the system resolver is not asked'); }),
    connect: async (ip, port, onData, onClose) => {
      tried.push(ip);
      const up = { write: () => {}, close: () => { log.closedUp++; } };
      if (behaviour[ip] === 'refuse') { setImmediate(onClose); throw new Error('ECONNREFUSED'); }
      if (behaviour[ip] === 'silent') { return new Promise((r) => { late[ip] = () => { r(up); onClose(); }; }); }
      return up;
    },
  };
  const s = new m.CYLConnectSession(client, network, timeoutMs);
  s.onTunnel = (h, p, ip) => tunnels.push(ip);
  s.feed(bytes('CONNECT x.test:443 HTTP/1.1\r\n\r\n'));
  return { s, out, tried, tunnels, log, late };
}

test('a refused first IP fails over to the next; its late close does not end the tunnel', async () => {
  const t = failover({ '192.0.2.1': 'refuse', '192.0.2.2': 'ok' });
  await tick();
  assert.deepEqual(t.tried, ['192.0.2.1', '192.0.2.2']);
  assert.deepEqual(t.tunnels, ['192.0.2.2']);
  assert.match(t.out[0], /^HTTP\/1\.1 200/);
  assert.equal(t.log.closedClient, 0);
});

test('a silent first IP is given up after its share of the time, and closed if it connects late', async () => {
  const t = failover({ '192.0.2.1': 'silent', '192.0.2.2': 'ok' });
  await new Promise((r) => setTimeout(r, 70));
  assert.deepEqual(t.tried, ['192.0.2.1', '192.0.2.2']);
  assert.match(t.out[0], /^HTTP\/1\.1 200/);
  t.late['192.0.2.1']();
  await tick();
  assert.equal(t.log.closedUp, 1);
  assert.equal(t.log.closedClient, 0);
});

test('every IP refused is one 502; a client that leaves stops the attempts', async () => {
  const t = failover({ '192.0.2.1': 'refuse', '192.0.2.2': 'refuse' });
  await tick();
  assert.equal(t.out.length, 1);
  assert.match(t.out[0], /^HTTP\/1\.1 502/);
  const u = failover({ '192.0.2.1': 'silent', '192.0.2.2': 'ok' }, 3000);
  await tick();
  u.s.clientClosed();
  // [EN] Long before the first address's 2 s share ends: its attempt is over at once, and the second address is not tried. [CN] 远早于第一个地址的 2 秒份额到期：其尝试立即结束，且不再尝试第二个地址。
  await tick();
  assert.deepEqual(u.tried, ['192.0.2.1']);
  assert.deepEqual(u.tunnels, [null]);
});

// [EN] A listening socket stand-in: `connect` is a client arriving on its port. [CN] 监听套接字替身：`connect` 表示一个客户端连到它的端口。
function listeningServers(withClose) {
  const servers = [];
  const listen = async () => {
    const server = { closed: 0, handler: null, connect: (client) => server.handler(client) };
    servers.push(server);
    return {
      port: 4000 + servers.length,
      onConnect: (handler) => { server.handler = handler; },
      close: withClose ? async () => { server.closed++; } : null,
    };
  };
  return { servers, listen };
}

test('after stop a client of the old port is closed at once; a server without close is used again', async () => {
  const net = listeningServers(false), served = [], refused = [];
  const port = new m.CYLProxyPort((client) => refused.push(client));
  assert.equal(await port.open(net.listen, (client) => served.push(client)), 4001);
  net.servers[0].connect('a');
  port.shut();
  net.servers[0].connect('b');
  assert.deepEqual([served, refused], [['a'], ['b']]);
  assert.equal(await port.open(net.listen, (client) => served.push(client)), 4001);
  net.servers[0].connect('c');
  assert.deepEqual([net.servers.length, served, refused], [1, ['a', 'c'], ['b']]);
});

test('a server with close is closed and a new one listens; the old one never serves again', async () => {
  const net = listeningServers(true), served = [], refused = [];
  const port = new m.CYLProxyPort((client) => refused.push(client));
  await port.open(net.listen, (client) => served.push(client));
  port.shut();
  assert.equal(net.servers[0].closed, 1);
  assert.equal(await port.open(net.listen, (client) => served.push(client)), 4002);
  net.servers[0].connect('late');
  net.servers[1].connect('new');
  assert.deepEqual([served, refused], [['new'], ['late']]);
});

// [EN] Below API 20 `TCPSocketServer.close` is missing or returns nothing: disable must still settle and not block the queue. [CN] API 20 以下 `close` 缺失或无返回值：disable 仍须结束，不能阻塞队列。
for (const [name, server] of [['no close', {}], ['close returns undefined', { close: () => undefined }]]) {
  test('enable, disable, enable all settle with a server that has ' + name, async () => {
    let starts = 0, closed = 0;
    const sessions = new Set([{ clientClosed: () => closed++ }]);
    const life = new m.CYLProxyLifecycle(async () => { starts++; return null; },
      () => new Promise((resolve) => { m.cylStopProxyServer(sessions, () => server.close()); resolve(); }));
    assert.equal(await life.enable(), null);
    await life.disable();
    assert.equal(await life.enable(), null);
    assert.deepEqual([starts, closed, sessions.size, life.enabled], [2, 1, 0, true]);
  });
}

test('a start that throws is a reason, and the switch is off', async () => {
  const life = new m.CYLProxyLifecycle(async () => { throw new Error('boom'); }, async () => {});
  assert.equal(await life.enable(), 'enable failed: boom');
  assert.equal(life.enabled, false);
});

// [EN] Review of PR 73 (harmony-send-order). [CN] PR 73 评审（harmony-send-order）。
test('sends start one after another and a flushing close comes after the last', async () => {
  const log = [], pending = [];
  const writer = new m.CYLOrderedWriter((b) => { log.push('send ' + text(b)); return new Promise((r) => pending.push(r)); }, () => log.push('close'), 1000);
  writer.write(bytes('a'));
  writer.write(bytes('b'));
  writer.close(false);
  writer.write(bytes('dropped'));
  await tick();
  assert.deepEqual(log, ['send a']);
  pending.shift()();
  await tick();
  assert.deepEqual(log, ['send a', 'send b']);
  pending.shift()();
  await tick();
  assert.deepEqual(log, ['send a', 'send b', 'close']);
});

test('a close now does not wait; a stuck send is cut off after the limit', async () => {
  let closed = 0;
  const stuck = () => new Promise(() => {});
  const now = new m.CYLOrderedWriter(stuck, () => closed++, 1000);
  now.write(bytes('a'));
  now.close(true);
  assert.equal(closed, 1);
  const late = new m.CYLOrderedWriter(stuck, () => closed++, 20);
  late.write(bytes('a'));
  late.close(false);
  assert.equal(closed, 1);
  await new Promise((r) => setTimeout(r, 60));
  assert.equal(closed, 2);
});

// [EN] harmony-no-error-listener. [CN] 同左。
test('a socket that only reports an error ends the session once', async () => {
  const out = [], log = { closedClient: 0, closed: 0 };
  let fail;
  const client = { write: (b) => out.push(text(b)), close: () => { log.closedClient++; } };
  const network = {
    resolve: async () => '192.0.2.1',
    connect: async (ip, port, onData, onClose) => {
      m.cylOnSocketEnd(() => {}, (ended) => { fail = ended; }, onClose);
      return { write: () => {}, close: () => {} };
    },
  };
  const s = new m.CYLConnectSession(client, network);
  s.onClosed = () => log.closed++;
  s.feed(bytes('CONNECT a.test:443 HTTP/1.1\r\n\r\n'));
  await tick();
  fail();
  fail();
  assert.deepEqual([log.closedClient, log.closed], [1, 1]);
});


// [EN] Carrier-grade NAT, and a local IPv4 inside NAT64 (64:ff9b::/96) or 6to4 (2002::/16). [CN] 运营商级 NAT，以及 NAT64、6to4 中嵌入的本地 IPv4。
test('carrier-grade NAT and a local IPv4 inside NAT64 or 6to4 are local; public ones are not', () => {
  for (const ip of ['100.64.0.1', '100.127.255.255', '::ffff:100.64.0.1', '64:ff9b::a00:1', '64:ff9b::192.168.1.1', '64:ff9b::7f00:1',
    '64:ff9b::6440:1', '2002:7f00:1::', '2002:c0a8:101::1', '2002:a00:1::', '2002:6440:1::1']) {
    assert.equal(m.cylIsLocalAddress(ip), true, ip);
  }
  // eslint-disable-next-line sonarjs/no-hardcoded-ip -- [EN] the address form is the case under test. [CN] 该地址写法就是被测用例。
  for (const ip of ['100.63.255.255', '100.128.0.1', '64:ff9b::808:808', '64:ff9b::198.51.100.8', '2002:808:808::1']) {
    assert.equal(m.cylIsLocalAddress(ip), false, ip);
  }
});

// [EN] A server socket whose `send` ends late, the first one latest: unordered calls would arrive reversed. [CN] `send` 完成较慢的服务器 socket，第一次最慢：不排序的调用会颠倒到达。
function slowSocket() {
  const log = [];
  let calls = 0;
  const upstream = m.cylOrderedUpstream((b) => new Promise((resolve) => {
    const delay = 15 - 5 * Math.min(calls++, 2);
    setTimeout(() => { log.push(text(b)); resolve(); }, delay);
  }), () => log.push('close'));
  return { log, upstream };
}

test('bytes toward a slow server arrive in order, and a client that leaves loses none: the close comes last', async () => {
  const server = slowSocket();
  const client = { write: () => {}, close: () => {} };
  const network = { resolve: async () => '192.0.2.1', connect: async () => server.upstream };
  const s = new m.CYLConnectSession(client, network);
  s.feed(bytes('CONNECT a.test:443 HTTP/1.1\r\n\r\nA'));
  await tick();
  s.feed(bytes('B'));
  s.feed(bytes('C'));
  s.clientClosed();
  await until(() => server.log.includes('close'));
  assert.deepEqual(server.log, ['A', 'B', 'C', 'close']);
});

test('the ArkTS glue sends to the server through the ordered writer', async () => {
  const fs = await import('node:fs');
  const glue = fs.readFileSync(new URL('../src/main/ets/CYLWebHostMapping.ets', import.meta.url), 'utf8');
  assert.match(glue, /return cylOrderedUpstream\(/);
});

// [EN] `fallbackToSystemDns`, as on Android and iOS: the mapped addresses first, then the system's answer. [CN] 与 Android、iOS 相同：先试映射地址，再用系统解析结果。
async function throughFallback({ mappings, system, dead, off }) {
  const t = new m.CYLHostMappingTable();
  t.set(m.cylParseHostMappings(mappings));
  if (off) t.fallbackToSystemDns = false;
  const tried = [], asked = [], written = [];
  const look = async (h) => { asked.push(h); return system; };
  const network = {
    resolve: (h) => t.resolve(h, look),
    fallback: (h) => t.fallback(h, look),
    connect: async (ip) => { tried.push(ip); if (dead.includes(ip)) throw new Error('refused');
      return { write() {}, close() {} }; },
  };
  const s = new m.CYLConnectSession({ write: (b) => written.push(text(b)), close: () => {} }, network);
  s.feed(bytes('CONNECT x.test:443 HTTP/1.1\r\n\r\n'));
  await tick();
  return { tried, asked, status: written[0].slice(9, 12) };
}

test('when every mapped address fails, the system DNS is asked, by default', async () => {
  assert.equal(new m.CYLHostMappingTable().fallbackToSystemDns, true);
  const r = await throughFallback({ mappings: 'x.test=203.0.113.10,203.0.113.11', system: '198.51.100.8', dead: ['203.0.113.10', '203.0.113.11'] });
  assert.deepEqual(r.tried, ['203.0.113.10', '203.0.113.11', '198.51.100.8']);
  assert.equal(r.status, '200');
});

test('no fallback when it is off, when a mapped address connects, or for a local answer to a public mapping', async () => {
  const off = await throughFallback({ mappings: 'x.test=203.0.113.10', system: '198.51.100.8', dead: ['203.0.113.10'], off: true });
  assert.deepEqual([off.tried, off.asked, off.status], [['203.0.113.10'], [], '502']);
  const up = await throughFallback({ mappings: 'x.test=203.0.113.10', system: '198.51.100.8', dead: [] });
  assert.deepEqual(up.asked, []);
  const local = await throughFallback({ mappings: 'x.test=203.0.113.10', system: '127.0.0.1', dead: ['203.0.113.10'] });
  assert.deepEqual([local.tried, local.status], [['203.0.113.10'], '502']);
  // [EN] A host mapped into the local network may be answered from it. [CN] 映射到内网的主机可以用内网答案。
  // eslint-disable-next-line sonarjs/no-hardcoded-ip -- [EN] the address form is the case under test. [CN] 该地址写法就是被测用例。
  const intranet = await throughFallback({ mappings: 'x.test=10.0.0.1', system: '10.0.0.2', dead: ['10.0.0.1'] });
  // eslint-disable-next-line sonarjs/no-hardcoded-ip -- [EN] the address form is the case under test. [CN] 该地址写法就是被测用例。
  assert.deepEqual(intranet.tried, ['10.0.0.1', '10.0.0.2']);
});

test('a silent mapped address leaves time for the system answer', async () => {
  const t = new m.CYLHostMappingTable();
  t.set(m.cylParseHostMappings('x.test=203.0.113.10'));
  const written = [];
  const network = {
    resolve: (h) => t.resolve(h, async () => '198.51.100.8'),
    fallback: (h) => t.fallback(h, async () => '198.51.100.8'),
    connect: (ip) => ip === '198.51.100.8' ? Promise.resolve({ write() {}, close() {} }) : new Promise(() => {}),
  };
  const s = new m.CYLConnectSession({ write: (b) => written.push(text(b)), close: () => {} }, network, 60);
  s.feed(bytes('CONNECT x.test:443 HTTP/1.1\r\n\r\n'));
  await new Promise((r) => setTimeout(r, 90));
  assert.match(written[0], /^HTTP\/1\.1 200/);
});

// [EN] Every address of the system answer is tried, not only the first. [CN] 系统应答的每个地址都会尝试，不只第一个。
test('the system fallback tries all of its addresses in order, leaving out local and tried ones', async () => {
  const r = await throughFallback({ mappings: 'x.test=203.0.113.10', system: ['203.0.113.10', '127.0.0.1', '198.51.100.8', '198.51.100.9'],
    dead: ['203.0.113.10', '198.51.100.8'] });
  assert.deepEqual([r.tried, r.status], [['203.0.113.10', '198.51.100.8', '198.51.100.9'], '200']);
});

test('silent system addresses each get their own time', async () => {
  const t = new m.CYLHostMappingTable();
  t.set(m.cylParseHostMappings('x.test=203.0.113.10'));
  const written = [];
  const look = async () => ['198.51.100.8', '198.51.100.4', '198.51.100.9'];
  const network = {
    resolve: (h) => t.resolve(h, look),
    fallback: (h) => t.fallback(h, look),
    connect: (ip) => ip === '198.51.100.9' ? Promise.resolve({ write() {}, close() {} }) : new Promise(() => {}),
  };
  const s = new m.CYLConnectSession({ write: (b) => written.push(text(b)), close: () => {} }, network, 150);
  s.feed(bytes('CONNECT x.test:443 HTTP/1.1\r\n\r\n'));
  await new Promise((r) => setTimeout(r, 420));
  assert.match(written[0], /^HTTP\/1\.1 200/);
});

// [EN] One client, with `dead` addresses silent and `slow` answering after 500 of 600 ms (more than the 400 ms share). [CN] 一个客户端：`dead` 中的地址无应答，`slow` 在 600 ms 中的第 500 ms 应答（超过 400 ms 的份额）。
async function slowConnect({ mappings, system, dead = [], slow, off = false }) {
  const t = new m.CYLHostMappingTable();
  t.fallbackToSystemDns = !off;
  if (mappings) { t.set(m.cylParseHostMappings(mappings)); }
  const written = [];
  const look = async () => system;
  const network = {
    resolve: (h) => t.resolve(h, look),
    fallback: (h) => t.fallback(h, look),
    connect: (ip) => ip === slow && !dead.includes(ip) ? new Promise((r) => setTimeout(() => r({ write() {}, close() {} }), 500)) : new Promise(() => {}),
  };
  const s = new m.CYLConnectSession({ write: (b) => written.push(text(b)), close: () => {} }, network, 600);
  s.feed(bytes('CONNECT x.test:443 HTTP/1.1\r\n\r\n'));
  await until(() => written.length > 0, 3000);
  return (written[0] ?? '').split(' ')[1];
}

test('the only address of the system DNS has the whole time', async () => {
  assert.equal(await slowConnect({ system: '198.51.100.8', slow: '198.51.100.8' }), '200');
});

test('the only mapped address has the whole time when the system DNS is off', async () => {
  assert.equal(await slowConnect({ mappings: 'x.test=203.0.113.10', system: '198.51.100.8', slow: '203.0.113.10', off: true }), '200');
});

test('a mapped address keeps its attempt when the system DNS has no other address', async () => {
  assert.equal(await slowConnect({ mappings: 'x.test=203.0.113.10', system: '203.0.113.10', slow: '203.0.113.10' }), '200');
  assert.equal(await slowConnect({ mappings: 'x.test=203.0.113.10', system: null, slow: '203.0.113.10' }), '200');
});

test('the last of several addresses has what is left of the time', async () => {
  // [EN] 600 + 400 ms in total: the first takes 400, the last would answer at 900. [CN] 总时限 600 + 400 ms：第一个占 400，最后一个在第 900 ms 应答。
  assert.equal(await slowConnect({ mappings: 'x.test=203.0.113.10,203.0.113.11', system: null, dead: ['203.0.113.10'], slow: '203.0.113.11', off: true }), '200');
});

test('a silent only address still ends with one 502 at the time limit', async () => {
  const t = failover({ '192.0.2.1': 'silent' }, 100);
  await new Promise((r) => setTimeout(r, 200));
  assert.equal(t.out.length, 1);
  assert.match(t.out[0], /^HTTP\/1\.1 502/);
  assert.deepEqual(t.tunnels, [null]);
});

test('a silent only mapped address with no other system address ends at the limit of one address', async () => {
  const started = Date.now();
  assert.equal(await slowConnect({ mappings: 'x.test=203.0.113.10', system: null, slow: '' }), '502');
  // [EN] 600 ms for one address, not 600 + 400. [CN] 单个地址为 600 ms，而非 600 + 400。
  assert.ok(Date.now() - started < 900, String(Date.now() - started));
});

test('a system answer that arrives after the connection is up does not end the tunnel', async () => {
  const t = new m.CYLHostMappingTable();
  t.set(m.cylParseHostMappings('x.test=203.0.113.10'));
  const written = [];
  let closed = 0;
  // [EN] The share ends at 400 ms and asks the system; connected at 450 ms, the system answers at 520 ms; one address has 600 ms. [CN] 第 400 ms 份额到期并询问系统；第 450 ms 连上，系统第 520 ms 应答；单个地址时限 600 ms。
  const after = (ms, value) => new Promise((r) => setTimeout(() => r(value), ms));
  const network = {
    resolve: (h) => t.resolve(h, async () => null),
    fallback: (h) => t.fallback(h, () => after(120, null)),
    connect: () => after(450, { write() {}, close() {} }),
  };
  const s = new m.CYLConnectSession({ write: (b) => written.push(text(b)), close: () => { closed++; } }, network, 600);
  s.feed(bytes('CONNECT x.test:443 HTTP/1.1\r\n\r\n'));
  await new Promise((r) => setTimeout(r, 900));
  assert.deepEqual([written.map((line) => line.split(' ')[1]), closed], [['200'], 0]);
});

test('an unmapped name keeps only the system addresses that are not local', async () => {
  const t = new m.CYLHostMappingTable();
  // eslint-disable-next-line sonarjs/no-hardcoded-ip -- [EN] the address form is the case under test. [CN] 该地址写法就是被测用例。
  assert.deepEqual(await t.resolve('y.test', async () => ['10.0.0.1', '198.51.100.8', '198.51.100.9']), ['198.51.100.8', '198.51.100.9']);
  // eslint-disable-next-line sonarjs/no-hardcoded-ip -- [EN] the address form is the case under test. [CN] 该地址写法就是被测用例。
  assert.equal(await t.resolve('y.test', async () => ['10.0.0.1', '127.0.0.1']), null);
});

test('the ArkTS glue asks for every system address', async () => {
  const fs = await import('node:fs');
  const glue = fs.readFileSync(new URL('../src/main/ets/CYLWebHostMapping.ets', import.meta.url), 'utf8');
  assert.doesNotMatch(glue, /addresses\[0\]/);
});

test('the ArkTS glue has the switch and hands the fallback to the session', async () => {
  const fs = await import('node:fs');
  const glue = fs.readFileSync(new URL('../src/main/ets/CYLWebHostMapping.ets', import.meta.url), 'utf8');
  assert.match(glue, /static set fallbackToSystemDns/);
  assert.match(glue, /this\.table\.fallback\(/);
});

test('bypass rules: trimmed, blanks and repeats dropped, the order kept', () => {
  assert.deepEqual(m.cylBypassRules([' *.Example.com ', '', 'a.test', '*.example.com', '  ']), ['*.example.com', 'a.test']);
});

test('the ArkTS glue hands the bypass rules to the proxy configuration, again when they changed', async () => {
  const fs = await import('node:fs');
  const glue = fs.readFileSync(new URL('../src/main/ets/CYLWebHostMapping.ets', import.meta.url), 'utf8');
  assert.match(glue, /static set bypassRules/);
  assert.match(glue, /config\.insertBypassRule\(rule\)/);
  assert.match(glue, /cylSameRules\(CYLWebHostMapping\.applied, CYLWebHostMapping\.bypass\)/);
  assert.equal(m.cylSameRules(['a', 'b'], ['a', 'b']), true);
  assert.equal(m.cylSameRules(['a'], ['a', 'b']), false);
});

// [EN] Plain http: the web view sends the whole address to the proxy. [CN] 明文 http：WebView 把完整地址发给代理。
async function plain(request, { mappings = 'api.test=127.0.0.1', more = [] } = {}) {
  const written = [], upstream = [], connected = [], log = { closed: 0 };
  let push = null, end = null;
  const network = {
    resolve: (h) => table(mappings).resolve(h, async () => null),
    connect: async (ip, port, onData, onClose) => { connected.push([ip, port]); push = onData; end = onClose; return { write: (b) => upstream.push(text(b)), close() {} }; },
  };
  const s = new m.CYLConnectSession({ write: (b) => written.push(text(b)), close: () => { log.closed++; } }, network);
  s.feed(bytes(request));
  await tick();
  for (const part of more) s.feed(bytes(part));
  return { written, upstream, connected, log, answer: (t) => push(bytes(t)), end: () => end() };
}

test('an absolute http request is forwarded in origin form, to the mapped address, one request per connection', async () => {
  const t = await plain('GET http://api.test:8080/a/b?c=1 HTTP/1.1\r\nHost: evil.test\r\nProxy-Connection: keep-alive\r\nConnection: keep-alive, X-Hop\r\nX-Hop: 1\r\nProxy-Authorization: x\r\nCookie: a=1\r\n\r\n');
  assert.deepEqual(t.connected, [['127.0.0.1', 8080]]);
  assert.equal(t.upstream.join(''), 'GET /a/b?c=1 HTTP/1.1\r\nHost: api.test:8080\r\nCookie: a=1\r\nConnection: close\r\n\r\n');
  assert.deepEqual(t.written, [], 'no tunnel answer of our own');
  t.answer('HTTP/1.1 200 OK\r\n\r\nhi');
  t.end();
  assert.deepEqual(t.written, ['HTTP/1.1 200 OK\r\n\r\nhi']);
  assert.equal(t.log.closed, 1);
});

test('the default port is 80, an address without a path asks for "/", a body follows by its Content-Length', async () => {
  const t = await plain('POST http://api.test HTTP/1.1\r\nContent-Length: 5\r\n\r\nab', { more: ['cde'] });
  assert.deepEqual(t.connected, [['127.0.0.1', 80]]);
  assert.equal(t.upstream.join(''), 'POST / HTTP/1.1\r\nHost: api.test\r\nContent-Length: 5\r\nConnection: close\r\n\r\nabcde');
  const q = await plain('GET http://api.test?x=1 HTTP/1.1\r\n\r\n');
  assert.match(q.upstream.join(''), /^GET \/\?x=1 HTTP\/1\.1\r\n/);
});

test('bytes past the request (a second request) close the connection and never reach the server', async () => {
  const early = await plain('GET http://api.test/ HTTP/1.1\r\n\r\nGET http://other.test/ HTTP/1.1\r\n\r\n');
  assert.equal(early.upstream.join('').includes('other.test'), false);
  assert.equal(early.log.closed, 1);
  const late = await plain('GET http://api.test/ HTTP/1.1\r\n\r\n', { more: ['GET http://other.test/ HTTP/1.1\r\n\r\n'] });
  assert.equal(late.upstream.join('').includes('other.test'), false);
  assert.equal(late.log.closed, 1);
});

test('a request the proxy cannot frame or trust ends with 400, a local target without a mapping with 502', async () => {
  for (const request of [
    'GET http://user@api.test/ HTTP/1.1\r\n\r\n', 'GET https://api.test/ HTTP/1.1\r\n\r\n', 'GET http://api.test:0/ HTTP/1.1\r\n\r\n',
    'POST http://api.test/ HTTP/1.1\r\nTransfer-Encoding: chunked\r\n\r\n', 'POST http://api.test/ HTTP/1.1\r\nContent-Length: 1\r\nContent-Length: 2\r\n\r\n',
    'POST http://api.test/ HTTP/1.1\r\nContent-Length: -1\r\n\r\n', 'GET http://api.test/ HTTP/1.1\r\nX : 1\r\n\r\n',
    'GET http://api.test/ HTTP/1.1\r\nA: 1\r\n folded\r\n\r\n', 'GET http://api.test/ HTTP/1.1\r\nA: 1\nB: 2\r\n\r\n',
  ]) {
    const t = await plain(request);
    assert.match(t.written[0] ?? '', /^HTTP\/1\.1 400/, request);
    assert.deepEqual(t.connected, [], request);
  }
  const local = new m.CYLHostMappingTable();
  const written = [];
  const s = new m.CYLConnectSession({ write: (b) => written.push(text(b)), close() {} },
    // eslint-disable-next-line sonarjs/no-hardcoded-ip -- [EN] the address form is the case under test. [CN] 该地址写法就是被测用例。
    { resolve: (h) => local.resolve(h, async () => '192.168.0.1'), connect: async () => assert.fail('connected') });
  s.feed(bytes('GET http://router.test/ HTTP/1.1\r\n\r\n'));
  await tick();
  assert.match(written[0], /^HTTP\/1\.1 502/);
});

test('a long request head (large cookies) is still read', async () => {
  const cookie = 'c=' + 'x'.repeat(20000);
  const t = await plain('GET http://api.test/ HTTP/1.1\r\nCookie: ' + cookie + '\r\n\r\n');
  assert.equal(t.upstream.join('').includes(cookie), true);
});

test('the ArkTS glue sends http to the proxy too', async () => {
  const fs = await import('node:fs');
  const glue = fs.readFileSync(new URL('../src/main/ets/CYLWebHostMapping.ets', import.meta.url), 'utf8');
  assert.match(glue, /insertProxyRule\(proxy, webview\.ProxySchemeFilter\.MATCH_HTTP\)/);
  assert.doesNotMatch(glue, /insertDirectRule/);
});

// [EN] A browser sends a request body without waiting for the connection, unlike bytes after CONNECT. [CN] 与 CONNECT 之后的字节不同，浏览器不等连接建立就发送请求体。
test('a body of 2 MiB sent while the connection is coming up arrives whole', async () => {
  const size = 2 * 1024 * 1024;
  const t = await plain('POST http://api.test/ HTTP/1.1\r\nContent-Length: ' + size + '\r\n\r\n' + 'z'.repeat(size));
  assert.equal(t.upstream.join('').endsWith('z'.repeat(size)), true);
  assert.equal(t.log.closed, 0);
});

// [EN] Pages on a private address went direct before http used the proxy, and must still do so: the proxy refuses local targets it has no mapping for.
// [CN] http 走代理之前私有地址的页面是直连的，现在仍须直连：代理会拒绝没有映射的本地目标。
test('private IPv4 literals are left out of the proxy, next to the rules of the app', async () => {
  const rules = m.cylPrivateBypassRules();
  assert.equal(rules.length, 18);
  for (const rule of ['10.*', '192.168.*', '172.16.*', '172.31.*']) assert.equal(rules.includes(rule), true, rule);
  assert.equal(rules.includes('172.15.*') || rules.includes('172.32.*'), false);
  const fs = await import('node:fs');
  const glue = fs.readFileSync(new URL('../src/main/ets/CYLWebHostMapping.ets', import.meta.url), 'utf8');
  assert.match(glue, /cylPrivateBypassRules\(\)\.concat\(rules\)\.forEach/);
});

// [EN] Sockets whose sends the test ends itself. [CN] 由测试控制发送何时结束的 socket。
function manualSocket() {
  const log = { sent: [], closed: 0 }, pending = [];
  return {
    log,
    send: (b) => { log.sent.push(text(b)); return new Promise((resolve, reject) => pending.push({ resolve, reject })); },
    close: () => { log.closed++; },
    next: async () => { pending.shift().resolve(); await tick(); },
    fail: async () => { pending.shift().reject(new Error('send failed')); await tick(); },
  };
}

// [EN] A session over ordered writers in both directions, as the ArkTS glue builds it. [CN] 两个方向都经过顺序写入器的会话，与 ArkTS 胶水层一致。
async function wired(head, { budget } = {}) {
  const page = manualSocket(), server = manualSocket(), got = {};
  const writer = new m.CYLOrderedWriter(page.send, page.close, 0, budget);
  const client = { write: (b) => writer.write(b), close: (now) => writer.close(now === true), onSendFailed: null };
  writer.onFail = () => { if (client.onSendFailed) client.onSendFailed(); };
  const network = {
    resolve: async () => '192.0.2.1',
    connect: async (ip, port, onData) => { got.data = onData; return m.cylOrderedUpstream(server.send, server.close, 1000, budget); },
  };
  const s = new m.CYLConnectSession(client, network, 15000, budget);
  s.feed(bytes(head));
  await tick();
  return { s, page, server, fromServer: (t) => got.data(bytes(t)) };
}
const TUNNEL = 'CONNECT a.test:443 HTTP/1.1\r\n\r\n';

test('a failed send toward the page drops what is queued, closes that socket at once and ends the server side', async () => {
  const t = await wired(TUNNEL);
  await t.page.next();
  t.fromServer('1111'); t.fromServer('2222'); t.fromServer('3333');
  t.s.feed(bytes('up')); t.s.feed(bytes('more'));
  await tick();
  await t.page.fail();
  assert.deepEqual([t.page.log.sent.slice(1), t.page.log.closed, t.server.log.closed], [['1111'], 1, 1]);
});

test('a failed send toward the server sends nothing more there and ends the page side after what it already has', async () => {
  const t = await wired(TUNNEL);
  await t.page.next();
  t.fromServer('answer');
  t.s.feed(bytes('AAAA')); t.s.feed(bytes('BBBB'));
  await tick();
  await t.server.fail();
  assert.deepEqual([t.server.log.sent, t.server.log.closed], [['AAAA'], 1]);
  await t.page.next();
  assert.deepEqual([t.page.log.sent.slice(1), t.page.log.closed], [['answer'], 1]);
});

test('a slow page gets the whole response: closing toward it has no time limit', async () => {
  let closed = 0;
  const sent = [];
  const writer = new m.CYLOrderedWriter((b) => new Promise((r) => setTimeout(() => { sent.push(text(b)); r(); }, 30)), () => closed++, 0);
  writer.write(bytes('a')); writer.write(bytes('b')); writer.write(bytes('c'));
  writer.close(false);
  await until(() => closed > 0);
  assert.deepEqual([sent, closed], [['a', 'b', 'c'], 1]);
  const glue = (await import('node:fs')).readFileSync(new URL('../src/main/ets/CYLWebHostMapping.ets', import.meta.url), 'utf8');
  assert.match(glue, /\(\): void => cylCloseQuietly\(\(\): Promise<void> => connection\.close\(\)\),\s*0\)/);
});

test('a client that leaves during the flush ends it', async () => {
  const page = manualSocket();
  const writer = new m.CYLOrderedWriter(page.send, page.close, 0);
  const client = { write: (b) => writer.write(b), close: (now) => writer.close(now === true) };
  let data = null, end = null;
  const s = new m.CYLConnectSession(client, { resolve: async () => '192.0.2.1', connect: async (ip, port, onData, onClose) => { data = onData; end = onClose; return { write() {}, close() {} }; } });
  s.feed(bytes(TUNNEL));
  await tick();
  data(bytes('x'));
  end();
  assert.equal(page.log.closed, 0, 'flushing');
  s.clientClosed();
  assert.equal(page.log.closed, 1);
});

test('queued bytes are limited per connection and over all connections; the connection above the limit ends', async () => {
  const one = manualSocket();
  let failed = 0;
  const writer = new m.CYLOrderedWriter(one.send, one.close, 0, new m.CYLByteBudget(100), 10);
  writer.onFail = () => failed++;
  writer.write(new Uint8Array(10));
  assert.equal(failed, 0, 'exactly the limit is kept');
  writer.write(new Uint8Array(1));
  assert.deepEqual([failed, one.log.closed], [1, 1]);
  const budget = new m.CYLByteBudget(15);
  const a = manualSocket(), b = manualSocket();
  const first = new m.CYLOrderedWriter(a.send, a.close, 0, budget, 10);
  const second = new m.CYLOrderedWriter(b.send, b.close, 0, budget, 10);
  first.write(new Uint8Array(10));
  second.write(new Uint8Array(6));
  assert.deepEqual([a.log.closed, b.log.closed, budget.used], [0, 1, 10]);
  await tick();
  await a.next();
  assert.equal(budget.used, 0, 'sent bytes are given back');
  assert.deepEqual([m.CYL_MAX_QUEUED_BYTES, m.CYL_MAX_HELD_BYTES], [64 * 1024 * 1024, 128 * 1024 * 1024]);
});

test('stalled connections that fill the total do not end a connection that holds little', () => {
  const writer = () => {
    const socket = manualSocket();
    return { socket, writer: new m.CYLOrderedWriter(socket.send, socket.close, 0) };
  };
  const mib = 1024 * 1024;
  const stalled = [writer(), writer(), writer()];
  stalled[0].writer.write(new Uint8Array(64 * mib));
  stalled[1].writer.write(new Uint8Array(64 * mib));
  stalled[2].writer.write(new Uint8Array(3 * m.CYL_FREE_HELD_BYTES));
  const small = writer();
  small.writer.write(new Uint8Array(m.CYL_FREE_HELD_BYTES));
  assert.equal(small.socket.log.closed, 0, 'the first bytes of a connection are outside the total');
  small.writer.write(new Uint8Array(1));
  assert.equal(small.socket.log.closed, 1, 'more than that counts, and the total is full');
  for (const s of stalled) s.writer.close(true);
  const next = writer();
  next.writer.write(new Uint8Array(2 * mib));
  assert.equal(next.socket.log.closed, 0, 'everything was given back');
  next.writer.close(true);
});

// [EN] A connection that is held: the head is fed, then the body in pieces. [CN] 暂不放行的连接：先送请求头，再分块送请求体。
async function held(head, budget) {
  let release;
  const gate = new Promise((r) => { release = r; });
  const written = [], upstream = [], log = { closed: 0, to: null };
  const network = {
    resolve: async () => '192.0.2.1',
    connect: async (ip, port) => { log.to = [ip, port]; await gate; return { write: (b) => upstream.push(b), close() {} }; },
  };
  const s = new m.CYLConnectSession({ write: (b) => written.push(text(b)), close: () => { log.closed++; } }, network, 15000, budget);
  s.feed(bytes(head));
  await tick();
  return { s, written, upstream, log, open: async () => { release(); await tick(); } };
}
const post = (length) => 'POST http://api.test/ HTTP/1.1\r\nContent-Length: ' + length + '\r\n\r\n';
const sizeOf = (list) => list.reduce((n, b) => n + b.length, 0);

test('a body of the limit sent while connecting arrives whole; one byte more is a 413', async () => {
  const limit = m.CYL_MAX_PENDING_HTTP_BYTES, piece = 64 * 1024;
  const t = await held(post(limit + 1));
  for (let i = 0; i < limit / piece; i++) t.s.feed(new Uint8Array(piece).fill(7));
  assert.deepEqual(t.written, []);
  const u = await held(post(limit));
  for (let i = 0; i < limit / piece; i++) u.s.feed(new Uint8Array(piece).fill(7));
  t.s.feed(new Uint8Array(1));
  assert.match(t.written[0], /^HTTP\/1\.1 413 /);
  assert.equal(t.log.closed, 1);
  await u.open();
  const head = Buffer.from(u.upstream[0]).toString('latin1').indexOf('\r\n\r\n');
  assert.equal(sizeOf(u.upstream) - (head < 0 ? 0 : head + 4), limit);
  await t.open();
});

test('collecting a large body does not copy everything for each piece', async () => {
  const piece = 1024, count = 8 * 1024;
  const t = await held(post(piece * count));
  const start = Date.now();
  for (let i = 0; i < count; i++) t.s.feed(new Uint8Array(piece).fill(7));
  assert.ok(Date.now() - start < 4000, 'took ' + (Date.now() - start) + ' ms');
  await t.open();
});

test('pending bytes are limited over all connections and given back', async () => {
  const budget = new m.CYLByteBudget(1000);
  const a = await held(post(800), budget), b = await held(post(800), budget);
  a.s.feed(new Uint8Array(800));
  b.s.feed(new Uint8Array(201));
  assert.match(b.written[0], /^HTTP\/1\.1 413 /);
  a.s.clientClosed();
  assert.equal(budget.used, 0);
  await a.open(); await b.open();
});

test('plain http: an IPv6 literal, a NUL in the head and a head over 64 KiB', async () => {
  const v6 = await plain('GET http://[2001:db8::1]:8080/x HTTP/1.1\r\n\r\n', { mappings: '2001:db8::1=203.0.113.9' });
  assert.deepEqual(v6.connected, [['203.0.113.9', 8080]]);
  assert.match(v6.upstream.join(''), /^GET \/x HTTP\/1\.1\r\nHost: \[2001:db8::1\]:8080\r\n/);
  const nul = await plain('GET http://api.test/ HTTP/1.1\r\nA: 1\0\r\n\r\n');
  assert.match(nul.written[0], /^HTTP\/1\.1 400/);
  const long = await plain('GET http://api.test/ HTTP/1.1\r\nA: ' + 'x'.repeat(65536) + '\r\n\r\n');
  assert.match(long.written[0], /^HTTP\/1\.1 400/);
  assert.deepEqual([nul.connected, long.connected], [[], []]);
});

test('onTunnel says null when nothing connected', async () => {
  const t = failover({ '192.0.2.1': 'refuse', '192.0.2.2': 'refuse' });
  await tick();
  assert.deepEqual(t.tunnels, [null]);
});

test('a plain http client that leaves before the answer ended aborts: nothing queued is sent, the server side closes at once', async () => {
  const t = await wired('POST http://a.test/ HTTP/1.1\r\nContent-Length: 8\r\n\r\n');
  t.s.feed(bytes('AAAA')); t.s.feed(bytes('BBBB'));
  await tick();
  t.s.clientClosed();
  assert.equal(t.server.log.closed, 1);
  const before = t.server.log.sent.length;
  await t.server.next();
  assert.equal(t.server.log.sent.length, before);
});

test('an onTunnel callback that throws does not fail the address', async () => {
  const t = make(table('a.test=192.0.2.1,192.0.2.2'));
  let calls = 0;
  t.s.onTunnel = () => { calls++; throw new Error('app bug'); };
  const warn = console.warn;
  console.warn = () => {};
  try {
    t.s.feed(bytes(TUNNEL));
    await tick();
  } finally {
    console.warn = warn;
  }
  assert.match(t.clientOut[0], /^HTTP\/1\.1 200/);
  assert.deepEqual([calls, t.log.connected, t.log.closedClient], [1, ['192.0.2.1', 443], 0]);
});

test('each mapped address has its own time, the total grows with the number of addresses', async () => {
  const tried = [], written = [];
  const t = table('x.test=192.0.2.1,192.0.2.2,192.0.2.3');
  t.fallbackToSystemDns = false;
  const network = {
    resolve: (h) => t.resolve(h, async () => null),
    connect: (ip) => { tried.push([ip, Date.now()]); return ip === '192.0.2.3' ? Promise.resolve({ write() {}, close() {} }) : new Promise(() => {}); },
  };
  // [EN] 300 ms in total for one address, 200 ms each: with shares of 300 ms each address had 100 ms. [CN] 单地址总时限 300 ms、每个地址 200 ms：按均分则每个只有 100 ms。
  const s = new m.CYLConnectSession({ write: (b) => written.push(text(b)), close() {} }, network, 300);
  s.feed(bytes(TUNNEL.replace('a.test', 'x.test')));
  await until(() => written.length > 0);
  assert.match(written[0], /^HTTP\/1\.1 200/);
  assert.ok(tried[1][1] - tried[0][1] >= 190 && tried[2][1] - tried[1][1] >= 190, JSON.stringify(tried));
});

test('a proxy call that never answers ends with a reason', async () => {
  assert.equal(await m.cylAnswerWithin((done) => done(null), 1000, 'late'), null);
  assert.equal(await m.cylAnswerWithin(() => {}, 20, 'late'), 'late');
  await assert.rejects(m.cylAnswerWithin(() => { throw new Error('boom'); }, 20, 'late'), /boom/);
  const glue = (await import('node:fs')).readFileSync(new URL('../src/main/ets/CYLWebHostMapping.ets', import.meta.url), 'utf8');
  assert.equal(glue.match(/cylAnswerWithin\(/g).length, 2);
});

test('stopping the proxy also ends a connection that is still sending the end of a response', async () => {
  const page = manualSocket();
  const writer = new m.CYLOrderedWriter(page.send, page.close, 0);
  const client = { write: (b) => writer.write(b), close: (now) => writer.close(now === true), whenClosed: (done) => writer.whenShut(done) };
  let data = null, end = null;
  const sessions = new Set();
  const s = new m.CYLConnectSession(client, { resolve: async () => '192.0.2.1', connect: async (ip, port, onData, onClose) => { data = onData; end = onClose; return { write() {}, close() {} }; } });
  sessions.add(s);
  s.onClosed = () => sessions.delete(s);
  s.feed(bytes(TUNNEL));
  await tick();
  data(bytes('x'));
  end();
  assert.deepEqual([page.log.closed, sessions.size], [0, 1], 'still flushing, still known');
  m.cylStopProxyServer(sessions, null);
  assert.deepEqual([page.log.closed, sessions.size], [1, 0]);
  const glue = (await import('node:fs')).readFileSync(new URL('../src/main/ets/CYLWebHostMapping.ets', import.meta.url), 'utf8');
  assert.match(glue, /whenClosed\(done: \(\) => void\): void \{\s*this\.writer\.whenShut\(done\);/);
});

test('a connection leaves the set once its socket is closed', async () => {
  const page = manualSocket();
  const writer = new m.CYLOrderedWriter(page.send, page.close, 0);
  let closed = 0, end = null;
  const s = new m.CYLConnectSession({ write: (b) => writer.write(b), close: (now) => writer.close(now === true), whenClosed: (done) => writer.whenShut(done) },
    { resolve: async () => '192.0.2.1', connect: async (ip, port, onData, onClose) => { end = onClose; return { write() {}, close() {} }; } });
  s.onClosed = () => closed++;
  s.feed(bytes(TUNNEL));
  await tick();
  end();
  assert.equal(closed, 0);
  await page.next();
  await until(() => closed > 0);
  assert.deepEqual([page.log.closed, closed], [1, 1]);
});

test('a start that fails removes the override too: it may still take effect later', async () => {
  const glue = (await import('node:fs')).readFileSync(new URL('../src/main/ets/CYLWebHostMapping.ets', import.meta.url), 'utf8');
  assert.equal(glue.match(/if \(reason !== null\) \{\s*await CYLWebHostMapping\.stopProxy\(\);/g).length, 2);
});

// [EN] A socket cannot be paused, so stalled connections are what fills memory: the total has a hard end, however many there are. [CN] socket 无法暂停，占用内存的正是停滞的连接：无论有多少连接，总量都有硬上限。
test('the bytes of any number of stalled connections stay under one bound', () => {
  const chunk = new Uint8Array(1024 * 1024);
  const small = new Uint8Array(64 * 1024);
  for (const piece of [chunk, small]) {
    const open = [];
    let held = 0;
    for (let i = 0; i < 4000; i++) {
      const socket = manualSocket();
      const writer = new m.CYLOrderedWriter(socket.send, socket.close, 0);
      writer.write(piece);
      if (socket.log.closed === 0) held += piece.length;
      open.push(writer);
    }
    for (const writer of open) writer.close(true);
    assert.ok(held <= 160 * 1024 * 1024, `held ${held / 1024 / 1024} MiB`);
  }
  const socket = manualSocket();
  const next = new m.CYLOrderedWriter(socket.send, socket.close, 0);
  next.write(chunk);
  assert.equal(socket.log.closed, 0, 'everything was given back');
  next.close(true);
});
