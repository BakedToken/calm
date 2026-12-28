import XCTest
@testable import CalmKit

final class SavedFileTests: XCTestCase {
    private var folder: URL!
    private var url: URL { folder.appending(path: "Settings.json") }

    override func setUp() {
        folder = FileManager.default.temporaryDirectory.appending(path: "calm-files-\(UUID().uuidString)")
        try! FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    }

    private func contents(of file: URL?) throws -> String {
        try String(contentsOf: XCTUnwrap(file), encoding: .utf8)
    }

    func testDamagedFileIsKeptAside() throws {
        try Data("{oops".utf8).write(to: url)
        let (value, setAside) = SavedFile(url, empty: Settings()).load()
        XCTAssertEqual(value, Settings())
        XCTAssertEqual(try contents(of: setAside), "{oops")
        XCTAssertFalse(FileManager.default.fileExists(atPath: url.path))
        XCTAssertTrue(try XCTUnwrap(setAside).lastPathComponent.hasPrefix("Settings (damaged "))
    }

    func testSecondDamagedFileDoesntReplaceTheFirst() throws {
        try Data("first".utf8).write(to: url)
        let first = SavedFile(url, empty: Settings()).load().setAside
        try Data("second".utf8).write(to: url)
        let second = SavedFile(url, empty: Settings()).load().setAside
        XCTAssertNotEqual(first, second)
        XCTAssertEqual(try contents(of: first), "first")
        XCTAssertEqual(try contents(of: second), "second")
    }

    /// A file damaged while Calm is running is kept too.
    func testSavingKeepsADamagedFile() throws {
        try Data("{oops".utf8).write(to: url)
        try SavedFile(url, empty: Settings()).save(Settings())
        let others = try FileManager.default.contentsOfDirectory(atPath: folder.path).filter { $0 != "Settings.json" }
        XCTAssertEqual(others.count, 1)
        XCTAssertEqual(try contents(of: folder.appending(path: others.first ?? "")), "{oops")
    }

    func testMissingFileIsNotDamage() {
        XCTAssertNil(SavedFile(url, empty: Settings()).load().setAside)
    }

    func testOlderFileGetsNewDefaults() throws {
        try Data(#"{"closesOldTabs": false}"#.utf8).write(to: url)
        let value = SavedFile(url, empty: Settings()).load().value
        XCTAssertEqual(value, Settings(closesOldTabs: false))
    }
}
