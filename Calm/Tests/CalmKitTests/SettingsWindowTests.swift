import AppKit
import XCTest
@testable import CalmKit

@MainActor
final class SettingsWindowTests: XCTestCase {
    private var browser: Browser!

    override func setUp() async throws {
        browser = Support.browser()
    }

    override func tearDown() async throws {
        browser.settingsWindow?.close()
        browser.windows.forEach { $0.close() }
    }

    func testChoosingAnEngineChangesTheNextSearch() {
        let list = TabList(browser: browser)
        browser.settings.searchEngine = .startpage
        list.go(to: "tea")
        XCTAssertEqual(list.selected.url, URL(string: "https://www.startpage.com/do/search?q=tea"))
    }

    func testSettingsWindowOpensOnce() {
        browser.showSettings()
        let first = browser.settingsWindow
        browser.showSettings()
        XCTAssertTrue(browser.settingsWindow === first)
        XCTAssertEqual(first?.window?.isVisible, true)
        XCTAssertEqual(first?.window?.isRestorable, false)
    }

    func testCloseTabClosesTheSettingsWindow() {
        browser.showSettings()
        browser.settingsWindow?.closeTab(nil)
        XCTAssertEqual(browser.settingsWindow?.window?.isVisible, false)
    }
}
