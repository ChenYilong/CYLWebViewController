package com.cyl.webview

import android.content.Context
import android.os.Bundle
import android.view.LayoutInflater
import android.view.View
import android.view.ViewGroup
import androidx.fragment.app.Fragment

/**
 * [EN] The core's container ([CYLWebViewContainer]) as a fragment: a page of a tab bar (CYLTabBarController's pages are
 *      fragments) or of any other fragment host. The host keeps the window insets and Back: call
 *      `container?.goBack()` from its Back handling. Override [createContainer] to return a subclass of the container
 *      (modules, another address field). The argument [ARG_URL] is loaded when the view is created.
 * [CN] 以 Fragment 形式提供的核心容器（[CYLWebViewContainer]）：可作为 TabBar 的页面（CYLTabBarController 的页面是 Fragment），
 *      也可用于其他 Fragment 宿主。窗口 insets 与返回键由宿主负责：在其返回处理中调用 `container?.goBack()`。
 *      重写 [createContainer] 以返回容器的子类（注册模块、更换地址栏）。视图创建时加载参数 [ARG_URL]。
 */
open class CYLWebViewFragment : Fragment() {
    /** [EN] The container, while the fragment has a view. [CN] 容器；仅在 Fragment 拥有视图期间存在。 */
    var container: CYLWebViewContainer? = null
        private set

    /** [EN] Creates the container, once per view. [CN] 创建容器，每个视图一次。 */
    protected open fun createContainer(context: Context): CYLWebViewContainer = CYLWebViewContainer(context)

    override fun onCreateView(inflater: LayoutInflater, container: ViewGroup?, savedInstanceState: Bundle?): View {
        val created = createContainer(requireContext())
        this.container = created
        val view = created.createView()
        arguments?.getString(ARG_URL)?.let { created.webView.loadUrl(it) }
        return view
    }

    override fun onDestroyView() {
        container?.destroy()
        container = null
        super.onDestroyView()
    }

    companion object {
        const val ARG_URL = "com.cyl.webview.URL"
    }
}
