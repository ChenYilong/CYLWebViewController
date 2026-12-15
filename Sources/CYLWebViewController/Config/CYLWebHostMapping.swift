import Foundation
import WebKit
import CYLLocalProxy

/**
 [EN] HTTPDNS for web pages (opt-in, iOS 17 and later): the page's traffic goes through `CYLLocalProxy` (our own library
      CYLCURLNetworking), a local CONNECT proxy that connects to the IP you give for a host and only relays bytes, so the
      page's own TLS keeps the host name for SNI and the certificate check. The proxy is set on
      `WKWebsiteDataStore.default()`, which every web view of this library uses. Nothing changes until
      `setHostMappings` is called; before iOS 17 it does nothing. The library does not query HTTPDNS: pass the answers in.
 [CN] 网页的 HTTPDNS（需主动开启，iOS 17 及以上）：页面流量经 `CYLLocalProxy`（我们自己的库 CYLCURLNetworking），一个本地
      CONNECT 代理，连接你给出的 IP 并只转发字节，因此页面自己的 TLS 仍以域名做 SNI 与证书校验。代理设置在
      `WKWebsiteDataStore.default()` 上，本库所有 web view 都使用它。调用 `setHostMappings` 之前不改变任何行为；
      iOS 17 以前无效。本库不查询 HTTPDNS，答案由调用方传入。
 */
@objc public final class CYLWebHostMapping: NSObject {
    /// [EN] True once the proxy listens and is set on the default data store. [CN] 代理已监听并设置到默认数据存储后为 true。
    @objc public private(set) static var isActive = false

    /// [EN] Test seam: the proxy used (default: the shared one). [CN] 测试接缝：所使用的代理（默认共享实例）。
    static var proxy: CYLLocalProxy = .shared

    /**
     [EN] Maps host names to IP literals (call again when the HTTPDNS answers change; the proxy starts once).
          `completion` runs on the main queue with whether the proxy is active (false before iOS 17 or on error).
     [CN] 设置域名到 IP 字面量的映射（HTTPDNS 答案变化时再次调用；代理只启动一次）。`completion` 在主队列回调，
          参数为代理是否已生效（iOS 17 以前或出错为 false）。
     */
    @objc public static func setHostMappings(_ mappings: [String: String], completion: ((Bool) -> Void)? = nil) {
        guard #available(iOS 17.0, *) else {
            DispatchQueue.main.async { completion?(false) }
            return
        }
        proxy.setHostMappings(mappings)
        if isActive {
            DispatchQueue.main.async { completion?(true) }
            return
        }
        proxy.portDidChange = { _ in DispatchQueue.main.async { apply(to: WKWebsiteDataStore.default()) } }
        proxy.start { _, error in
            DispatchQueue.main.async {
                if error == nil {
                    apply(to: WKWebsiteDataStore.default())
                    isActive = true
                }
                completion?(isActive)
            }
        }
    }

    /**
     [EN] Sets the proxy on another data store (for example a non-persistent one), before its web view loads a page.
     [CN] 把代理设置到另一个数据存储（例如非持久化的），需在其 web view 加载页面之前调用。
     */
    @available(iOS 17.0, *)
    @objc public static func apply(to dataStore: WKWebsiteDataStore) {
        proxy.apply(to: dataStore)
    }

    /// [EN] Stops the proxy and takes it off the default data store. [CN] 停止代理并从默认数据存储移除。
    @objc public static func stop() {
        guard #available(iOS 17.0, *) else { return }
        proxy.remove(from: WKWebsiteDataStore.default())
        proxy.stop()
        isActive = false
    }
}
