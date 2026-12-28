import AppKit
import WebKit

/// Browses a little and quits, so a check can see that nothing was left on the Mac. GitHub runs this.
@MainActor
enum Visit {
    static func run(_ url: URL, in window: BrowserWindowController) async {
        await load(url, window.tabs.selected)
        window.tabs.go(to: url.query() ?? "calm")
        await settle(window.tabs.selected)
        let extra = window.tabs.open(nil)
        await load(url, extra)
        window.tabs.close(extra)
        print("VISIT DONE")
        NSApp.terminate(nil)
    }

    private static func load(_ url: URL, _ tab: BrowserTab) async {
        tab.open(url)
        await settle(tab)
    }

    private static func settle(_ tab: BrowserTab) async {
        for _ in 0..<60 {
            try? await Task.sleep(for: .seconds(1))
            if !tab.isLoading { return }
        }
    }
}
