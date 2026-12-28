import Foundation
import Observation
import WebKit

/// What all windows share.
@MainActor
@Observable
final class Browser {
    let folder: URL
    let now: () -> Date
    /// Kept in memory only, so nothing about browsing is written to disk. All pages share it, which is
    /// why signing in to a site works in every tab.
    let dataStore = WKWebsiteDataStore.nonPersistent()

    /// Where bookmarks and settings are saved. The name leaves out "Calm", so that can still change.
    nonisolated static var standardFolder: URL {
        URL.applicationSupportDirectory.appending(path: "io.github.bakedtoken.browser", directoryHint: .isDirectory)
    }

    init(folder: URL, now: @escaping () -> Date = Date.init) {
        self.folder = folder
        self.now = now
    }
}
