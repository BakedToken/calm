import Foundation
import XCTest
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

    /// Waits for something a page or WebKit does in its own time.
    static func wait(
        _ seconds: Double = 10, file: StaticString = #filePath, line: UInt = #line,
        until condition: @MainActor () -> Bool
    ) async throws {
        let end = Date().addingTimeInterval(seconds)
        while !condition() {
            if Date() > end {
                XCTFail("Still waiting after \(seconds) seconds", file: file, line: line)
                throw CancellationError()
            }
            try await Task.sleep(for: .milliseconds(50))
        }
    }

    nonisolated static func newFolder() -> URL {
        let folder = FileManager.default.temporaryDirectory.appending(path: "calm-tests-\(UUID().uuidString)")
        try! FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder
    }
}
