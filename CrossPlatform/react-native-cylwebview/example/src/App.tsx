/**
 * [EN] The React Native example: it loads the demo page every platform shares (Example-Shared/web/index.html, packed into
 *      the app's assets by android/app/build.gradle) and implements the "demo" module the page checks itself against.
 *      echo, sendEvent and report are JavaScript methods; deviceInfo is native (android/.../MainApplication.kt), because
 *      the page calls it with syncCall and only a native method can answer a sync call.
 * [CN] React Native 示例：加载各平台共用的演示页面（Example-Shared/web/index.html，由 android/app/build.gradle 打包进 App 的 assets），
 *      并实现页面自检所用的 "demo" 模块。echo、sendEvent、report 是 JavaScript 方法；deviceInfo 是原生方法
 *      （android/.../MainApplication.kt），因为页面用 syncCall 调用它，而只有原生方法才能应答同步调用。
 */
import { useMemo, useRef, useState } from 'react';
import { StyleSheet, Text } from 'react-native';
import { SafeAreaView } from 'react-native-safe-area-context';
import { CYLJSBridgeModuleRegister, CYLWebView, type CYLWebViewHandle } from 'cyl-web-view-controller-react-native';

export default function App() {
  const webView = useRef<CYLWebViewHandle>(null);
  const [status, setStatus] = useState('waiting for the bridge…');

  const moduleRegister = useMemo(() => {
    const register = new CYLJSBridgeModuleRegister();
    register.registerModule('demo', {
      echo: (params, responseCallback) => responseCallback?.(params),
      sendEvent: (params) => {
        const name = typeof params?.name === 'string' ? params.name : 'demoEvent';
        webView.current?.dispatchEvent(name, { from: 'native' });
      },
      // [EN] The page's self-check; also in the log (`adb logcat -s ReactNativeJS`). [CN] 页面自检结果；同时写入日志（`adb logcat -s ReactNativeJS`）。
      report: (params) => {
        console.log('CYLWebViewDemo report ' + JSON.stringify(params));
        setStatus('report ' + JSON.stringify(params));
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
        url="file:///android_asset/web/index.html"
        moduleRegister={moduleRegister}
        onBridgeReady={() => setStatus('bridge ready')}
      />
    </SafeAreaView>
  );
}

const styles = StyleSheet.create({
  page: { flex: 1 },
  status: { padding: 8, fontSize: 12 },
});
