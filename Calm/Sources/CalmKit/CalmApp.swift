import AppKit
import WebKit

/// The app itself: opens windows and answers the Mac.
@MainActor
public final class CalmApp: NSObject, NSApplicationDelegate {
    private let browser: Browser
    private let isSmokeTest: Bool
    private var window: NSWindow?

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

        let menu = NSMenu()
        let item = NSMenuItem()
        item.submenu = NSMenu()
        item.submenu?.addItem(withTitle: "Quit Calm", action: #selector(NSApplication.terminate), keyEquivalent: "q")
        menu.addItem(item)
        app.mainMenu = menu

        withExtendedLifetime(delegate) { app.run() }
    }

    public func applicationDidFinishLaunching(_ notification: Notification) {
        let page = WKWebView(frame: .zero, configuration: PageSetup.configuration(for: browser))
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 1100, height: 750),
            styleMask: [.titled, .closable, .miniaturizable, .resizable], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = page
        window.center()
        window.makeKeyAndOrderFront(nil)
        self.window = window
        NSApp.activate()

        page.load(URLRequest(url: URL(string: "https://example.com")!))
        if isSmokeTest { Task { await SmokeTest.run(page) } }
    }
}
