package com.cyl.webview

import com.chenyilong.cyllocalproxy.CYLLocalProxy
import com.chenyilong.cyllocalproxy.CYLLocalProxyWebView
import java.net.InetSocketAddress
import java.net.Proxy
import java.net.URL

/**
 * [EN] Opt-in HTTPDNS / IP direct connection for every WebView of the process (CYLCURLNetworking's `CYLLocalProxy`). A local proxy on
 *      127.0.0.1 relays `CONNECT host:443` to the mapped IP, so the WebView's own TLS keeps the host name for SNI and the certificate
 *      check. Default behaviour is unchanged: nothing starts until [enable] is called. The app supplies the HTTPDNS answers (this does not query
 *      HTTPDNS) as IP literals; a host without a mapping, or whose IPs all fail, uses the system DNS. Main thread only.
 *      Needs `INTERNET` and `ACCESS_NETWORK_STATE`. See docs/HTTPDNS-Android.md.
 * [CN] 可选启用的 HTTPDNS / IP 直连，作用于本进程所有 WebView（CYLCURLNetworking 的 `CYLLocalProxy`）。127.0.0.1 上的本地代理把
 *      `CONNECT host:443` 转发到映射的 IP，WebView 自己的 TLS 仍以域名做 SNI 与证书校验。默认行为不变：调用 [enable] 前什么都不启动。
 *      HTTPDNS 的结果由 App 以 IP 字面量传入（本类不查询 HTTPDNS）；没有映射的域名，或其 IP 全部失败时，使用系统 DNS。仅限主线程。
 *      需要 `INTERNET` 与 `ACCESS_NETWORK_STATE` 权限。见 docs/HTTPDNS-Android.md。
 */
object CYLWebViewHttpDns {

    // [EN] Also read by the threads that send Ajax requests. [CN] 发送 Ajax 请求的线程也会读取。
    @Volatile
    private var proxy: CYLLocalProxy? = null

    /**
     * [EN] Send the requests of the Ajax hook through the local proxy while it runs, so they use the same mapping and fallback
     *      as the page. Off by default. A request to the device itself, or with no running proxy, goes as usual, and an app's own
     *      `ajaxConnectionFactory` wins. While on, the system's proxy settings do not apply to these requests, and a server the
     *      proxy cannot reach is answered by the proxy with an HTTP error status instead of a network error. HTTP/1.1 only.
     * [CN] 代理运行期间，让 Ajax hook 的请求经由本地代理，使用与页面相同的映射与回退。默认关闭。发往本机的请求，或代理未运行时，
     *      按原方式发送；App 自己的 `ajaxConnectionFactory` 优先。开启时系统代理设置不作用于这些请求；代理无法连接的服务器由代理
     *      以 HTTP 错误状态应答，而不是网络错误。仅 HTTP/1.1。
     */
    @JvmStatic
    @Volatile
    var proxiesAjax: Boolean = false

    /** [EN] The proxy an Ajax request of [url] goes through; null: none. [CN] [url] 的 Ajax 请求要经由的代理；null 表示不经代理。 */
    internal fun ajaxProxy(url: String): Proxy? {
        if (!proxiesAjax) return null
        val running = proxy?.takeIf { it.isRunning } ?: return null
        val host = runCatching { URL(url).host.lowercase().removeSurrounding("[", "]") }.getOrNull() ?: return null
        val loopbackName = host == "localhost" || host.endsWith(".localhost") || host == "::1"
        if (loopbackName || LOOPBACK_V4.matches(host)) return null
        return Proxy(Proxy.Type.HTTP, InetSocketAddress("127.0.0.1", running.port))
    }

    private val LOOPBACK_V4 = Regex("127(\\.\\d{1,3}){3}")

    /** [EN] For tests: the proxy's WebView hooks. [CN] 测试用：代理的 WebView 挂接。 */
    internal var applyToWebViews: (CYLLocalProxy) -> Boolean = { CYLLocalProxyWebView.apply(it) }
    internal var clearFromWebViews: () -> Unit = { CYLLocalProxyWebView.clear() }

    /**
     * [EN] True while WebViews of this process go through the proxy. [CN] WebView 的流量正经由代理时为 true。
     */
    val isEnabled: Boolean
        get() = proxy?.isRunning == true

    /**
     * [EN] Whether a mapped host whose IPs all fail is looked up with the system DNS. Default true. Set false when a wrong mapping must fail
     *      visibly instead of being hidden by the system DNS. A host without a mapping is resolved by the system DNS either way. Applied to the
     *      running proxy now and to a proxy created later; it stays across [disable] and [enable]. Main thread only.
     * [CN] 有映射且 IP 全部失败的域名，是否改用系统 DNS 解析。默认 true。需要让错误的映射明确失败、而不被系统 DNS 掩盖时设为 false。
     *      没有映射的域名无论如何都由系统 DNS 解析。立即作用于正在运行的代理，也作用于之后创建的代理；[disable] 与 [enable] 之后保持不变。仅限主线程。
     */
    var fallbackToSystemDns: Boolean = true
        set(value) {
            field = value
            proxy?.fallbackToSystemDns = value
            applyConnectTimeout()
        }

    /**
     * [EN] How long one address may take to connect through the proxy, in milliseconds; null (the default): 10000. It
     *      counts for every address: mapped ones, hosts without a mapping, and the system DNS fallback itself. An app that
     *      wants the fallback to start while the web view still waits for a silent mapped address sets a shorter limit
     *      (the examples use 3000), and then slow networks have that little time too. Addresses are tried one after
     *      another. Applied to the running proxy too. A value below 1 is refused (IllegalArgumentException; the old value stays). Main thread only.
     * [CN] 经代理连接单个地址的时限（毫秒）；null（默认）为 10000。它作用于所有地址：映射地址、未映射的主机，以及系统 DNS 回退本身。
     *      希望在 WebView 仍在等待无应答的映射地址时就开始回退的 App 可设置更短的时限（示例使用 3000），此时慢速网络也只有这么长时间。
     *      多个地址依次尝试。同样作用于正在运行的代理。小于 1 的值被拒绝（IllegalArgumentException，原值保持不变）。仅限主线程。
     */
    var connectTimeoutMillis: Int? = null
        set(value) {
            require(value == null || value >= 1) { "connectTimeoutMillis must be null or at least 1" }
            field = value
            applyConnectTimeout()
        }

    private fun applyConnectTimeout() {
        proxy?.let { it.connectTimeoutMillis = connectTimeoutMillis ?: 10000 }
    }

    /**
     * [EN] Starts the proxy and routes every WebView through it. Returns false (and starts nothing) when this WebView has no proxy
     *      override; the app then keeps its current approach. [hostMappings]: host name to IP literal; [resolver]: optional lookup
     *      in the HTTPDNS SDK's cache, run on a proxy thread. Calling it again only replaces the mappings.
     * [CN] 启动代理并让所有 WebView 经它转发。当前 WebView 不支持代理覆盖时返回 false 且不启动任何东西，App 保持原有方式。
     *      [hostMappings]：域名到 IP 字面量；[resolver]：可选，查询 HTTPDNS SDK 缓存，在代理线程运行。再次调用只替换映射。
     */
    fun enable(hostMappings: Map<String, String> = emptyMap(), resolver: ((String) -> List<String>?)? = null): Boolean {
        proxy?.let {
            if (it.isRunning) {
                it.setHostMappings(hostMappings)
                if (resolver != null) it.resolver = resolver
                return true
            }
        }
        val created = CYLLocalProxy()
        created.fallbackToSystemDns = fallbackToSystemDns
        created.setHostMappings(hostMappings)
        if (resolver != null) created.resolver = resolver
        created.start()
        if (!applyToWebViews(created)) {
            created.stop()
            return false
        }
        proxy = created
        applyConnectTimeout()
        return true
    }

    /**
     * [EN] Replaces the host to IP mappings when the HTTPDNS answers change; no effect while disabled. [CN] HTTPDNS 结果变化时替换映射；未启用时无效。
     */
    fun setHostMappings(hostMappings: Map<String, String>) {
        proxy?.takeIf { it.isRunning }?.setHostMappings(hostMappings)
    }

    /**
     * [EN] Replaces the answers with several IPs per host, in order of preference (an HTTPDNS answer has several A records): the proxy
     *      tries them one after the other and uses the next when a connection fails. No effect while disabled.
     * [CN] 用“每个域名多个 IP”替换答案，按优先顺序排列（HTTPDNS 的答案有多条 A 记录）：代理依次尝试，连接失败就换下一个。未启用时无效。
     */
    fun setHostAddresses(hostAddresses: Map<String, List<String>>) {
        proxy?.takeIf { it.isRunning }?.setHostAddresses(hostAddresses)
    }

    /**
     * [EN] Removes the proxy override and stops the proxy. [CN] 移除代理覆盖并停止代理。
     */
    fun disable() {
        val running = proxy ?: return
        clearFromWebViews()
        running.stop()
        proxy = null
    }
}
