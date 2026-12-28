import AppKit
import ProbeKit
import WebKit

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    /// Always the same, so the test vault is still there after a restart.
    private static let storeID = UUID(uuidString: "C0A1F00D-0000-4000-8000-000000000001")!

    private let isSmokeTest: Bool
    private var windowController: ProbeWindowController?

    init(isSmokeTest: Bool) {
        self.isSmokeTest = isSmokeTest
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        let host = ExtensionHost(storeID: Self.storeID, recordsErrors: isSmokeTest)
        host.confirmOwner = OwnerCheck.confirm
        let controller = ProbeWindowController(host: host)
        windowController = controller
        controller.show(ChecksPanel(probe: controller))
        controller.showWindow(nil)
        NSApp.activate()
        Task { await start(host, in: controller) }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }

    private func start(_ host: ExtensionHost, in controller: ProbeWindowController) async {
        do {
            guard let folder = Bundle.main.url(forResource: "Bramble", withExtension: nil) else {
                throw CocoaError(.fileNoSuchFile)
            }
            try await host.load(from: folder)
        } catch {
            controller.showBrambleFailure(error)
            if isSmokeTest { SmokeTest.finish(problem: "Bramble didn't load: \(error)") }
            return
        }
        controller.open(URL(string: "https://webauthn.io")!)
        if CommandLine.arguments.contains("--show-bramble") { controller.openBramble() }
        if isSmokeTest { await SmokeTest.run(host: host, page: controller.page) }
    }

    /// Without an Edit menu, copy and paste don't work.
    static func makeMenu() -> NSMenu {
        let app = NSMenu()
        app.addItem(withTitle: "Quit Calm Probe", action: #selector(NSApplication.terminate), keyEquivalent: "q")
        let edit = NSMenu(title: "Edit")
        edit.addItem(withTitle: "Undo", action: Selector(("undo:")), keyEquivalent: "z")
        edit.addItem(withTitle: "Redo", action: Selector(("redo:")), keyEquivalent: "Z")
        edit.addItem(.separator())
        edit.addItem(withTitle: "Cut", action: #selector(NSText.cut), keyEquivalent: "x")
        edit.addItem(withTitle: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        edit.addItem(withTitle: "Paste", action: #selector(NSText.paste), keyEquivalent: "v")
        edit.addItem(withTitle: "Select All", action: #selector(NSText.selectAll), keyEquivalent: "a")

        let menu = NSMenu()
        for submenu in [app, edit] {
            let item = NSMenuItem()
            item.submenu = submenu
            menu.addItem(item)
        }
        return menu
    }
}
