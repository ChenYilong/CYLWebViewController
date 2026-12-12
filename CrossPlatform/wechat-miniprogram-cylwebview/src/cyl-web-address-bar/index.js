/*
 * [EN] cyl-web-address-bar: the default address field of CYLWebViewController on a Mini Program (Android:
 *      CYLWebViewActivity.createAddressBar()). It is CYLSearchViewController's <cyl-search-bar>, used through its public
 *      properties, events and methods only, so the package that holds it must be installed
 *      (cyl-search-view-controller-miniprogram with its own two sub-dependencies; see the README, "Dependencies").
 *
 *        <cyl-web-address-bar address="{{address}}" placeholder="Enter an address" bind:go="onGo" />
 *
 *      A <web-view> fills its page, so this field cannot be on the page of the cyl-web-view: put it on a page before
 *      it, and open the page of the cyl-web-view from the go event.
 *      Properties: address (the address of the page that is shown; the field's text), placeholder, editable (true by
 *      default; false makes the field a button, the first-level field of rule 4 of docs/instructions/examples.md).
 *      Events: go, detail { url }: the user pressed Go (the return key) or the search button; url is the text as an
 *      address (cylAddressForInput). Nothing is sent for an empty text. fieldtap: a tap on the field while editable is
 *      false; open the second-level address page from it.
 *      Cancel puts address back. The URL behaviour is the library's preset (cyl-search-bar's urlFieldInput).
 *      What rule 11 of docs/instructions/examples.md asks and this field cannot do is listed in docs/Lifecycle.md.
 * [CN] cyl-web-address-bar：CYLWebViewController 在小程序上的默认地址栏（Android：CYLWebViewActivity.createAddressBar()）。
 *      它就是 CYLSearchViewController 的 <cyl-search-bar>，只使用其公开的属性、事件与方法，因此必须安装该包
 *      （cyl-search-view-controller-miniprogram 及其两个子依赖；见 README 的“依赖”）。
 *      <web-view> 铺满所在页面，所以地址栏不能与 cyl-web-view 放在同一页面：请把它放在前一个页面，并在 go 事件中打开 cyl-web-view 所在页面。
 *      属性：address（当前页面的地址，即输入框中的文本）、placeholder、editable（默认 true；false 时输入框成为按钮，
 *      即 docs/instructions/examples.md 规则 4 的一级输入框）。
 *      事件：go，detail 为 { url }：用户按下“前往”（回车键）或搜索按钮；url 是按地址规则（cylAddressForInput）处理后的文本。空文本不触发。
 *      fieldtap：editable 为 false 时点击输入框；在其中打开二级地址页面。
 *      点击取消会恢复 address。URL 行为来自库的预设（cyl-search-bar 的 urlFieldInput）。
 *      docs/instructions/examples.md 规则 11 中本输入框做不到的各项，见 docs/Lifecycle.md。
 */
const { cylAddressForInput } = require('../core/cyl_web_address')

Component({
  properties: {
    address: { type: String, value: '' },
    placeholder: { type: String, value: '' },
    editable: { type: Boolean, value: true },
  },

  methods: {
    onSubmit(event) {
      const url = cylAddressForInput(event.detail && event.detail.text)
      if (!url) return
      const bar = this.selectComponent('#bar')
      bar.hideKeyboard()
      // [EN] The field shows the address with its scheme. [CN] 输入框显示补全协议后的地址。
      bar.setText(url, false)
      this.triggerEvent('go', { url })
    },

    // [EN] A tap on the field while it is a button (cyl-search-bar's tapwhilenoteditable). [CN] 输入框作为按钮时被点击（cyl-search-bar 的 tapwhilenoteditable）。
    onFieldTap() {
      this.triggerEvent('fieldtap')
    },

    // [EN] Cancel puts the address of the current page back. [CN] 点击取消时恢复当前页面的地址。
    onCancel() {
      this.selectComponent('#bar').setText(this.data.address, false)
    },
  },
})
