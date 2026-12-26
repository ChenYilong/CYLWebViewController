import {
  CYLHeaderPair, CYLLocalRequest, CYLLocalResponse, CYLLocalRouter, cylFormEncode
} from './CYLLocalHttp';

/**
 * [EN] The example's endpoints, pure (no socket, no timer): the same answers as `CYLExampleLocalServer.kt` of the Android
 *      example, so the `localServerScenarios` of Example-Shared/catalog/cyl_webview_scenarios.json mean the same thing on
 *      both platforms: `/echo`, `/status/<n>`, `/slow?ms=` (the wait is the response's `delayMs`, which the socket server
 *      honours), `/cookie`, `/dns`, and the single sign-on style chain `/sso/start` -> `/sso/hop` -> `/sso/final` over two
 *      hosts of one server. `/web/` (the files of Example-Shared/web) is the asset route the socket server adds.
 *      Differences from Android: `/status/<n>` answers 400 for a number outside 100 to 599 (Android would write an
 *      invalid status line); the form encoding of the redirect parameters is Java's (`cylFormEncode`), so the Location
 *      headers are the same bytes.
 * [CN] 示例的接口，纯逻辑（无 socket、无计时器）：与 Android 示例 `CYLExampleLocalServer.kt` 的应答相同，使 Example-Shared/catalog/
 *      cyl_webview_scenarios.json 的 `localServerScenarios` 在两个平台上含义一致：`/echo`、`/status/<n>`、`/slow?ms=`（等待时间是
 *      响应的 `delayMs`，由 socket 服务器执行）、`/cookie`、`/dns`，以及同一服务两个主机之间的单点登录式链
 *      `/sso/start` -> `/sso/hop` -> `/sso/final`。`/web/`（Example-Shared/web 的文件）是 socket 服务器添加的资源路由。
 *      与 Android 的差异：`/status/<n>` 在数字不在 100 到 599 时返回 400（Android 会写出无效的状态行）；重定向参数的表单编码与
 *      Java 相同（`cylFormEncode`），因此 Location 头的字节一致。
 */

const CYL_TEXT: string = 'text/plain; charset=utf-8';
export const CYL_SLOW_DEFAULT_MS: number = 1000;
export const CYL_SLOW_MAX_MS: number = 10000;

function cylEnc(text: string | undefined): string {
  return cylFormEncode(text ?? '(none)');
}

/**
 * [EN] The body of `/echo`: method, content type (null when absent), body text, its length in bytes and who sent it, as on
 *      Android: a web view adds `X-Requested-With` or `Sec-Fetch-Mode`, the app's own connection (the Ajax hook) does not.
 * [CN] `/echo` 的正文：方法、内容类型（没有则为 null）、正文文本、字节数以及发送者，与 Android 相同：WebView 会添加
 *      `X-Requested-With` 或 `Sec-Fetch-Mode`，App 自己的连接（Ajax hook）不会。
 */
export function cylEchoBody(request: CYLLocalRequest): string {
  const contentType = request.header('content-type');
  const fromWebView = request.header('x-requested-with') !== undefined || request.header('sec-fetch-mode') !== undefined;
  return '{"method":' + JSON.stringify(request.method) + ',"contentType":' +
    (contentType === undefined ? 'null' : JSON.stringify(contentType)) + ',"body":' + JSON.stringify(request.bodyText) +
    ',"length":' + request.body.length + ',"sentBy":' + (fromWebView ? '"web view"' : '"app"') + '}';
}

/** [EN] The milliseconds of `/slow?ms=`: 1000 when missing or not a number, clamped to 0..10000. [CN] `/slow?ms=` 的毫秒数：缺失或不是数字时为 1000，限制在 0..10000。 */
export function cylSlowMs(request: CYLLocalRequest): number {
  const text = request.param('ms');
  const parsed = text !== undefined && /^-?[0-9]{1,15}$/.test(text) ? Number(text) : CYL_SLOW_DEFAULT_MS;
  return Math.min(Math.max(parsed, 0), CYL_SLOW_MAX_MS);
}

/** [EN] The host names the example's pages and cards use for the local server. [CN] 示例页面与卡片访问本地服务器时使用的主机名。 */
export const CYL_LOCAL_HOSTS: string[] = ['127.0.0.1', 'localhost', 'api.cyl.test'];

/** [EN] As Android: a redirect cannot carry a header, so it carries the request's `token` in the query; none, unchanged. [CN] 与 Android 相同：重定向不能带头，因此把请求的 `token` 放进查询参数；没有则原样。 */
export function cylWithToken(url: string, token: string | undefined): string {
  return token === undefined ? url : url + (url.includes('?') ? '&' : '?') + 'token=' + cylFormEncode(token);
}

/**
 * [EN] Registers the example's endpoints on `router`. `origin` gives "http://<host>:<port>" of the running server (the
 *      redirects of the chain go between `localhost` and `127.0.0.1`).
 * [CN] 在 `router` 上注册示例的接口。`origin` 返回运行中服务的 "http://<host>:<port>"（链上的重定向在 `localhost` 与 `127.0.0.1` 之间跳转）。
 */
export function cylRegisterExampleRoutes(router: CYLLocalRouter, origin: (host: string) => string): void {
  router.route('/echo', (request: CYLLocalRequest): CYLLocalResponse =>
    CYLLocalResponse.text(cylEchoBody(request), 200, 'application/json; charset=utf-8'));
  router.route('/status/', (request: CYLLocalRequest): CYLLocalResponse => {
    const last = request.path.substring(request.path.lastIndexOf('/') + 1);
    const number = /^[0-9]{1,3}$/.test(last) ? Number(last) : 400;
    const response = CYLLocalResponse.text('status ' + last, number >= 100 && number <= 599 ? number : 400, CYL_TEXT);
    // [EN] The burst page asks it from another origin. [CN] 并发页面从另一个源请求它。
    response.headers.push(new CYLHeaderPair('Access-Control-Allow-Origin', '*'));
    return response;
  });
  router.route('/slow', (request: CYLLocalRequest): CYLLocalResponse => {
    const ms = cylSlowMs(request);
    const response = CYLLocalResponse.text('slow done after ' + ms + ' ms', 200, CYL_TEXT);
    response.delayMs = ms;
    return response;
  });
  // [EN] `/cookies` is an alias of `/cookie`; no page asks for it. [CN] `/cookies` 是 `/cookie` 的别名；没有页面请求它。
  for (const path of ['/cookie', '/cookies']) {
    router.route(path, (request: CYLLocalRequest): CYLLocalResponse =>
      CYLLocalResponse.text('Cookie header the server got: ' + (request.header('cookie') ?? '(none)'), 200, CYL_TEXT,
        [new CYLHeaderPair('Set-Cookie', 'cylLocal=1; Path=/; Max-Age=60')]));
  }
  router.route('/dns', (request: CYLLocalRequest): CYLLocalResponse =>
    CYLLocalResponse.text('host ' + request.host, 200, CYL_TEXT));
  router.route('/sso/start', (request: CYLLocalRequest): CYLLocalResponse =>
    CYLLocalResponse.redirect(
      cylWithToken(origin('localhost') + '/sso/hop?start=' + cylEnc(request.header('cookie')), request.param('token')),
      [new CYLHeaderPair('Set-Cookie', 'sid=chain; Path=/; Max-Age=60')]));
  router.route('/sso/hop', (request: CYLLocalRequest): CYLLocalResponse =>
    CYLLocalResponse.redirect(cylWithToken(origin('127.0.0.1') + '/sso/final?start=' + cylEnc(request.param('start')) + '&hop=' +
      cylEnc(request.header('cookie')), request.param('token')), [new CYLHeaderPair('Set-Cookie', 'hop=chain; Path=/; Max-Age=60')]));
  router.route('/sso/final', (request: CYLLocalRequest): CYLLocalResponse =>
    CYLLocalResponse.redirect(cylWithToken('/web/local/sso.html?start=' + cylEnc(request.param('start')) + '&hop=' +
      cylEnc(request.param('hop')) + '&final=' + cylEnc(request.header('cookie')), request.param('token'))));
}

/** [EN] Replaces `{port}` and `{token}` of a catalog address with the running port and this run's token. [CN] 把目录地址中的 `{port}`、`{token}` 换成运行中的端口和本次的令牌。 */
export function cylResolveLocalAddress(address: string, port: number, token: string = ''): string {
  return address.split('{port}').join(String(port)).split('{token}').join(token);
}
