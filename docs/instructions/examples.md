# Examples and demos (tag: `examples`)

Full text of the `examples` rules. [AGENTS.md](../../AGENTS.md) keeps the summary; the design, the dependency matrix and the
status per platform are in [docs/Examples.md](../Examples.md). Added 2026-12-12 by the owner. **Read this file in full, every line, before any
work on an example or a demo of any platform** (owner, 2026-12-12; [instructions.md](instructions.md), rule 6).

- Prompt (verbatim, 2026-12-12): "advisor 为各个平台设计example 演示，最大限度地利用Example 中使用CYLTabBar，CVCM， CYLSearch 。为instructions文件更新example tag 新增或者更新该tag文档，为所有平台设计example"
- Prompt (English): "Advisor: design example demos for every platform that use CYLTabBar, CVCM and CYLSearch as much as possible in the
  example. Update the example tag of the instruction files: add or update its document. Design the example for all platforms."

## Rules

1. **One design, every platform.** Every example (iOS demo, `Example-Android`, `CrossPlatform/*/example`, the HarmonyOS entry,
   the Mini Program example) has the same four parts, named in [docs/Examples.md](../Examples.md): a CYLTabBarController root
   with a raised plus button, a Browser tab with a CYLSearchBarView in the navigation bar, a Demos tab that is a
   CollectionViewClassifyMenu tag list, and the self-check page behind the plus button.
2. **The tag list replaces every grouped list.** Sections and tags come from `Example-Shared/catalog/cyl_webview_catalog.json`
   (one file, never a copy that differs). Liquid Glass tags on a gradient page (the colours come from the Mac session,
   never invented), fold at 3 rows with the tail control, a long press shows the subtitle in a bubble, a tap opens the demo.
3. **The tab bar comes from a configuration file** (`Example-Shared/Configurations/cyl_tabbar_configuration.json`): tabs
   and plus button with its own page, raised plus button. No tabs written only in code.
4. **The search field is CYLSearchBarView** with the navigation preset and the default search button; never a system
   search bar or a text field of your own. Tapping it on the Browser tab pushes the second-level page whose recent and
   popular entries are tag lists. The field's text is the address of the page the web view loads.
5. **Depend on the three libraries by commit, never by version, branch or tag**, with the mechanism the sibling projects
   use on the platform (Android: `pinnedCheckout` in `settings.gradle.kts` with `cyl.tabbar.commit`, `cyl.classifymenu.commit`,
   `cyl.search.commit` in `gradle.properties`; Flutter: git `ref` and `path`; React Native: `portal:` under `vendor/`;
   HarmonyOS: `file:` under `vendor/`; Mini Program: the commit keys in `package.json`). Take the newest commit on any
   branch (`git log --remotes -1`), and name it in the report.
6. **A missing capability goes into the core of the library that owns it**, never worked around in the example. A platform
   where a library does not exist yet stays TODO in the status table of [docs/Examples.md](../Examples.md); do not fake it.
7. **The example calls only the public API** of CYLWebViewController (`CYLJSBridge…`) and the three libraries, and it runs
   the shared self-check page (`Example-Shared/web/index.html`) unchanged.
8. **Evidence per platform**: a screenshot of the Browser tab (tab bar, search bar), of the Demos tab (tag list) and of
   the self-check result, taken on an emulator or simulator; images go to the image repository (documentation tag).
9. **iOS belongs to the Mac session.** A Windows session writes the iOS parts as TODO rows and tells the Mac session; it
   does not edit the demo project.

## Address field and check list (added 2026-12-12, owner)

- Prompt (verbatim, 2026-12-12): "example tag更新，如下， URL 地址输入框，使用CYLSearch， 如有必要更新CYLSearch 增加URL输入框样式，如有必要，可以在本项目的core层面， 依赖CYLSearch以方便完成默认地址输入框展示，以及后续行为继承。 以满足 URL地址输入框完整需求。 check list复用 CVCM组件，"
- Prompt (English): "Update the example tag as follows. The URL address field uses CYLSearch. If necessary, update CYLSearch and add a
  URL field style. If necessary, the core of this project may depend on CYLSearch, so that the default address field is shown
  and its behaviour can be inherited later, to meet the full needs of a URL address field. The check list reuses the CVCM component."
- Skill: `cyl-example-address-field` (`docs/instructions/skills`).

10. **The URL address field is CYLSearch's field** (`CYLSearchBarView`) on every platform, in every example and in any
    container the core ships. Never a text field of your own, never a system search bar.
11. **What a complete address field does** (check each item against CYLSearch's public API of the platform before writing code):
    the URL keyboard; no autocorrection and no capitalisation; the return key is Go and loads the text; a text without a
    scheme gets one; the text follows the page (navigation, redirects, Back); focus selects the whole text; cancel puts the
    current address back; a loading state with a way to stop.
12. **A missing item goes into CYLSearch as a URL field style**, in its core, on a branch of its repository with a pull
    request; this project then pins that commit (rule 5). It is not worked around in the example (rule 6).
13. **The core of this project depends on CYLSearch directly** (owner, 2026-12-12, second prompt of that day: tag
    `lifecycle`, [lifecycle.md](lifecycle.md), rule 6, which replaces this session's earlier reading "may depend, container
    only"). The default address field is the core's, and an app inherits its behaviour. Every package that compiles the
    core's sources (the Flutter and React Native plugins do) gets the dependency in the same change, and each is built again.
14. **The check list reuses the CVCM component.** The self-check results (the `report` data of
    `Example-Shared/web/index.html`) are shown natively as a CollectionViewClassifyMenu tag list: one tag per check, its state in
    the icon and the subtitle. The page itself runs unchanged (rule 7). (Reading of "check list": the self-check list;
    this session's, 2026-12-12.)

## Every input box and every tag (added 2026-12-13, owner)

- Prompt (verbatim, 2026-12-13): "UPDATE EXAMPLE TAG IN AGENT.MD, ALL INPUT BOX SHOULD REUSE CYLSEARCH , AND ALL TAGS SHOULD REUSE CVVM."
- Reading (this session's, 2026-12-13): "AGENT.MD" is `AGENTS.md` (summary) with this file (full text); "CVVM" is CVCM,
  CollectionViewClassifyMenu, as in the prompts above.
- Skill: `cyl-example-address-field` (`docs/instructions/skills`).

15. **Every input box reuses CYLSearch.** In every example, demo and container of every platform, each native box the user
    types into (the address field, a search over the catalog, a filter, a field for an event name or a parameter, any
    later one) is CYLSearch's field (`CYLSearchBarView`; Mini Program: `cyl-search-bar`) with the preset that fits. Never a
    platform text field (`EditText`, `TextField`, `TextInput`, `<input>` in a Mini Program page), never a system search bar,
    never a field of your own. A style CYLSearch lacks is added in CYLSearch (rule 12), not worked around.
16. **Every tag reuses the CVCM component.** Each tag-shaped item an example shows natively (the catalog, the check list,
    recent and popular addresses, history, filters, states, any chip or pill) is a CollectionViewClassifyMenu tag in its tag
    list. Never a chip of the platform, never a rounded label or button drawn by hand. A look CVCM lacks is added in CVCM (rule 6).
17. **Outside these rules: the web page.** The shared self-check page (`Example-Shared/web/index.html`) is page content
    and runs unchanged (rule 7); its own HTML `<input>` is what the `textInput` check tests. Check before a commit that
    touches an example: search the example and the container sources for platform text fields and chips; each hit is
    replaced or is a TODO row in [docs/Examples.md](../Examples.md) that names the missing library part.

## Default look of the libraries (added 2026-12-13, owner)

- Prompt (verbatim, 2026-12-13): "MAKE SURE TO USE DEFAULT LIQUIDGLASS STYPLE OF CVCM , IF THIS BUG STILL EXIST , YOU SHOULD FIX IN THE CORE OF CVCM TO MAKE SURE IT SHOWS RIGHT BY DEFAULT OF CVCM INSTEAD OF FIXING IT IN EXAMPLE"
- Prompt (English): "Make sure to use the default Liquid Glass style of CVCM. If the bug still exists, fix it in the core of CVCM, so that
  it shows right by CVCM's default, instead of fixing it in the example."

18. **A tag list in an example uses CVCM's default style with its default Liquid Glass**, and sets nothing else of the
    look (no header height, inset, spacing, font or colour of the example's own, and not another library's tag-list defaults).
    **A look that is wrong with the defaults is a defect of CVCM: fix it in CVCM's core** (branch and pull request there, then pin
    the commit, rule 5), never with a value set in the example. The same holds for CYLSearch's field and CYLTabBarController's bar.
    What an example may decide is layout: where a list is, and whether it is the whole page.

## Read this file first (restated by the owner, 2026-12-14 and 2026-12-18)

"Before an example operation, read the tag file of examples in full. Then do the example operation." Every line, before
any work on an example or demo. The tab bar of an example also follows [tabbar.md](tabbar.md): the plus button of
rule 3 takes a custom tap, and that tap opens its page. It is not raised: it sits on the items' centre line (tabbar rule 5,
owner, 2026-12-14, later than the "raised" of rules 2 and 3).
