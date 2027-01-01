import Foundation
import WebKit
import CYLLocalProxy

/**
 [EN] HTTPDNS for web pages (opt-in; the iOS 17 road, the only one): the page's traffic goes through `CYLLocalProxy` (our own library
      CYLCURLNetworking), a local CONNECT proxy that connects to the IP you give for a host and only relays bytes, so the
      page's own TLS keeps the host name for SNI and the certificate check. The proxy is set on
      `WKWebsiteDataStore.default()`, which every web view of this library uses. Nothing changes until
      `setHostMappings` is called. The library does not query HTTPDNS: pass the answers in. One call feeds every
      network path of the library: the proxy of the web pages and, when installed, Cronet (`CYLJSBridgeCronet`).
 [EN] iOS 17.5 (measured): WebKit sends https through a proxy configuration (wss is not measured), so the mapping is known to cover https only; a plain http request
      never reaches the proxy, and a mapped made-up host ends with -1003 (a real host loads through the system DNS, without the mapping). On iOS 26.5
      plain http goes through the proxy too. Other 17.x and all 18.x versions are not measured. Hooked Ajax through Cronet or the libcurl engine
      is not concerned: they apply the mapping themselves (`mappingsHandler`), not through the system proxy. Hooked Ajax of the default session uses
      the same proxy configuration as the page, but on 17.5 a plain http request of that session also goes around the proxy (-1003 for a made-up name, the proxy log empty), so neither the mapping nor
      `fallbackToSystemDns = false` applies to it there: for mapped http hosts on iOS 17 the libcurl engine (`CYLJSBridgeNetworkEngine`) or Cronet is the way. Https goes through the proxy in WebKit; for the bridge's own URLSession https was not measured on 17.5.
 [CN] iOS 17.5（实测）：WebKit 把 https 交给代理配置（wss 未测），所以已知映射只覆盖 https；普通 http 请求到不了代理，映射的虚构域名以 -1003 结束
      （真实域名走系统 DNS 加载，不使用映射）。iOS 26.5 上普通 http 同样经过代理。其他 17.x 与全部 18.x 版本未测。经 Cronet 或 libcurl 引擎的 hook Ajax
      不受影响：它们自己应用映射（`mappingsHandler`），不走系统代理。默认 session 的 hook Ajax 使用与页面相同的代理配置，但在 17.5 上该 session 的普通 http 请求同样绕过代理（虚构域名得到 -1003，代理日志为空），所以映射与
      `fallbackToSystemDns = false` 在那里都不适用于它：iOS 17 上映射的 http 主机请用 libcurl 引擎（`CYLJSBridgeNetworkEngine`）或 Cronet。https 在 WebKit 中经过代理；桥自己的 URLSession 的 https 在 17.5 上未测量。
 [CN] 网页的 HTTPDNS（需主动开启，iOS 17 及以上）：页面流量经 `CYLLocalProxy`（我们自己的库 CYLCURLNetworking），一个本地
      CONNECT 代理，连接你给出的 IP 并只转发字节，因此页面自己的 TLS 仍以域名做 SNI 与证书校验。代理设置在
      `WKWebsiteDataStore.default()` 上，本库所有 web view 都使用它。调用 `setHostMappings` 之前不改变任何行为；
      本库不查询 HTTPDNS，答案由调用方传入。一次调用同时供给本库的所有网络路径：网页的代理，以及已安装时的 Cronet（`CYLJSBridgeCronet`）。
 */
@objc public final class CYLWebHostMapping: NSObject {
    /// [EN] True once the proxy listens and is set on the default data store. [CN] 代理已监听并设置到默认数据存储后为 true。
    @objc public private(set) static var isActive = false

    /// [EN] The port of the local proxy while it is active (the bridge's own session uses it). [CN] 本地代理生效时的端口（桥接自己的 session 使用）。
    static var activeProxyPort: UInt16? { isActive ? proxy.port : nil }

    /// [EN] Called with the answers on every `setHostMappings`: the Cronet product listens here, so one call feeds
    ///      the proxy and Cronet. `stop()` calls it with an empty dictionary, which means: clear the mapping.
    ///      A handler set while a table is in force (after `setHostMappings`, before `stop()`) gets that table at once, so an engine installed later uses it too.
    /// [CN] 每次 `setHostMappings` 都以答案调用：Cronet 产品在此监听，一次调用即同时供给代理与 Cronet。`stop()` 以空字典调用它，意思是：清除映射。
    ///      在表生效期间（`setHostMappings` 之后、`stop()` 之前）设置的回调会立即得到当前的表，因此之后安装的引擎同样使用它。
    public static var mappingsHandler: (([String: String]) -> Void)? {
        didSet {
            guard let handler = mappingsHandler else { return }
            let current = currentTable.mapValues { $0 }.compactMapValues { $0.first }
            if !current.isEmpty { handler(current) }
        }
    }

    /// [EN] The table in force with the first address of each host (what `mappingsHandler` carries; empty before `setHostMappings` and after `stop()`). The `install` of an engine merges its own mappings over it. [CN] 生效的表，每个域名取第一个地址（即 `mappingsHandler` 所带的内容；`setHostMappings` 之前与 `stop()` 之后为空）。引擎的 `install` 把自己的映射合并在它之上。
    public static var hostMappingsInForce: [String: String] { currentTable.compactMapValues { $0.first } }

    // [EN] The table in force (every address of each host, as the app gave them; empty after `stop()`) and a counter that goes up when the table, the proxy or its port really changed. The
    //      sessions of the library that carry the proxy (the bridge's own, the offline package's) make a new session when the counter differs from the one they were made with: a kept connection
    //      to the old address does not live on in them. [CN] 生效的表（每个域名按 App 给出的全部地址；`stop()` 之后为空）与一个计数：表、代理或其端口真正变化时加一。带代理的本库 session
    //      （桥自己的、离线包的）在计数与创建时不同时新建 session：到旧地址的保持连接不会在其中延续。
    private static let tableLock = NSLock()
    private static var table: [String: [String]] = [:]
    private static var storedGeneration = 0
    private static var currentTable: [String: [String]] { tableLock.lock(); defer { tableLock.unlock() }; return table }
    static var generation: Int { tableLock.lock(); defer { tableLock.unlock() }; return storedGeneration }

    /// [EN] Stores the table; true when it differs from the one in force. [CN] 保存表；与生效的表不同时返回 true。
    private static func record(_ newTable: [String: [String]]) -> Bool {
        tableLock.lock(); defer { tableLock.unlock() }
        let changed = table != newTable
        table = newTable
        return changed
    }

    /// [EN] The table, the proxy or its port changed. [CN] 表、代理或其端口发生了变化。
    private static func didChange() {
        tableLock.lock(); storedGeneration += 1; tableLock.unlock()
        CYLJSBridgeAjaxSessionRouter.shared.proxyDidChange()
    }

    /// [EN] Test seam: the proxy used (default: the shared one). [CN] 测试接缝：所使用的代理（默认共享实例）。
    static var proxy: CYLLocalProxy = .shared

    /**
     [EN] Maps host names to IP literals (call again when the HTTPDNS answers change; the proxy starts once).
          `completion` runs on the main queue with whether the proxy is active (false on error).
          Call it before the first page of a host loads: a host that a page loaded directly before can go on without the mapping, over a connection WebKit
          already has open (measured on iOS 26.5: a direct load of github.com, then the mapping: 3 of 3 loads bypassed the proxy; with the mapping set first: 3 of 3 went through it).
     [CN] 设置域名到 IP 字面量的映射（HTTPDNS 答案变化时再次调用；代理只启动一次）。`completion` 在主队列回调，
          参数为代理是否已生效（出错为 false）。
          请在某个域名的第一个页面加载之前调用：页面此前已直接加载过的域名，可能经 WebKit 已打开的连接继续绕过映射
          （在 iOS 26.5 上测得：先直接加载 github.com 再设置映射，3 次加载全部绕过代理；先设置映射则 3 次全部经过代理）。
     */
    @objc public static func setHostMappings(_ mappings: [String: String], completion: ((Bool) -> Void)? = nil) {
        proxy.setHostMappings(mappings)
        let changed = record(mappings.mapValues { [$0] })
        mappingsHandler?(mappings)
        startOrAnswer(completion, tableChanged: changed)
    }

    /**
     [EN] Like `setHostMappings`, with several addresses per host in order of preference (an HTTPDNS answer has several A records), as `setHostAddresses` on Android: the proxy of
          the web pages tries them one after the other and takes the next when a connection fails. A silent address takes the connect time of the proxy (`CYLLocalProxy.shared.connectTimeout`, 10 s by default) before the next one is tried. Cronet and the libcurl engine take the first address of each host only
          (`mappingsHandler` carries one address per host; they do not fail over).
     [CN] 与 `setHostMappings` 相同，但每个域名可有多个按优先顺序排列的地址（HTTPDNS 的答案有多条 A 记录），与 Android 的 `setHostAddresses` 一致：网页的代理依次尝试，
          连接失败就换下一个。不应答的地址会占用代理的连接超时（`CYLLocalProxy.shared.connectTimeout`，默认 10 秒），之后才试下一个。Cronet 与 libcurl 引擎只取每个域名的第一个地址（`mappingsHandler` 每个域名只带一个地址，不会换地址重试）。
     */
    @objc public static func setHostAddresses(_ hostAddresses: [String: [String]], completion: ((Bool) -> Void)? = nil) {
        proxy.setHostAddresses(hostAddresses)
        let changed = record(hostAddresses)
        mappingsHandler?(hostAddresses.compactMapValues { $0.first })
        startOrAnswer(completion, tableChanged: changed)
    }

    /**
     [EN] Whether a host whose mapped addresses all fail is looked up with the system DNS afterwards. Default true, as `fallbackToSystemDns` on Android. Set false to let a polluted or wrong
          answer fail visibly. A host without a mapping is always looked up with the system DNS, whatever this says; so is a host whose list is empty or holds no IP literal (it counts as not mapped).
          It is the property `fallbackToSystemDNS` of `CYLLocalProxy.shared` itself (read and written there, so a value an app set on the proxy is not overwritten by `setHostMappings`),
          and it stays across `stop()`. On iOS 17.5 a plain http request of the bridge's own `URLSession` goes around the proxy (-1003 for a made-up name, the proxy log empty), so neither the mapping nor
          `fallbackToSystemDns = false` applies to it there; the libcurl engine or Cronet is the way for mapped http hosts. Https goes through the proxy in WebKit; for the bridge's own URLSession https was not measured on 17.5.
     [CN] 映射的地址全部失败的域名，之后是否改用系统 DNS 解析。默认 true，与 Android 的 `fallbackToSystemDns` 一致。设为 false 可让被污染或错误的答案明确失败。没有映射的域名无论如何都用系统 DNS
          解析；列表为空或不含 IP 字面量的域名也是（视为没有映射）。它就是 `CYLLocalProxy.shared` 的 `fallbackToSystemDNS` 属性本身（在那里读写，因此应用已在代理上设置的值不会被 `setHostMappings` 覆盖），
          `stop()` 之后保持不变。在 iOS 17.5 上，桥自己的 `URLSession` 的普通 http 请求绕过代理（虚构域名得到 -1003，代理日志为空），所以映射与 `fallbackToSystemDns = false` 在那里都不适用于它；
          映射的 http 主机请用 libcurl 引擎或 Cronet。https 在 WebKit 中经过代理；桥自己的 URLSession 的 https 在 17.5 上未测量。
     */
    @objc public static var fallbackToSystemDns: Bool {
        get { proxy.fallbackToSystemDNS }
        set { proxy.fallbackToSystemDNS = newValue }
    }

    /**
     [EN] How long the proxy of the web pages waits for a connection to one address, in seconds (default 10). It counts for connections opened afterwards.
          It is the property `connectTimeout` of `CYLLocalProxy.shared` itself, as `connectTimeoutMillis` on Android.
     [CN] 网页代理连接一个地址的超时（秒，默认 10）。对之后建立的连接生效。即 `CYLLocalProxy.shared` 的 `connectTimeout` 属性本身，对应 Android 的 `connectTimeoutMillis`。
     */
    @objc public static var connectTimeout: TimeInterval {
        get { proxy.connectTimeout }
        set { proxy.connectTimeout = newValue }
    }

    private static func startOrAnswer(_ completion: ((Bool) -> Void)?, tableChanged: Bool) {
        if isActive {
            // [EN] The table changed while the proxy runs: the sessions that carry the proxy are made again, so a connection they kept to the old address is not used. [CN] 代理运行期间表变化：
            //      带代理的 session 会重新创建，它们到旧地址的保持连接不会再被使用。
            if tableChanged { didChange() }
            DispatchQueue.main.async { completion?(true) }
            return
        }
        // [EN] FIX: [138] A start result that comes after `stop()` is out of date: it must not set the proxy again or mark the mapping active,
        //      and the completion of a start that `stop()` overtook is called (with false) by `stop()` itself, once.
        // [CN] FIX: [138] `stop()` 之后才到达的启动结果已过期：不能再次设置代理或把映射标为生效；被 `stop()` 超过的启动，其 completion 由 `stop()` 以 false 调用一次。
        let generation = state.begin(completion)
        proxy.portDidChange = { _ in
            DispatchQueue.main.async {
                guard state.isCurrent(generation) else { return }
                apply(to: WKWebsiteDataStore.default())
                didChange()
            }
        }
        proxy.start { _, error in
            DispatchQueue.main.async {
                let current = state.isCurrent(generation)
                if error == nil && current {
                    apply(to: WKWebsiteDataStore.default())
                    isActive = true
                    didChange()
                }
                // [EN] Every call that still waits is waiting for this one proxy: the result answers all of them (a second call while the first
                //      start ran too), in order; none when `stop()` already answered them. [CN] 仍在等待的调用等的都是同一个代理：本次结果按顺序应答全部
                //      （第一次启动期间的第二次调用也是）；`stop()` 已应答的则没有。
                for completion in state.finishAll(of: generation) { completion(current && isActive) }
            }
        }
    }

    /// [EN] The starts in flight: their generation (it changes at `stop()`) and the completions not answered yet. [CN] 进行中的启动：其代数（`stop()` 时改变）与尚未应答的 completion。
    private final class StartState: @unchecked Sendable {
        private let lock = NSLock()
        private var generation = 0
        private var nextToken = 0
        private var pending: [Int: (generation: Int, completion: (Bool) -> Void)] = [:]

        func begin(_ completion: ((Bool) -> Void)?) -> Int {
            lock.lock(); defer { lock.unlock() }
            nextToken += 1
            if let completion = completion { pending[nextToken] = (generation, completion) }
            return generation
        }

        func isCurrent(_ value: Int) -> Bool {
            lock.lock(); defer { lock.unlock() }
            return value == generation
        }

        /// [EN] Takes every waiting completion of this generation, in the order of the calls (none of an older one: `stop()` answered those). [CN] 取出本代所有等待中的 completion，按调用顺序（更早一代的没有：`stop()` 已应答）。
        func finishAll(of generation: Int) -> [(Bool) -> Void] {
            lock.lock(); defer { lock.unlock() }
            let keys = pending.filter { $0.value.generation == generation }.keys.sorted()
            return keys.compactMap { pending.removeValue(forKey: $0)?.completion }
        }

        /// [EN] Outdates every start in flight and returns the completions to answer. [CN] 使所有进行中的启动过期，并返回需要应答的 completion。
        func invalidate() -> [(Bool) -> Void] {
            lock.lock(); defer { lock.unlock() }
            generation += 1
            let answered = pending.keys.sorted().compactMap { pending[$0]?.completion }
            pending.removeAll()
            return answered
        }
    }

    private static let state = StartState()

    /**
     [EN] Sets the proxy on another data store (for example a non-persistent one), before its web view loads a page.
     [CN] 把代理设置到另一个数据存储（例如非持久化的），需在其 web view 加载页面之前调用。
     */
    @objc public static func apply(to dataStore: WKWebsiteDataStore) {
        proxy.apply(to: dataStore)
    }

    /// [EN] Stops the proxy, takes it off the default data store and clears the mapping of the installed engine (Cronet or libcurl). [CN] 停止代理，从默认数据存储移除，并清除已安装引擎（Cronet 或 libcurl）的映射。
    @objc public static func stop() {
        let unanswered = state.invalidate()
        proxy.remove(from: WKWebsiteDataStore.default())
        proxy.stop()
        isActive = false
        // [EN] FIX: [139] The installed engine (Cronet, libcurl) is told too: an empty mapping. Cronet gets a new engine without the mapping at once. libcurl
        //      (CYLCURLNetworking 1.101.2 and later) maps a host with `CURLOPT_CONNECT_TO`, which is part of the connection key: a request after this
        //      call finds no old address in a DNS cache (measured, see `testARequestAfterStopDoesNotReachTheOldAddress`) and, by the design of
        //      `CURLOPT_CONNECT_TO`, does not reuse a connection that was opened to it (the reuse is not measured). Before 1.101.2 (`CURLOPT_RESOLVE` in a cache all handles share) a host it had used
        //      could still go to the old address for about 60 s.
        // [CN] FIX: [139] 已安装的引擎（Cronet、libcurl）同样被通知：空映射。Cronet 立即得到一个不含映射的新引擎。libcurl（CYLCURLNetworking 1.101.2
        //      及之后）用 `CURLOPT_CONNECT_TO` 映射域名，它是连接键的一部分：本调用之后的请求在 DNS 缓存中找不到旧地址（已测量，见 `testARequestAfterStopDoesNotReachTheOldAddress`），
        //      并且按 `CURLOPT_CONNECT_TO` 的设计不会复用已向旧地址打开的连接（连接复用未测量）。1.101.2 之前（`CURLOPT_RESOLVE`，缓存由所有 handle 共享）
        //      已用过的域名仍可能在约 60 秒内走向旧地址。
        _ = record([:])
        mappingsHandler?([:])
        didChange()
        for completion in unanswered {
            DispatchQueue.main.async { completion(false) }
        }
    }
}
