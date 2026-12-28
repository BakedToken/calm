import Foundation
@testable import CalmKit

@MainActor
enum Support {
    /// Every browser made so far. WebKit stops the program when its processes are thrown away while
    /// they're in use. The app keeps its browser until it quits, so the tests do too.
    private static var browsers: [Browser] = []

    static func browser(folder: URL = newFolder(), now: @escaping () -> Date = Date.init) -> Browser {
        let browser = Browser(folder: folder, now: now)
        browsers.append(browser)
        return browser
    }

    nonisolated static func newFolder() -> URL {
        let folder = FileManager.default.temporaryDirectory.appending(path: "calm-tests-\(UUID().uuidString)")
        try! FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder
    }
}
