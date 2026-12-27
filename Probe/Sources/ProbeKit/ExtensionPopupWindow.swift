// Adapted from Nook's ExtensionPopupWindow.swift, licensed under GPL-3.0.
// https://github.com/nook-browser/Nook
// Changed for Calm Probe on 27 December 2026.

import AppKit
import WebKit

/// A real window for one of the extension's own pages. Bramble uses it to ask for the vault password,
/// then closes it.
@MainActor
final class ExtensionPopupWindow: NSObject, WKWebExtensionWindow, NSWindowDelegate, WKUIDelegate {
    let webView: WKWebView
    let window: NSWindow
    private(set) lazy var tab = ExtensionPopupTab(popup: self)

    private weak var controller: WKWebExtensionController?
    private let onClose: (ExtensionPopupWindow) -> Void

    private static let defaultSize = CGSize(width: 500, height: 640)

    init(
        url: URL, frame: CGRect, configuration: WKWebViewConfiguration, title: String,
        controller: WKWebExtensionController, onClose: @escaping (ExtensionPopupWindow) -> Void
    ) {
        let frame = Self.usableFrame(from: frame, on: NSScreen.main?.visibleFrame)
        webView = WKWebView(frame: CGRect(origin: .zero, size: frame.size), configuration: configuration)
        window = NSWindow(
            contentRect: frame, styleMask: [.titled, .closable, .resizable], backing: .buffered, defer: false)
        self.controller = controller
        self.onClose = onClose
        super.init()

        webView.isInspectable = true
        webView.uiDelegate = self
        window.isReleasedWhenClosed = false
        window.title = title
        window.contentView = webView
        window.delegate = self
        window.setFrame(frame, display: false)
        webView.load(URLRequest(url: url))
    }

    func show() {
        window.makeKeyAndOrderFront(nil)
        NSApp?.activate()
    }

    /// WebKit gives NaN for every part of the frame that the extension left out.
    static func usableFrame(from frame: CGRect, on screen: CGRect?) -> CGRect {
        let screen = screen ?? CGRect(origin: .zero, size: defaultSize)
        func value(_ given: CGFloat, or fallback: CGFloat) -> CGFloat { given.isFinite ? given : fallback }
        let asked = frame.isNull ? CGRect(x: CGFloat.nan, y: .nan, width: .nan, height: .nan) : frame
        let width = value(asked.size.width, or: defaultSize.width)
        let height = value(asked.size.height, or: defaultSize.height)
        return CGRect(
            x: value(asked.origin.x, or: screen.midX - width / 2),
            y: value(asked.origin.y, or: screen.midY - height / 2),
            width: width, height: height)
    }

    // MARK: - WKWebExtensionWindow

    func tabs(for context: WKWebExtensionContext) -> [any WKWebExtensionTab] { [tab] }

    func activeTab(for context: WKWebExtensionContext) -> (any WKWebExtensionTab)? { tab }

    func windowType(for context: WKWebExtensionContext) -> WKWebExtension.WindowType { .popup }

    func windowState(for context: WKWebExtensionContext) -> WKWebExtension.WindowState {
        window.isMiniaturized ? .minimized : .normal
    }

    func isPrivate(for context: WKWebExtensionContext) -> Bool { false }

    func frame(for context: WKWebExtensionContext) -> CGRect { window.frame }

    func screenFrame(for context: WKWebExtensionContext) -> CGRect {
        (window.screen ?? NSScreen.main)?.frame ?? .zero
    }

    func setFrame(
        _ frame: CGRect, for context: WKWebExtensionContext,
        completionHandler: @escaping ((any Error)?) -> Void
    ) {
        window.setFrame(Self.usableFrame(from: frame, on: window.screen?.visibleFrame), display: true)
        completionHandler(nil)
    }

    func focus(for context: WKWebExtensionContext, completionHandler: @escaping ((any Error)?) -> Void) {
        show()
        completionHandler(nil)
    }

    func close(for context: WKWebExtensionContext, completionHandler: @escaping ((any Error)?) -> Void) {
        window.close()
        completionHandler(nil)
    }

    // MARK: - Closing

    /// The page called `window.close()`.
    func webViewDidClose(_ webView: WKWebView) {
        window.close()
    }

    func windowWillClose(_ notification: Notification) {
        window.delegate = nil
        webView.uiDelegate = nil
        controller?.didCloseTab(tab, windowIsClosing: true)
        controller?.didCloseWindow(self)
        onClose(self)
    }
}

/// The only tab of an `ExtensionPopupWindow`.
@MainActor
final class ExtensionPopupTab: NSObject, WKWebExtensionTab {
    private weak var popup: ExtensionPopupWindow?

    init(popup: ExtensionPopupWindow) {
        self.popup = popup
        super.init()
    }

    func window(for context: WKWebExtensionContext) -> (any WKWebExtensionWindow)? { popup }

    func webView(for context: WKWebExtensionContext) -> WKWebView? { popup?.webView }

    func url(for context: WKWebExtensionContext) -> URL? { popup?.webView.url }

    func title(for context: WKWebExtensionContext) -> String? { popup?.webView.title }

    func isSelected(for context: WKWebExtensionContext) -> Bool { true }

    func close(for context: WKWebExtensionContext, completionHandler: @escaping ((any Error)?) -> Void) {
        popup?.window.close()
        completionHandler(nil)
    }
}
