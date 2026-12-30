import AppKit
import SwiftUI
import WebKit

extension NSToolbarItem.Identifier {
    static let back = Self("back")
    static let forward = Self("forward")
    static let address = Self("address")
    static let downloads = Self("downloads")
}

/// One browser window: a toolbar, a sidebar that can be hidden, and the page.
@MainActor
final class BrowserWindowController: NSWindowController, NSWindowDelegate, NSToolbarDelegate {
    let browser: Browser
    let tabs: TabList
    let addressBar = AddressBar()
    let pageArea = PageArea()
    let suggestions = SuggestionList()

    private let split = NSSplitViewController()
    private let sidebarItem: NSSplitViewItem
    private var sidebarWatch: NSKeyValueObservation?
    /// The hidden sidebar is showing only because the pointer is there.
    private var isPeeking = false
    private let pointer = PointerWatch()
    /// A page's video or other element is filling the window.
    private(set) var videoFills = false
    private var sidebarBeforeVideo = false
    private var wentFullScreenForVideo = false
    /// Tests replace this, as they have no screen to fill.
    var toggleScreen: () -> Void = {}
    private let backItem = NSToolbarItem(itemIdentifier: .back)
    private let forwardItem = NSToolbarItem(itemIdentifier: .forward)
    private var addressTab: UUID?
    private var isClosed = false
    /// Sheets showing, by the tab that asked.
    var sheets: [UUID: [NSWindow]] = [:]
    private var downloadsPopover: NSPopover?

    init(browser: Browser) {
        self.browser = browser
        tabs = TabList(browser: browser)
        let sidebar = NSHostingController(rootView: Sidebar(browser: browser, tabs: tabs))
        sidebar.sizingOptions = []
        sidebarItem = NSSplitViewItem(sidebarWithViewController: sidebar)
        sidebarItem.minimumThickness = 180
        sidebarItem.maximumThickness = 360
        sidebarItem.canCollapse = true

        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 1100, height: 750),
            styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
            backing: .buffered, defer: false)
        super.init(window: window)

        let content = NSSplitViewItem(viewController: pageArea)
        content.minimumThickness = 420
        split.addSplitViewItem(sidebarItem)
        split.addSplitViewItem(content)
        window.contentViewController = split
        window.setContentSize(NSSize(width: 1100, height: 750))
        window.minSize = NSSize(width: 640, height: 400)
        window.isReleasedWhenClosed = false
        window.isRestorable = false
        window.titleVisibility = .hidden
        window.delegate = self

        setUpToolbar(window)
        sidebarItem.isCollapsed = browser.settings.hidesSidebar
        sidebarWatch = sidebarItem.observe(\.isCollapsed) { [weak self] _, _ in
            MainActor.assumeIsolated { self?.sidebarChanged() }
        }

        toggleScreen = { [weak window] in window?.toggleFullScreen(nil) }
        pointer.moved = { [weak self] in self?.pointerMoved(to: $0) }
        split.view.addTrackingArea(
            NSTrackingArea(
                rect: .zero, options: [.mouseMoved, .mouseEnteredAndExited, .activeInKeyWindow, .inVisibleRect],
                owner: pointer, userInfo: nil))

        tabs.onEmpty = { [weak self] in self?.close() }
        tabs.dialogs = self
        pageArea.onRetry = { [weak self] in self?.tabs.selected.reload() }
        pageArea.onSearch = { [weak self] words in
            guard let self else { return }
            tabs.selected.typed = nil
            tabs.selected.open(browser.settings.searchEngine.url(for: words))
        }
        addressBar.onReturn = { [weak self] in self?.go(to: $0) }
        addressBar.onTyping = { [weak self] in self?.suggest($0) }
        addressBar.onArrow = { [weak self] in self?.suggestions.move($0) ?? false }
        addressBar.onEditingEnded = { [weak self] in self?.suggestions.hide() }
        suggestions.onChoose = { [weak self] in self?.choose($0) }
        addressBar.onLeave = { [weak self] in self?.focusPage() }
        addressBar.onReloadOrStop = { [weak self] in self?.reloadOrStop() }
        pageArea.onCloseNotice = { [weak self] in self?.browser.notice = nil }
        pageArea.loadViewIfNeeded()
        pageArea.findBar.onClose = { [weak self] in self?.hideFind() }
        watch()
    }

    required init?(coder: NSCoder) { fatalError("Windows are made in code.") }

    var sidebarIsHidden: Bool { sidebarItem.isCollapsed }

    // MARK: Keeping what's on screen up to date

    /// Refreshes, and again whenever something it read changes.
    private func watch() {
        guard !isClosed else { return }
        withObservationTracking {
            refresh()
        } onChange: { [weak self] in
            Task { @MainActor in self?.watch() }
        }
    }

    func refresh() {
        guard !isClosed, !tabs.tabs.isEmpty else { return }
        let tab = tabs.selected
        backItem.isEnabled = tab.canGoBack
        forwardItem.isEnabled = tab.canGoForward
        if addressTab != tab.id {
            // What was half typed belongs to the tab being left.
            if addressTab != nil {
                addressBar.abandonEditing(in: window)
                pageArea.findBar.clearHighlights()
                pageArea.findBar.isHidden = true
            }
            addressTab = tab.id
        }
        addressBar.show(url: tab.url, connection: tab.connection, isLoading: tab.isLoading, progress: tab.progress)
        show(browser.settings.theme)
        pageArea.show(tab)
        pageArea.show(browser.notice)
        fillWindow(tab.fillsWindow)
        window?.title = tab.title
        showDownloadsButton()
    }

    private func show(_ theme: Theme) {
        window?.appearance = theme.appearance
        window?.titlebarAppearsTransparent = theme != .system
        window?.backgroundColor = theme.background ?? .windowBackgroundColor
        pageArea.color = theme.background
    }

    private func fillWindow(_ fill: Bool) {
        guard fill != videoFills, let window else { return }
        if fill {
            if isPeeking {
                sidebarItem.isCollapsed = true
                isPeeking = false
            }
            sidebarBeforeVideo = sidebarItem.isCollapsed
            videoFills = true
            sidebarItem.isCollapsed = true
            window.toolbar?.isVisible = false
            if !window.styleMask.contains(.fullScreen) {
                wentFullScreenForVideo = true
                toggleScreen()
            }
        } else {
            window.toolbar?.isVisible = true
            sidebarItem.isCollapsed = sidebarBeforeVideo
            videoFills = false
            if wentFullScreenForVideo {
                wentFullScreenForVideo = false
                toggleScreen()
            }
        }
    }

    /// Left with the green button or the menu: the page leaves too.
    func windowDidExitFullScreen(_ notification: Notification) {
        guard videoFills else { return }
        wentFullScreenForVideo = false
        tabs.selected.leaveFullScreen()
    }

    private func sidebarChanged() {
        guard !isPeeking, !videoFills else { return }
        browser.settings.hidesSidebar = sidebarItem.isCollapsed
    }

    // MARK: Actions

    /// Return opens the highlighted suggestion, and otherwise exactly what was typed.
    private func go(to typed: String) {
        let chosen = suggestions.chosen
        suggestions.hide()
        if let chosen {
            open(chosen)
        } else {
            tabs.go(to: typed)
            refresh()
        }
    }

    private func suggest(_ typed: String) {
        let open = browser.windows.flatMap(\.tabs.tabs).compactMap { tab -> (id: UUID, title: String, url: URL)? in
            guard tab !== tabs.selected, let url = tab.url else { return nil }
            return (tab.id, tab.title, url)
        }
        suggestions.show(
            Suggestions.matches(typed, tabs: open, bookmarks: browser.bookmarks.all), under: addressBar)
    }

    /// A click on a suggestion.
    private func choose(_ suggestion: Suggestion) {
        suggestions.hide()
        addressBar.abandonEditing(in: window)
        open(suggestion)
        focusPage()
    }

    private func open(_ suggestion: Suggestion) {
        switch suggestion.kind {
        case .bookmark:
            tabs.selected.open(suggestion.url)
            refresh()
        case .tab(let id):
            for window in browser.windows {
                guard let tab = window.tabs.tabs.first(where: { $0.id == id }) else { continue }
                window.tabs.select(tab)
                window.refresh()
                window.window?.makeKeyAndOrderFront(nil)
            }
        }
    }

    func focusPage() {
        window?.makeFirstResponder(pageArea.shownPage)
    }

    private func reloadOrStop() {
        tabs.selected.isLoading ? tabs.selected.stop() : tabs.selected.reload()
    }

    /// Shows the hidden sidebar while the pointer is at the left edge or over it.
    func pointerMoved(to x: CGFloat) {
        guard !videoFills else { return }
        if isPeeking {
            guard x > max(sidebarItem.viewController.view.frame.width, sidebarItem.minimumThickness) + 20 else { return }
            sidebarItem.isCollapsed = true
            isPeeking = false
        } else if browser.settings.revealsSidebarOnHover, sidebarItem.isCollapsed, x <= 6 {
            isPeeking = true
            sidebarItem.isCollapsed = false
        }
    }

    @objc func toggleSidebar(_ sender: Any?) {
        // Asked for while peeking: keep it open.
        if isPeeking {
            isPeeking = false
            browser.settings.hidesSidebar = false
            return
        }
        let hide = !sidebarItem.isCollapsed
        browser.settings.hidesSidebar = hide
        sidebarItem.animator().isCollapsed = hide
    }

    @objc func focusAddress(_ sender: Any?) {
        window?.makeFirstResponder(addressBar.field)
    }

    @objc func newTab(_ sender: Any?) {
        tabs.open(nil)
        refresh()
        focusAddress(sender)
    }

    @objc func addBookmark(_ sender: Any?) {
        let tab = tabs.selected
        if let url = tab.url { browser.bookmarks.add(title: tab.title, url: url) }
    }

    @objc func closeTab(_ sender: Any?) { tabs.close(tabs.selected) }
    @objc func reopenClosedTab(_ sender: Any?) { browser.reopenTab(in: tabs) }
    @objc func goBack(_ sender: Any?) { tabs.selected.goBack() }
    @objc func goForward(_ sender: Any?) { tabs.selected.goForward() }
    @objc func reloadPage(_ sender: Any?) { tabs.selected.reload() }
    @objc func stopPage(_ sender: Any?) { tabs.selected.stop() }
    @objc func showNextTab(_ sender: Any?) { tabs.selectNext() }
    @objc func showPreviousTab(_ sender: Any?) { tabs.selectPrevious() }

    // MARK: Find, zoom and print

    @objc func showFind(_ sender: Any?) {
        guard tabs.selected.webView != nil else { return }
        pageArea.findBar.isHidden = false
        window?.makeFirstResponder(pageArea.findBar.field)
    }

    @objc func findNext(_ sender: Any?) {
        pageArea.findBar.isHidden ? showFind(sender) : pageArea.findBar.findNext()
    }

    @objc func findPrevious(_ sender: Any?) {
        pageArea.findBar.isHidden ? showFind(sender) : pageArea.findBar.findPrevious()
    }

    private func hideFind() {
        pageArea.findBar.isHidden = true
        focusPage()
    }

    @objc func zoomIn(_ sender: Any?) { zoom { $0 + 0.15 } }
    @objc func zoomOut(_ sender: Any?) { zoom { $0 - 0.15 } }
    @objc func actualSize(_ sender: Any?) { zoom { _ in 1 } }

    private func zoom(_ change: (CGFloat) -> CGFloat) {
        guard let page = tabs.selected.webView else { return }
        page.pageZoom = min(3, max(0.5, change(page.pageZoom)))
    }

    @objc func printPage(_ sender: Any?) {
        guard let page = tabs.selected.webView, let window else { return }
        let operation = page.printOperation(with: .shared)
        // Without a size the pages come out blank.
        operation.view?.frame = page.bounds
        operation.runModal(for: window, delegate: nil, didRun: nil, contextInfo: nil)
    }

    // MARK: Downloads

    /// The button appears with the first download.
    private func showDownloadsButton() {
        guard !browser.downloads.items.isEmpty, let toolbar = window?.toolbar,
            !toolbar.items.contains(where: { $0.itemIdentifier == .downloads })
        else { return }
        toolbar.insertItem(withItemIdentifier: .downloads, at: toolbar.items.count)
    }

    @objc private func showDownloads(_ sender: Any?) {
        guard let item = window?.toolbar?.items.first(where: { $0.itemIdentifier == .downloads }) else { return }
        let popover = NSPopover()
        popover.behavior = .transient
        popover.contentViewController = NSHostingController(rootView: DownloadsView(downloads: browser.downloads))
        popover.show(relativeTo: item)
        downloadsPopover = popover
    }

    // MARK: Window

    func windowWillClose(_ notification: Notification) {
        guard !isClosed else { return }
        isClosed = true
        sidebarWatch = nil
        for tab in tabs.tabs {
            browser.remember(tab)
            tab.discard()
        }
        browser.windows.removeAll { $0 === self }
        // The browser held the last reference; keep one until the window has finished closing.
        DispatchQueue.main.async { _ = self }
    }

    // MARK: Toolbar

    private func setUpToolbar(_ window: NSWindow) {
        style(backItem, symbol: "chevron.left", label: "Back", action: #selector(goBack(_:)))
        style(forwardItem, symbol: "chevron.right", label: "Forward", action: #selector(goForward(_:)))
        let toolbar = NSToolbar(identifier: "browser")
        toolbar.delegate = self
        toolbar.displayMode = .iconOnly
        toolbar.allowsUserCustomization = false
        toolbar.centeredItemIdentifiers = [.address]
        window.toolbarStyle = .unified
        window.toolbar = toolbar
    }

    private func style(_ item: NSToolbarItem, symbol: String, label: String, action: Selector) {
        item.image = NSImage(systemSymbolName: symbol, accessibilityDescription: label)
        item.label = label
        item.toolTip = label
        item.isBordered = true
        item.target = self
        item.action = action
        item.autovalidates = false
    }

    func toolbarDefaultItemIdentifiers(_ toolbar: NSToolbar) -> [NSToolbarItem.Identifier] {
        [.toggleSidebar, .sidebarTrackingSeparator, .back, .forward, .flexibleSpace, .address, .flexibleSpace]
    }

    func toolbarAllowedItemIdentifiers(_ toolbar: NSToolbar) -> [NSToolbarItem.Identifier] {
        toolbarDefaultItemIdentifiers(toolbar) + [.downloads]
    }

    func toolbar(
        _ toolbar: NSToolbar, itemForItemIdentifier identifier: NSToolbarItem.Identifier,
        willBeInsertedIntoToolbar flag: Bool
    ) -> NSToolbarItem? {
        switch identifier {
        case .back:
            return backItem
        case .forward:
            return forwardItem
        case .address:
            let item = NSToolbarItem(itemIdentifier: .address)
            item.view = addressBar
            item.label = "Address"
            item.visibilityPriority = .high
            return item
        case .downloads:
            let item = NSToolbarItem(itemIdentifier: .downloads)
            style(item, symbol: "arrow.down.circle", label: "Downloads", action: #selector(showDownloads(_:)))
            return item
        default:
            return nil
        }
    }
}

/// Hears where the pointer is over a window.
private final class PointerWatch: NSResponder {
    var moved: (CGFloat) -> Void = { _ in }
    override func mouseMoved(with event: NSEvent) { moved(event.locationInWindow.x) }
    override func mouseExited(with event: NSEvent) { moved(event.locationInWindow.x) }
}
