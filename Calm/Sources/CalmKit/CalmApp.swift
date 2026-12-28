import AppKit
import WebKit

/// The app itself: opens windows and answers the Mac.
@MainActor
public final class CalmApp: NSObject, NSApplicationDelegate {
    private let browser: Browser
    private let isSmokeTest: Bool
    private let visit: URL?
    private var oldTabsTimer: Timer?
    private var wakeWatch: (any NSObjectProtocol)?

    init(browser: Browser, isSmokeTest: Bool = false, visit: URL? = nil) {
        self.browser = browser
        self.visit = visit
        self.isSmokeTest = isSmokeTest
    }

    public static func run() {
        let app = NSApplication.shared
        let arguments = CommandLine.arguments
        // The address after --visit, for the check that nothing is left behind.
        let visit = arguments.firstIndex(of: "--visit").flatMap { arguments.dropFirst($0 + 1).first }
        let delegate = CalmApp(
            browser: Browser(folder: Browser.standardFolder),
            isSmokeTest: arguments.contains("--smoke-test"), visit: visit.flatMap { URL(string: $0) })
        app.delegate = delegate
        app.setActivationPolicy(.regular)
        app.mainMenu = MainMenu.make()
        withExtendedLifetime(delegate) { app.run() }
    }

    public func applicationDidFinishLaunching(_ notification: Notification) {
        // A link that started the app has already opened a window.
        if browser.windows.isEmpty { browser.openWindow() }
        NSApp.activate()
        watchForOldTabs()
        if let visit, let window = browser.windows.first {
            Task { await Visit.run(visit, in: window) }
        }
        if isSmokeTest, let window = browser.windows.first {
            window.tabs.selected.open(URL(string: "https://example.com")!)
            Task { await SmokeTest.run(window.tabs.selected) }
        }
    }

    /// Looks for old tabs every 5 minutes, when the Mac wakes and when Calm comes to the front.
    private func watchForOldTabs() {
        oldTabsTimer = Timer.scheduledTimer(withTimeInterval: 5 * 60, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.closeOldTabs() }
        }
        wakeWatch = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didWakeNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.closeOldTabs() }
        }
    }

    private func closeOldTabs() {
        Task { await OldTabs.close(in: browser) }
    }

    public func applicationDidBecomeActive(_ notification: Notification) {
        closeOldTabs()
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

    @objc func showSettings(_ sender: Any?) {
        browser.showSettings()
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
