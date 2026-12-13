# Address field suggestions / 地址栏备选框

## TODO (2026-12-13): tapping the address field shows the suggestions

Part of [TabBar-Navigation.md](TabBar-Navigation.md) (pull request 9).

- **[EN]** Owner: tapping the input field in CYLWeb shows CollectionViewClassifyMenu's search suggestions. The style already exists in CYLSearch (`showsHistoryAndSuggestionsLaunchView` on Android, CYLSearchViewController pull request 60), so this is an API call here, with no CYLSearch change for this item. To check on iOS: whether the same launch view exists in CYLSearch's iOS core; pull request 60 lists iOS as not having it.
- **[CN]** 负责人：在 CYLWeb 中点击输入框时展示 CollectionViewClassifyMenu 的搜索备选框。CYLSearch 已有该样式（Android 的 `showsHistoryAndSuggestionsLaunchView`，CYLSearchViewController pull request 60），这里只需调用接口，此项不需要改 CYLSearch。iOS 待核实：CYLSearch 的 iOS 核心是否已有相同的起始页；pull request 60 写明 iOS 尚无。
- **[EN]** The default search engine and the clipboard tag are CYLSearch changes: its pull request 63.
- **[CN]** 默认搜索引擎与剪切板标签属于 CYLSearch 的改动：其 pull request 63。

Status: TODO, score **0 / 100**. / 状态：未开始。

## TODO (2026-12-13 16:30): the tags of the examples use CollectionViewClassifyMenu's Liquid Glass style

- **Prompt (verbatim):** 修复cylsearch中 taglist展示问题，样式不统一，见截图 …6b8cf6c_pr9-typing-icon-cancel.png example中出现的tag应使用cvcm的液态玻璃默认样式，修改所有example展示
- **[EN]** Fix the tag list display: the style is not uniform. Every tag shown by the examples uses CollectionViewClassifyMenu's
  default Liquid Glass style; change all the examples.
- **Context:** the black blocks of the screenshot are the demo web pages' own HTML buttons; the suggestion tags asked for
  above were not built yet, so the page showed through while typing.
- **Requirements:** tapping the address field lists the suggestions as Liquid Glass tags (with the copied-text tag); the
  demo pages' buttons look like those tags (CSS: a web page cannot hold the native view).
