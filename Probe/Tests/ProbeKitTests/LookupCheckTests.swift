import XCTest
@testable import ProbeKit

final class LookupCheckTests: XCTestCase {
    func testLookupResults() {
        XCTAssertEqual(LookupResult(domainProtocol: .https, failed: false).text, "Encrypted")
        XCTAssertEqual(LookupResult(domainProtocol: .tls, failed: false).text, "Encrypted")
        XCTAssertEqual(LookupResult(domainProtocol: .udp, failed: false).text, "Not encrypted")
        XCTAssertEqual(LookupResult(domainProtocol: .tcp, failed: false).text, "Not encrypted")
        XCTAssertEqual(LookupResult(domainProtocol: .unknown, failed: false).text, "Couldn't check")
        XCTAssertEqual(LookupResult(domainProtocol: nil, failed: false).text, "Couldn't check")
        XCTAssertEqual(LookupResult(domainProtocol: .https, failed: true).text, "Couldn't check")
    }
}
