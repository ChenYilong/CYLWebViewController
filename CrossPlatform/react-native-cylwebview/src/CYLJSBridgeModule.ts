/**
 * [EN] The data of a call, an answer or an event: a JSON object. The native cores carry objects only (Android:
 *      `JSONObject?`), so an answer that is not an object reaches the page as null.
 * [CN] 调用、应答或事件的数据：一个 JSON 对象。原生核心只传递对象（Android：`JSONObject?`），非对象的应答到达页面时为 null。
 */
export type CYLJSBridgeData = Record<string, unknown>;

/**
 * [EN] Hands the result of a module method back to the page.
 * [CN] 把模块方法的结果交还页面。
 */
export type CYLJSBridgeResponseCallback = (responseData?: CYLJSBridgeData | null) => void;

/**
 * [EN] One method of a module. `responseCallback` is null when the page gave no callback.
 * [CN] 模块的一个方法。页面未传回调时 `responseCallback` 为 null。
 */
export type CYLJSBridgeMethod = (
  params: CYLJSBridgeData | null,
  responseCallback: CYLJSBridgeResponseCallback | null
) => void;

/**
 * [EN] A JSBridge module written in JavaScript: the page calls `window.CYLJSBridge.call(moduleName, method, data, callback)`.
 *      `methodInvokeMapper` sends a method of this module to another JavaScript module, `{ method: 'otherModule.otherMethod' }`,
 *      one level only, as in the native cores.
 * [CN] 用 JavaScript 编写的 JSBridge 模块：页面调用 `window.CYLJSBridge.call(moduleName, method, data, callback)`。
 *      `methodInvokeMapper` 把本模块的方法映射到另一个 JavaScript 模块，`{ method: 'otherModule.otherMethod' }`，与原生核心相同，只映射一层。
 */
export type CYLJSBridgeModule = {
  moduleName: string;
  methods: Record<string, CYLJSBridgeMethod>;
  methodInvokeMapper: Record<string, string>;
};

/**
 * [EN] The JavaScript modules of one `CYLWebView`, by name. Registering a name again replaces the module. Register the
 *      modules before the component renders: the names are read at each render and sent to the native side.
 * [CN] 一个 `CYLWebView` 的全部 JavaScript 模块，按名称索引。同名再次注册会替换。请在组件渲染之前注册模块：名称在每次渲染时读取并发给原生端。
 */
export class CYLJSBridgeModuleRegister {
  private modules = new Map<string, CYLJSBridgeModule>();

  /**
   * [EN] Grows by one with every `registerModule`: `CYLWebView` sends the names to the native side again only when it changed.
   * [CN] 每次 `registerModule` 加一：`CYLWebView` 仅在其变化时才重新把名称发给原生端。
   */
  version = 0;

  private listeners = new Set<() => void>();

  /**
   * [EN] Calls `listener` after every `registerModule`; returns the function that stops it. `CYLWebView` uses it to render
   *      again, so a module registered after the first render (in an effect) reaches the native side.
   * [CN] 每次 `registerModule` 之后调用 `listener`；返回停止监听的函数。`CYLWebView` 借此重新渲染，使首次渲染之后（如在 effect 中）
   *      注册的模块也能到达原生端。
   */
  subscribe(listener: () => void): () => void {
    this.listeners.add(listener);
    return () => {
      this.listeners.delete(listener);
    };
  }

  registerModule(
    moduleName: string,
    methods: Record<string, CYLJSBridgeMethod>,
    methodInvokeMapper: Record<string, string> = {}
  ): void {
    this.modules.set(moduleName, { moduleName, methods, methodInvokeMapper });
    this.version += 1;
    this.listeners.forEach((listener) => listener());
  }

  getModule(moduleName: string): CYLJSBridgeModule | undefined {
    return this.modules.get(moduleName);
  }

  /**
   * [EN] Every name the page can call, as `"module.method"` (the mapped names too). The native side forwards these calls.
   * [CN] 页面可以调用的全部名称，格式为 `"module.method"`（包括被映射的名称）。原生端转发这些调用。
   */
  moduleMethods(): string[] {
    const names: string[] = [];
    for (const module of this.modules.values()) {
      for (const method of new Set([...Object.keys(module.methods), ...Object.keys(module.methodInvokeMapper)])) {
        names.push(module.moduleName + '.' + method);
      }
    }
    return names;
  }
}
