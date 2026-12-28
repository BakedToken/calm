import AppKit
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
    let downloads = Downloads()
    /// The app that would open an address Calm can't, and the way to hand it over. Tests replace these.
    @ObservationIgnored var appName: (URL) -> String? = { url in
        NSWorkspace.shared.urlForApplication(toOpen: url).map { FileManager.default.displayName(atPath: $0.path) }
    }
    @ObservationIgnored var openElsewhere: (URL) -> Void = { NSWorkspace.shared.open($0) }
    var settings: Settings {
        didSet { if settings != oldValue { saveSettings() } }
    }
    var notice: Notice?
    @ObservationIgnored var settingsWindow: SettingsWindow?
    @ObservationIgnored var windows: [BrowserWindowController] = []
    /// Newest last. Only in memory.
    @ObservationIgnored var closedTabs: [ClosedTab] = []

    @ObservationIgnored private let settingsFile: SavedFile<Settings>

    /// Where bookmarks and settings are saved. The name leaves out "Calm", so that can still change.
    nonisolated static var standardFolder: URL {
        URL.applicationSupportDirectory.appending(path: "io.github.bakedtoken.browser", directoryHint: .isDirectory)
    }

    /// When Calm opened, plus the time since. It goes on while the Mac sleeps, and changing the Mac's
    /// clock doesn't move it, so no tab grows old all at once. Nothing saved depends on it.
    nonisolated static func steadyNow(from start: Date = Date(), elapsed: (() -> Duration)? = nil) -> () -> Date {
        let clock = ContinuousClock()
        let began = clock.now
        return {
            let passed = (elapsed?() ?? began.duration(to: clock.now)).components
            return start.addingTimeInterval(Double(passed.seconds) + Double(passed.attoseconds) / 1e18)
        }
    }

    init(folder: URL, now: @escaping () -> Date = Browser.steadyNow()) {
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
