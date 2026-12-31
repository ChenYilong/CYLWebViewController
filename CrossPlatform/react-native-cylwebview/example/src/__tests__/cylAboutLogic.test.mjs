/*
 * [EN] The origin tags of the About page, as the Android example words them.
 *      Run: node --test --experimental-strip-types example/src/__tests__/cylAboutLogic.test.mjs
 * [CN] About 页的来源标签，措辞与 Android 示例一致。
 */
import test from 'node:test';
import assert from 'node:assert';
import { cylOriginTags } from '../cylAboutLogic.ts';

test('one tag per origin rule in force', () => {
  const subtitle = 'allowedOriginRules: pages of this origin get the bridge';
  assert.deepStrictEqual(cylOriginTags(['*']), [{ title: 'origin *', subtitle }]);
  assert.deepStrictEqual(cylOriginTags(['https://a.example', 'https://b.example']), [
    { title: 'origin https://a.example', subtitle },
    { title: 'origin https://b.example', subtitle },
  ]);
  assert.deepStrictEqual(cylOriginTags([]), []);
});
