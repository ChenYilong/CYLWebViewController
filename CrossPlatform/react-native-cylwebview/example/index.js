import { AppRegistry } from 'react-native';
import { SafeAreaProvider } from 'react-native-safe-area-context';
import App from './src/App';
import { name as appName } from './app.json';

// [EN] `demoPage` is a launch option of MainActivity (the intent extra `cylDemoPage`). [CN] `demoPage` 是 MainActivity 的启动参数（intent extra `cylDemoPage`）。
AppRegistry.registerComponent(appName, () => (props) => (
  <SafeAreaProvider>
    <App demoPage={props.demoPage} />
  </SafeAreaProvider>
));
