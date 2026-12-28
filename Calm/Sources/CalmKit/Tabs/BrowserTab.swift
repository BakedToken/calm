import Foundation
import Observation
import WebKit

enum Connection { case none, encrypted, notEncrypted }

/// A web view that knows its tab.
final class PageWebView: WKWebView {
    weak var tab: BrowserTab?
}

/// One tab. It has no web view until something is opened in it.
@MainActor
@Observable
final class BrowserTab: Identifiable {
    nonisolated let id = UUID()
    private(set) var webView: PageWebView?
    var title = "New tab"
    var url: URL?
    var isLoading = false
    var progress = 0.0
    var canGoBack = false
    var canGoForward = false
    var connection = Connection.none
    var lastSeen: Date
    /// Something was typed into the page. Never what.
    @ObservationIgnored var hasTyping = false

    @ObservationIgnored weak var list: TabList?
    /// What was typed to get to the address, so a search can be offered if it isn't found.
    @ObservationIgnored var typed: String?
    @ObservationIgnored let browser: Browser
    @ObservationIgnored private var delegate: PageDelegate?
    @ObservationIgnored private var observations: [NSKeyValueObservation] = []
    /// The address of the page on screen, as opposed to one still being fetched.
    @ObservationIgnored private var committedURL: URL?

    init(browser: Browser) {
        self.browser = browser
        lastSeen = browser.now()
    }

    func open(_ url: URL) {
        let page = makePage()
        self.url = url
        if url.isFileURL {
            page.loadFileURL(url, allowingReadAccessTo: url)
        } else {
            page.load(URLRequest(url: url))
        }
    }

    func restore(_ closed: ClosedTab) {
        let page = makePage()
        title = closed.title
        url = closed.url
        if let state = closed.state {
            page.interactionState = state
        } else {
            page.load(URLRequest(url: closed.url))
        }
    }

    func goBack() { webView?.goBack() }
    func goForward() { webView?.goForward() }
    func reload() { webView?.reload() }
    func stop() { webView?.stopLoading() }

    /// The tab's web view, made when first needed. A window a page opens brings its own setup.
    @discardableResult
    func makePage(_ configuration: WKWebViewConfiguration? = nil) -> PageWebView {
        if let webView { return webView }
        let page = PageWebView(
            frame: .zero, configuration: configuration ?? PageSetup.configuration(for: browser))
        page.tab = self
        page.allowsBackForwardNavigationGestures = true
        page.allowsMagnification = true
        let delegate = PageDelegate(tab: self)
        page.navigationDelegate = delegate
        page.uiDelegate = delegate
        self.delegate = delegate
        observations = [
            watch(page, \.title), watch(page, \.url), watch(page, \.isLoading), watch(page, \.estimatedProgress),
            watch(page, \.canGoBack), watch(page, \.canGoForward), watch(page, \.hasOnlySecureContent),
        ]
        webView = page
        return page
    }

    /// Stops everything the page is doing, for a tab that's closing.
    func discard() {
        observations = []
        webView?.pauseAllMediaPlayback(completionHandler: nil)
        webView?.stopLoading()
        webView?.navigationDelegate = nil
        webView?.uiDelegate = nil
        webView?.removeFromSuperview()
        webView = nil
        delegate = nil
    }

    func isPlayingSound() async -> Bool {
        await webView?.requestMediaPlaybackState() == .playing
    }

    func committed(_ url: URL?) {
        committedURL = url
        hasTyping = false
        sync()
    }

    private func watch<Value>(_ page: PageWebView, _ path: KeyPath<PageWebView, Value>) -> NSKeyValueObservation {
        page.observe(path) { [weak self] _, _ in
            MainActor.assumeIsolated { self?.sync() }
        }
    }

    private func sync() {
        guard let webView else { return }
        url = webView.url
        title = webView.title.flatMap { $0.isEmpty ? nil : $0 } ?? url?.shownAddress ?? "New tab"
        isLoading = webView.isLoading
        progress = webView.estimatedProgress
        canGoBack = webView.canGoBack
        canGoForward = webView.canGoForward
        connection = currentConnection(webView)
    }

    /// Nothing is claimed about a site until its page has arrived.
    private func currentConnection(_ page: WKWebView) -> Connection {
        guard let url = page.url, let shown = committedURL, url.scheme == shown.scheme, url.host() == shown.host(),
            url.port == shown.port
        else { return .none }
        return switch url.scheme {
        case "https": page.hasOnlySecureContent ? .encrypted : .notEncrypted
        case "http": .notEncrypted
        default: .none
        }
    }
}
