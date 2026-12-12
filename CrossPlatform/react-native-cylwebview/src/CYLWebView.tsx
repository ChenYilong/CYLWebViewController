import type { CYLWebViewProps } from './CYLWebView.android';

/**
 * [EN] Android only for now: the iOS side waits for the iOS rename (ios/README.md).
 * [CN] 目前仅支持 Android：iOS 部分等待 iOS 重命名完成（见 ios/README.md）。
 */
export function CYLWebView(_props: CYLWebViewProps): never {
  throw new Error("'cyl-web-view-controller-react-native' is only supported on Android for now (see ios/README.md).");
}
