import AppKit
import WebKit

/// The app itself: opens windows and answers the Mac.
@MainActor
public final class CalmApp: NSObject, NSApplicationDelegate {
    private let browser: Browser
    private let isSmokeTest: Bool

    init(browser: Browser, isSmokeTest: Bool = false) {
        self.browser = browser
        self.isSmokeTest = isSmokeTest
    }

    public static func run() {
        let app = NSApplication.shared
        let delegate = CalmApp(
            browser: Browser(folder: Browser.standardFolder),
            isSmokeTest: CommandLine.arguments.contains("--smoke-test"))
        app.delegate = delegate
        app.setActivationPolicy(.regular)
        app.mainMenu = MainMenu.make()
        withExtendedLifetime(delegate) { app.run() }
    }

    public func applicationDidFinishLaunching(_ notification: Notification) {
        // A link that started the app has already opened a window.
        if browser.windows.isEmpty { browser.openWindow() }
        NSApp.activate()
        if isSmokeTest, let window = browser.windows.first {
            window.tabs.selected.open(URL(string: "https://example.com")!)
            Task { await SmokeTest.run(window.tabs.selected) }
        }
    }

    public func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        if browser.windows.isEmpty { browser.openWindow() }
        return true
    }

    /// Links clicked in other apps, when Calm is the default browser.
    public func application(_ application: NSApplication, open urls: [URL]) {
        for url in urls where ["http", "https", "file"].contains(url.scheme) {
            if let window = browser.frontWindow {
                window.tabs.open(url)
                window.refresh()
                window.window?.makeKeyAndOrderFront(nil)
            } else {
                browser.openWindow(url)
            }
        }
    }

    @objc func newWindow(_ sender: Any?) {
        browser.openWindow()
    }

    // These two are reached only when no window is open to answer them.
    @objc func newTab(_ sender: Any?) {
        browser.openWindow()
    }

    @objc func reopenClosedTab(_ sender: Any?) {
        guard !browser.closedTabs.isEmpty else { return }
        let window = browser.openWindow()
        let blank = window.tabs.selected
        browser.reopenTab(in: window.tabs)
        window.tabs.close(blank)
    }
}
