// Usage: node --test scripts/generate-shared-tab-images.test.js
//
// [EN] Fails when Example-Shared/images differs from its source, the Android vector drawables
//      Example-Android/app/src/main/res/drawable/tab_*.xml: an SVG whose path data, colour, viewport or size is not the
//      XML's, an image the shared tab bar configuration names without an SVG or a PNG, or a PNG of the wrong pixel size.
//      After a change of a drawable run scripts/generate-shared-tab-images.js.
// [CN] 当 Example-Shared/images 与其源文件（Android 矢量图 Example-Android/app/src/main/res/drawable/tab_*.xml）不一致时失败：
//      SVG 的路径数据、颜色、视口或尺寸与 XML 不同，共用 Tab 配置引用的图片缺少 SVG 或 PNG，或 PNG 的像素尺寸不对。
//      修改矢量图后请运行 scripts/generate-shared-tab-images.js。
'use strict';

const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const test = require('node:test');
const generator = require('./generate-shared-tab-images.js');

const names = generator.cylTabImageNames();
const readText = (file) => fs.readFileSync(file, 'utf8').replace(/\r\n/g, '\n');
const drawable = (name) => generator.cylParseVectorDrawable(readText(path.join(generator.CYL_DRAWABLE_DIRECTORY, name + '.xml')));
const attributes = (tag) => Object.fromEntries([...tag.matchAll(/\s([\w-]+)="([^"]*)"/g)].map((match) => [match[1], match[2]]));

test('the shared tab bar configuration names exactly the Android tab drawables', () => {
  const configuration = JSON.parse(readText(path.join(generator.CYL_IMAGE_DIRECTORY, '..', 'Configurations', 'cyl_tabbar_configuration.json')));
  const named = [];
  for (const item of [...configuration.CYLTabBarControllerTabBarItemsAttributes, configuration.CYLTabBarControllerPlusButton]) {
    for (const key of ['CYLTabBarItemImage', 'CYLTabBarItemSelectedImage']) if (item[key]) named.push(item[key]);
  }
  assert.deepEqual(named.sort((a, b) => a.localeCompare(b)), names);
});

for (const name of names) {
  test(name + '.svg has the path data, colour, viewport and size of ' + name + '.xml', () => {
    const vector = drawable(name);
    const svg = readText(path.join(generator.CYL_IMAGE_DIRECTORY, name + '.svg'));
    const root = attributes(/<svg[^>]*>/.exec(svg)[0]);
    assert.equal(root.viewBox, '0 0 ' + vector.viewportWidth + ' ' + vector.viewportHeight);
    assert.equal(root.width, String(vector.width));
    assert.equal(root.height, String(vector.height));
    const paths = (svg.match(/<path[^>]*>/g) || []).map(attributes);
    assert.equal(paths.length, vector.paths.length);
    vector.paths.forEach((item, index) => {
      assert.equal(paths[index].d, item.pathData);
      const { fill, opacity } = generator.cylSVGFill(item.fillColor);
      assert.equal(paths[index].fill, fill);
      assert.equal(paths[index]['fill-opacity'] ?? null, opacity);
    });
    // [EN] Nothing else is in the file: it is the generator's output. [CN] 文件中没有其他内容：它就是生成脚本的输出。
    assert.equal(svg, generator.cylSVGFromVectorDrawable(name, readText(path.join(generator.CYL_DRAWABLE_DIRECTORY, name + '.xml'))));
  });

  test(name + ' has PNG files of 1x, 2x and 3x the size of ' + name + '.xml', () => {
    const vector = drawable(name);
    for (const scale of generator.CYL_SCALES) {
      const bytes = fs.readFileSync(path.join(generator.CYL_IMAGE_DIRECTORY, generator.cylPNGFileName(name, scale)));
      assert.equal(bytes.subarray(0, 8).toString('hex'), '89504e470d0a1a0a');
      assert.equal(bytes.readUInt32BE(16), vector.width * scale);
      assert.equal(bytes.readUInt32BE(20), vector.height * scale);
    }
  });
}

test('an Android colour becomes an SVG fill and an opacity', () => {
  assert.deepEqual(generator.cylSVGFill('#FF007AFF'), { fill: '#007AFF', opacity: null });
  assert.deepEqual(generator.cylSVGFill('#8e8e93'), { fill: '#8E8E93', opacity: null });
  assert.deepEqual(generator.cylSVGFill('#80000000'), { fill: '#000000', opacity: '0.502' });
});

test('a drawable with something this script does not convert is refused', () => {
  const head = '<vector xmlns:android="http://schemas.android.com/apk/res/android" android:width="24dp" android:height="24dp" android:viewportWidth="24" android:viewportHeight="24">';
  assert.throws(() => generator.cylParseVectorDrawable(head + '<group><path android:fillColor="#FF000000" android:pathData="M0,0z" /></group></vector>'), /unsupported element/);
  assert.throws(() => generator.cylParseVectorDrawable(head + '<path android:strokeColor="#FF000000" android:pathData="M0,0z" /></vector>'), /unsupported path attributes/);
});
