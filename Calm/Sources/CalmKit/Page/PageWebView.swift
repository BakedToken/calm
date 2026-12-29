import AppKit
import WebKit

/// A web view that knows its tab.
final class PageWebView: WKWebView {
    weak var tab: BrowserTab?
    /// When the person last clicked or pressed a key on the page.
    var lastTouched = Date.distantPast

    override func mouseDown(with event: NSEvent) {
        lastTouched = Date()
        super.mouseDown(with: event)
    }

    override func keyDown(with event: NSEvent) {
        lastTouched = Date()
        super.keyDown(with: event)
    }

    /// WebKit's download items do nothing in an app like this. Each is wired to its neighbour that
    /// opens a window, and what that window would show is downloaded instead.
    private static let downloadItems = [
        "WKMenuItemIdentifierDownloadLinkedFile": "WKMenuItemIdentifierOpenLinkInNewWindow",
        "WKMenuItemIdentifierDownloadImage": "WKMenuItemIdentifierOpenImageInNewWindow",
        "WKMenuItemIdentifierDownloadMedia": "WKMenuItemIdentifierOpenMediaInNewWindow",
    ]

    override func willOpenMenu(_ menu: NSMenu, with event: NSEvent) {
        super.willOpenMenu(menu, with: event)
        for item in menu.items {
            guard let wanted = item.identifier.flatMap({ Self.downloadItems[$0.rawValue] }),
                let opener = menu.items.first(where: { $0.identifier?.rawValue == wanted })
            else { continue }
            item.representedObject = opener
            item.target = self
            item.action = #selector(downloadFromMenu(_:))
        }
    }

    @objc private func downloadFromMenu(_ item: NSMenuItem) {
        guard let opener = item.representedObject as? NSMenuItem, let action = opener.action else { return }
        tab?.delegate?.downloadNextWindow()
        NSApplication.shared.sendAction(action, to: opener.target, from: opener)
    }
}
