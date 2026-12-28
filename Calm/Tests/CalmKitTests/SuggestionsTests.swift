import AppKit
import XCTest
@testable import CalmKit

final class SuggestionsTests: XCTestCase {
    private func bookmark(_ title: String, _ address: String) -> Bookmark {
        Bookmark(id: UUID(), title: title, url: URL(string: address)!)
    }

    private func titles(_ typed: String, tabs: [(id: UUID, title: String, url: URL)] = [], bookmarks: [Bookmark]) -> [String] {
        Suggestions.matches(typed, tabs: tabs, bookmarks: bookmarks).map(\.title)
    }

    func testMatchesWordStartsAndSites() {
        let bookmarks = [
            bookmark("Green Tea", "https://drinks.example"),
            bookmark("Home", "https://www.tea.example"),
            bookmark("Steam", "https://steam.example"),
        ]
        XCTAssertEqual(titles("tea", bookmarks: bookmarks), ["Green Tea", "Home"])
        XCTAssertEqual(titles("green t", bookmarks: bookmarks), ["Green Tea"])
        XCTAssertEqual(titles("tea.ex", bookmarks: bookmarks), ["Home"])
    }

    func testIgnoresCaseAndAccents() {
        XCTAssertEqual(titles("cafe", bookmarks: [bookmark("Café", "https://c.example")]), ["Café"])
        XCTAssertEqual(titles("CAFÉ", bookmarks: [bookmark("cafe", "https://c.example")]), ["cafe"])
    }

    func testTabsComeFirstWithoutRepeats() {
        let id = UUID()
        let found = Suggestions.matches(
            "tea", tabs: [(id, "Tea shop", URL(string: "https://tea.example/")!)],
            bookmarks: [bookmark("Tea tips", "https://tips.example"), bookmark("Tea shop", "https://tea.example")])
        XCTAssertEqual(found.map(\.title), ["Tea shop", "Tea tips"])
        XCTAssertEqual(found.first?.kind, .tab(id))
    }

    func testAtMostSix() {
        let many = (1...9).map { bookmark("Tea \($0)", "https://\($0).example") }
        XCTAssertEqual(titles("tea", bookmarks: many).count, 6)
    }

    func testNothingTypedShowsNothing() {
        XCTAssertEqual(titles("", bookmarks: [bookmark("Tea", "https://tea.example")]), [])
        XCTAssertEqual(titles("  ", bookmarks: [bookmark("Tea", "https://tea.example")]), [])
    }
}
