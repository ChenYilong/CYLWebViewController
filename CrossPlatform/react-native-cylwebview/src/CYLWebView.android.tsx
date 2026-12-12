import { useEffect, useImperativeHandle, useMemo, useReducer, useRef, type ComponentRef, type Ref } from 'react';
import type { ViewProps } from 'react-native';
import NativeWebView, { Commands } from './CylwebviewViewNativeComponent';
import { CYLJSBridgeMessageDispatcher, type CYLJSBridgeNativeMessage } from './CYLJSBridgeMessageDispatcher';
import { CYLJSBridgeModuleRegister, type CYLJSBridgeData } from './CYLJSBridgeModule';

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
  ref?: Ref<CYLWebViewHandle>;
};

/**
 * [EN] A web view with the JSBridge engine of CYLWebViewController (Android: the core's `CYLWebView`). The same pages as
 *      on iOS run in it: `window.CYLJSBridge` (legacy alias `window.KKJSBridge`), event `CYLJSBridgeReady`.
 * [CN] 带有 CYLWebViewController JSBridge 引擎的 WebView（Android：核心的 `CYLWebView`）。与 iOS 运行相同的页面。
 */
export function CYLWebView({ url, source, moduleRegister, onMessage, onBridgeReady, ref, ...rest }: CYLWebViewProps) {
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
    />
  );
}
