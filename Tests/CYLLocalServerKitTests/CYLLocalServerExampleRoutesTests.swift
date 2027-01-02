import XCTest
@testable import CYLLocalServerKit

final class CYLLocalServerExampleRoutesTests: XCTestCase {
    private func status(_ url: String, host: String? = nil) throws -> Int {
        var request = URLRequest(url: try XCTUnwrap(URL(string: url)))
        if let host { request.setValue(host, forHTTPHeaderField: "Host") }
        var code = 0
        let done = expectation(description: url)
        URLSession(configuration: .ephemeral).dataTask(with: request) { _, response, _ in
            code = (response as? HTTPURLResponse)?.statusCode ?? 0
            done.fulfill()
        }.resume()
        wait(for: [done], timeout: 10)
        return code
    }

    func testTheExampleRoutesAnswerWithTheTokenAndTheAllowedHostsOnly() throws {
        let server = CYLLocalServer()
        server.addExampleRoutes()
        server.allowedHosts = ["127.0.0.1", "localhost", "[::1]"]
        let port = try server.start(token: "t")
        defer { server.stop() }
        let base = "http://127.0.0.1:\(port)"
        XCTAssertEqual(try status(base + "/status/418?token=t"), 418)
        XCTAssertEqual(try status(base + "/echo"), 403, "no token")
        XCTAssertEqual(try status("http://localhost:\(port)/echo?token=t"), 200)
        server.allowedHosts = ["localhost"]
        XCTAssertEqual(try status(base + "/echo?token=t"), 403, "the Host is not allowed")
    }
}
