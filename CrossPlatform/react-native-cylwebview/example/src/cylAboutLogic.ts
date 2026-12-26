/*
 * [EN] The pure logic of the About page. [CN] About 页的纯逻辑。
 */

/** [EN] One tag per origin rule in force, worded as in the Android example. [CN] 每条生效的来源规则一个标签，措辞与 Android 示例一致。 */
export function cylOriginTags(rules: string[]): { title: string; subtitle: string }[] {
  return rules.map((rule) => ({ title: 'origin ' + rule, subtitle: 'allowedOriginRules: pages of this origin get the bridge' }));
}
