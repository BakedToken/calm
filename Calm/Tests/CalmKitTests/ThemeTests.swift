import AppKit
import XCTest
@testable import CalmKit

@MainActor
final class ThemeTests: XCTestCase {
    func testAThemeColoursTheWindowAndSystemLeavesItAlone() {
        let browser = Support.browser()
        let window = browser.openWindow()
        defer { window.close() }
        XCTAssertEqual(browser.settings.theme, .system)
        XCTAssertEqual(window.window?.titlebarAppearsTransparent, false)

        browser.settings.theme = .ocean
        window.refresh()
        XCTAssertEqual(window.window?.titlebarAppearsTransparent, true)
        XCTAssertEqual(window.window?.backgroundColor, Theme.ocean.background)

        browser.settings.theme = .midnight
        window.refresh()
        XCTAssertEqual(window.window?.appearance?.name, .darkAqua)

        browser.settings.theme = .system
        window.refresh()
        XCTAssertEqual(window.window?.titlebarAppearsTransparent, false)
        XCTAssertNil(window.window?.appearance)
    }

    func testOlderSettingsUseTheSystemTheme() throws {
        let settings = try JSONDecoder().decode(Settings.self, from: Data("{}".utf8))
        XCTAssertEqual(settings.theme, .system)
    }
}
