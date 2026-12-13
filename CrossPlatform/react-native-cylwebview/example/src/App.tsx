/**
 * [EN] The React Native example: it loads the demo page every platform shares (Example-Shared/web/index.html, packed into
 *      the app's assets by android/app/build.gradle) and implements the "demo" module the page checks itself against.
 *      echo, sendEvent and report are JavaScript methods; deviceInfo is native (android/.../MainApplication.kt), because
 *      the page calls it with syncCall and only a native method can answer a sync call.
 * [CN] React Native 示例：加载各平台共用的演示页面（Example-Shared/web/index.html，由 android/app/build.gradle 打包进 App 的 assets），
 *      并实现页面自检所用的 "demo" 模块。echo、sendEvent、report 是 JavaScript 方法；deviceInfo 是原生方法
 *      （android/.../MainApplication.kt），因为页面用 syncCall 调用它，而只有原生方法才能应答同步调用。
 *      The address field above the page is the native one of the core's container (CYLSearch's CYLSearchBarView), so there
 *      is no JavaScript text field. The self-check results are a CollectionViewClassifyMenu tag list below the page
 *      (src/checkList.ts; docs/instructions/examples.md, rule 14).
 * [CN] 网页上方的地址栏是核心容器的原生地址栏（CYLSearch 的 CYLSearchBarView），因此没有 JavaScript 输入框。自检结果以
 *      CollectionViewClassifyMenu 标签列表显示在网页下方（src/checkList.ts；docs/instructions/examples.md 规则 14）。
 */
import { useMemo, useRef, useState } from 'react';
import { StyleSheet, Text } from 'react-native';
import { SafeAreaView } from 'react-native-safe-area-context';
import { CylTagListView } from 'cyl-collection-view-classify-menu-react-native';
import { CYLJSBridgeModuleRegister, CYLWebView, type CYLWebViewHandle } from 'cyl-web-view-controller-react-native';
import { cylCheckListConfiguration } from './checkList';

/**
 * [EN] `demoPage`: another page than the shared demo page (MainActivity passes the intent extra `cylDemoPage`); the
 *      content height case is `file:///android_asset/web/height.html`, or the same file from a local server.
 * [CN] `demoPage`：改为显示共用演示页面以外的页面（MainActivity 传入 intent extra `cylDemoPage`）；内容高度用例为
 *      `file:///android_asset/web/height.html`，或由本地服务器提供的同一文件。
 */
export default function App({ demoPage }: { demoPage?: string }) {
  const webView = useRef<CYLWebViewHandle>(null);
  const [status, setStatus] = useState('waiting for the bridge…');
  const [report, setReport] = useState<Record<string, unknown> | null>(null);
  const [checkListHeight, setCheckListHeight] = useState(1);

  const moduleRegister = useMemo(() => {
    const register = new CYLJSBridgeModuleRegister();
    register.registerModule('demo', {
      echo: (params, responseCallback) => responseCallback?.(params),
      sendEvent: (params) => {
        const name = typeof params?.name === 'string' ? params.name : 'demoEvent';
        webView.current?.dispatchEvent(name, { from: 'native' });
      },
      // [EN] The content height case (Example-Shared/web/height.html): the page's height in CSS px, answered with the
      //      same data so that the page knows it arrived.
      // [CN] 内容高度用例（Example-Shared/web/height.html）：页面高度（CSS px），原样应答，让页面知道已送达。
      contentHeight: (params, responseCallback) => {
        console.log('CYLWebViewDemo contentHeight ' + params?.height);
        setStatus('content height ' + params?.height + ' px');
        responseCallback?.(params);
      },
      // [EN] The page's self-check; also in the log (`adb logcat -s ReactNativeJS`). [CN] 页面自检结果；同时写入日志（`adb logcat -s ReactNativeJS`）。
      report: (params) => {
        console.log('CYLWebViewDemo report ' + JSON.stringify(params));
        setStatus('report ' + JSON.stringify(params));
        setReport(params);
      },
    });
    return register;
  }, []);

  return (
    <SafeAreaView style={styles.page}>
      <Text style={styles.status}>{status}</Text>
      <CYLWebView
        ref={webView}
        style={styles.page}
        url={demoPage ?? 'file:///android_asset/web/index.html'}
        moduleRegister={moduleRegister}
        onBridgeReady={() => setStatus('bridge ready')}
        // [EN] What the native container reports; also in the log. [CN] 原生容器报告的内容；同时写入日志。
        onAddressChange={(address) => console.log('CYLWebViewDemo address ' + address)}
        onLoadStateChange={(state) => {
          if (state.state === 'progress') {
            return;
          }
          console.log('CYLWebViewDemo load ' + state.state + ' ' + state.url + ' ' + (state.description ?? ''));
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
    </SafeAreaView>
  );
}

const styles = StyleSheet.create({
  page: { flex: 1 },
  status: { padding: 8, fontSize: 12 },
});
