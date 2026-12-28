import Foundation
import Observation
import WebKit

/// A line shown above the page, such as a problem with saving.
struct Notice: Equatable {
    let text: String
    var file: URL? = nil
}

/// What all windows share.
@MainActor
@Observable
final class Browser {
    let folder: URL
    let now: () -> Date
    /// Kept in memory only, so nothing about browsing is written to disk. All pages share it, which is
    /// why signing in to a site works in every tab.
    let dataStore = WKWebsiteDataStore.nonPersistent()
    let bookmarks: Bookmarks
    var settings: Settings {
        didSet { if settings != oldValue { saveSettings() } }
    }
    var notice: Notice?
    @ObservationIgnored var windows: [BrowserWindowController] = []
    /// Newest last. Only in memory.
    @ObservationIgnored var closedTabs: [ClosedTab] = []

    @ObservationIgnored private let settingsFile: SavedFile<Settings>

    /// Where bookmarks and settings are saved. The name leaves out "Calm", so that can still change.
    nonisolated static var standardFolder: URL {
        URL.applicationSupportDirectory.appending(path: "io.github.bakedtoken.browser", directoryHint: .isDirectory)
    }

    init(folder: URL, now: @escaping () -> Date = Date.init) {
        self.folder = folder
        self.now = now
        settingsFile = SavedFile(folder.appending(path: "Settings.json"), empty: Settings())
        let loaded = settingsFile.load()
        settings = loaded.value
        bookmarks = Bookmarks(folder: folder)

        if let file = bookmarks.damaged {
            notice = Notice(text: Self.damaged("bookmarks"), file: file)
        } else if let file = loaded.setAside {
            notice = Notice(text: Self.damaged("settings"), file: file)
        }
        bookmarks.report = { [weak self] in self?.notice = $0 }
    }

    private static func damaged(_ what: String) -> String {
        "Your \(what) file was damaged, so Calm started a new one. The old file is still in its folder."
    }

    private func saveSettings() {
        do {
            try settingsFile.save(settings)
        } catch {
            notice = Notice(text: "Settings couldn't be saved. Check that your disk isn't full.")
        }
    }
}
