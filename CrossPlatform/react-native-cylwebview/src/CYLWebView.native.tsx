import { useEffect, useImperativeHandle, useMemo, useReducer, useRef, type ComponentRef, type Ref } from 'react';
import type { ViewProps } from 'react-native';
import NativeWebView, { Commands } from './CylwebviewViewNativeComponent';
import { CYLJSBridgeMessageDispatcher, type CYLJSBridgeNativeMessage } from './CYLJSBridgeMessageDispatcher';
import { CYLJSBridgeModuleRegister, type CYLJSBridgeData } from './CYLJSBridgeModule';
import { cylWebViewLoadState, type CYLWebViewLoadState } from './CYLWebViewLoadState';

/**
 * [EN] The page to show: `uri`, or `html` (with `baseUrl` as its address).
 * [CN] 要展示的页面：`uri`，或 `html`（`baseUrl` 为其地址）。
 */
export type CYLWebViewSource = { uri?: string; html?: string; baseUrl?: string };

/**
 * [EN] A call of the page for a JavaScript module. `callbackId` is a token of the native side, not the page's own id.
 * [CN] 页面对 JavaScript 模块的一次调用。`callbackId` 是原生端生成的令牌，不是页面自己的 id。
 */
export type CYLJSBridgeMessage = {
  module: string;
  method: string;
  data: CYLJSBridgeData | null;
  callbackId: string | null;
};

/**
 * [EN] The commands of a `CYLWebView`, through its `ref`.
 * [CN] `CYLWebView` 的命令，通过 `ref` 调用。
 */
export type CYLWebViewHandle = {
  loadUrl: (url: string) => void;
  /**
   * [EN] Loads a text as if it were typed into the address field and Go were pressed (the core completes the scheme).
   * [CN] 像在地址栏中输入并按下“前往”一样加载一段文本（核心补全协议）。
   */
  loadAddress: (text: string) => void;
  /** [EN] One step back in the page's history. Nothing happens without a page to go back to. [CN] 网页历史后退一步。没有可后退的页面时不做任何事。 */
  goBack: () => void;
  /** [EN] Loads the page again; while the error page is shown, the address that failed. [CN] 重新加载页面；错误页展示时加载失败的地址。 */
  reload: () => void;
  /** [EN] Stops the load, as the stop button of the address field does. [CN] 停止加载，与地址栏的停止按钮相同。 */
  stopLoading: () => void;
  /** [EN] Sends an event to the page: `window.CYLJSBridge.on(eventName, callback)`. [CN] 向页面发送事件。 */
  dispatchEvent: (eventName: string, data?: CYLJSBridgeData | null) => void;
  /**
   * [EN] Answers a call seen in `onMessage` whose module method does not answer itself. A token is answered once.
   * [CN] 应答 `onMessage` 中看到的、其模块方法自己不应答的调用。一个令牌只能应答一次。
   */
  respond: (callbackId: string, data?: CYLJSBridgeData | null) => void;
};

export type CYLWebViewProps = ViewProps & {
  /** [EN] The same as `source={{ uri: url }}`; `source` wins when both are given. [CN] 等同于 `source={{ uri: url }}`；两者都给时以 `source` 为准。 */
  url?: string;
  source?: CYLWebViewSource;
  /**
   * [EN] The JavaScript modules the page can call. Sync calls (`window.CYLJSBridge.syncCall`) never reach them: only a
   *      module registered natively can answer one (README, "Sync calls").
   * [CN] 页面可以调用的 JavaScript 模块。同步调用（`window.CYLJSBridge.syncCall`）不会得到它们的应答：只有原生注册的模块才能应答（见 README「同步调用」）。
   */
  moduleRegister?: CYLJSBridgeModuleRegister;
  /** [EN] Every call forwarded to JavaScript, before its module method runs. [CN] 每一次转发到 JavaScript 的调用，在模块方法执行之前。 */
  onMessage?: (message: CYLJSBridgeMessage) => void;
  /** [EN] The first message of a page arrived. Once per page (every platform of this library). [CN] 收到页面的第一条消息。每个页面一次（本库各平台一致）。 */
  onBridgeReady?: () => void;
  /**
   * [EN] Whether the native address field of the core's container (CYLSearch's `CYLSearchBarView`) is shown above the page. Default true.
   * [CN] 是否在网页上方显示核心容器的原生地址栏（CYLSearch 的 `CYLSearchBarView`）。默认 true。
   */
  addressBarVisible?: boolean;
  /**
   * [EN] Hosts the Ajax hook treats as one site, as `ajaxSameSiteHosts` of the Android library: a `withCredentials`
   *      request between two of them carries Strict and Lax cookies. Default empty (that of `CYLWebViewHost.config`).
   * [CN] Ajax hook 视为同一站点的主机（Android 库的 `ajaxSameSiteHosts`）：两者之间的 `withCredentials` 请求携带 Strict 与
   *      Lax Cookie。默认为空（用 `CYLWebViewHost.config` 的值）。
   */
  ajaxSameSiteHosts?: ReadonlyArray<string>;
  /**
   * [EN] The largest answer body the Ajax hook passes to the page, in bytes. Default 0 (that of `CYLWebViewHost.config`;
   *      the library's default there).
   * [CN] Ajax hook 传给页面的应答 body 上限（字节）。默认 0（用 `CYLWebViewHost.config` 的值，其默认即库的默认值）。
   */
  ajaxMaxResponseBytes?: number;
  /** [EN] Whether a pull at the top of the page reloads it. Default true. [CN] 在页面顶部下拉是否重新加载。默认 true。 */
  refreshEnabled?: boolean;
  /**
   * [EN] true keeps the page the server sent with a main frame answer of 401, 403 or 404: it counts as loaded. Default false: every status of 400 or more shows the error page. An answer with `Content-Length: 0` shows the error page. A change counts for the next answer. An empty answer without a `Content-Length` shows WebView's own error page and counts as loaded.
   * [CN] 为 true 时保留主 frame 的 401、403、404 应答中服务器发来的页面，视为加载成功。默认 false：任何不小于 400 的状态码都显示错误页。`Content-Length: 0` 的应答仍显示错误页。修改从下一个应答起生效。没有 `Content-Length` 的空应答显示 WebView 自带的错误页，并视为加载成功。
   */
  keepsServerErrorPage?: boolean;
  /**
   * [EN] Whether a tap on the native address field edits it. Default true. False makes the field a button that calls
   *      `onAddressBarPress`: show your own address page there and load its result with `loadAddress`.
   * [CN] 点击原生地址栏是否进入编辑。默认 true。为 false 时地址栏是一个调用 `onAddressBarPress` 的按钮：
   *      在其中展示自己的地址页面，并用 `loadAddress` 加载其结果。
   */
  addressBarEditable?: boolean;
  /** [EN] The address field was tapped while `addressBarEditable` is false. [CN] `addressBarEditable` 为 false 时地址栏被点击。 */
  onAddressBarPress?: () => void;
  /**
   * [EN] The address the address field shows changed: the page that loads or is shown (navigation, redirects, Back). Null: none.
   * [CN] 地址栏显示的地址发生变化：正在加载或已展示的页面（导航、重定向、后退）。null 表示没有地址。
   */
  onAddressChange?: (url: string | null) => void;
  /**
   * [EN] Whether `goBack()` and a step forward can go anywhere, for the system Back key. Also sent when nothing changed.
   * [CN] `goBack()` 与前进是否有页面可去，用于系统返回键。即使没有变化也会发送。
   */
  onHistoryChange?: (history: { canGoBack: boolean; canGoForward: boolean }) => void;
  /** [EN] Every step of a page load: started, progress, finished, failed. [CN] 页面加载的每一步：开始、进度、结束、失败。 */
  onLoadStateChange?: (state: CYLWebViewLoadState) => void;
  ref?: Ref<CYLWebViewHandle>;
};

/**
 * [EN] A web view with the JSBridge engine of CYLWebViewController (Android: the core's container, `CYLWebViewContainer`:
 *      its `CYLWebView` with the native address field, progress HUD, error page with Retry and pull to refresh). The same pages as
 *      on iOS run in it: `window.CYLJSBridge`, event `CYLJSBridgeReady`.
 * [CN] 带有 CYLWebViewController JSBridge 引擎的 WebView（Android：核心的 `CYLWebView`）。与 iOS 运行相同的页面。
 */
export function CYLWebView({
  url,
  source,
  moduleRegister,
  onMessage,
  onBridgeReady,
  onAddressChange,
  onHistoryChange,
  onAddressBarPress,
  onLoadStateChange,
  ref,
  ...rest
}: CYLWebViewProps) {
  const nativeRef = useRef<ComponentRef<typeof NativeWebView>>(null);
  const sendToPage = useRef((message: CYLJSBridgeNativeMessage) => {
    const view = nativeRef.current;
    if (!view) {
      return;
    }
    if (message.messageType === 'callback') {
      Commands.respond(view, message.callbackId, JSON.stringify(message.data));
    } else {
      Commands.dispatchEvent(view, message.eventName, JSON.stringify(message.data));
    }
  }).current;
  const dispatcher = useMemo(
    () => new CYLJSBridgeMessageDispatcher(moduleRegister ?? new CYLJSBridgeModuleRegister(), sendToPage),
    [moduleRegister, sendToPage]
  );

  // [EN] A new array on every render would make the native side register every module again.
  // [CN] 每次渲染都生成新数组会让原生端重新注册所有模块。
  // [EN] A module registered after this render bumps the register's version; subscribe so that it renders again.
  // [CN] 本次渲染之后注册的模块会使注册表的 version 增加；订阅它，以便重新渲染。
  const [, rerender] = useReducer((count: number) => count + 1, 0);
  useEffect(() => moduleRegister?.subscribe(rerender), [moduleRegister]);
  const moduleVersion = moduleRegister?.version;
  const moduleMethods = useMemo(
    () => moduleRegister?.moduleMethods(),
    // eslint-disable-next-line react-hooks/exhaustive-deps
    [moduleRegister, moduleVersion]
  );

  useImperativeHandle(
    ref,
    () => ({
      loadUrl: (value) => {
        if (nativeRef.current) {
          Commands.loadUrl(nativeRef.current, value);
        }
      },
      loadAddress: (text) => {
        if (nativeRef.current) {
          Commands.loadAddress(nativeRef.current, text);
        }
      },
      goBack: () => {
        if (nativeRef.current) {
          Commands.goBack(nativeRef.current);
        }
      },
      reload: () => {
        if (nativeRef.current) {
          Commands.reload(nativeRef.current);
        }
      },
      stopLoading: () => {
        if (nativeRef.current) {
          Commands.stopLoading(nativeRef.current);
        }
      },
      dispatchEvent: (eventName, data) => dispatcher.dispatchEvent(eventName, data),
      respond: (callbackId, data) => sendToPage({ messageType: 'callback', callbackId, data: data ?? null }),
    }),
    [dispatcher, sendToPage]
  );

  return (
    <NativeWebView
      {...rest}
      ref={nativeRef}
      source={source ?? (url ? { uri: url } : undefined)}
      moduleMethods={moduleMethods}
      onBridgeMessage={(event) => {
        // [EN] Parsed once; text that is not a JSON object is dropped here. [CN] 只解析一次；不是 JSON 对象的文本在此丢弃。
        let message: unknown;
        try {
          message = JSON.parse(event.nativeEvent.message);
        } catch {
          return;
        }
        if (typeof message !== 'object' || message === null || Array.isArray(message)) {
          return;
        }
        onMessage?.(message as CYLJSBridgeMessage);
        dispatcher.dispatchMessage(message);
      }}
      onBridgeReady={onBridgeReady ? () => onBridgeReady() : undefined}
      onAddressBarPress={onAddressBarPress ? () => onAddressBarPress() : undefined}
      onAddressChange={onAddressChange ? (event) => onAddressChange(event.nativeEvent.url || null) : undefined}
      onHistoryChange={
        onHistoryChange
          ? (event) => onHistoryChange({ canGoBack: event.nativeEvent.canGoBack, canGoForward: event.nativeEvent.canGoForward })
          : undefined
      }
      onLoadStateChange={
        onLoadStateChange
          ? (event) => {
              const state = cylWebViewLoadState(event.nativeEvent);
              if (state) {
                onLoadStateChange(state);
              }
            }
          : undefined
      }
    />
  );
}
