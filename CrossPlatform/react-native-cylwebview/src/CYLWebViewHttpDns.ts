import { NativeModules, Platform } from 'react-native';
import { createCYLWebViewHttpDns } from './CYLWebViewHttpDnsCore';
import type { CYLWebViewHttpDnsNative } from './CYLWebViewHttpDnsCore';

/**
 * [EN] See `CYLWebViewHttpDnsCore.ts`. Android and iOS; elsewhere it returns false.
 * [CN] 见 `CYLWebViewHttpDnsCore.ts`。支持 Android 与 iOS；其他平台返回 false。
 */
export const CYLWebViewHttpDns = createCYLWebViewHttpDns(
  Platform.OS === 'android' || Platform.OS === 'ios' ? (NativeModules.CYLWebViewHttpDns as CYLWebViewHttpDnsNative | undefined) : null
);
