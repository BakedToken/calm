import AppKit
import WebKit

/// Loads one web extension and answers what it asks the app for.
///
/// This is a test app, so it grants the extension everything it asks for. Calm itself will ask first.
@MainActor
public final class ExtensionHost: NSObject {
    /// Bramble works out which browser it's in from the address of its own pages. This scheme means
    /// Apple's engine. It treats any it doesn't know as Chrome.
    public static let scheme = "safari-web-extension"
    private static let identifier = "calm-bramble"
    private static let registerScheme: Void =
        WKWebExtension.MatchPattern.registerCustomURLScheme(scheme)

    public let controller: WKWebExtensionController
    public private(set) var context: WKWebExtensionContext?
    public let window: ProbeWindowModel

    /// Shows the popup of the extension's toolbar button.
    public var showPopup: ((WKWebExtension.Action) -> Void)?

    /// Makes sure that the Mac's owner is there. The text finishes the sentence "Calm Probe is trying
    /// to". Nobody is let through until the app sets this.
    public var confirmOwner: (String) async -> Bool = { _ in false }

    private let pageConfiguration: WKWebViewConfiguration
    private var popupWindows: [ExtensionPopupWindow] = []
    private var keepAwake: Task<Void, Never>?
    /// Bramble says when this changes. It's locked whenever the app starts.
    private var isVaultLocked = true

    /// `storeID` names where the extension's data and website data are saved. `recordsErrors` keeps
    /// each page's errors for `ExtensionPageReport`.
    public init(storeID: UUID, recordsErrors: Bool = false) {
        _ = Self.registerScheme
        let store = WKWebsiteDataStore(forIdentifier: storeID)
        pageConfiguration = WKWebViewConfiguration()
        pageConfiguration.websiteDataStore = store
        if recordsErrors {
            pageConfiguration.userContentController.addUserScript(ExtensionPageReport.errorLog)
        }

        // The controller keeps a copy of its configuration, so everything is set before it's made.
        let configuration = WKWebExtensionController.Configuration(identifier: storeID)
        configuration.defaultWebsiteDataStore = store
        configuration.webViewConfiguration = pageConfiguration
        controller = WKWebExtensionController(configuration: configuration)
        window = ProbeWindowModel()
        super.init()

        controller.delegate = self
        pageConfiguration.webExtensionController = controller
        controller.didOpenWindow(window)
        controller.didFocusWindow(window)
    }

    /// Loads the unpacked extension in `folder`.
    public func load(from folder: URL) async throws {
        let webExtension = try await WKWebExtension(resourceBaseURL: folder)
        let context = WKWebExtensionContext(for: webExtension)
        context.uniqueIdentifier = Self.identifier
        context.baseURL = URL(string: "\(Self.scheme)://\(Self.identifier)/")!
        context.isInspectable = true
        for permission in webExtension.requestedPermissions {
            context.setPermissionStatus(.grantedExplicitly, for: permission)
        }
        context.setPermissionStatus(
            .grantedExplicitly, for: WKWebExtension.MatchPattern.allHostsAndSchemes())
        try controller.load(context)
        self.context = context
        try await startBackground()
        keepBackgroundAwake()
    }

    /// Opens the popup of the extension's toolbar button.
    public func openAction() async throws {
        guard let context else { throw ProbeError("The extension isn't loaded.") }
        try await startBackground()
        context.performAction(for: window.activeTab)
    }

    /// The extension's background has to be running before any of its pages open. A page that asks it
    /// something too early gets no answer, and Bramble's screen then stays empty.
    private func startBackground() async throws {
        guard let context, context.webExtension.hasBackgroundContent else { return }
        try await context.loadBackgroundContent()
    }

    /// macOS puts the background to sleep 30 seconds after its last event, even while Bramble waits
    /// for someone to click its passkey card. The request is then lost. Asking for the background
    /// again restarts that countdown.
    private func keepBackgroundAwake() {
        keepAwake?.cancel()
        keepAwake = Task { [weak context] in
            while (try? await Task.sleep(for: .seconds(20))) != nil {
                guard let context else { return }
                try? await context.loadBackgroundContent()
            }
        }
    }

    public func unload() throws {
        guard let context else { return }
        keepAwake?.cancel()
        popupWindows.forEach { $0.window.close() }
        try controller.unload(context)
        self.context = nil
    }

    /// A web view for websites. The extension sees it as a new tab in `window`.
    public func makePageWebView() -> WKWebView {
        let webView = WKWebView(frame: .zero, configuration: pageConfiguration)
        webView.isInspectable = true
        let previous = window.activeTab
        let tab = window.addTab(for: webView, controller: controller)
        controller.didOpenTab(tab)
        controller.didActivateTab(tab, previousActiveTab: previous)
        return webView
    }

    /// A web view showing one of the extension's own pages, such as `options.html`. No other web
    /// view can load them.
    public func makeExtensionPageWebView(path: String) -> WKWebView {
        guard let context, let configuration = context.webViewConfiguration,
            let url = URL(string: path, relativeTo: context.baseURL)
        else { preconditionFailure("Load the extension before opening its pages") }
        let webView = WKWebView(frame: .zero, configuration: configuration)
        webView.isInspectable = true
        webView.load(URLRequest(url: url.absoluteURL))
        return webView
    }

    /// An open vault shows everything in it, so Bramble's own screens need the owner too. A locked one
    /// asks for its password.
    private func mayShowBramble() async -> Bool {
        isVaultLocked ? true : await confirmOwner("open Bramble")
    }

    /// Opens one of the extension's own pages in a small window.
    private func openPopupWindow(
        _ url: URL, frame: CGRect, for context: WKWebExtensionContext
    ) -> ExtensionPopupWindow? {
        guard let configuration = context.webViewConfiguration else { return nil }
        let popup = ExtensionPopupWindow(
            url: url, frame: frame, configuration: configuration,
            title: context.webExtension.displayName ?? "Extension", controller: controller
        ) { [weak self] closed in
            self?.popupWindows.removeAll { $0 === closed }
        }
        popupWindows.append(popup)
        controller.didOpenWindow(popup)
        controller.didOpenTab(popup.tab)
        popup.show()
        return popup
    }

    private func isOwnPage(_ url: URL, of context: WKWebExtensionContext) -> Bool {
        url.scheme == context.baseURL.scheme && url.host() == context.baseURL.host()
    }
}

// MARK: - What the extension asks for

extension ExtensionHost: WKWebExtensionControllerDelegate {
    public func webExtensionController(
        _ controller: WKWebExtensionController, openWindowsFor extensionContext: WKWebExtensionContext
    ) -> [any WKWebExtensionWindow] {
        [window] + popupWindows
    }

    public func webExtensionController(
        _ controller: WKWebExtensionController, focusedWindowFor extensionContext: WKWebExtensionContext
    ) -> (any WKWebExtensionWindow)? {
        popupWindows.first { $0.window.isKeyWindow } ?? window
    }

    /// Bramble uses this to ask for the vault password.
    public func webExtensionController(
        _ controller: WKWebExtensionController,
        openNewWindowUsing configuration: WKWebExtension.WindowConfiguration,
        for extensionContext: WKWebExtensionContext,
        completionHandler: @escaping ((any WKWebExtensionWindow)?, (any Error)?) -> Void
    ) {
        guard let url = configuration.tabURLs.first else {
            return completionHandler(nil, ProbeError("The extension asked for an empty window."))
        }
        guard isOwnPage(url, of: extensionContext) else {
            window.activeTab?.webView.load(URLRequest(url: url))
            return completionHandler(window, nil)
        }
        Task {
            guard await mayShowBramble() else { return completionHandler(nil, ProbeError.notTheOwner) }
            let popup = openPopupWindow(url, frame: configuration.frame, for: extensionContext)
            completionHandler(popup, popup == nil ? ProbeError("The window couldn't be opened.") : nil)
        }
    }

    /// Websites open in the page that's showing, because the app shows only one.
    public func webExtensionController(
        _ controller: WKWebExtensionController,
        openNewTabUsing configuration: WKWebExtension.TabConfiguration,
        for extensionContext: WKWebExtensionContext,
        completionHandler: @escaping ((any WKWebExtensionTab)?, (any Error)?) -> Void
    ) {
        guard let url = configuration.url else {
            return completionHandler(nil, ProbeError("The extension asked for an empty tab."))
        }
        if isOwnPage(url, of: extensionContext) {
            Task {
                guard await mayShowBramble() else { return completionHandler(nil, ProbeError.notTheOwner) }
                let popup = openPopupWindow(url, frame: .null, for: extensionContext)
                completionHandler(
                    popup?.tab, popup == nil ? ProbeError("The page couldn't be opened.") : nil)
            }
            return
        }
        guard let tab = window.activeTab else {
            return completionHandler(nil, ProbeError("There's no page to open it in."))
        }
        tab.webView.load(URLRequest(url: url))
        completionHandler(tab, nil)
    }

    public func webExtensionController(
        _ controller: WKWebExtensionController,
        openOptionsPageFor extensionContext: WKWebExtensionContext,
        completionHandler: @escaping ((any Error)?) -> Void
    ) {
        Task {
            guard await mayShowBramble() else { return completionHandler(ProbeError.notTheOwner) }
            guard let url = extensionContext.optionsPageURL,
                openPopupWindow(url, frame: .null, for: extensionContext) != nil
            else { return completionHandler(ProbeError("The settings page couldn't be opened.")) }
            completionHandler(nil)
        }
    }

    public func webExtensionController(
        _ controller: WKWebExtensionController,
        presentActionPopup action: WKWebExtension.Action,
        for extensionContext: WKWebExtensionContext,
        completionHandler: @escaping ((any Error)?) -> Void
    ) {
        guard let showPopup else {
            return completionHandler(ProbeError("There's nowhere to show the popup."))
        }
        Task {
            guard await mayShowBramble() else {
                action.closePopup()
                return completionHandler(ProbeError.notTheOwner)
            }
            showPopup(action)
            completionHandler(nil)
        }
    }

    /// Bramble asks for the owner this way before it uses or saves a passkey, or fills in a login.
    public func webExtensionController(
        _ controller: WKWebExtensionController,
        sendMessage message: Any,
        toApplicationWithIdentifier applicationIdentifier: String?,
        for extensionContext: WKWebExtensionContext,
        replyHandler: @escaping (Any?, (any Error)?) -> Void
    ) {
        switch AppMessage(message) {
        case .confirmOwner(let reason):
            Task { replyHandler(["confirmed": await confirmOwner(reason)], nil) }
        case .vault(let isLocked):
            isVaultLocked = isLocked
            replyHandler([String: Any](), nil)
        case nil:
            replyHandler(nil, ProbeError("The app doesn't know that message."))
        }
    }

    public func webExtensionController(
        _ controller: WKWebExtensionController,
        promptForPermissions permissions: Set<WKWebExtension.Permission>,
        in tab: (any WKWebExtensionTab)?,
        for extensionContext: WKWebExtensionContext,
        completionHandler: @escaping (Set<WKWebExtension.Permission>, Date?) -> Void
    ) {
        completionHandler(permissions, nil)
    }

    public func webExtensionController(
        _ controller: WKWebExtensionController,
        promptForPermissionToAccess urls: Set<URL>,
        in tab: (any WKWebExtensionTab)?,
        for extensionContext: WKWebExtensionContext,
        completionHandler: @escaping (Set<URL>, Date?) -> Void
    ) {
        completionHandler(urls, nil)
    }

    public func webExtensionController(
        _ controller: WKWebExtensionController,
        promptForPermissionMatchPatterns matchPatterns: Set<WKWebExtension.MatchPattern>,
        in tab: (any WKWebExtensionTab)?,
        for extensionContext: WKWebExtensionContext,
        completionHandler: @escaping (Set<WKWebExtension.MatchPattern>, Date?) -> Void
    ) {
        completionHandler(matchPatterns, nil)
    }
}

struct ProbeError: LocalizedError {
    static let notTheOwner = ProbeError("Bramble stays closed until you confirm it's you.")

    let errorDescription: String?
    init(_ message: String) { errorDescription = message }
}
