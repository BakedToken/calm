import AppKit
import ProbeKit
import WebKit

MainActor.assumeIsolated {
    let app = NSApplication.shared
    app.setActivationPolicy(.regular)

    let page = WKWebView()
    let window = NSWindow(
        contentRect: NSRect(x: 0, y: 0, width: 1100, height: 760),
        styleMask: [.titled, .closable, .miniaturizable, .resizable], backing: .buffered, defer: false)
    window.title = "Calm Probe"
    window.contentView = page
    window.center()
    window.makeKeyAndOrderFront(nil)
    if let url = AddressInput.url(from: "webauthn.io") { page.load(URLRequest(url: url)) }

    app.run()
}
