import { DeviceEventEmitter, NativeModules, Platform } from 'react-native';
import { createCYLWebViewHostControl } from './CYLWebViewHostControlCore';
import type { CYLWebViewHostControlNative } from './CYLWebViewHostControlCore';

/**
 * [EN] See `CYLWebViewHostControlCore.ts`; the native module exists on Android only.
 * [CN] 见 `CYLWebViewHostControlCore.ts`；原生模块仅 Android 有。
 */
export const CYLWebViewHostControl = createCYLWebViewHostControl(
  Platform.OS === 'android' ? (NativeModules.CYLWebViewHostControl as CYLWebViewHostControlNative | undefined) : undefined,
  DeviceEventEmitter
);
