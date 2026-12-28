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
        XCTAssertEqual(findBar.shownMessage, "")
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
