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

/** [EN] The address the native address field shows; "" when there is none. [CN] 原生地址栏显示的地址；没有时为 ""。 */
type AddressChangeEvent = Readonly<{ url: string }>;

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
  /** [EN] Whether a pull at the top of the page reloads it. [CN] 在页面顶部下拉是否重新加载。 */
  refreshEnabled?: CodegenTypes.WithDefault<boolean, true>;
  onAddressChange?: CodegenTypes.DirectEventHandler<AddressChangeEvent>;
  onLoadStateChange?: CodegenTypes.DirectEventHandler<LoadStateChangeEvent>;
  onBridgeMessage?: CodegenTypes.DirectEventHandler<BridgeMessageEvent>;
  /**
   * [EN] The page's first message arrived (the bridge script ran). Once per view, not once per page.
   * [CN] 收到页面的第一条消息（桥接脚本已运行）。每个视图一次，而不是每个页面一次。
   */
  onBridgeReady?: CodegenTypes.DirectEventHandler<BridgeReadyEvent>;
}

type ComponentType = HostComponent<NativeProps>;

interface NativeCommands {
  loadUrl: (viewRef: React.ElementRef<ComponentType>, url: string) => void;
  /** [EN] `data` is JSON text: an object, or "null". [CN] `data` 为 JSON 文本：对象或 "null"。 */
  dispatchEvent: (viewRef: React.ElementRef<ComponentType>, eventName: string, data: string) => void;
  /** [EN] `data` is JSON text: an object, or "null". [CN] `data` 为 JSON 文本：对象或 "null"。 */
  respond: (viewRef: React.ElementRef<ComponentType>, callbackId: string, data: string) => void;
}

export const Commands: NativeCommands = codegenNativeCommands<NativeCommands>({
  supportedCommands: ['loadUrl', 'dispatchEvent', 'respond'],
});

export default codegenNativeComponent<NativeProps>('CylwebviewView') as ComponentType;
