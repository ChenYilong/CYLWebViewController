
// [EN] Appended to the AppDelegate of the throwaway host app: the native hook of the plugin, used as an app would use it.
// [CN] 追加到临时宿主 App 的 AppDelegate：按 App 的方式使用插件的原生钩子。
enum CYLHostHooks {
  private static var webViews: [() -> CYLWebView?] = []
  private static var microphoneRequests = 0

  static func install() {
    CYLFlutterWebViewPlugin.onWebViewCreated = { webView, engine in
      webViews.append({ [weak webView] in webView })
      engine.moduleRegister.registerModule(name: "native", methods: ["echo", "alive", "handleMicrophone", "asked"], mapper: nil) { [weak webView] method, params, _, callback in
        switch method {
        case "echo":
          callback?(["text": params?["text"] ?? ""])
        case "alive":
          // [EN] A view that never showed a page may wait in the pool; that is not a leak. [CN] 从未展示页面的 WebView 可以在复用池中等待，不算泄漏。
          callback?(["count": webViews.compactMap { $0() }.filter { !CYLWebViewPool.sharedInstance().isWaitingInPool($0) }.count])
        case "handleMicrophone":
          webView?.mediaCapturePermissionHandler = { _, _, _, decide in
            microphoneRequests += 1
            decide(.deny)
          }
          callback?([:])
        default:
          callback?(["count": microphoneRequests])
        }
      }
    }
  }
}
