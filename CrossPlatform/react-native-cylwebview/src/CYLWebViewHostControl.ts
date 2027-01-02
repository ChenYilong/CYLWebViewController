import { DeviceEventEmitter, NativeModules, Platform } from 'react-native';
import { createCYLWebViewHostControl } from './CYLWebViewHostControlCore';
import type { CYLWebViewHostControlNative } from './CYLWebViewHostControlCore';

/**
 * [EN] See `CYLWebViewHostControlCore.ts`; the native module exists on Android and iOS.
 * [CN] 见 `CYLWebViewHostControlCore.ts`；原生模块 Android 与 iOS 都有。
 */
export const CYLWebViewHostControl = createCYLWebViewHostControl(
  Platform.OS === 'android' || Platform.OS === 'ios' ? (NativeModules.CYLWebViewHostControl as CYLWebViewHostControlNative | undefined) : undefined,
  DeviceEventEmitter
);
