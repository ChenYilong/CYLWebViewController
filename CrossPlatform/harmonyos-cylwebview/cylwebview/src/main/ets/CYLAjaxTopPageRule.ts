// [EN] Where ajax is served only to frames of the top page's origin. [CN] 哪些系统上 ajax 只服务与顶层页面同源的 frame。

/** [EN] The first API version not limited (HarmonyOS 6.0); a test may change it. [CN] 首个不受限的 API 版本（HarmonyOS 6.0）；测试可修改。 */
export const CYL_AJAX_TOP_PAGE_RULE = { firstUnlimitedApi: 20 };

/**
 * [EN] Below HarmonyOS 6.0 the web view may report a kept proxy object of a navigated frame with the new page's address
 *      (from review; not run on a 5.x system).
 * [CN] HarmonyOS 6.0 以下，WebView 可能用新页面的地址报告已跳转 frame 保留下来的代理对象（来自评审；未在 5.x 系统上运行）。
 */
export function cylAjaxTopPageOnly(apiVersion: number): boolean {
  return apiVersion < CYL_AJAX_TOP_PAGE_RULE.firstUnlimitedApi;
}
