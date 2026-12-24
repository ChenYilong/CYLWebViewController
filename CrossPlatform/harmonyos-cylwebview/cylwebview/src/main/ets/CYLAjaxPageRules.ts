// [EN] The page rules of the Ajax hook (`ajaxHookIncludedPageRules` / `ajaxHookExcludedPageRules` of iOS): the same
//      matching as Android's CYLAjaxPageRules.kt and the script's CYLJSBridgeAjaxHookTail.js. Plain TypeScript, tested with
//      `node --test`. [CN] Ajax hook 的页面规则（iOS 的 `ajaxHookIncludedPageRules` / `ajaxHookExcludedPageRules`）：匹配方式与 Android 的
//      CYLAjaxPageRules.kt、脚本的 CYLJSBridgeAjaxHookTail.js 相同。纯 TypeScript，用 `node --test` 测试。
import { cylPageOf } from './CYLJSBridgeFrameOrigin';
import { cylOriginMatches } from './CYLJSBridgeOriginRules';

export function cylAjaxHookApplies(included: Array<string>, excluded: Array<string>, address: string | null): boolean {
  // [EN] A `blob:` frame is matched by the address inside it, as its origin is. [CN] `blob:` frame 按其内部地址匹配，与其源一致。
  const page = address === null ? null : cylPageOf(address);
  return cylOriginMatches(included, page) && !(excluded.length > 0 && cylOriginMatches(excluded, page));
}

// [EN] What goes in front of the Ajax hook script; nothing for the default rules. [CN] 放在 Ajax hook 脚本前面的内容；默认规则时为空。
export function cylAjaxPageRulesScript(included: Array<string>, excluded: Array<string>): string {
  if (included.indexOf('*') >= 0 && excluded.length === 0) {
    return '';
  }
  return 'window.__CYLAjaxPageRules={"included":' + JSON.stringify(included) + ',"excluded":' + JSON.stringify(excluded) + ',"matchOwnScheme":true};\n';
}
