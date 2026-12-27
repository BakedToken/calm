import AppKit
import WebKit

/// The app's main window, as the extension sees it.
@MainActor
public final class ProbeWindowModel: NSObject, WKWebExtensionWindow {
    /// The real window, once there is one.
    public weak var nsWindow: NSWindow?
    public private(set) var tabs: [ProbeTab] = []

    /// The app shows only the page opened last.
    public var activeTab: ProbeTab? { tabs.last }

    func addTab(for webView: WKWebView, controller: WKWebExtensionController) -> ProbeTab {
        let tab = ProbeTab(webView: webView, window: self, controller: controller)
        tabs.append(tab)
        return tab
    }

    public func tabs(for context: WKWebExtensionContext) -> [any WKWebExtensionTab] { tabs }

    public func activeTab(for context: WKWebExtensionContext) -> (any WKWebExtensionTab)? { activeTab }

    public func windowType(for context: WKWebExtensionContext) -> WKWebExtension.WindowType { .normal }

    public func windowState(for context: WKWebExtensionContext) -> WKWebExtension.WindowState { .normal }

    public func isPrivate(for context: WKWebExtensionContext) -> Bool { false }

    public func frame(for context: WKWebExtensionContext) -> CGRect { nsWindow?.frame ?? .zero }

    public func screenFrame(for context: WKWebExtensionContext) -> CGRect {
        (nsWindow?.screen ?? NSScreen.main)?.frame ?? .zero
    }

    public func focus(
        for context: WKWebExtensionContext, completionHandler: @escaping ((any Error)?) -> Void
    ) {
        nsWindow?.makeKeyAndOrderFront(nil)
        completionHandler(nil)
    }
}

/// One website page, as the extension sees it.
@MainActor
public final class ProbeTab: NSObject, WKWebExtensionTab {
    public let webView: WKWebView
    private weak var parent: ProbeWindowModel?
    private var observers: [NSKeyValueObservation] = []

    init(webView: WKWebView, window: ProbeWindowModel, controller: WKWebExtensionController) {
        self.webView = webView
        parent = window
        super.init()

        // The extension isn't told about page changes unless the app says so.
        let report: (WKWebExtension.TabChangedProperties) -> Void = { [weak self, weak controller] change in
            guard let self else { return }
            controller?.didChangeTabProperties(change, for: self)
        }
        observers = [
            webView.observe(\.url) { _, _ in MainActor.assumeIsolated { report(.URL) } },
            webView.observe(\.title) { _, _ in MainActor.assumeIsolated { report(.title) } },
            webView.observe(\.isLoading) { _, _ in MainActor.assumeIsolated { report(.loading) } },
        ]
    }

    public func window(for context: WKWebExtensionContext) -> (any WKWebExtensionWindow)? { parent }

    public func webView(for context: WKWebExtensionContext) -> WKWebView? { webView }

    public func url(for context: WKWebExtensionContext) -> URL? { webView.url }

    public func title(for context: WKWebExtensionContext) -> String? { webView.title }

    public func isSelected(for context: WKWebExtensionContext) -> Bool { parent?.activeTab === self }

    public func isLoadingComplete(for context: WKWebExtensionContext) -> Bool { !webView.isLoading }

    public func size(for context: WKWebExtensionContext) -> CGSize { webView.frame.size }

    public func loadURL(
        _ url: URL, for context: WKWebExtensionContext, completionHandler: @escaping ((any Error)?) -> Void
    ) {
        webView.load(URLRequest(url: url))
        completionHandler(nil)
    }
}
