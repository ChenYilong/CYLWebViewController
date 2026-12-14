# Shared tab images / 共用 Tab 图片

**[EN]** The nine images that `Example-Shared/Configurations/cyl_tabbar_configuration.json` names, for the examples that
cannot read an Android vector drawable (HarmonyOS, Flutter, React Native, Mini Program).

**[CN]** `Example-Shared/Configurations/cyl_tabbar_configuration.json` 引用的九张图片，供无法读取 Android 矢量图的示例使用
（HarmonyOS、Flutter、React Native、小程序）。

## Source / 源文件

**[EN]** The source is the Android vector drawable `Example-Android/app/src/main/res/drawable/tab_*.xml`. Every file here
is generated from it: do not edit a file in this folder, change the XML and regenerate.

**[CN]** 源文件是 Android 矢量图 `Example-Android/app/src/main/res/drawable/tab_*.xml`。本目录的所有文件均由它生成：
请勿直接修改本目录中的文件，应修改 XML 后重新生成。

## Files / 文件

| Image / 图片 | SVG | PNG 1x, 2x, 3x |
|:---|:---|:---|
| `tab_browser`, `tab_browser_selected`, `tab_demos`, `tab_demos_selected`, `tab_events`, `tab_events_selected`, `tab_about`, `tab_about_selected` | `<name>.svg`, 24 x 24, `viewBox` 0 0 24 24 | `<name>.png` 24 px, `<name>@2x.png` 48 px, `<name>@3x.png` 72 px |
| `tab_selfcheck` (plus button / 加号按钮) | `tab_selfcheck.svg`, 48 x 48, `viewBox` 0 0 24 24 | 48 px, 96 px, 144 px |

**[EN]** Colours, as in the XML: `#8E8E93` (normal), `#007AFF` (selected and the plus button). The PNG background is
transparent. **[CN]** 颜色与 XML 相同：`#8E8E93`（普通）、`#007AFF`（选中及加号按钮）。PNG 背景透明。

## Regenerate / 重新生成

```sh
node scripts/generate-shared-tab-images.js            # SVG + PNG
node scripts/generate-shared-tab-images.js --svg-only # SVG only / 只生成 SVG
node --test scripts/generate-shared-tab-images.test.js
```

**[EN]** Node 22 or newer. The PNGs are drawn by a headless Edge or Chrome that is already installed (`CYL_BROWSER` names
another Chromium-based browser); no package is installed. The test fails when an SVG's path data, colour, viewport or
size differs from its XML, or when a PNG is missing or has the wrong pixel size; the workflow `cross-platform.yml` runs it.

**[CN]** 需要 Node 22 或更高版本。PNG 由本机已安装的无头 Edge 或 Chrome 绘制（`CYL_BROWSER` 可指定其他 Chromium 内核浏览器），
不安装任何依赖包。当 SVG 的路径数据、颜色、视口或尺寸与 XML 不一致，或 PNG 缺失、像素尺寸不对时，测试失败；
工作流 `cross-platform.yml` 会运行该测试。
