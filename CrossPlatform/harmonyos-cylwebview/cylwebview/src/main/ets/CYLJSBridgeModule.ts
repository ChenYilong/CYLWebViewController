// [EN] The module types of the JSBridge. Plain TypeScript with no ArkUI import, so `node --test` runs it.
// [CN] JSBridge 的模块类型。纯 TypeScript，不导入 ArkUI，因此 `node --test` 可以运行。

/**
 * [EN] The data of a call, an answer or an event: a JSON object, or null.
 * [CN] 调用、应答或事件携带的数据：一个 JSON 对象，或 null。
 */
export type CYLJSBridgeData = Record<string, Object> | null;

/**
 * [EN] Hands the result of a module method back to the caller (the page, or native code that called `dispatchCall`).
 * [CN] 把模块方法的结果交还调用方（页面，或调用 `dispatchCall` 的原生代码）。
 */
export type CYLJSBridgeResponseCallback = (responseData: CYLJSBridgeData) => void;

/**
 * [EN] One method of a module. On iOS this is `- (void)method:(CYLJSBridgeEngine *)engine params:responseCallback:`;
 *      here a module that needs the engine takes it in its constructor. `responseCallback` is null when the page gave none.
 * [CN] 模块的一个方法。iOS 上为 `method:params:responseCallback:`；此处需要引擎的模块在构造时取得。页面未传回调时
 *      `responseCallback` 为 null。
 */
export type CYLJSBridgeMethod = (params: CYLJSBridgeData, responseCallback: CYLJSBridgeResponseCallback | null,
  caller?: string | null, sync?: boolean) => void;

/**
 * [EN] Runs a piece of work, now or later (Android: `Executor`, iOS: a dispatch queue).
 * [CN] 立即或稍后执行一段工作（Android：`Executor`，iOS：dispatch queue）。
 */
export type CYLJSBridgeExecutor = (run: () => void) => void;

/**
 * [EN] A JSBridge module: the page calls `window.CYLJSBridge.call(moduleName, method, data, callback)`.
 * [CN] JSBridge 模块：页面调用 `window.CYLJSBridge.call(moduleName, method, data, callback)`。
 */
export interface CYLJSBridgeModule {
  moduleName: string;

  /** [EN] The methods by name. [CN] 按名称索引的方法。 */
  methods: Map<string, CYLJSBridgeMethod>;

  /**
   * [EN] Sends a method of this module to another one: key `"method"`, value `"otherModule.otherMethod"`. One level only, as on iOS.
   * [CN] 把本模块的方法映射到其他模块：键为 `"method"`，值为 `"otherModule.otherMethod"`。与 iOS 相同，只映射一层。
   */
  methodInvokeMapper?: Map<string, string>;

  /**
   * [EN] Where the methods run; absent means the engine's executor (iOS: `methodInvokeQueue`). Sync calls always run in the caller.
   * [CN] 方法在何处执行；缺省为引擎的执行器（iOS：`methodInvokeQueue`）。同步调用始终在调用方执行。
   */
  methodInvokeExecutor?: CYLJSBridgeExecutor;
}

/**
 * [EN] The modules of one engine, by name. Registering a name again replaces the module.
 * [CN] 一个引擎的全部模块，按名称索引。同名再次注册会替换。
 */
export class CYLJSBridgeModuleRegister {
  private modules: Map<string, CYLJSBridgeModule> = new Map<string, CYLJSBridgeModule>();

  registerModule(module: CYLJSBridgeModule): void {
    this.modules.set(module.moduleName, module);
  }

  getModule(moduleName: string): CYLJSBridgeModule | undefined {
    return this.modules.get(moduleName);
  }
}
