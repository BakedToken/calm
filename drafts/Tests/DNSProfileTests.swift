import XCTest
@testable import ProbeKit

final class DNSProfileTests: XCTestCase {
    func testProfile() throws {
        let root = try XCTUnwrap(
            PropertyListSerialization.propertyList(from: DNSProfile.quad9(), format: nil) as? [String: Any])
        XCTAssertEqual(root["PayloadType"] as? String, "Configuration")
        XCTAssertEqual(root["PayloadScope"] as? String, "System")

        let item = try XCTUnwrap((root["PayloadContent"] as? [[String: Any]])?.first)
        XCTAssertEqual(item["PayloadType"] as? String, "com.apple.dnsSettings.managed")

        let dns = try XCTUnwrap(item["DNSSettings"] as? [String: Any])
        XCTAssertEqual(dns["DNSProtocol"] as? String, "HTTPS")
        XCTAssertEqual(dns["ServerURL"] as? String, "https://dns.quad9.net/dns-query")
        XCTAssertEqual(
            dns["ServerAddresses"] as? [String],
            ["9.9.9.9", "149.112.112.112", "2620:fe::fe", "2620:fe::9"])
    }

    /// macOS refuses a settings file without these.
    func testProfileHasWhatMacOSRequires() throws {
        let root = try XCTUnwrap(
            PropertyListSerialization.propertyList(from: DNSProfile.quad9(), format: nil) as? [String: Any])
        let item = try XCTUnwrap((root["PayloadContent"] as? [[String: Any]])?.first)

        for payload in [root, item] {
            XCTAssertEqual(payload["PayloadVersion"] as? Int, 1)
            XCTAssertFalse(try XCTUnwrap(payload["PayloadIdentifier"] as? String).isEmpty)
            XCTAssertNotNil(UUID(uuidString: try XCTUnwrap(payload["PayloadUUID"] as? String)))
        }
        XCTAssertNotEqual(root["PayloadUUID"] as? String, item["PayloadUUID"] as? String)
    }
}
