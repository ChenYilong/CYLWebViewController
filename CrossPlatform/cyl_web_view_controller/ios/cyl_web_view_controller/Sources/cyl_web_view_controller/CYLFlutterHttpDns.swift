import CYLWebViewController
import Flutter
import Foundation

/**
 [EN] The channel of Dart's `CYLWebViewHttpDns`, with the argument checks and error codes of the Android plugin, on `CYLWebHostMapping`.
 [CN] Dart `CYLWebViewHttpDns` 的 channel：参数检查与错误码与 Android 插件一致，基于 `CYLWebHostMapping`。
 */
enum CYLFlutterHttpDns {
    static let channelName = "com.cyl.webview/CYLWebViewHttpDns"

    static func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        let arguments = call.arguments as? [String: Any] ?? [:]
        func bad(_ message: String) { result(FlutterError(code: "bad_args", message: message, details: nil)) }
        switch call.method {
        case "enable":
            // [EN] The flag stays only when the start succeeds. [CN] 仅当启动成功时保留该开关。
            let previous = CYLWebHostMapping.fallbackToSystemDns
            if let fallback = arguments["fallbackToSystemDns"] as? Bool { CYLWebHostMapping.fallbackToSystemDns = fallback }
            CYLWebHostMapping.setHostMappings(mappings(arguments)) { started in
                if !started { CYLWebHostMapping.fallbackToSystemDns = previous }
                result(started)
            }
        case "disable":
            CYLWebHostMapping.stop()
            result(nil)
        case "isEnabled":
            result(CYLWebHostMapping.isActive)
        default:
            handleSetting(call.method, arguments: arguments, result: result, bad: bad)
        }
    }

    private static func handleSetting(_ method: String, arguments: [String: Any], result: FlutterResult, bad: (String) -> Void) {
        switch method {
        case "getFallbackToSystemDns":
            result(CYLWebHostMapping.fallbackToSystemDns)
        case "setFallbackToSystemDns":
            guard let value = arguments["fallbackToSystemDns"] as? Bool else { return bad("fallbackToSystemDns must be a boolean") }
            CYLWebHostMapping.fallbackToSystemDns = value
            result(nil)
        case "setHostMappings":
            // [EN] On iOS a table also starts the proxy, so nothing is set while disabled, as on Android. [CN] iOS 上设置映射会启动代理，因此未启用时不设置，与 Android 一致。
            if CYLWebHostMapping.isActive { CYLWebHostMapping.setHostMappings(mappings(arguments)) }
            result(nil)
        case "setHostAddresses":
            if CYLWebHostMapping.isActive {
                let addresses = (arguments["hostAddresses"] as? [String: Any] ?? [:]).compactMapValues { ($0 as? [Any])?.compactMap { $0 as? String } }
                CYLWebHostMapping.setHostAddresses(addresses)
            }
            result(nil)
        case "setConnectTimeoutMillis":
            setConnectTimeout(arguments["connectTimeoutMillis"], result: result, bad: bad)
        default:
            result(FlutterMethodNotImplemented)
        }
    }

    private static func setConnectTimeout(_ value: Any?, result: FlutterResult, bad: (String) -> Void) {
        guard let value else { return bad(Self.timeoutMessage) }
        if value is NSNull {
            CYLWebHostMapping.connectTimeout = 10
        } else {
            guard let number = value as? NSNumber, number.doubleValue == Double(number.int32Value), number.int32Value >= 1 else { return bad(Self.timeoutMessage) }
            CYLWebHostMapping.connectTimeout = number.doubleValue / 1000
        }
        result(nil)
    }

    private static let timeoutMessage = "connectTimeoutMillis must be null or a whole number from 1 to 2147483647"

    private static func mappings(_ arguments: [String: Any]) -> [String: String] {
        (arguments["hostMappings"] as? [String: Any] ?? [:]).compactMapValues { $0 as? String }
    }
}
