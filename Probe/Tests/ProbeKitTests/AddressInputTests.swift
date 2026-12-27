import XCTest
@testable import ProbeKit

final class AddressInputTests: XCTestCase {
    func testAddsHTTPS() {
        XCTAssertEqual(AddressInput.url(from: "webauthn.io")?.absoluteString, "https://webauthn.io")
    }

    func testTrimsSpaces() {
        XCTAssertEqual(AddressInput.url(from: "  webauthn.io \n")?.absoluteString, "https://webauthn.io")
    }

    func testKeepsScheme() {
        XCTAssertEqual(AddressInput.url(from: "http://example.com")?.absoluteString, "http://example.com")
    }

    func testRejectsWords() {
        XCTAssertNil(AddressInput.url(from: "two words"))
        XCTAssertNil(AddressInput.url(from: ""))
    }
}
