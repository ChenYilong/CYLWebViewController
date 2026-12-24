import Foundation

/// [EN] Who sent a request to the example server, for `sentBy` in the `/echo` answer (`headers` with lowercased names).
///      WKWebView sends `Sec-Fetch-*` to `127.0.0.1`, and `Priority` also to a mapped name over plain http, where it sends no
///      `Sec-Fetch-*`; the app's own connection of the Ajax hook sent neither (measured on an iOS 26.5 simulator with POST requests).
///      Not `Origin`: the hook sets it on a cross-origin request.
/// [CN] 是谁向示例服务发的请求，用于 `/echo` 应答里的 `sentBy`（`headers` 的名称为小写）。
///      WKWebView 向 `127.0.0.1` 发送 `Sec-Fetch-*`；对明文 http 的映射域名不发 `Sec-Fetch-*`，但仍发 `Priority`；
///      Ajax 钩子所用的 App 自己的连接两者都没有发（iOS 26.5 模拟器上用 POST 请求实测）。
///      不用 `Origin`：钩子会在跨源请求上设置它。
enum CYLExampleSentBy {
    static func sentBy(headers: [String: String]) -> String {
        headers["sec-fetch-mode"] != nil || headers["priority"] != nil ? "web view" : "app"
    }
}
