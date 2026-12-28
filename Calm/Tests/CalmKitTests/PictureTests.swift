import AppKit
import WebKit
import XCTest
@testable import CalmKit

/// Takes pictures of the windows, so they can be looked at. Only when GitHub asks for them.
@MainActor
final class PictureTests: XCTestCase {
    private var folder = ""

    func testTakePictures() async throws {
        guard let folder = ProcessInfo.processInfo.environment["CALM_PICTURES"] else {
            throw XCTSkip("Pictures are only taken when CALM_PICTURES names a folder.")
        }
        self.folder = folder
        NSApplication.shared.setActivationPolicy(.regular)
        NSApplication.shared.activate()

        let server = try await TestServer.start([
            "/": "<title>Green tea - an example page</title><body style='font: 24px -apple-system'><h1>Green tea</h1><p>An example page.</p>",
        ])
        let browser = Support.browser()
        browser.bookmarks.add(title: "Mail", url: server.url("/mail"))
        browser.bookmarks.add(title: "Calendar", url: server.url("/calendar"))
        let window = browser.openWindow(server.url("/"))
        defer { browser.windows.forEach { $0.close() } }
        try await Support.wait { window.tabs.selected.title.hasPrefix("Green") }

        try await take("light", window)
        window.tabs.selected.open(URL(string: "https://nothing.invalid")!)
        try await Support.wait(30) { window.tabs.selected.problem != nil }
        try await take("problem", window)
        window.tabs.selected.goBack()
        browser.bookmarks.addFolder(named: "Food")
        window.focusAddress(nil)
        window.addressBar.text = "cal"
        window.addressBar.onTyping("cal")
        try await Task.sleep(for: .seconds(1))
        try await take("suggestions", window, onScreen: true)
        window.suggestions.hide()
        window.addressBar.abandonEditing(in: window.window)
        NSApplication.shared.appearance = NSAppearance(named: .darkAqua)
        defer { NSApplication.shared.appearance = nil }
        try await take("dark", window)
        window.toggleSidebar(nil)
        try await take("sidebar-hidden", window)
        window.toggleSidebar(nil)
        NSApplication.shared.appearance = nil
        for number in 1...30 {
            window.tabs.open(nil, inBackground: true).title = "Tab \(number): a page with a very long title that has to be cut short"
        }
        try await take("thirty-tabs", window)
        for (name, section) in [("settings", SettingsSection.general), ("settings-about", .about)] {
            let settings = SettingsWindow(browser: browser, section: section)
            settings.showWindow(nil)
            settings.window?.makeKeyAndOrderFront(nil)
            try await Task.sleep(for: .seconds(2))
            try shoot(name, ["-o", "-l", "\(settings.window?.windowNumber ?? 0)"])
            settings.close()
        }
    }

    /// The list under the address field is its own window, so it takes a picture of the screen.
    func take(_ name: String, _ window: BrowserWindowController, onScreen: Bool = false) async throws {
        window.window?.makeKeyAndOrderFront(nil)
        try await Task.sleep(for: .seconds(2))
        try shoot(name, onScreen ? [] : ["-o", "-l", "\(window.window?.windowNumber ?? 0)"])
    }

    private func shoot(_ name: String, _ which: [String]) throws {
        let camera = Process()
        camera.executableURL = URL(filePath: "/usr/sbin/screencapture")
        camera.arguments = ["-x"] + which + ["\(folder)/\(name).png"]
        try camera.run()
        camera.waitUntilExit()
    }
}
