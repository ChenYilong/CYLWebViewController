import { NativeModules, Platform } from 'react-native';
import { createCYLWebViewHttpDns } from './CYLWebViewHttpDnsCore';
import type { CYLWebViewHttpDnsNative } from './CYLWebViewHttpDnsCore';

/**
 * [EN] See `CYLWebViewHttpDnsCore.ts`. Android only; iOS returns false until its own implementation lands.
 * [CN] 见 `CYLWebViewHttpDnsCore.ts`。仅 Android；iOS 在有自己的实现之前返回 false。
 */
export const CYLWebViewHttpDns = createCYLWebViewHttpDns(
  Platform.OS === 'android' ? (NativeModules.CYLWebViewHttpDns as CYLWebViewHttpDnsNative | undefined) : null
);
