import AppKit
import ProbeKit
import WebKit

/// The app's only window: a bar on top, the page on the left and the checks on the right.
@MainActor
final class ProbeWindowController: NSWindowController {
    let panelContainer = NSView()
    let page: WKWebView

    private let host: ExtensionHost
    private let addressField = NSTextField()
    private let message = NSTextField(wrappingLabelWithString: "")
    private var brambleButton = NSButton()
    private var addressObserver: NSKeyValueObservation?

    init(host: ExtensionHost) {
        self.host = host
        page = host.makePageWebView()
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 1100, height: 760),
            styleMask: [.titled, .closable, .miniaturizable, .resizable], backing: .buffered, defer: false)
        window.title = "Calm Probe"
        window.minSize = NSSize(width: 800, height: 500)
        window.center()
        super.init(window: window)

        host.window.nsWindow = window
        host.showPopup = { [weak self] action in self?.showPopup(of: action) }
        page.uiDelegate = self
        page.navigationDelegate = self
        page.allowsBackForwardNavigationGestures = true
        addressObserver = page.observe(\.url) { [weak self] webView, _ in
            MainActor.assumeIsolated {
                self?.addressField.stringValue = webView.url?.absoluteString ?? ""
            }
        }
        layOut(in: window)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("This window isn't loaded from a file") }

    func open(_ url: URL) {
        message.stringValue = ""
        page.load(URLRequest(url: url))
    }

    /// Shows a page made by the app, as if it came from `url`.
    func showPage(html: String, url: URL) {
        message.stringValue = ""
        page.loadSimulatedRequest(URLRequest(url: url), responseHTML: html)
    }

    func show(_ panel: NSView) {
        panel.translatesAutoresizingMaskIntoConstraints = false
        panelContainer.addSubview(panel)
        NSLayoutConstraint.activate([
            panel.topAnchor.constraint(equalTo: panelContainer.topAnchor),
            panel.leadingAnchor.constraint(equalTo: panelContainer.leadingAnchor),
            panel.trailingAnchor.constraint(equalTo: panelContainer.trailingAnchor),
        ])
    }

    func showBrambleFailure(_ error: any Error) {
        message.stringValue = "Bramble didn't load. \(error.localizedDescription)"
    }

    // MARK: - Bar

    @objc private func goBack() { page.goBack() }

    @objc private func goForward() { page.goForward() }

    @objc private func openTypedAddress() {
        // This also runs when the field merely loses focus, so ignore an unchanged address.
        guard addressField.stringValue != page.url?.absoluteString else { return }
        guard let url = AddressInput.url(from: addressField.stringValue) else {
            message.stringValue = "Type a web address, such as webauthn.io."
            return
        }
        open(url)
    }

    @objc private func openBramble() {
        guard let context = host.context else {
            message.stringValue = "Bramble isn't loaded."
            return
        }
        context.performAction(for: host.window.activeTab)
    }

    private func showPopup(of action: WKWebExtension.Action) {
        guard let popover = action.popupPopover else {
            message.stringValue = "Bramble has no window to show."
            return
        }
        popover.behavior = .transient
        popover.show(relativeTo: brambleButton.bounds, of: brambleButton, preferredEdge: .maxY)
    }

    private func layOut(in window: NSWindow) {
        let back = NSButton(title: "‹", target: self, action: #selector(goBack))
        back.setAccessibilityLabel("Back")
        let forward = NSButton(title: "›", target: self, action: #selector(goForward))
        forward.setAccessibilityLabel("Forward")
        brambleButton = NSButton(title: "Bramble", target: self, action: #selector(openBramble))

        addressField.placeholderString = "Web address"
        addressField.target = self
        addressField.action = #selector(openTypedAddress)
        addressField.cell?.sendsActionOnEndEditing = false
        addressField.setContentHuggingPriority(.defaultLow, for: .horizontal)

        let bar = NSStackView(views: [back, forward, addressField, brambleButton])
        bar.edgeInsets = NSEdgeInsets(top: 8, left: 12, bottom: 8, right: 12)
        message.textColor = .systemRed
        message.isSelectable = true

        let content = NSView()
        for view in [bar, message, page, panelContainer] as [NSView] {
            view.translatesAutoresizingMaskIntoConstraints = false
            content.addSubview(view)
        }
        NSLayoutConstraint.activate([
            bar.topAnchor.constraint(equalTo: content.topAnchor),
            bar.leadingAnchor.constraint(equalTo: content.leadingAnchor),
            bar.trailingAnchor.constraint(equalTo: content.trailingAnchor),
            message.topAnchor.constraint(equalTo: bar.bottomAnchor),
            message.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 12),
            message.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -12),
            page.topAnchor.constraint(equalTo: message.bottomAnchor, constant: 4),
            page.leadingAnchor.constraint(equalTo: content.leadingAnchor),
            page.bottomAnchor.constraint(equalTo: content.bottomAnchor),
            panelContainer.topAnchor.constraint(equalTo: page.topAnchor),
            panelContainer.leadingAnchor.constraint(equalTo: page.trailingAnchor),
            panelContainer.trailingAnchor.constraint(equalTo: content.trailingAnchor),
            panelContainer.bottomAnchor.constraint(equalTo: content.bottomAnchor),
            panelContainer.widthAnchor.constraint(equalToConstant: 280),
        ])
        window.contentView = content
        window.setContentSize(NSSize(width: 1100, height: 760))
    }
}

extension ProbeWindowController: WKUIDelegate, WKNavigationDelegate {
    /// On the app's own microphone page only the Mac asks, because that's the question being tested.
    /// Everywhere else the web engine asks too.
    func webView(
        _ webView: WKWebView, requestMediaCapturePermissionFor origin: WKSecurityOrigin,
        initiatedByFrame frame: WKFrameInfo, type: WKMediaCaptureType,
        decisionHandler: @escaping @MainActor @Sendable (WKPermissionDecision) -> Void
    ) {
        decisionHandler(origin.host == TestPages.microphoneURL.host() ? .grant : .prompt)
    }

    /// Links that ask for a new window open in the same page.
    func webView(
        _ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration,
        for navigationAction: WKNavigationAction, windowFeatures: WKWindowFeatures
    ) -> WKWebView? {
        webView.load(navigationAction.request)
        return nil
    }

    func webView(
        _ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: any Error
    ) {
        // Going to another page before the first one finished isn't a problem.
        guard (error as? URLError)?.code != .cancelled else { return }
        message.stringValue = "This page didn't open. \(error.localizedDescription)"
    }
}
