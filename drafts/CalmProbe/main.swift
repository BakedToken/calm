import AppKit
import ProbeKit

MainActor.assumeIsolated {
    let app = NSApplication.shared
    let delegate = AppDelegate(isSmokeTest: CommandLine.arguments.contains("--smoke-test"))
    app.delegate = delegate
    app.setActivationPolicy(.regular)
    app.mainMenu = AppDelegate.makeMenu()
    withExtendedLifetime(delegate) { app.run() }
}
