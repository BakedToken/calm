import AppKit
import WebKit
import XCTest
@testable import CalmKit

@MainActor
final class FindBarTests: XCTestCase {
    private var browser: Browser!
    private var window: BrowserWindowController!
    private var findBar: FindBar { window.pageArea.findBar }

    override func setUp() async throws {
        browser = Support.browser()
        window = browser.openWindow()
        let server = try await TestServer.start(["/": "<title>Tea</title><p>green tea and black tea</p>"])
        window.tabs.selected.open(server.url("/"))
        try await Support.wait { self.window.tabs.selected.title == "Tea" && !self.window.tabs.selected.isLoading }
        window.refresh()
    }

    override func tearDown() async throws {
        browser.windows.forEach { $0.close() }
    }

    func testFindSaysWhenThereAreNoMatches() async throws {
        window.showFind(nil)
        XCTAssertFalse(findBar.isHidden)
        findBar.text = "coffee"
        await findBar.find()
        XCTAssertEqual(findBar.shownMessage, "No matches")
        findBar.text = "black"
        await findBar.find()
        XCTAssertEqual(findBar.shownMessage, "1 of 1")
    }

    private func highlighted() async throws -> Int {
        let page = try XCTUnwrap(window.tabs.selected.webView)
        let count = try await page.callAsyncJavaScript(
            "return CSS.highlights.get('calm-find')?.size ?? 0", contentWorld: .world(name: "CalmFind"))
        return try XCTUnwrap(count as? Int)
    }

    func testFindCountsHighlightsAndSteps() async throws {
        window.showFind(nil)
        findBar.text = "tea"
        for (backwards, message) in [(false, "1 of 2"), (false, "2 of 2"), (false, "1 of 2"), (true, "2 of 2")] {
            await findBar.find(backwards: backwards)
            XCTAssertEqual(findBar.shownMessage, message)
        }
        let marked = try await highlighted()
        XCTAssertEqual(marked, 2)
        findBar.close()
        try await Task.sleep(for: .milliseconds(300))
        let left = try await highlighted()
        XCTAssertEqual(left, 0)
    }

    func testFindReadsAcrossStyledWords() async throws {
        let server = try await TestServer.start(["/": "<title>Cup</title><p>green\n  <b>tea</b></p>"])
        window.tabs.selected.open(server.url("/"))
        try await Support.wait { self.window.tabs.selected.title == "Cup" && !self.window.tabs.selected.isLoading }
        window.showFind(nil)
        findBar.text = "Green Tea"
        await findBar.find()
        XCTAssertEqual(findBar.shownMessage, "1 of 1")
    }

    func testEscapeClosesFind() throws {
        window.showFind(nil)
        let editor = try XCTUnwrap(findBar.field.currentEditor() as? NSTextView)
        XCTAssertTrue(findBar.control(findBar.field, textView: editor, doCommandBy: #selector(NSResponder.cancelOperation(_:))))
        XCTAssertTrue(findBar.isHidden)
        XCTAssertTrue(window.window?.firstResponder === window.tabs.selected.webView)
    }

    func testZoomStaysWithinLimits() throws {
        let page = try XCTUnwrap(window.tabs.selected.webView)
        window.zoomIn(nil)
        XCTAssertEqual(page.pageZoom, 1.15, accuracy: 0.001)
        for _ in 0..<20 { window.zoomIn(nil) }
        XCTAssertEqual(page.pageZoom, 3, accuracy: 0.001)
        for _ in 0..<20 { window.zoomOut(nil) }
        XCTAssertEqual(page.pageZoom, 0.5, accuracy: 0.001)
        window.actualSize(nil)
        XCTAssertEqual(page.pageZoom, 1, accuracy: 0.001)
    }
}
