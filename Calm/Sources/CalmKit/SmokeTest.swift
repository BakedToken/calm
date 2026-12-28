import WebKit

/// Checks that the packaged app opens a website, then quits. GitHub runs this.
@MainActor
enum SmokeTest {
    static func run(_ tab: BrowserTab) async {
        for _ in 0..<60 {
            if await showsText(tab.webView) { finish(problem: nil) }
            try? await Task.sleep(for: .seconds(1))
        }
        finish(problem: "no text after 60 seconds, loading: \(tab.isLoading)")
    }

    static func finish(problem: String?) -> Never {
        print(problem.map { "SMOKE FAILED \($0)" } ?? "SMOKE OK")
        exit(problem == nil ? 0 : 1)
    }

    private static func showsText(_ webView: WKWebView?) async -> Bool {
        guard let webView, !webView.isLoading, webView.url != nil else { return false }
        let length = try? await webView.callAsyncJavaScript(
            "return document.body.innerText.trim().length", contentWorld: .page)
        return (length as? Int ?? 0) > 0
    }
}
