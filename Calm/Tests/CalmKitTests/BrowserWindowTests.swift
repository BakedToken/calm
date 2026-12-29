import AppKit
import WebKit
import XCTest
@testable import CalmKit

@MainActor
final class BrowserWindowTests: XCTestCase {
    private var folder: URL!
    private var browser: Browser!
    private var window: BrowserWindowController!
    private var others: [Browser] = []

    override func setUp() async throws {
        folder = Support.newFolder()
        browser = Support.browser(folder: folder)
        window = browser.openWindow()
    }

    override func tearDown() async throws {
        for browser in [browser!] + others {
            browser.windows.forEach { $0.close() }
        }
    }

    private var tab: BrowserTab { window.tabs.selected }
    private var bar: AddressBar { window.addressBar }

    private func shownItems(_ window: BrowserWindowController) -> [NSToolbarItem.Identifier] {
        let spacing: [NSToolbarItem.Identifier] = [.flexibleSpace, .sidebarTrackingSeparator]
        return (window.window?.toolbar?.items ?? []).map(\.itemIdentifier).filter { !spacing.contains($0) }
    }

    private func press(_ command: Selector) throws {
        let editor = try XCTUnwrap(bar.field.currentEditor() as? NSTextView)
        XCTAssertTrue(bar.control(bar.field, textView: editor, doCommandBy: command))
    }

    /// Puts a page on screen as if it came from that address, without the internet.
    private func show(_ address: String, title: String) async throws {
        let url = URL(string: address)!
        tab.makePage().loadSimulatedRequest(URLRequest(url: url), responseHTML: "<title>\(title)</title>")
        try await Support.wait { self.tab.title == title && !self.tab.isLoading }
        window.refresh()
    }

    func testToolbarOrder() {
        XCTAssertEqual(shownItems(window), [.toggleSidebar, .back, .forward, .address])
    }

    func testHiddenSidebarIsRemembered() async throws {
        XCTAssertFalse(window.sidebarIsHidden)
        window.toggleSidebar(nil)
        // The sidebar folds away over a moment.
        try await Support.wait { self.window.sidebarIsHidden }
        let again = Support.browser(folder: folder)
        others.append(again)
        XCTAssertTrue(again.openWindow().sidebarIsHidden)
    }

    func testNewTabPutsTheCursorInTheAddressField() {
        window.newTab(nil)
        XCTAssertEqual(window.tabs.tabs.count, 2)
        XCTAssertNotNil(bar.field.currentEditor())
        XCTAssertEqual(bar.text, "")
    }

    func testAddressShowsTheSiteUntilClicked() async throws {
        try await show("https://www.wikipedia.org/wiki/Tea", title: "Tea")
        window.window?.makeFirstResponder(nil)
        XCTAssertEqual(bar.text, "wikipedia.org")
        window.focusAddress(nil)
        XCTAssertEqual(bar.text, "https://www.wikipedia.org/wiki/Tea")
        XCTAssertEqual(bar.field.currentEditor()?.selectedRange, NSRange(location: 0, length: bar.text.utf16.count))
    }

    func testEscapeBringsTheAddressBack() async throws {
        try await show("https://www.wikipedia.org/wiki/Tea", title: "Tea")
        window.focusAddress(nil)
        bar.text = "something else"
        try press(#selector(NSResponder.cancelOperation(_:)))
        XCTAssertNil(bar.field.currentEditor())
        XCTAssertEqual(bar.text, "wikipedia.org")
    }

    func testReturnOpensThePageAndLeavesTheField() async throws {
        let server = try await TestServer.start(["/": "<title>Home</title>"])
        window.focusAddress(nil)
        bar.text = server.url("/").absoluteString
        try press(#selector(NSResponder.insertNewline(_:)))
        XCTAssertNil(bar.field.currentEditor())
        XCTAssertTrue(window.window?.firstResponder === tab.webView)
        try await Support.wait { self.tab.title == "Home" }
    }

    func testClosingTheLastTabClosesTheWindow() {
        window.closeTab(nil)
        XCTAssertEqual(browser.windows.count, 0)
        XCTAssertEqual(window.window?.isVisible, false)
    }

    func testWindowsShareBookmarksButNotTabs() {
        let second = browser.openWindow()
        second.newTab(nil)
        XCTAssertTrue(window.browser.bookmarks === second.browser.bookmarks)
        XCTAssertEqual(window.tabs.tabs.count, 1)
        XCTAssertEqual(second.tabs.tabs.count, 2)
    }

    func testWindowsArentRestored() {
        XCTAssertEqual(window.window?.isRestorable, false)
    }

    func testLinkFromAnotherAppOpensInANewTab() {
        let app = CalmApp(browser: browser)
        let url = URL(string: "https://example.com/from-mail")!
        app.application(NSApplication.shared, open: [url])
        XCTAssertEqual(browser.windows.count, 1)
        XCTAssertEqual(window.tabs.tabs.count, 2)
        XCTAssertEqual(tab.url, url)

        window.close()
        app.application(NSApplication.shared, open: [url])
        XCTAssertEqual(browser.windows.count, 1)
        XCTAssertEqual(browser.windows.first?.tabs.tabs.count, 1)
        XCTAssertEqual(browser.windows.first?.tabs.selected.url, url)
    }

    func testPointerAtTheEdgeShowsTheHiddenSidebar() async throws {
        let browser = Support.browser()
        let window = browser.openWindow()
        defer { window.close() }
        window.toggleSidebar(nil)
        try await Support.wait { window.sidebarIsHidden }

        window.pointerMoved(to: 2)
        XCTAssertTrue(window.sidebarIsHidden, "Off until asked for")

        browser.settings.revealsSidebarOnHover = true
        window.pointerMoved(to: 2)
        XCTAssertFalse(window.sidebarIsHidden)
        XCTAssertTrue(browser.settings.hidesSidebar, "Only showing, not kept")
        window.pointerMoved(to: 600)
        XCTAssertTrue(window.sidebarIsHidden)

        window.pointerMoved(to: 2)
        window.toggleSidebar(nil)
        window.pointerMoved(to: 600)
        XCTAssertFalse(window.sidebarIsHidden, "The key keeps it open")
        XCTAssertFalse(browser.settings.hidesSidebar)
    }
}
