import WebKit
import XCTest
@testable import CalmKit

@MainActor
final class TabListTests: XCTestCase {
    private final class Clock {
        var now = Date(timeIntervalSince1970: 1_800_000_000)
    }

    private let clock = Clock()
    private var browser: Browser!
    private var list: TabList!
    private var emptied = 0

    override func setUp() async throws {
        browser = Support.browser(now: { [clock] in clock.now })
        list = TabList(browser: browser)
        list.onEmpty = { [unowned self] in emptied += 1 }
    }

    private func url(_ name: String) -> URL { URL(string: "https://\(name).example/")! }

    func testNewTabIsBlankAndSelected() {
        let tab = list.open(nil)
        XCTAssertNil(tab.webView)
        XCTAssertTrue(list.selected === tab)
        XCTAssertEqual(tab.title, "New tab")
    }

    func testBackgroundTabOpensNextToTheCurrentOne() {
        let a = list.selected
        let b = list.open(url("b"))
        list.select(a)
        let new = list.open(url("new"), inBackground: true)
        XCTAssertEqual(list.tabs.map(\.id), [a.id, new.id, b.id])
        XCTAssertTrue(list.selected === a)
    }

    func testClosingSelectsTheNeighbour() {
        let a = list.selected
        let b = list.open(nil), c = list.open(nil)
        list.select(b)
        list.close(b)
        XCTAssertTrue(list.selected === c)
        list.close(c)
        XCTAssertTrue(list.selected === a)
    }

    func testClosingTheOnlyTabEmptiesTheWindow() {
        list.close(list.selected)
        XCTAssertEqual(list.tabs.count, 0)
        XCTAssertEqual(emptied, 1)
    }

    func testReopenBringsBackThePage() async throws {
        let server = try await TestServer.start(["/one": "<title>One</title>", "/two": "<title>Two</title>"])
        let tab = list.open(server.url("/one"))
        try await Support.wait { tab.title == "One" && !tab.isLoading }
        tab.open(server.url("/two"))
        try await Support.wait { tab.title == "Two" && !tab.isLoading }
        list.close(tab)
        XCTAssertNil(tab.webView)

        browser.reopenTab(in: list)
        let again = list.selected
        try await Support.wait { again.title == "Two" && again.canGoBack }
        XCTAssertEqual(again.url, server.url("/two"))
    }

    func testReopenWithNothingClosedDoesNothing() {
        browser.reopenTab(in: list)
        XCTAssertEqual(list.tabs.count, 1)
    }

    func testBlankTabsArentReopened() {
        list.close(list.open(nil))
        XCTAssertEqual(browser.closedTabs.count, 0)
    }

    func testOnlyFiftyClosedTabsAreKept() {
        for number in 0..<52 { list.close(list.open(url("n\(number)"))) }
        XCTAssertEqual(browser.closedTabs.count, 50)
        XCTAssertEqual(browser.closedTabs.first?.url, url("n2"))
    }

    func testSelectingWrapsAround() {
        let a = list.selected
        let b = list.open(nil)
        list.selectNext()
        XCTAssertTrue(list.selected === a)
        list.selectPrevious()
        XCTAssertTrue(list.selected === b)
    }

    func testLeavingATabRecordsWhenItWasSeen() {
        let a = list.selected
        let b = list.open(nil)
        list.select(a)
        clock.now += 3600
        list.select(b)
        XCTAssertEqual(a.lastSeen, clock.now)
    }

    func testTypedTextOpensOrSearches() {
        list.go(to: "example.com/tea")
        XCTAssertEqual(list.selected.url, URL(string: "https://example.com/tea"))
        list.go(to: "tea")
        XCTAssertEqual(list.selected.url, URL(string: "https://duckduckgo.com/?q=tea"))
        XCTAssertEqual(list.tabs.count, 1)
    }

    func testConnection() async throws {
        let server = try await TestServer.start(["/": "<p>hi</p>"])
        let plain = list.selected
        XCTAssertEqual(plain.connection, .none)
        plain.open(server.url("/"))
        try await Support.wait { plain.connection == .notEncrypted }

        let secure = list.open(nil)
        secure.makePage().loadSimulatedRequest(URLRequest(url: url("secure")), responseHTML: "<p>hi</p>")
        try await Support.wait { secure.connection == .encrypted }
    }
}
