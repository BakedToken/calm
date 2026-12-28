import Foundation
import Observation
import WebKit

/// The tabs of one window.
@MainActor
@Observable
final class TabList {
    private(set) var tabs: [BrowserTab] = []
    private(set) var selected: BrowserTab
    /// Called when the last tab is closed.
    @ObservationIgnored var onEmpty: () -> Void = {}
    @ObservationIgnored let browser: Browser
    /// Who answers what pages ask.
    @ObservationIgnored weak var dialogs: (any PageDialogs)?

    init(browser: Browser) {
        self.browser = browser
        let first = BrowserTab(browser: browser)
        selected = first
        tabs = [first]
        first.list = self
    }

    /// Opens a tab, blank if there's no address. A tab a page asked for gets `configuration`, and
    /// WebKit then fills it itself.
    @discardableResult
    func open(_ url: URL?, inBackground: Bool = false, configuration: WKWebViewConfiguration? = nil) -> BrowserTab {
        let tab = BrowserTab(browser: browser)
        tab.list = self
        if inBackground || configuration != nil, let index = index(of: selected) {
            tabs.insert(tab, at: index + 1)
        } else {
            tabs.append(tab)
        }
        if let configuration {
            tab.makePage(configuration)
        } else if let url {
            tab.open(url)
        }
        if !inBackground { select(tab) }
        return tab
    }

    func close(_ tab: BrowserTab) {
        guard let index = index(of: tab) else { return }
        browser.remember(tab)
        tabs.remove(at: index)
        tab.discard()
        if tabs.isEmpty {
            onEmpty()
        } else if tab === selected {
            selected = tabs[min(index, tabs.count - 1)]
            selected.lastSeen = browser.now()
            selected.shown()
        }
    }

    func select(_ tab: BrowserTab) {
        guard tab !== selected, index(of: tab) != nil else { return }
        selected.lastSeen = browser.now()
        selected = tab
        tab.lastSeen = browser.now()
        tab.shown()
    }

    func selectNext() { step(1) }
    func selectPrevious() { step(-1) }

    /// Opens or searches for what was typed, in the current tab.
    func go(to typed: String) {
        switch AddressInput(typed) {
        case .nothing:
            break
        case .address(let url):
            selected.typed = typed.trimmingCharacters(in: .whitespacesAndNewlines)
            selected.open(url)
        case .search(let words):
            selected.typed = nil
            selected.open(browser.settings.searchEngine.url(for: words))
        }
    }

    private func index(of tab: BrowserTab) -> Int? {
        tabs.firstIndex { $0 === tab }
    }

    private func step(_ direction: Int) {
        guard let index = index(of: selected) else { return }
        select(tabs[(index + direction + tabs.count) % tabs.count])
    }
}
