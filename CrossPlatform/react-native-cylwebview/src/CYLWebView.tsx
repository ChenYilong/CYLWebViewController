import type { CYLWebViewProps } from './CYLWebView.native';

/**
 * [EN] The fallback for platforms other than Android and iOS (see CYLWebView.native.tsx).
 * [CN] Android 与 iOS 以外平台的兜底实现（见 CYLWebView.native.tsx）。
 */
export function CYLWebView(_props: CYLWebViewProps): never {
  throw new Error("'cyl-web-view-controller-react-native' is only supported on Android and iOS.");
}
