import {
  codegenNativeCommands,
  codegenNativeComponent,
  type CodegenTypes,
  type HostComponent,
  type ViewProps,
} from 'react-native';
import type * as React from 'react';

/**
 * [EN] A call of the page for a module registered in JavaScript, as JSON text `{module, method, data, callbackId}`.
 *      `callbackId` is a token of the native side (not the page's own id), or null when the page gave no callback;
 *      answer with the command `respond`.
 * [CN] 页面对 JavaScript 模块的一次调用，JSON 文本 `{module, method, data, callbackId}`。`callbackId` 是原生端生成的令牌（不是页面自己的 id），
 *      页面未传回调时为 null；用命令 `respond` 应答。
 */
type BridgeMessageEvent = Readonly<{ message: string }>;

type BridgeReadyEvent = Readonly<{}>;

type AddressBarPressEvent = Readonly<{}>;

/** [EN] The address the native address field shows; "" when there is none. [CN] 原生地址栏显示的地址；没有时为 ""。 */
type AddressChangeEvent = Readonly<{ url: string }>;

/** [EN] Whether there is a page to go back or forward to. [CN] 能否后退与前进。 */
type HistoryChangeEvent = Readonly<{ canGoBack: boolean; canGoForward: boolean }>;

/**
 * [EN] One step of a page load: `state` is "started", "progress", "finished" or "failed"; `url` and `description` are ""
 *      where they do not apply, `progress` is 0 to 100 (with "progress" only).
 * [CN] 页面加载的一步：`state` 为 "started"、"progress"、"finished" 或 "failed"；`url` 与 `description` 不适用时为 ""，
 *      `progress` 为 0 到 100（仅 "progress" 时有意义）。
 */
type LoadStateChangeEvent = Readonly<{ state: string; url: string; progress: CodegenTypes.Int32; description: string }>;

/**
 * [EN] The page to show: `uri`, or `html` (with `baseUrl` as its address).
 * [CN] 要展示的页面：`uri`，或 `html`（`baseUrl` 为其地址）。
 */
type Source = Readonly<{ uri?: string; html?: string; baseUrl?: string }>;

export interface NativeProps extends ViewProps {
  source?: Source;
  /**
   * [EN] The methods of the JavaScript modules, each `"module.method"`. The native side forwards the page's calls of
   *      these names as `onBridgeMessage`; a native method of the same name wins.
   * [CN] JavaScript 模块的方法，每项为 `"module.method"`。原生端把页面对这些名称的调用通过 `onBridgeMessage` 转发；同名的原生方法优先。
   */
  moduleMethods?: ReadonlyArray<string>;
  /**
   * [EN] Whether the native address field of the core's container (CYLSearch's `CYLSearchBarView`) is shown above the page.
   * [CN] 是否在网页上方显示核心容器的原生地址栏（CYLSearch 的 `CYLSearchBarView`）。
   */
  addressBarVisible?: CodegenTypes.WithDefault<boolean, true>;
  /**
   * [EN] Hosts the Ajax hook treats as one site (`CYLJSBridgeConfig.ajaxSameSiteHosts`). Empty: those of `CYLWebViewHost.config`.
   * [CN] Ajax hook 视为同一站点的主机（`CYLJSBridgeConfig.ajaxSameSiteHosts`）。为空时用 `CYLWebViewHost.config` 的值。
   */
  ajaxSameSiteHosts?: ReadonlyArray<string>;
  /**
   * [EN] The largest answer body the Ajax hook passes to the page, in bytes. 0: that of `CYLWebViewHost.config`.
   * [CN] Ajax hook 传给页面的应答 body 上限（字节）。0：用 `CYLWebViewHost.config` 的值。
   */
  ajaxMaxResponseBytes?: CodegenTypes.WithDefault<CodegenTypes.Double, 0>;
  /** [EN] Whether a pull at the top of the page reloads it. [CN] 在页面顶部下拉是否重新加载。 */
  refreshEnabled?: CodegenTypes.WithDefault<boolean, true>;
  /**
   * [EN] true keeps the page the server sent with a main frame answer of 401, 403 or 404: it counts as loaded. Default false: every status of 400 or more shows the error page. An answer with `Content-Length: 0` shows the error page. A change counts for the next answer. An empty answer without a `Content-Length` shows WebView's own error page and counts as loaded.
   * [CN] 为 true 时保留主 frame 的 401、403、404 应答中服务器发来的页面，视为加载成功。默认 false：任何不小于 400 的状态码都显示错误页。`Content-Length: 0` 的应答仍显示错误页。修改从下一个应答起生效。没有 `Content-Length` 的空应答显示 WebView 自带的错误页，并视为加载成功。
   */
  keepsServerErrorPage?: CodegenTypes.WithDefault<boolean, false>;
  /**
   * [EN] Whether a tap on the native address field edits it. False makes the field a button: a tap sends `onAddressBarPress`
   *      and the text is not edited (its back, forward and stop buttons work as before).
   * [CN] 点击原生地址栏是否进入编辑。为 false 时地址栏是一个按钮：点击发送 `onAddressBarPress`，文字不可编辑（后退、前进与停止按钮照常工作）。
   */
  addressBarEditable?: CodegenTypes.WithDefault<boolean, true>;
  /** [EN] The address field was tapped while `addressBarEditable` is false. [CN] `addressBarEditable` 为 false 时地址栏被点击。 */
  onAddressBarPress?: CodegenTypes.DirectEventHandler<AddressBarPressEvent>;
  onAddressChange?: CodegenTypes.DirectEventHandler<AddressChangeEvent>;
  onHistoryChange?: CodegenTypes.DirectEventHandler<HistoryChangeEvent>;
  onLoadStateChange?: CodegenTypes.DirectEventHandler<LoadStateChangeEvent>;
  onBridgeMessage?: CodegenTypes.DirectEventHandler<BridgeMessageEvent>;
  /**
   * [EN] The page's first message arrived (the bridge script ran). Once per page.
   * [CN] 收到页面的第一条消息（桥接脚本已运行）。每个页面一次。
   */
  onBridgeReady?: CodegenTypes.DirectEventHandler<BridgeReadyEvent>;
}

type ComponentType = HostComponent<NativeProps>;

interface NativeCommands {
  loadUrl: (viewRef: React.ElementRef<ComponentType>, url: string) => void;
  /**
   * [EN] Loads a text as if it were typed into the address field and Go were pressed: the core completes the scheme and
   *      the field shows the address.
   * [CN] 像在地址栏中输入并按下“前往”一样加载一段文本：核心补全协议，地址栏显示该地址。
   */
  loadAddress: (viewRef: React.ElementRef<ComponentType>, text: string) => void;
  /** [EN] One step back in the page's history; nothing without a page to go back to. [CN] 网页历史后退一步；没有可后退的页面时不做任何事。 */
  goBack: (viewRef: React.ElementRef<ComponentType>) => void;
  /** [EN] Loads the page again; on the error page, the address that failed. [CN] 重新加载页面；在错误页上则加载失败的地址。 */
  reload: (viewRef: React.ElementRef<ComponentType>) => void;
  /** [EN] Stops the load. [CN] 停止加载。 */
  stopLoading: (viewRef: React.ElementRef<ComponentType>) => void;
  /** [EN] `data` is JSON text: an object, or "null". [CN] `data` 为 JSON 文本：对象或 "null"。 */
  dispatchEvent: (viewRef: React.ElementRef<ComponentType>, eventName: string, data: string) => void;
  /** [EN] `data` is JSON text: an object, or "null". [CN] `data` 为 JSON 文本：对象或 "null"。 */
  respond: (viewRef: React.ElementRef<ComponentType>, callbackId: string, data: string) => void;
}

export const Commands: NativeCommands = codegenNativeCommands<NativeCommands>({
  supportedCommands: ['loadUrl', 'loadAddress', 'goBack', 'reload', 'stopLoading', 'dispatchEvent', 'respond'],
});

export default codegenNativeComponent<NativeProps>('CylwebviewView') as ComponentType;
