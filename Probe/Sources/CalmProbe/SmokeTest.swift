import AppKit
import ProbeKit
import WebKit

/// Checks that the packaged app opens a website and Bramble, then quits. GitHub runs this.
@MainActor
enum SmokeTest {
    static func run(host: ExtensionHost, page: WKWebView) async {
        let popup = host.makeExtensionPageWebView(path: "popup.html")
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 400, height: 600), styleMask: [.titled],
            backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = popup
        window.orderFront(nil)

        for _ in 0..<60 {
            let pageShows = await showsText(page)
            let popupShows = await showsText(popup)
            if pageShows && popupShows { finish(problem: nil) }
            try? await Task.sleep(for: .seconds(1))
        }
        let pageShows = await showsText(page)
        let popupShows = await showsText(popup)
        let report = await ExtensionPageReport.make(for: popup)
        finish(problem: "after 60 seconds, website: \(pageShows), Bramble: \(popupShows)\n\(report)")
    }

    static func finish(problem: String?) -> Never {
        print(problem.map { "SMOKE FAILED \($0)" } ?? "SMOKE OK")
        exit(problem == nil ? 0 : 1)
    }

    private static func showsText(_ webView: WKWebView) async -> Bool {
        guard !webView.isLoading, webView.url != nil else { return false }
        let length = try? await webView.callAsyncJavaScript(
            "return document.body.innerText.trim().length", contentWorld: .page)
        return (length as? Int ?? 0) > 0
    }
}
