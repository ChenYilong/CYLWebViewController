import { NativeModules, Platform } from 'react-native';
import { createCYLLocalServer } from './CYLLocalServerCore';
import type { CYLLocalServerNative } from './CYLLocalServerCore';

/**
 * [EN] See `CYLLocalServerCore.ts`. Android only; on iOS `start` resolves to null until its own implementation lands.
 * [CN] 见 `CYLLocalServerCore.ts`。仅 Android；iOS 在有自己的实现之前 `start` resolve 为 null。
 */
export const CYLLocalServer = createCYLLocalServer(
  Platform.OS === 'android' ? (NativeModules.CYLLocalServer as CYLLocalServerNative | undefined) : null
);
