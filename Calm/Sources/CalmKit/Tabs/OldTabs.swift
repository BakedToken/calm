import Foundation

/// Tabs that haven't been looked at for 12 hours close by themselves.
@MainActor
enum OldTabs {
    static let limit: TimeInterval = 12 * 60 * 60

    static func close(in browser: Browser) async {
        for window in browser.windows {
            for tab in window.tabs.tabs where isOld(tab, in: window.tabs, browser) {
                if await tab.isPlayingSound() { continue }
                // The page took a moment to answer, so look again.
                if isOld(tab, in: window.tabs, browser) { window.tabs.close(tab) }
            }
        }
    }

    /// Never the tab on screen, nor one with something typed into it. A clock set back makes tabs
    /// look newer, so it closes nothing.
    private static func isOld(_ tab: BrowserTab, in list: TabList, _ browser: Browser) -> Bool {
        browser.settings.closesOldTabs && tab !== list.selected && list.tabs.contains { $0 === tab }
            && !tab.hasTyping && browser.now().timeIntervalSince(tab.lastSeen) > limit
    }
}
