// [EN] The page rules of the Ajax hook (`ajaxHookIncludedPageRules` / `ajaxHookExcludedPageRules` of iOS): the same
//      matching as Android's CYLAjaxPageRules.kt and the script's CYLJSBridgeAjaxHookTail.js. Plain TypeScript, tested with
//      `node --test`. [CN] Ajax hook 的页面规则（iOS 的 `ajaxHookIncludedPageRules` / `ajaxHookExcludedPageRules`）：匹配方式与 Android 的
//      CYLAjaxPageRules.kt、脚本的 CYLJSBridgeAjaxHookTail.js 相同。纯 TypeScript，用 `node --test` 测试。
import { cylPageOf } from './CYLJSBridgeFrameOrigin';
import { cylOriginMatches } from './CYLJSBridgeOriginRules';

export function cylAjaxHookApplies(included: Array<string>, excluded: Array<string>, address: string | null): boolean {
  // [EN] A `blob:` frame is matched by the address inside it, as its origin is. [CN] `blob:` frame 按其内部地址匹配，与其源一致。
  const page = address === null ? null : cylPageOf(address);
  // [EN] ArkWeb reports only `about:blank` for a page given with loadData and a base address, and for an `about:` frame:
  //      the script, which knows the origin, has decided. So it is inside the included rules when there is one.
  // [CN] 对以 loadData 加基地址给出的页面与 `about:` frame，ArkWeb 只上报 `about:blank`：知道其源的脚本已经决定。
  //      因此只要存在包含规则，就视为在其中。
  const inside = page !== null && page.toLowerCase().startsWith('about:') ? included.length > 0 : cylOriginMatches(included, page);
  return inside && !(excluded.length > 0 && cylOriginMatches(excluded, page));
}

// [EN] What goes in front of the Ajax hook script; nothing for the default rules. [CN] 放在 Ajax hook 脚本前面的内容；默认规则时为空。
export function cylAjaxPageRulesScript(included: Array<string>, excluded: Array<string>): string {
  if (included.indexOf('*') >= 0 && excluded.length === 0) {
    return '';
  }
  return 'window.__CYLAjaxPageRules={"included":' + JSON.stringify(included) + ',"excluded":' + JSON.stringify(excluded) + ',"matchOwnScheme":true};\n';
}
