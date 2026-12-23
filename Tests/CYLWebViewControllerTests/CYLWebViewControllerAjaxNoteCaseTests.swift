import WebKit
import XCTest
@testable import CYLWebViewController

/// [EN] The cases of the "open problems of the Ajax hook" note, each replayed against the local server in the default
///      hook mode (URLProtocol): submit-button forms, a form through a 307, an XMLHttpRequest inside an iframe the
///      page appended by script, the order of a synchronous request, and a `Set-Cookie` that deletes or empties.
/// [CN] “Ajax hook 待解决问题”笔记中的各个用例，在默认 hook 模式（URLProtocol）下对本地服务逐一重放：提交按钮表单、
///      经过 307 的表单、页面用脚本追加的 iframe 内的 XMLHttpRequest、同步请求的顺序、删除或清空 cookie 的 `Set-Cookie`。
final class CYLWebViewControllerAjaxNoteCaseTests: XCTestCase {
    private var server = CYLLocalHTTPServer()
    private var webView: CYLWebView?
    private var engine: CYLJSBridgeEngine?
    private var window: UIWindow?
    private let waiter = CYLNavigationWaiter()

    override func setUp() {
        super.setUp()
        server = CYLLocalHTTPServer()
        XCTAssertTrue(server.start())
        let webView = makeWebView()
        // [EN] In a window, as in the other classes: a web view in no window stops answering `evaluateJavaScript` about a second after the page loaded (iOS 26.5 simulator, also a plain web view without this library). [CN] 与其他测试类一样放进窗口：不在窗口里的 web view 在页面加载约一秒后不再应答 `evaluateJavaScript`（iOS 26.5 模拟器，不含本库的普通 web view 也一样）。
        let window = UIWindow(frame: webView.frame)
        window.addSubview(webView)
        window.isHidden = false
        self.window = window
        webView.navigationDelegate = waiter
        let engine = CYLJSBridgeEngine.bridge(for: webView)
        engine.config.enableAjaxHook = true
        self.webView = webView
        self.engine = engine
        deleteTestCookies()
        loadPage(URL(string: "http://127.0.0.1:\(server.port)/page") ?? URL(fileURLWithPath: "/"), in: webView, waiter: waiter)
    }

    override func tearDown() {
        deleteTestCookies()
        engine?.config.enableAjaxHook = false
        webView?.navigationDelegate = nil
        webView = nil
        engine = nil
        window?.isHidden = true
        window = nil
        deleteTestCookies()
        server.stop()
        super.tearDown()
    }

    private func deleteTestCookies() {
        let storage = HTTPCookieStorage.shared
        for cookie in storage.cookies ?? [] where cookie.domain == "127.0.0.1" && cookie.name.hasPrefix("cyl") {
            storage.deleteCookie(cookie)
        }
    }

    /// [EN] Waits until the server has a request that contains `text`. [CN] 等待服务端收到包含 `text` 的请求。
    private func request(containing text: String, timeout: TimeInterval = 30) -> String? {
        let deadline = Date(timeIntervalSinceNow: timeout)
        while deadline.timeIntervalSinceNow > 0 {
            if let found = server.requests.first(where: { $0.contains(text) }) { return found }
            RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.2))
        }
        return nil
    }

    private func count(of prefix: String) -> Int {
        RunLoop.current.run(until: Date(timeIntervalSinceNow: 1))
        return server.requests.filter { $0.hasPrefix(prefix) }.count
    }

    /// [EN] An asynchronous XMLHttpRequest; returns its response text. [CN] 异步 XMLHttpRequest，返回响应文本。
    private func xhr(_ method: String, _ path: String) -> String? {
        guard let webView else { return nil }
        evaluate("""
        window.cylText = null;
        var x = new XMLHttpRequest();
        x.open('\(method)', '\(path)', true);
        x.onloadend = function () { window.cylText = x.status + ':' + x.responseText; };
        x.send(); 1
        """, in: webView)
        let deadline = Date(timeIntervalSinceNow: 30)
        while deadline.timeIntervalSinceNow > 0 {
            if let text = evaluate("window.cylText || ''", in: webView) as? String, !text.isEmpty { return text }
            RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.1))
        }
        return nil
    }

    private func storedCookieValue(_ name: String) -> String? {
        (HTTPCookieStorage.shared.cookies ?? []).first { $0.name == name && $0.domain == "127.0.0.1" }?.value
    }

    private let formScript = """
    function cylForm(action, enctype) {
      var form = document.createElement('form');
      form.method = 'post';
      if (action) { form.action = action; }
      if (enctype) { form.enctype = enctype; }
      var input = document.createElement('input'); input.name = 'a'; input.value = 'formBody'; form.appendChild(input);
      var button = document.createElement('input'); button.type = 'submit'; button.name = 'go'; button.value = 'yes';
      form.appendChild(button);
      document.body.appendChild(form);
      return button;
    }

    """

    // MARK: - Problem 1: a form sent by <input type="submit">

    /// [EN] The body, with the clicked button's name and value, reaches the server once.
    /// [CN] body（含被点击按钮的 name 与 value）到达服务端，且只有一次。
    func testSubmitButtonFormBodyReachesTheServer() {
        guard let webView else { return XCTFail("no web view") }
        evaluate(formScript + "cylForm('/echo').click(); 1", in: webView)
        let found = request(containing: "POST /echo")
        XCTAssertEqual(found, "POST /echo|a=formBody&go=yes")
        XCTAssertEqual(count(of: "POST /echo"), 1)
    }

    /// [EN] The same with `multipart/form-data`. [CN] `multipart/form-data` 的同一用例。
    func testMultipartSubmitButtonFormBodyReachesTheServer() {
        guard let webView else { return XCTFail("no web view") }
        evaluate(formScript + "cylForm('/echo', 'multipart/form-data').click(); 1", in: webView)
        let found = request(containing: "POST /echo") ?? ""
        XCTAssertTrue(found.contains("name=\"a\"\r\n\r\nformBody\r\n"), found)
        XCTAssertTrue(found.contains("name=\"go\"\r\n\r\nyes\r\n"), found)
        XCTAssertEqual(count(of: "POST /echo"), 1)
    }

    /// [EN] The note's first page: the page listens for `submit`, sends the form by XMLHttpRequest and calls
    ///      `preventDefault`. The hook leaves it alone: one request, with the fields of the form and the added one.
    /// [CN] 笔记中的第一个页面：页面监听 `submit`，用 XMLHttpRequest 发送表单并调用 `preventDefault`。hook 不接管：
    ///      只有一个请求，包含表单字段与追加的字段。
    func testPageSubmitListenerThatSendsByXHRMakesOneRequest() {
        guard let webView else { return XCTFail("no web view") }
        evaluate(formScript + """
        document.addEventListener('submit', function (ev) {
          var formData = new FormData(ev.target);
          formData.append('key', 'added');
          var x = new XMLHttpRequest();
          x.open('POST', '/echo', true);
          x.send(formData);
          ev.preventDefault();
        }, false);
        cylForm('', 'multipart/form-data').click(); 1
        """, in: webView)
        let found = request(containing: "POST /echo") ?? ""
        XCTAssertTrue(found.contains("name=\"a\"\r\n\r\nformBody\r\n"), found)
        XCTAssertTrue(found.contains("name=\"key\"\r\n\r\nadded\r\n"), found)
        XCTAssertEqual(count(of: "POST "), 1, "\(server.requests)")
    }

    /// [EN] The note's 307 demo is a form: method and body are kept on the redirected request.
    /// [CN] 笔记中的 307 示例是表单：重定向后的请求保留 method 与 body。
    func testSubmitButtonFormThrough307KeepsItsBody() {
        guard let webView else { return XCTFail("no web view") }
        evaluate(formScript + "cylForm('/r307').click(); 1", in: webView)
        XCTAssertEqual(request(containing: "POST /r307"), "POST /r307|a=formBody&go=yes")
        XCTAssertEqual(request(containing: "POST /echo"), "POST /echo|a=formBody&go=yes")
    }

    /// [EN] A cookie set by the 307 response is saved in the app's store (the note's code saves on every redirect).
    /// [CN] 307 响应设置的 cookie 被保存到 App 的存储中（笔记中的代码在每次重定向时都保存）。
    func testCookieSetByA307ResponseIsSaved() {
        guard let webView else { return XCTFail("no web view") }
        evaluate(formScript + "cylForm('/r307c').click(); 1", in: webView)
        XCTAssertEqual(request(containing: "POST /echo"), "POST /echo|a=formBody&go=yes")
        let deadline = Date(timeIntervalSinceNow: 5)
        while deadline.timeIntervalSinceNow > 0, storedCookieValue("cyl307") == nil {
            RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.2))
        }
        XCTAssertEqual(storedCookieValue("cyl307"), "1")
    }

    // MARK: - Problem 2: an iframe the page appended by script

    /// [EN] An XMLHttpRequest POST inside a same-origin iframe appended by script keeps its body.
    /// [CN] 页面用脚本追加的同源 iframe 内的 XMLHttpRequest POST 保留 body。
    func testXHRInAScriptAppendedIframeKeepsItsBody() {
        guard let webView else { return XCTFail("no web view") }
        evaluate("""
        var frame = document.createElement('iframe');
        frame.src = '/page?frame=1';
        frame.onload = function () {
          frame.onload = null;
          var x = new frame.contentWindow.XMLHttpRequest();
          x.open('POST', '/echo', true);
          x.setRequestHeader('Content-Type', 'application/x-www-form-urlencoded');
          x.send('a=iframeXHR');
        };
        document.body.appendChild(frame); 1
        """, in: webView)
        XCTAssertEqual(request(containing: "POST /echo"), "POST /echo|a=iframeXHR")
    }

    // MARK: - Problem 3: a synchronous request

    private let synchronousSnippet = """
    (function () {
      var log = [];
      var xhr = new XMLHttpRequest();
      xhr.open('POST', '/echo', false);
      xhr.onreadystatechange = function () { if (xhr.readyState === 4) { log.push('1'); } };
      xhr.send('bodyData');
      log.push('2:' + xhr.responseText);
      log.push('3');
      return log.join(',');
    })()
    """

    /// [EN] The note's snippet: the callback of a synchronous request runs before the line after `send`, and the
    ///      response is there when `send` returns. Expected order: 1, 2, 3.
    /// [CN] 笔记中的代码：同步请求的回调先于 `send` 之后的语句执行，`send` 返回时响应已就绪。期望顺序：1、2、3。
    func testSynchronousRequestOrderInTheDefaultMode() {
        guard let webView else { return XCTFail("no web view") }
        let result = evaluate(synchronousSnippet, in: webView) as? String
        XCTAssertEqual(result, "1,2:echo:POST:bodyData,3")
    }

    /// [EN] Every event of the synchronous request arrives once and before `send` returns; nothing comes later; the
    ///      carrier request of the body is answered by native code and does not reach the server.
    /// [CN] 同步请求的每个事件只到达一次，且在 `send` 返回之前；之后不再有事件；承载 body 的请求由原生应答，不会到达服务器。
    func testSynchronousRequestEventsArriveOnceBeforeSendReturns() {
        guard let webView else { return XCTFail("no web view") }
        let during = evaluate("""
        (function () {
          window.cylLog = [];
          var xhr = new XMLHttpRequest();
          ['readystatechange', 'load', 'loadend', 'error'].forEach(function (name) {
            xhr.addEventListener(name, function () { window.cylLog.push(name + xhr.readyState); });
          });
          xhr.open('POST', '/echo', false);
          xhr.send('bodyData');
          window.cylLog.push('returned:' + xhr.responseText);
          return window.cylLog.join(',');
        })()
        """, in: webView) as? String
        let expected = "readystatechange1,readystatechange4,load4,loadend4,returned:echo:POST:bodyData"
        XCTAssertEqual(during, expected)
        RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.5))
        XCTAssertEqual(evaluate("window.cylLog.join(',')", in: webView) as? String, expected)
        XCTAssertEqual(server.requests.filter { $0.contains("/echo") }, ["POST /echo|bodyData"])
        XCTAssertFalse(server.requests.contains { $0.contains("CYLJSBridgeBodyCache") }, "\(server.requests)")
    }

    /// [EN] A body over the header limit still arrives (through `prompt`, the old way).
    /// [CN] 超过请求头上限的 body 仍然到达（走原来的 `prompt` 方式）。
    func testSynchronousRequestWithALargeBodyKeepsItsBody() {
        guard let webView else { return XCTFail("no web view") }
        let length = evaluate("""
        (function () {
          var body = new Array(600 * 1024 + 1).join('a');
          var xhr = new XMLHttpRequest();
          xhr.open('POST', '/echo', false);
          xhr.send(body);
          return xhr.status + ':' + xhr.responseText.length;
        })()
        """, in: webView) as? String
        XCTAssertEqual(length, "200:\(600 * 1024 + "echo:POST:".count)")
    }

    /// [EN] Control: the same snippet in a plain WKWebView, without the bridge and without the hook.
    /// [CN] 对照：同一段代码在不带 bridge、不带 hook 的原生 WKWebView 中执行。
    func testSynchronousRequestOrderInAPlainWebView() {
        engine?.config.enableAjaxHook = false
        let plain = WKWebView(frame: CGRect(x: 0, y: 0, width: 320, height: 480), configuration: cylTestConfiguration())
        let plainWaiter = CYLNavigationWaiter()
        showInWindow(plain)
        plain.navigationDelegate = plainWaiter
        loadPage(URL(string: "http://127.0.0.1:\(server.port)/page") ?? URL(fileURLWithPath: "/"), in: plain, waiter: plainWaiter)
        XCTAssertEqual(evaluate(synchronousSnippet, in: plain) as? String, "1,2:echo:POST:bodyData,3")
    }

    // MARK: - Problem 4: a Set-Cookie that deletes or empties a cookie

    /// [EN] After a response deleted the cookie, the next request does not send it, and the app's store has it no more.
    /// [CN] 响应删除 cookie 之后，下一个请求不再携带它，App 的存储中也不再有它。
    func testCookieDeletedBySetCookieIsNotSentAgain() {
        XCTAssertEqual(xhr("GET", "/setc"), "200:set")
        XCTAssertTrue((xhr("GET", "/cookies") ?? "").contains("cylDel=1"), "the cookie is sent after it was set")
        XCTAssertEqual(storedCookieValue("cylDel"), "1")
        XCTAssertEqual(xhr("GET", "/delc"), "200:deleted")
        let after = xhr("GET", "/cookies") ?? ""
        XCTAssertFalse(after.contains("cylDel"), after)
        XCTAssertNil(storedCookieValue("cylDel"))
    }

    /// [EN] The note's log: `Set-Cookie: name=;` empties the value; the next request sends the empty value, not the old one.
    /// [CN] 笔记中的日志：`Set-Cookie: name=;` 把值清空；下一个请求携带空值，而不是旧值。
    func testCookieEmptiedBySetCookieIsSentEmpty() {
        XCTAssertEqual(xhr("GET", "/setc"), "200:set")
        XCTAssertEqual(xhr("GET", "/emptyc"), "200:emptied")
        let after = xhr("GET", "/cookies") ?? ""
        XCTAssertFalse(after.contains("cylDel=1"), after)
        XCTAssertNotEqual(storedCookieValue("cylDel"), "1")
    }
}
