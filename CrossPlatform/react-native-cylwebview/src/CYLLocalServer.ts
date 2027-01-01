import { NativeModules, Platform } from 'react-native';
import { createCYLLocalServer } from './CYLLocalServerCore';
import type { CYLLocalServerNative } from './CYLLocalServerCore';

/**
 * [EN] See `CYLLocalServerCore.ts`. Android and iOS; elsewhere `start` resolves to null.
 * [CN] 见 `CYLLocalServerCore.ts`。支持 Android 与 iOS；其他平台 `start` resolve 为 null。
 */
export const CYLLocalServer = createCYLLocalServer(
  Platform.OS === 'android' || Platform.OS === 'ios' ? (NativeModules.CYLLocalServer as CYLLocalServerNative | undefined) : null
);
