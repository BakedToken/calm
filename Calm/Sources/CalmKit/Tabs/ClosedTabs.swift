import Foundation
import WebKit

/// A tab that was closed, kept in memory until Calm quits.
struct ClosedTab {
    let url: URL
    let title: String
    let state: Any?
}

extension Browser {
    func remember(_ tab: BrowserTab) {
        guard let url = tab.url, ["http", "https", "file"].contains(url.scheme) else { return }
        closedTabs.append(ClosedTab(url: url, title: tab.title, state: tab.webView?.interactionState))
        if closedTabs.count > 50 { closedTabs.removeFirst() }
    }

    func reopenTab(in list: TabList) {
        guard let closed = closedTabs.popLast() else { return }
        list.open(nil).restore(closed)
    }
}
