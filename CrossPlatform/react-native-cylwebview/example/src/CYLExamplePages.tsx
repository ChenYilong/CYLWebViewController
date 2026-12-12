/**
 * [EN] The pages of the example (docs/Examples.md; docs/instructions/examples.md, rules 1 to 4 and 14 to 18), the same as
 *      Example-Android/app's CYLExamplePages.kt: Browser, its second-level address page, Demos, a pushed demo, Events,
 *      Self-check (behind the plus button) and About. Every web view is the Fabric view of this package, which hosts the
 *      core's native container. Every input box is CYLSearchViewController's (its React Native package), every tag is a tag
 *      of CollectionViewClassifyMenu's tag list (its React Native package); there is no TextInput and no chip of the example.
 * [CN] 示例的各个页面（docs/Examples.md；docs/instructions/examples.md 规则 1 至 4、14 至 18），与 Example-Android/app 的
 *      CYLExamplePages.kt 相同：Browser 及其二级地址页面、Demos、被推入的单个示例、Events、Self-check（PlusButton 的页面）与 About。
 *      每个 WebView 都是本包的 Fabric 视图，承载核心的原生容器。每个输入框都来自 CYLSearchViewController（其 React Native 包），
 *      每个标签都是 CollectionViewClassifyMenu 标签列表（其 React Native 包）中的标签；示例没有 TextInput，也没有自绘的标签。
 */
import { useEffect, useMemo, useRef, useState, type RefObject } from 'react';
import { StyleSheet, View } from 'react-native';
import { CylTagListView } from 'cyl-collection-view-classify-menu-react-native';
import {
  CYLSearchBarView,
  CYLSearchView,
  cylSearchNavigationBarStandardHeight,
  type CYLSearchBarHandle,
  type CYLSearchViewHandle,
} from 'cyl-search-view-controller-react-native';
import {
  CYLJSBridgeModuleRegister,
  CYLWebView,
  type CYLJSBridgeData,
  type CYLWebViewHandle,
} from 'cyl-web-view-controller-react-native';
import { version } from '../package.json';
import { cylCheckListConfiguration } from './checkList';
import {
  CYL_EXAMPLE_PAGE,
  cylExampleAssetAddress,
  cylExampleCatalog,
  cylExamplePopularAddresses,
  cylExampleTagList,
  type CYLExampleCatalogItem,
} from './CYLExampleShared';

/**
 * [EN] The "demo" module the shared page (Example-Shared/web/index.html) checks itself against, for one web view. echo,
 *      sendEvent and report are JavaScript methods; deviceInfo is native (android/.../MainApplication.kt), because the page
 *      calls it with syncCall and only a native method can answer a sync call.
 * [CN] 共用页面（Example-Shared/web/index.html）自检所用的 "demo" 模块，对应一个 WebView。echo、sendEvent、report 是 JavaScript 方法；
 *      deviceInfo 是原生方法（android/.../MainApplication.kt），因为页面用 syncCall 调用它，而只有原生方法才能应答同步调用。
 *
 * @param options.logsReport [EN] Whether the self-check is written to the log (`adb logcat -s ReactNativeJS`). Default true. [CN] 是否把自检结果写入日志。默认 true。
 * @param options.onReport [EN] Gets the page's self-check results. [CN] 接收页面的自检结果。
 * @param options.onEventDispatched [EN] Called after the page asked for an event and it was dispatched. [CN] 页面请求事件且事件已派发后调用。
 */
function useCYLDemoModule(
  webView: RefObject<CYLWebViewHandle | null>,
  options: { logsReport?: boolean; onReport?: (report: CYLJSBridgeData) => void; onEventDispatched?: () => void } = {}
): CYLJSBridgeModuleRegister {
  const current = useRef(options);
  current.current = options;
  return useMemo(() => {
    const register = new CYLJSBridgeModuleRegister();
    register.registerModule('demo', {
      echo: (params, responseCallback) => responseCallback?.(params),
      sendEvent: (params) => {
        const name = typeof params?.name === 'string' ? params.name : 'demoEvent';
        webView.current?.dispatchEvent(name, { from: 'native' });
        current.current.onEventDispatched?.();
      },
      report: (params) => {
        if (current.current.logsReport !== false) {
          console.log('CYLWebViewDemo report ' + JSON.stringify(params));
        }
        if (params) {
          current.current.onReport?.(params);
        }
      },
    });
    return register;
  }, [webView]);
}

/**
 * [EN] The Browser tab: the core's container with its native address field. Rule 4: a tap on the field does not edit it in
 *      place (`addressBarEditable={false}`); it opens the second-level page ([CYLExampleAddressPage]), and the address chosen
 *      or typed there is loaded here with `loadAddress`, the core's own Go handling.
 * [CN] Browser 页：核心的容器及其原生地址栏。规则 4：点击地址栏不原地编辑（`addressBarEditable={false}`），而是打开二级页面
 *      （[CYLExampleAddressPage]）；在那里选择或输入的地址通过 `loadAddress`（核心自身的“前往”逻辑）在此加载。
 */
export function CYLExampleBrowserPage({
  webView,
  onAddressBarPress,
}: {
  webView: RefObject<CYLWebViewHandle | null>;
  onAddressBarPress: () => void;
}) {
  const moduleRegister = useCYLDemoModule(webView);
  return (
    <CYLWebView
      ref={webView}
      style={styles.fill}
      url={CYL_EXAMPLE_PAGE}
      moduleRegister={moduleRegister}
      addressBarEditable={false}
      onAddressBarPress={onAddressBarPress}
      onBridgeReady={() => console.log('CYLWebViewDemo bridge ready')}
      // [EN] What the native container reports; in the log. [CN] 原生容器报告的内容；写入日志。
      onAddressChange={(address) => console.log('CYLWebViewDemo address ' + address)}
      onLoadStateChange={(state) => {
        if (state.state !== 'progress') {
          console.log('CYLWebViewDemo load ' + state.state + ' ' + state.url + ' ' + (state.description ?? ''));
        }
      }}
    />
  );
}

/**
 * [EN] The second-level page of the Browser tab (rule 4): CYLSearchViewController's search page (`CYLSearchView`) over the
 *      whole screen. Its history is the library's suggestion cache (a database, kept between launches), which records
 *      every submitted text. While the field is empty the page shows this example's `launchView`: one tag list (rules 16
 *      and 18) with the sections Recent (the cache, newest first) and Popular (the shared file). A tap on a tag adds it to
 *      the cache and loads it; Go submits what was typed; Cancel, the back arrow and Back close the page and load nothing.
 *      While the person types, the library lists the matching recent and popular addresses itself.
 *      TODO (gaps of the libraries' React Native packages, recorded in docs/Examples.md, not worked around): the page's
 *      field has no URL field input (`applyURLFieldInput()` of the Android core: URL keyboard, Go key); there is no
 *      `setQuery(text, submit)` command, so a tag is recorded with `addQuery` and not submitted through the page; the tag
 *      list has no clear button for a section, so Recent cannot be cleared here.
 * [CN] Browser 页的二级页面（规则 4）：CYLSearchViewController 的搜索页（`CYLSearchView`），覆盖整个屏幕。历史记录使用库的建议缓存
 *      （数据库，重启后仍在），每次提交的文本都会被记录。输入框为空时显示本示例的 `launchView`：一个标签列表（规则 16 与 18），
 *      含 Recent（缓存，最新在前）与 Popular（共用文件）两个分组。点击标签把它加入缓存并加载；“前往”提交输入的内容；
 *      取消、返回箭头与返回键关闭页面且不加载任何内容。输入过程中，匹配的最近与热门地址由库自行列出。
 *      TODO（各库 React Native 包的缺口，记录在 docs/Examples.md，未在示例中绕过）：该页面的输入框没有 URL 输入样式
 *      （Android 核心的 `applyURLFieldInput()`：URL 键盘、“前往”键）；没有 `setQuery(text, submit)` 命令，因此标签通过 `addQuery` 记录，
 *      而不是经由页面提交；标签列表没有分组的清除按钮，因此这里无法清空 Recent。
 *
 * @param onChoose [EN] Gets the submitted text; the page then closes. [CN] 接收提交的文本；随后页面关闭。
 */
export function CYLExampleAddressPage({ onChoose, onClose }: { onChoose: (text: string) => void; onClose: () => void }) {
  const searchView = useRef<CYLSearchViewHandle>(null);
  const [recent, setRecent] = useState<string[]>([]);
  useEffect(() => {
    let mounted = true;
    searchView.current?.getState().then((state) => {
      if (mounted && state) {
        setRecent(state.history);
      }
    });
    return () => {
      mounted = false;
    };
  }, []);
  const sections = [
    { title: 'Recent', addresses: recent },
    { title: 'Popular', addresses: cylExamplePopularAddresses },
  ].filter((section) => section.addresses.length > 0);
  // [EN] The page hides its keyboard when it closes; then it is taken away. [CN] 页面关闭时收起键盘；随后移除页面。
  const choose = (text: string) => {
    onChoose(text.trim());
    searchView.current?.closeSearch(false);
  };
  return (
    <CYLSearchView
      ref={searchView}
      style={styles.fill}
      placeholder="Enter an address"
      suggestions={cylExamplePopularAddresses}
      suggestionCacheName="CYLWebViewExampleAddresses"
      submitsOnSuggestionSelection
      // [EN] The next visit starts with an empty field, so with the two sections. [CN] 下次进入时输入框为空，因而显示两个分组。
      clearsQueryOnClose
      launchView={
        // [EN] The list is the page under the field: it scrolls by itself. [CN] 列表即输入框下方的页面：自行滚动。
        <CylTagListView
          style={styles.fill}
          configuration={cylExampleTagList(
            sections.map((section) => ({ title: section.title, items: section.addresses.map((address) => ({ title: address })) }))
          )}
          onTagTap={(tag) => {
            searchView.current?.addQuery(tag.title);
            choose(tag.title);
          }}
        />
      }
      onSubmit={(event) => choose(event.nativeEvent.text)}
      onClose={onClose}
    />
  );
}

// [EN] The catalog's sections as tag list sections: the subtitle is what a long press shows.
//      TODO: the catalog's icons are SF Symbol names; no library and no file of Example-Shared ships an image under those
//      names (docs/Examples.md), and none is drawn or downloaded for the example, so the tags have no icon.
// [CN] 把目录的分组转换为标签列表的分组：副标题在长按时显示。
//      TODO：目录中的图标是 SF Symbol 名称；各库与 Example-Shared 都没有以这些名称提供的图片（见 docs/Examples.md），
//      示例也不自行绘制或下载，因此标签没有图标。
function catalogTags(items: CYLExampleCatalogItem[]) {
  return items.map((item) => ({ title: item.title, subtitle: item.subtitle }));
}

/**
 * [EN] The Demos tab (rule 2): Example-Shared/catalog/cyl_webview_catalog.json as a tag list that is the page, one section
 *      per catalog section, folded after `foldRows` rows behind the tail control. A long press shows the subtitle; a tap
 *      opens the item's page ([CYLExampleDemoPage]).
 * [CN] Demos 页（规则 2）：把 Example-Shared/catalog/cyl_webview_catalog.json 展示为作为页面的标签列表，目录的每个分组对应一个 section，
 *      超过 `foldRows` 行后折叠，末尾为展开控件。长按显示副标题；点击打开该项的页面（[CYLExampleDemoPage]）。
 */
export function CYLExampleDemosPage({ onOpenDemo }: { onOpenDemo: (page: string) => void }) {
  const configuration = useMemo(
    () => ({
      ...cylExampleTagList(cylExampleCatalog.sections.map((section) => ({ title: section.title, items: catalogTags(section.items) }))),
      defaultVisibleRows: cylExampleCatalog.foldRows,
      foldControl: { position: 'tail' as const, content: 'icon' as const },
    }),
    []
  );
  return (
    <CylTagListView
      style={styles.fill}
      configuration={configuration}
      onTagTap={(tag) => {
        const page = cylExampleCatalog.sections[tag.section]?.items[tag.item]?.page;
        if (page) {
          onOpenDemo(page);
        }
      }}
    />
  );
}

/**
 * [EN] One demo of the catalog, pushed over the whole screen from the Demos and About tabs: the core's container with its
 *      address field and the demo module. Back closes it.
 * [CN] 示例目录中的单个示例，从 Demos 与 About 页覆盖整个屏幕打开：核心的容器及其地址栏，加上演示模块。返回键关闭它。
 */
export function CYLExampleDemoPage({ page }: { page: string }) {
  const webView = useRef<CYLWebViewHandle>(null);
  const moduleRegister = useCYLDemoModule(webView);
  return <CYLWebView ref={webView} style={styles.fill} url={cylExampleAssetAddress(page)} moduleRegister={moduleRegister} />;
}

// [EN] How many events the Events page lists (the newest). [CN] Events 页列出的事件数量（最新的若干条）。
const EVENT_LIMIT = 12;

/**
 * [EN] The Events tab. A tag list with two sections above the shared page: Native has one tag, a tap on it dispatches
 *      `demoEvent` from native (`dispatchEvent`); Events lists what the core reported for the page, newest first (bridge
 *      ready, the steps of a load, the address, the calls of the page), the detail in the subtitle. The page below writes
 *      what its `on()` listener got into its log. The tab's badge (CYLTabBarController) counts the events dispatched
 *      since the tab was last opened (also while it is shown, as in the Android example): opening the tab marks them read.
 * [CN] Events 页。共用页面上方是含两个分组的标签列表：Native 只有一个标签，点击它从原生派发 `demoEvent`（`dispatchEvent`）；
 *      Events 按从新到旧列出核心为该页面报告的内容（桥就绪、加载的各个步骤、地址、页面的调用），细节在副标题中。
 *      下方的页面把 `on()` 监听到的内容写入其日志。Tab 的角标（CYLTabBarController）显示自上次打开该 Tab 以来派发的事件数
 *      （该 Tab 正在显示时也计数，与 Android 示例相同）：打开该 Tab 即视为已读。
 *
 * @param active [EN] Whether the tab is the one shown. [CN] 该 Tab 是否为当前显示的 Tab。
 * @param onUnreadChange [EN] Gets the number for the badge. [CN] 接收角标的数字。
 */
export function CYLExampleEventsPage({ active, onUnreadChange }: { active: boolean; onUnreadChange: (unread: number) => void }) {
  const webView = useRef<CYLWebViewHandle>(null);
  const dispatched = useRef(0);
  const [unread, setUnread] = useState(0);
  const [events, setEvents] = useState<{ title: string; subtitle: string }[]>([]);
  const reported = useRef(0);
  const addEvent = (title: string, subtitle: string) => {
    reported.current += 1;
    const numbered = reported.current + ' ' + title;
    setEvents((list) => [{ title: numbered, subtitle }, ...list].slice(0, EVENT_LIMIT));
  };
  const eventDispatched = () => {
    dispatched.current += 1;
    setUnread((count) => count + 1);
  };
  // [EN] The page asks for one event when it loads; its report is the Self-check page's business, not logged here.
  // [CN] 页面加载时会请求一次事件；其自检报告由 Self-check 页负责，这里不写日志。
  const moduleRegister = useCYLDemoModule(webView, { logsReport: false, onEventDispatched: eventDispatched });
  useEffect(() => {
    if (active) {
      setUnread(0);
    }
  }, [active]);
  useEffect(() => onUnreadChange(unread), [unread, onUnreadChange]);
  const configuration = cylExampleTagList(
    [
      { title: 'Native', items: [{ title: 'dispatchEvent("demoEvent")', subtitle: 'Sends demoEvent to the page below' }] },
      { title: 'Events', items: events },
    ].filter((section) => section.items.length > 0)
  );
  return (
    <View style={styles.fill}>
      <CylTagListView
        style={styles.fill}
        configuration={configuration}
        onTagTap={(tag) => {
          if (tag.section === 0) {
            webView.current?.dispatchEvent('demoEvent', { from: 'native', count: dispatched.current + 1 });
            addEvent('dispatchEvent demoEvent', 'count ' + (dispatched.current + 1));
            eventDispatched();
          }
        }}
      />
      <CYLWebView
        ref={webView}
        style={styles.fill}
        url={CYL_EXAMPLE_PAGE}
        moduleRegister={moduleRegister}
        // [EN] No address field on this page. [CN] 本页不显示地址栏。
        addressBarVisible={false}
        onBridgeReady={() => addEvent('bridge ready', 'onBridgeReady')}
        onAddressChange={(address) => addEvent('address', address ?? 'none')}
        onMessage={(message) => addEvent(message.module + '.' + message.method, 'onMessage')}
        onLoadStateChange={(state) => {
          if (state.state !== 'progress') {
            addEvent('load ' + state.state, (state.url ?? '') + (state.description ? ' ' + state.description : ''));
          }
        }}
      />
    </View>
  );
}

/**
 * [EN] The Self-check page, behind the plus button: the shared page runs every check, and its `report` data is shown
 *      below it as a tag list (rule 14, src/checkList.ts): one tag per check, its state in the icon and the subtitle, the
 *      pass count in the section title.
 * [CN] Self-check 页（PlusButton 的页面）：共用页面执行全部检查，其 `report` 数据在下方以标签列表展示（规则 14，src/checkList.ts）：
 *      每项检查一个标签，状态体现在图标与副标题上，分组标题为通过数量。
 */
export function CYLExampleSelfCheckPage() {
  const webView = useRef<CYLWebViewHandle>(null);
  const [report, setReport] = useState<CYLJSBridgeData | null>(null);
  const [checkListHeight, setCheckListHeight] = useState(1);
  const moduleRegister = useCYLDemoModule(webView, { onReport: setReport });
  return (
    <View style={styles.fill}>
      <CYLWebView
        ref={webView}
        style={styles.fill}
        url={CYL_EXAMPLE_PAGE}
        moduleRegister={moduleRegister}
        addressBarVisible={false}
        onLoadStateChange={(state) => {
          // [EN] A new page: the results of the page before it go away. [CN] 新页面：上一个页面的结果不再显示。
          if (state.state === 'started') {
            setReport(null);
          }
        }}
      />
      {report ? (
        <CylTagListView
          style={{ height: checkListHeight }}
          configuration={cylCheckListConfiguration(report)}
          onContentHeightChange={setCheckListHeight}
        />
      ) : null}
    </View>
  );
}

/**
 * [EN] The About tab: a search field (CYLSearchBarView, rule 15) above one tag list that is the page. With an empty field
 *      the list has the section About (the example's version, the platform id) and the section Catalog (every title of
 *      the shared catalog). While the person types, only the catalog titles that contain the text (any case) are listed;
 *      with no match the list has no section. A long press shows the subtitle; a tap on a catalog title opens its page, as
 *      on the Demos tab.
 *      TODO: the origin rules in force (the Android example lists them): this package gives JavaScript no way to read
 *      `CYLWebViewHost.config.allowedOriginRules`, and the value is not written here by hand.
 * [CN] About 页：搜索框（CYLSearchBarView，规则 15）位于作为页面的标签列表上方。搜索框为空时，列表包含 About 分组（示例版本、平台标识）
 *      与 Catalog 分组（共用目录的全部标题）。输入时只列出包含该文本（不区分大小写）的目录标题；没有匹配时列表没有分组。
 *      长按显示副标题；点击目录标题打开其页面，与 Demos 页相同。
 *      TODO：当前生效的来源规则（Android 示例会列出）：本包没有让 JavaScript 读取 `CYLWebViewHost.config.allowedOriginRules` 的途径，
 *      这里也不手写该值。
 */
export function CYLExampleAboutPage({ onOpenDemo }: { onOpenDemo: (page: string) => void }) {
  const searchBar = useRef<CYLSearchBarHandle>(null);
  const [query, setQuery] = useState('');
  const text = query.trim().toLowerCase();
  const catalog = cylExampleCatalog.sections.flatMap((section) => section.items);
  const matches = text === '' ? catalog : catalog.filter((item) => item.title.toLowerCase().includes(text));
  const about = [
    { title: 'version ' + version, subtitle: 'The version of the example (package.json)' },
    { title: 'platform android', subtitle: 'The platform id the demo module reports (deviceInfo)' },
  ];
  const sections = [
    ...(text === '' ? [{ title: 'About', items: about, pages: [] as string[] }] : []),
    { title: 'Catalog', items: catalogTags(matches), pages: matches.map((item) => item.page) },
  ].filter((section) => section.items.length > 0);
  return (
    <View style={styles.fill}>
      {/* [EN] The field, in CYLSearchViewController's navigation bar above the list. [CN] 搜索框放在列表上方 CYLSearchViewController 的导航栏中。 */}
      <CYLSearchBarView
        ref={searchBar}
        style={{ height: cylSearchNavigationBarStandardHeight() }}
        embedsInNavigationBar
        preset="navigationField"
        placeholder="Search the catalog"
        onTextChange={(event) => setQuery(event.nativeEvent.text)}
        // [EN] The search button and the return key: the list already shows the matches. [CN] 搜索按钮与回车键：列表已显示匹配项。
        onSubmit={() => searchBar.current?.hideKeyboard()}
      />
      <CylTagListView
        style={styles.fill}
        configuration={cylExampleTagList(sections.map((section) => ({ title: section.title, items: section.items })))}
        onTagTap={(tag) => {
          const page = sections[tag.section]?.pages[tag.item];
          if (page) {
            onOpenDemo(page);
          }
        }}
      />
    </View>
  );
}

const styles = StyleSheet.create({
  fill: { flex: 1 },
});
