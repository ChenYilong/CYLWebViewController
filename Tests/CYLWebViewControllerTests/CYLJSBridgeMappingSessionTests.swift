import XCTest
@testable import CYLWebViewController

/// [EN] The sessions of the library that carry the local proxy of `CYLWebHostMapping`: the app's `sessionConfigurationHandler` does not run under the router's lock, and a table that changes while
///      the mapping is active gives the next request a new connection.
/// [CN] 带着 `CYLWebHostMapping` 本地代理的本库 session：App 的 `sessionConfigurationHandler` 不在路由的锁内运行；映射生效期间表发生变化，下一个请求使用新连接。
final class CYLJSBridgeMappingSessionTests: XCTestCase {
    private var server = CYLLocalHTTPServer()
    private let lock = NSLock()
    private var proxyLog: [String] = []

    override func setUp() {
        super.setUp()
        server = CYLLocalHTTPServer()
        XCTAssertTrue(server.start())
        proxyLog = []
    }

    override func tearDown() {
        CYLJSBridgeConfig.sessionConfigurationHandler = nil
        CYLWebHostMapping.proxy.connectionLogger = nil
        CYLWebHostMapping.stop()
        server.stop()
        super.tearDown()
    }

    private func logged() -> [String] { lock.lock(); defer { lock.unlock() }; return proxyLog }

    private func map(_ call: (@escaping (Bool) -> Void) -> Void) {
        CYLWebHostMapping.proxy.connectionLogger = { [weak self] host, port, address, _ in
            guard let self else { return }
            self.lock.lock(); self.proxyLog.append("\(host):\(port)->\(address ?? "nil")"); self.lock.unlock()
        }
        let done = expectation(description: "mapping")
        call { _ in done.fulfill() }
        wait(for: [done], timeout: 60)
    }

    private final class Probe: CYLJSBridgeAjaxSessionTarget {
        let done = XCTestExpectation(description: "request")
        var status = 0
        func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) { done.fulfill() }
        func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse, newRequest request: URLRequest, completionHandler: @escaping (URLRequest?) -> Void) { completionHandler(request) }
        func urlSession(_ session: URLSession, dataTask: URLSessionDataTask, didReceive response: URLResponse, completionHandler: @escaping (URLSession.ResponseDisposition) -> Void) {
            status = (response as? HTTPURLResponse)?.statusCode ?? -1
            completionHandler(.allow)
        }
        func urlSession(_ session: URLSession, dataTask: URLSessionDataTask, didReceive data: Data) {}
    }

    private func send(_ url: String) -> Int {
        let probe = Probe()
        CYLJSBridgeAjaxSessionRouter.shared.dataTask(with: URLRequest(url: URL(string: url)!), for: probe).resume()
        wait(for: [probe.done], timeout: 60)
        return probe.status
    }

    // [EN] The table changes while the mapping is active: the change counter goes up, so the bridge's next request and the offline package use a new session (a connection kept to the old address is not used again).
    //      The same table again changes nothing. Before, the sessions stayed as they were. [CN] 映射生效期间表发生变化：变化计数增加，桥的下一个请求与离线包使用新 session（不再使用到旧地址的保持连接）。
    //      同一张表再次设置不改变任何东西。此前 session 保持不变。
    func testATableChangedWhileTheMappingIsActiveGivesNewSessions() {
        let host = "cyl-mapsession-1.invalid"
        // [EN] Before iOS 18 a plain http request of the bridge's session does not go through the proxy (measured on 17.5: -1003 for a made-up name), so there the requests go to 127.0.0.1 itself: they still prove that
        //      the session after the change works; the table, the counter and the offline package's session are checked on every version. [CN] iOS 18 之前，桥的 session 的普通 http 请求不经过代理（17.5 实测：虚构域名得到 -1003），
        //      所以那里请求直接发往 127.0.0.1：它们仍能证明变化之后的 session 可用；表、计数与离线包的 session 在所有版本上检查。
        let target: String
        if #available(iOS 18, *) { target = "http://\(host):\(server.port)/echo" } else { target = "http://127.0.0.1:\(server.port)/echo" }
        map { CYLWebHostMapping.setHostMappings([host: "127.0.0.1"], completion: $0) }
        let package = CYLOfflinePackage(scheme: "cyl-offline-table")
        let before = package.session
        let generation = CYLWebHostMapping.generation
        XCTAssertEqual(send(target), 200)
        map { CYLWebHostMapping.setHostMappings([host: "127.0.0.1"], completion: $0) }
        XCTAssertEqual(CYLWebHostMapping.generation, generation, "an unchanged table changes nothing")
        XCTAssertTrue(package.session === before, "an unchanged table keeps the offline package's session")
        map { CYLWebHostMapping.setHostAddresses([host: ["127.0.0.1", "127.0.0.1"]], completion: $0) }
        XCTAssertGreaterThan(CYLWebHostMapping.generation, generation, "a changed table counts")
        XCTAssertFalse(package.session === before, "the offline package's session is new")
        XCTAssertEqual(send(target), 200, "the bridge's next request works on its new session")
    }

    // [EN] The app's `sessionConfigurationHandler` waits for the main queue while the main queue calls `proxyDidChange()` (here `stop()`): no deadlock. The queue `main` below stands for the main
    //      queue; the request is started on another thread. Before, the handler ran under the router's lock and both waited for ever.
    // [CN] App 的 `sessionConfigurationHandler` 等待主队列，而主队列正在调用 `proxyDidChange()`（这里是 `stop()`）：不会死锁。下面的队列 `main` 代表主队列；请求在另一个线程上开始。
    //      此前处理器在路由的锁内运行，二者永远互相等待。
    func testAHandlerThatWaitsForTheMainQueueDoesNotBlockAChangeOfTheProxy() {
        let main = DispatchQueue(label: "cyl.test.main-standin")
        let entered = DispatchSemaphore(value: 0)
        let changed = DispatchSemaphore(value: 0)
        let started = expectation(description: "task made")
        CYLJSBridgeAjaxSessionRouter.shared.proxyDidChange()
        CYLJSBridgeConfig.sessionConfigurationHandler = { _ in
            entered.signal()
            main.sync {}
        }
        main.async {
            entered.wait()
            CYLJSBridgeAjaxSessionRouter.shared.proxyDidChange()
            changed.signal()
        }
        DispatchQueue.global().async {
            let task = CYLJSBridgeAjaxSessionRouter.shared.dataTask(with: URLRequest(url: URL(string: "http://127.0.0.1:\(self.server.port)/echo")!), for: Probe())
            task.cancel()
            started.fulfill()
        }
        XCTAssertEqual(changed.wait(timeout: .now() + 20), .success, "proxyDidChange() returned while the handler waited for the main queue")
        wait(for: [started], timeout: 60)
    }
}
