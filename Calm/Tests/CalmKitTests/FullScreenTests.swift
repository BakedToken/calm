import AppKit
import WebKit
import XCTest
@testable import CalmKit

@MainActor
final class FullScreenTests: XCTestCase {
    private var browser: Browser!
    private var window: BrowserWindowController!
    private var toggles = 0
    private var tab: BrowserTab { window.tabs.selected }

    override func setUp() async throws {
        browser = Support.browser()
        window = browser.openWindow()
        window.toggleScreen = { [unowned self] in toggles += 1 }
        let server = try await TestServer.start([
            "/": "<title>Film</title><div id=film>film</div><iframe id=frame allowfullscreen src=/inner></iframe>",
            "/inner": "<div id=inner>inner</div>",
        ])
        tab.open(server.url("/"))
        try await Support.wait { self.tab.title == "Film" && !self.tab.isLoading }
        window.refresh()
    }

    override func tearDown() async throws {
        browser.windows.forEach { $0.close() }
    }

    private func run(_ script: String) async throws -> String {
        let page = try XCTUnwrap(tab.webView)
        let value = try await page.callAsyncJavaScript(script, contentWorld: .page)
        return value as? String ?? ""
    }

    private var shown: String { "return document.fullscreenElement?.id ?? ''" }

    func testVideoFillsTheWindowAndGoesBack() async throws {
        tab.webView?.lastTouched = Date()
        _ = try await run("document.getElementById('film').requestFullscreen(); return ''")
        try await Support.wait { self.window.videoFills }
        XCTAssertTrue(window.sidebarIsHidden)
        XCTAssertEqual(window.window?.toolbar?.isVisible, false)
        XCTAssertEqual(toggles, 1)
        let full = try await run(shown)
        XCTAssertEqual(full, "film")

        _ = try await run("document.exitFullscreen(); return ''")
        try await Support.wait { !self.window.videoFills }
        XCTAssertFalse(window.sidebarIsHidden)
        XCTAssertFalse(browser.settings.hidesSidebar)
        XCTAssertEqual(window.window?.toolbar?.isVisible, true)
        XCTAssertEqual(toggles, 2)
    }

    func testAPageCantFillTheScreenByItself() async throws {
        tab.webView?.lastTouched = .distantPast
        _ = try await run("document.getElementById('film').requestFullscreen(); return ''")
        try await Task.sleep(for: .seconds(1))
        XCTAssertFalse(window.videoFills)
        let full = try await run(shown)
        XCTAssertEqual(full, "")
    }

    func testAFrameCanFillTheWindow() async throws {
        tab.webView?.lastTouched = Date()
        _ = try await run(
            "document.getElementById('frame').contentDocument.getElementById('inner').requestFullscreen(); return ''")
        try await Support.wait { self.window.videoFills }
        let full = try await run(shown)
        XCTAssertEqual(full, "frame")
    }

    func testChangingTabPutsTheWindowBack() async throws {
        tab.webView?.lastTouched = Date()
        _ = try await run("document.getElementById('film').requestFullscreen(); return ''")
        try await Support.wait { self.window.videoFills }
        window.newTab(nil)
        XCTAssertFalse(window.videoFills)
        XCTAssertEqual(window.window?.toolbar?.isVisible, true)
    }
}
