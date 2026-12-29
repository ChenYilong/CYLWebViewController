// [EN] The page rules of the Ajax hook (`ajaxHookIncludedPageRules` / `ajaxHookExcludedPageRules` of iOS): the same
//      matching as Android's CYLAjaxPageRules.kt and the script's CYLJSBridgeAjaxHookTail.js. Plain TypeScript, tested with
//      `node --test`. [CN] Ajax hook 的页面规则（iOS 的 `ajaxHookIncludedPageRules` / `ajaxHookExcludedPageRules`）：匹配方式与 Android 的
//      CYLAjaxPageRules.kt、脚本的 CYLJSBridgeAjaxHookTail.js 相同。纯 TypeScript，用 `node --test` 测试。
import { cylPageOf } from './CYLJSBridgeFrameOrigin';
import { cylOriginMatches } from './CYLJSBridgeOriginRules';

export function cylAjaxHookApplies(included: Array<string>, excluded: Array<string>, address: string | null,
  shownPage: string | null = null): boolean {
  // [EN] A `blob:` frame is matched by the address inside it, as its origin is. [CN] `blob:` frame 按其内部地址匹配，与其源一致。
  let page = address === null ? null : cylPageOf(address);
  // [EN] ArkWeb reports only `about:blank` for an `about:` frame: the rules are read
  //      against the top page. When nothing is known about that page, only the default rules let the caller pass.
  // [CN] 对 `about:` frame，ArkWeb 只上报 `about:blank`：按顶层页面判断规则。对该页面一无所知时，
  //      只有默认规则放行调用方。
  if (cylIsAbout(page)) {
    if (shownPage === null || shownPage === '' || cylIsAbout(shownPage)) {
      return cylAjaxDefaultPageRules(included, excluded);
    }
    page = cylPageOf(shownPage);
  }
  return cylOriginMatches(included, page) && !(excluded.length > 0 && cylOriginMatches(excluded, page));
}

// [EN] Every page is hooked. [CN] 所有页面都被 hook。
export function cylAjaxDefaultPageRules(included: Array<string>, excluded: Array<string>): boolean {
  return included.indexOf('*') >= 0 && excluded.length === 0;
}

function cylIsAbout(address: string | null): boolean {
  return address !== null && address.toLowerCase().startsWith('about:');
}

// [EN] What goes in front of the Ajax hook script; nothing for the default rules. [CN] 放在 Ajax hook 脚本前面的内容；默认规则时为空。
export function cylAjaxPageRulesScript(included: Array<string>, excluded: Array<string>): string {
  if (cylAjaxDefaultPageRules(included, excluded)) {
    return '';
  }
  return 'window.__CYLAjaxPageRules={"included":' + JSON.stringify(included) + ',"excluded":' + JSON.stringify(excluded) + ',"matchOwnScheme":true};\n';
}
