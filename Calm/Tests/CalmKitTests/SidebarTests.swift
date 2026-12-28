import AppKit
import WebKit
import XCTest
@testable import CalmKit

@MainActor
final class SidebarTests: XCTestCase {
    private var browser: Browser!
    private var window: BrowserWindowController!

    override func setUp() async throws {
        browser = Support.browser()
        window = browser.openWindow()
    }

    override func tearDown() async throws {
        browser.windows.forEach { $0.close() }
    }

    private var tab: BrowserTab { window.tabs.selected }
    private var bar: AddressBar { window.addressBar }

    private func type(_ text: String) {
        window.focusAddress(nil)
        bar.text = text
        bar.controlTextDidChange(Notification(name: NSControl.textDidChangeNotification, object: bar.field))
    }

    private func press(_ command: Selector) throws {
        let editor = try XCTUnwrap(bar.field.currentEditor() as? NSTextView)
        XCTAssertTrue(bar.control(bar.field, textView: editor, doCommandBy: command))
    }

    private func arrowDown() throws { try press(#selector(NSResponder.moveDown(_:))) }
    private func pressReturn() throws { try press(#selector(NSResponder.insertNewline(_:))) }

    func testArrowThenReturnOpensTheSuggestion() throws {
        let other = window.tabs.open(nil, inBackground: true)
        other.title = "Tea shop"
        other.url = URL(string: "http://127.0.0.1:9/shop")
        browser.bookmarks.add(title: "Rice", url: URL(string: "http://127.0.0.1:9/rice")!)

        type("tea")
        try arrowDown()
        try pressReturn()
        XCTAssertTrue(window.tabs.selected === other)

        type("rice")
        try arrowDown()
        try pressReturn()
        XCTAssertTrue(window.tabs.selected === other)
        XCTAssertEqual(tab.url, URL(string: "http://127.0.0.1:9/rice"))
    }

    func testReturnWithoutArrowUsesWhatWasTyped() throws {
        browser.bookmarks.add(title: "Tea", url: URL(string: "http://127.0.0.1:9/tea")!)
        type("tea")
        XCTAssertEqual(window.suggestions.items.map(\.title), ["Tea"])
        try pressReturn()
        XCTAssertEqual(tab.url, URL(string: "https://duckduckgo.com/?q=tea"))
        XCTAssertEqual(window.suggestions.items, [])
    }

    func testAddBookmarkUsesThePagesTitle() async throws {
        let server = try await TestServer.start(["/": "<title>Green tea</title>"])
        tab.open(server.url("/"))
        try await Support.wait { self.tab.title == "Green tea" && !self.tab.isLoading }
        window.addBookmark(nil)
        window.addBookmark(nil)
        XCTAssertEqual(browser.bookmarks.all.map(\.title), ["Green tea"])
        XCTAssertEqual(browser.bookmarks.all.map(\.url), [server.url("/")])
    }

    func testABlankTabCantBeBookmarked() {
        window.addBookmark(nil)
        XCTAssertEqual(browser.bookmarks.items, [])
    }

    func testBookmarkMenu() {
        let bookmark = BookmarkItem.bookmark(Bookmark(id: UUID(), title: "Tea", url: URL(string: "https://tea.example")!))
        let folder = BookmarkItem.folder(BookmarkFolder(id: UUID(), name: "Food", bookmarks: []))
        XCTAssertEqual(BookmarkAction.menu(for: bookmark).map(\.rawValue), ["Open in New Tab", "Rename", "Delete"])
        XCTAssertEqual(BookmarkAction.menu(for: folder).map(\.rawValue), ["Rename", "Delete"])
        XCTAssertEqual(BookmarkAction.menu(for: nil).map(\.rawValue), ["New Folder"])
    }

    func testDroppingReordersAndMovesInAndOutOfFolders() {
        let bookmarks = browser.bookmarks
        bookmarks.add(title: "A", url: URL(string: "https://a.example")!)
        bookmarks.add(title: "B", url: URL(string: "https://b.example")!)
        bookmarks.addFolder(named: "F")
        let ids = bookmarks.items.map(\.id)
        func names() -> [String] {
            bookmarks.items.map {
                switch $0 {
                case .bookmark(let bookmark): bookmark.title
                case .folder(let folder): "\(folder.name)(\(folder.bookmarks.map(\.title).joined()))"
                }
            }
        }
        bookmarks.drop(ids[1], on: ids[0])
        XCTAssertEqual(names(), ["B", "A", "F()"])
        bookmarks.drop(ids[0], on: ids[2])
        XCTAssertEqual(names(), ["B", "F(A)"])
        bookmarks.drop(ids[1], on: ids[0])
        XCTAssertEqual(names(), ["F(BA)"])
        bookmarks.drop(ids[0], on: nil)
        XCTAssertEqual(names(), ["F(B)", "A"])
        bookmarks.drop(ids[0], on: ids[0])
        XCTAssertEqual(names(), ["F(B)", "A"])
    }
}
