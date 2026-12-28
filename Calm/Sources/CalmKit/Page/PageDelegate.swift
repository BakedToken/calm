import WebKit

/// Hears from one tab's page.
@MainActor
final class PageDelegate: NSObject, WKNavigationDelegate, WKUIDelegate {
    private weak var tab: BrowserTab?

    init(tab: BrowserTab) {
        self.tab = tab
    }

    func webView(_ webView: WKWebView, didCommit navigation: WKNavigation!) {
        tab?.committed(webView.url)
    }
}
