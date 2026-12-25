/**
 * [EN] The React Native example (docs/Examples.md; docs/instructions/examples.md, rules 1 to 4): a root tab bar of
 *      CYLTabBarController (its React Native package) built from Example-Shared/Configurations/cyl_tabbar_configuration.json
 *      (the tabs Browser, Demos, Events, About and the plus button with its Self-check page). The bar draws only itself:
 *      the pages are React views, found by the page identifier the bar reports, as CYLTabBarPageRegistry does in the
 *      Android example. Every page is created at the start and stays (the Android tab bar does the same), so a web view
 *      keeps its page while another tab is shown. The pages are in src/CYLExamplePages.tsx.
 *      The nine tab images the shared configuration names (`tab_browser`, …) are those of Example-Shared/images: the build
 *      copies them into the app's drawables (android/app/build.gradle), where the tab bar finds them by name.
 * [CN] React Native 示例（docs/Examples.md；docs/instructions/examples.md 规则 1 至 4）：根部是 CYLTabBarController（其 React Native 包）
 *      的标签栏，由 Example-Shared/Configurations/cyl_tabbar_configuration.json 创建（Browser、Demos、Events、About 四个 Tab，
 *      以及带 Self-check 页面的 PlusButton）。标签栏只绘制自身：各页面是 React 视图，按标签栏上报的页面标识查找，
 *      与 Android 示例中的 CYLTabBarPageRegistry 相同。所有页面在启动时创建并一直保留（Android 的标签栏也是如此），
 *      因此显示其他 Tab 时 WebView 仍保留其页面。各页面在 src/CYLExamplePages.tsx 中。
 *      共用配置引用的九张 Tab 图片（`tab_browser` 等）来自 Example-Shared/images：构建时复制为 App 的 drawable
 *      （android/app/build.gradle），标签栏按名称找到它们。
 */
import { useCallback, useEffect, useRef, useState, type ReactNode } from 'react';
import { BackHandler, StatusBar, StyleSheet, useColorScheme, View } from 'react-native';
import { SafeAreaView } from 'react-native-safe-area-context';
import { CYLTabBar } from 'cyl-tab-bar-controller-react-native';
import type { CYLWebViewHandle, CYLWebViewLoadState } from 'cyl-web-view-controller-react-native';
import {
  CYLExampleAboutPage,
  CYLExampleAddressPage,
  CYLExampleBrowserPage,
  CYLExampleDemoPage,
  CYLExampleDemosPage,
  CYLExampleEventsPage,
  CYLExampleSelfCheckPage,
} from './CYLExamplePages';
import { CYLExampleShowcaseBanner, CYLExampleTestPanel, cylExampleEventLog } from './CYLExampleTestPanel';
import type { CYLShowcaseDemo } from './cylShowcaseLogic';
import {
  CYL_EXAMPLE_TAB_BAR_ROUTE,
  cylExamplePlusButtonPageIdentifier,
  cylExampleTabPageIdentifiers,
} from './CYLExampleShared';
import { cylEndBelongsToLoad } from './cylTestPanelLogic';

/**
 * [EN] `demoPage` (from master): the first page of the Browser tab when it is not the shared demo page (MainActivity
 *      passes the intent extra `cylDemoPage`, index.js hands it on); the content height case is
 *      `file:///android_asset/web/height.html`, or the same file from a local server.
 * [CN] `demoPage`（来自 master）：Browser 页的第一个页面不是共用演示页面时使用（MainActivity 传入 intent extra `cylDemoPage`，
 *      由 index.js 转交）；内容高度用例为 `file:///android_asset/web/height.html`，或由本地服务器提供的同一文件。
 */
export default function App({ demoPage: browserPage }: { demoPage?: string }) {
  // [EN] The page identifier of the page shown; the first tab at the start. [CN] 当前显示页面的页面标识；启动时为第一个 Tab。
  const [shown, setShown] = useState(cylExampleTabPageIdentifiers[0] ?? '');
  const [unreadEvents, setUnreadEvents] = useState(0);
  // [EN] The pages over the whole screen: a demo of the catalog, the second-level address page. [CN] 覆盖整个屏幕的页面：目录中的示例、二级地址页面。
  const [demoPage, setDemoPage] = useState<string | null>(null);
  const [addressPageOpen, setAddressPageOpen] = useState(false);
  // [EN] The Test panel (docs/Example-Test-Panel.md) and the listeners of the Browser tab's load states it waits on. [CN] 测试面板，以及它等待的 Browser 页加载状态的监听者。
  const [testPanelOpen, setTestPanelOpen] = useState(false);
  // [EN] The Showcase demo whose banner is above the Browser tab's page. [CN] 横幅显示在 Browser 页上方的展示示例。
  const [showcase, setShowcase] = useState<CYLShowcaseDemo | null>(null);
  const loadListeners = useRef(new Set<(state: CYLWebViewLoadState) => void>());
  // [EN] The address the Browser tab's field shows, for the second-level page. [CN] Browser 页地址栏当前显示的地址，供二级页面使用。
  const [address, setAddress] = useState<string | null>(null);
  const browser = useRef<CYLWebViewHandle>(null);
  // [EN] Whether the Browser tab has a page to go back to. [CN] Browser 页是否有可后退的页面。
  const [canGoBack, setCanGoBack] = useState(false);
  const dark = useColorScheme() === 'dark';

  // [EN] The Test panel's event log is on from the start, so the first page's requests are listed. [CN] 测试面板的事件日志启动即开启，使第一个页面的请求能被列出。
  useEffect(() => {
    cylExampleEventLog.start();
  }, []);

  // [EN] Back closes the page over the screen, then goes back in the Browser tab, then leaves the app. [CN] 返回键先关闭覆盖屏幕的页面，再让 Browser 页后退，最后退出应用。
  useEffect(() => {
    const subscription = BackHandler.addEventListener('hardwareBackPress', () => {
      if (testPanelOpen) {
        setTestPanelOpen(false);
        return true;
      }
      if (addressPageOpen) {
        setAddressPageOpen(false);
        return true;
      }
      if (demoPage !== null) {
        setDemoPage(null);
        return true;
      }
      if (shown === cylExampleTabPageIdentifiers[0] && canGoBack) {
        browser.current?.goBack();
        return true;
      }
      return false;
    });
    return () => subscription.remove();
  }, [addressPageOpen, canGoBack, demoPage, shown, testPanelOpen]);

  const openAddressPage = useCallback(() => setAddressPageOpen(true), []);

  // [EN] Loads an address in the Browser tab; resolves when a page of that host ends loading: `loaded` is false with `failed` (`error` is its description) and after `limit` ms (default 30 s). [CN] 在 Browser 页加载地址；该主机的页面加载结束时 resolve：`failed` 或超过 `limit` 毫秒（默认 30 秒）时 `loaded` 为 false（`error` 为原因）。
  const loadAndWait = useCallback((url: string, limit = 30000) => {
    return new Promise<{ loaded: boolean; error: string | null; timedOut?: boolean }>((resolve) => {
      const done = (result: { loaded: boolean; error: string | null; timedOut?: boolean }) => {
        loadListeners.current.delete(listener);
        clearTimeout(timer);
        resolve(result);
      };
      const listener = (state: CYLWebViewLoadState) => {
        if ((state.state === 'finished' || state.state === 'failed') && cylEndBelongsToLoad(state.url, url)) {
          done(state.state === 'finished' ? { loaded: true, error: null } : { loaded: false, error: state.description ?? 'load failed' });
        }
      };
      const timer = setTimeout(() => done({ loaded: false, error: 'did not finish loading in ' + limit / 1000 + ' s', timedOut: true }), limit);
      loadListeners.current.add(listener);
      browser.current?.loadUrl(url);
    });
  }, []);

  // [EN] The pages by page identifier (the shared configuration's CYLTabBarItemPageIdentifier). [CN] 按页面标识（共用配置的 CYLTabBarItemPageIdentifier）索引的页面。
  const pages: Record<string, ReactNode> = {
    browser: <CYLExampleBrowserPage webView={browser} page={browserPage} onAddressBarPress={openAddressPage} onAddressChange={setAddress} onHistoryChange={setCanGoBack} onLoadState={(state) => loadListeners.current.forEach((listener) => listener(state))} onTestPress={() => { setShowcase(null); setTestPanelOpen(true); }} banner={showcase !== null ? <CYLExampleShowcaseBanner key={showcase.id} demo={showcase} onReload={() => browser.current?.reload()} onHide={() => setShowcase(null)} /> : null} />,
    demos: <CYLExampleDemosPage onOpenDemo={setDemoPage} />,
    events: <CYLExampleEventsPage active={shown === 'events'} onUnreadChange={setUnreadEvents} />,
    about: <CYLExampleAboutPage onOpenDemo={setDemoPage} />,
    selfcheck: <CYLExampleSelfCheckPage />,
  };
  const overlay = [styles.overlay, dark ? styles.dark : styles.light];

  return (
    <View style={styles.fill}>
      {/* [EN] Dark status bar icons on the light pages, light ones in dark mode. [CN] 浅色页面使用深色状态栏图标，深色模式使用浅色图标。 */}
      <StatusBar barStyle={dark ? 'light-content' : 'dark-content'} />
      <SafeAreaView style={styles.fill} edges={['top', 'left', 'right']}>
        <View style={styles.fill}>
          {Object.entries(pages).map(([identifier, page]) => (
            <View key={identifier} style={identifier === shown ? styles.fill : styles.hidden}>
              {page}
            </View>
          ))}
        </View>
        <CYLTabBar
          style={styles.tabBar}
          configurationRoute={CYL_EXAMPLE_TAB_BAR_ROUTE}
          badgeValues={cylExampleTabPageIdentifiers.map((identifier) =>
            identifier === 'events' && unreadEvents > 0 ? String(unreadEvents) : ''
          )}
          // [EN] A tab reports its index; the plus button's own page is index -1. [CN] Tab 上报其下标；PlusButton 自己的页面下标为 -1。
          onTabSelect={(index) => setShown(index < 0 ? cylExamplePlusButtonPageIdentifier : (cylExampleTabPageIdentifiers[index] ?? shown))}
        />
      </SafeAreaView>
      {demoPage !== null ? (
        <SafeAreaView style={overlay} edges={['top', 'bottom', 'left', 'right']}>
          <CYLExampleDemoPage page={demoPage} />
        </SafeAreaView>
      ) : null}
      {testPanelOpen ? (
        <SafeAreaView style={overlay} edges={['top', 'bottom', 'left', 'right']}>
          <CYLExampleTestPanel
            loadAndWait={loadAndWait}
            onClose={() => setTestPanelOpen(false)}
            onOpenDemo={(url, demo) => {
              setTestPanelOpen(false);
              setShown(cylExampleTabPageIdentifiers[0] ?? shown);
              setShowcase(demo);
              browser.current?.loadUrl(url);
            }}
          />
        </SafeAreaView>
      ) : null}
      {addressPageOpen ? (
        // [EN] No top edge here: the search page keeps clear of the status bar itself. [CN] 此处不加顶部边距：搜索页自己避开状态栏。
        <SafeAreaView style={overlay} edges={['bottom', 'left', 'right']}>
          <CYLExampleAddressPage
            address={address}
            onChoose={(text) => browser.current?.loadAddress(text)}
            onClose={() => setAddressPageOpen(false)}
          />
        </SafeAreaView>
      ) : null}
    </View>
  );
}

const styles = StyleSheet.create({
  fill: { flex: 1 },
  hidden: { display: 'none' },
  tabBar: { alignSelf: 'stretch' },
  // [EN] A page over the whole screen covers what is under it. [CN] 覆盖整个屏幕的页面遮住其下方的内容。
  overlay: { position: 'absolute', top: 0, left: 0, right: 0, bottom: 0 },
  light: { backgroundColor: '#FFFFFF' },
  dark: { backgroundColor: '#000000' },
});
