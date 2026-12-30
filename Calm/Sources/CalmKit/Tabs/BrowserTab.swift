import Foundation
import Observation
import WebKit

enum Connection { case none, encrypted, notEncrypted }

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
    /// The page has asked for full screen, such as for a video.
    var fillsWindow = false
    /// Something was typed into the page. Never what.
    @ObservationIgnored var hasTyping = false

    @ObservationIgnored weak var list: TabList?
    /// What was typed to get to the address, so a search can be offered if it isn't found.
    @ObservationIgnored var typed: String?
    @ObservationIgnored let browser: Browser
    @ObservationIgnored private(set) var delegate: PageDelegate?
    @ObservationIgnored private var waitingToBeShown: [CheckedContinuation<Bool, Never>] = []
    @ObservationIgnored private var isClosed = false
    var problem: PageProblem? {
        didSet { if problem != oldValue { sync() } }
    }
    @ObservationIgnored private var observations: [NSKeyValueObservation] = []
    /// The address of the page on screen, as opposed to one still being fetched.
    @ObservationIgnored private var committedURL: URL?

    init(browser: Browser) {
        self.browser = browser
        lastSeen = browser.now()
    }

    func open(_ url: URL) {
        let page = makePage()
        delegate?.personNavigated()
        problem = nil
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

    func goBack() {
        delegate?.personNavigated()
        if isOverAPage {
            problem = nil
        } else {
            webView?.goBack()
        }
    }
    func goForward() {
        delegate?.personNavigated()
        webView?.goForward()
    }
    func reload() {
        delegate?.personNavigated()
        if let failed = problem?.failedURL {
            open(failed)
        } else {
            problem = nil
            webView?.reload()
        }
    }
    func stop() { webView?.stopLoading() }

    func leaveFullScreen() {
        fillsWindow = false
        webView?.evaluateJavaScript(FullScreenFill.leave, completionHandler: nil)
    }

    /// The words to offer a search for, when a typed address led nowhere.
    var searchOffer: String? {
        guard problem?.offersSearch == true, let typed, case .address(let url) = AddressInput(typed),
            url.host() == problem?.failedURL?.host()
        else { return nil }
        return typed
    }

    /// A page that failed to arrive leaves the one before it underneath.
    private var isOverAPage: Bool {
        guard let failed = problem?.failedURL, let page = webView?.backForwardList.currentItem?.url else { return false }
        return failed != page
    }

    /// A tab in the background asks nothing until it's looked at. False if it closed first.
    func waitUntilShown() async -> Bool {
        guard !isClosed, let list else { return false }
        if list.selected === self { return true }
        return await withCheckedContinuation { waitingToBeShown.append($0) }
    }

    func shown() {
        let waiting = waitingToBeShown
        waitingToBeShown = []
        waiting.forEach { $0.resume(returning: true) }
    }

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
        isClosed = true
        let waiting = waitingToBeShown
        waitingToBeShown = []
        waiting.forEach { $0.resume(returning: false) }
        delegate?.closed()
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
        fillsWindow = false
        sync()
    }

    private func watch<Value>(_ page: PageWebView, _ path: KeyPath<PageWebView, Value>) -> NSKeyValueObservation {
        page.observe(path) { [weak self] _, _ in
            MainActor.assumeIsolated { self?.sync() }
        }
    }

    private func sync() {
        guard let webView else { return }
        // WebKit has no address until a first page arrives. Keep the one that was asked for.
        url = problem?.failedURL ?? webView.url ?? url
        let pageTitle = problem == nil ? webView.title : nil
        title = pageTitle.flatMap { $0.isEmpty ? nil : $0 } ?? url?.shownAddress ?? "New tab"
        isLoading = webView.isLoading
        progress = webView.estimatedProgress
        canGoBack = webView.canGoBack || isOverAPage
        canGoForward = webView.canGoForward
        connection = problem == nil ? currentConnection(webView) : .none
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
