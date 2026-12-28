import XCTest
@testable import CalmKit

final class AddressInputTests: XCTestCase {
    func testAddresses() {
        for (typed, url) in [
            ("wikipedia.org", "https://wikipedia.org"),
            ("  wikipedia.org/wiki/Tea ", "https://wikipedia.org/wiki/Tea"),
            ("http://example.com", "http://example.com"),
            ("localhost:3000", "https://localhost:3000"),
            ("192.168.1.1", "https://192.168.1.1"),
            ("münchen.de", "https://xn--mnchen-3ya.de"),
            ("https://www.youtube.com/@channel", "https://www.youtube.com/@channel"),
            ("example.com/search?q=a@b", "https://example.com/search?q=a@b"),
        ] {
            XCTAssertEqual(AddressInput(typed), .address(URL(string: url)!), typed)
        }
    }

    func testSearches() {
        for typed in [
            "tea", "how to cook rice", "what is node.js", "3.14", "user@example.com", "javascript:alert(1)",
            "data:text/html,hi", "file:///etc/passwd", "http://", "https://user@example.com", "example.com:port",
        ] {
            XCTAssertEqual(AddressInput(typed), .search(typed), typed)
        }
        XCTAssertEqual(AddressInput("  \n"), .nothing)
    }

    func testSearchKeepsEveryCharacter() {
        XCTAssertEqual(
            SearchEngine.duckDuckGo.url(for: "a&b c+d").absoluteString, "https://duckduckgo.com/?q=a%26b%20c%2Bd")
        XCTAssertEqual(
            SearchEngine.google.url(for: "café #1").absoluteString, "https://www.google.com/search?q=caf%C3%A9%20%231")
    }

    func testShownAddress() {
        XCTAssertEqual(URL(string: "https://www.wikipedia.org/wiki/Tea")!.shownAddress, "wikipedia.org")
        XCTAssertEqual(URL(string: "https://en.wikipedia.org")!.shownAddress, "en.wikipedia.org")
        XCTAssertEqual(URL(string: "http://localhost:3000/a")!.shownAddress, "localhost:3000")
    }
}
