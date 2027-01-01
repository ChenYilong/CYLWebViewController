// [EN] The app of scripts/react-native-ios-host.sh: it drives the real plugin on a simulator and posts each check to the
//      server (ios_host/server.js), which holds the expected answers.
// [CN] scripts/react-native-ios-host.sh 生成的 App：在模拟器上驱动真实插件，把每项检查结果发给服务器（ios_host/server.js），
//      预期应答由服务器持有。
import React, { useEffect, useRef, useState } from 'react';
import { View } from 'react-native';
import {
  CYLJSBridgeModuleRegister,
  CYLLocalServer,
  CYLWebView,
  CYLWebViewHostControl,
  CYLWebViewHttpDns,
  type CYLWebViewHandle,
  type CYLWebViewProps,
} from 'cyl-web-view-controller-react-native';

const port = __PORT__;
const base = `http://127.0.0.1:${port}`;

const send = (name: string, value: unknown) =>
  fetch(`${base}/result`, { method: 'POST', body: JSON.stringify({ name, value }) });

const sleep = (ms: number) => new Promise<void>((resolve) => setTimeout(resolve, ms));

async function until(done: () => boolean, what: string) {
  for (let i = 0; i < 300 && !done(); i++) await sleep(100);
  if (!done()) throw new Error(`timed out: ${what}`);
}

type Shown = { key: number; props: CYLWebViewProps } | null;

export default function App() {
  const [shown, setShown] = useState<Shown>(null);
  const ref = useRef<CYLWebViewHandle>(null);
  const started = useRef(false);

  useEffect(() => {
    if (started.current) return;
    started.current = true;
    let key = 0;
    const seen = { report: null as unknown, ready: 0, states: [] as string[], address: null as string | null, canGoBack: false };
    const register = new CYLJSBridgeModuleRegister();
    register.registerModule({
      name: 'demo',
      methods: {
        echo: (data, callback) => callback({ text: data?.text ?? '' }),
        ready: () => ref.current?.dispatchEvent('hello', { from: 'js' }),
        report: (data) => {
          seen.report = data;
        },
      },
    });

    // [EN] A new view for a page; the former one is unmounted first. [CN] 每个页面使用新视图；先卸载前一个。
    const show = async (uri: string) => {
      setShown(null);
      await sleep(100);
      Object.assign(seen, { report: null, ready: 0, states: [], address: null, canGoBack: false });
      setShown({
        key: ++key,
        props: {
          source: { uri },
          moduleRegister: register,
          onBridgeReady: () => seen.ready++,
          onAddressChange: (url) => {
            seen.address = url;
          },
          onHistoryChange: (history) => {
            seen.canGoBack = history.canGoBack;
          },
          onLoadStateChange: (state) => seen.states.push(state.state),
        },
      });
    };

    const run = async () => {
      await show(`${base}/calls`);
      await until(() => seen.report !== null && seen.states.includes('finished'), 'the page reports');
      await send('calls', seen.report);
      await send('ready', seen.ready);
      await send('address', seen.address);
      await send('evaluate', await CYLWebViewHostControl.evaluateJavaScript(base, 'document.title'));

      ref.current?.loadUrl(`${base}/two`);
      await until(() => seen.canGoBack && seen.address === `${base}/two`, 'the second page');
      ref.current?.goBack();
      await until(() => seen.address === `${base}/calls`, 'Back');
      await send('back', true);

      await show('http://127.0.0.1:1/');
      await until(() => seen.states.includes('failed') && seen.states.at(-1) === 'finished', `the failed load ${seen.states}`);
      await send('failed', seen.states.filter((state) => state !== 'progress'));

      for (let i = 0; i < 5; i++) {
        await show(`${base}/idle`);
        await until(() => seen.ready > 0, 'an idle page');
      }
      await show(`${base}/hook`);
      await until(() => seen.report !== null, 'the native hook page');
      await send('hook', seen.report);

      await send('dnsEnabled', [await CYLWebViewHttpDns.enable({ 'cyl-mapped.test': '127.0.0.1' }), await CYLWebViewHttpDns.isEnabled()]);
      await show(`http://cyl-mapped.test:${port}/idle`);
      await until(() => seen.ready > 0, 'the mapped page');
      await CYLWebViewHttpDns.disable();
      await send('dnsDisabled', await CYLWebViewHttpDns.isEnabled());

      const server = (await CYLLocalServer.start({ exampleRoutes: true }))!;
      const status = async (path: string) => (await fetch(server.origin() + path)).status;
      await send('localServer', [await status('/status/418'), await status(`/status/418?token=${server.token}`), await CYLLocalServer.isRunning()]);
      await CYLLocalServer.stop();
      await send('localServerStopped', await CYLLocalServer.isRunning());

      let finished: unknown = null;
      await CYLWebViewHostControl.setAjaxHook(true);
      await CYLWebViewHostControl.setAjaxHookEventHandler((event, info) => {
        if (event === 'requestFinished') finished = info.status;
      });
      await show(`${base}/fetch`);
      await until(() => finished !== null, 'the hooked request');
      await send('ajaxHook', [finished, (await CYLWebViewHostControl.getState()).ajaxHook]);
      await CYLWebViewHostControl.setAjaxHookEventHandler(null);
      await CYLWebViewHostControl.setAjaxHook(false);
    };

    run()
      .catch((error) => send('error', String(error)))
      .finally(() => send('done', true));
  }, []);

  return <View style={{ flex: 1 }}>{shown && <CYLWebView key={shown.key} ref={ref} style={{ flex: 1 }} {...shown.props} />}</View>;
}
