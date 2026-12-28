import XCTest
@testable import CalmKit

@MainActor
final class BookmarksTests: XCTestCase {
    private var folder: URL!
    private var browser: Browser!
    private let tea = URL(string: "https://tea.example/green")!
    private let rice = URL(string: "https://rice.example")!

    override func setUp() async throws {
        folder = Support.newFolder()
        browser = Support.browser(folder: folder)
    }

    override func tearDown() async throws {
        try? FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: folder.path)
    }

    private func names(_ items: [BookmarkItem]) -> [String] {
        items.map {
            switch $0 {
            case .bookmark(let bookmark): bookmark.title
            case .folder(let folder): "\(folder.name)(\(folder.bookmarks.map(\.title).joined(separator: ",")))"
            }
        }
    }

    func testFailedSaveKeepsBookmarksAndSaysSo() throws {
        try FileManager.default.setAttributes([.posixPermissions: 0o500], ofItemAtPath: folder.path)
        browser.bookmarks.add(title: "Tea", url: tea)
        XCTAssertEqual(browser.bookmarks.items.count, 1)
        XCTAssertEqual(browser.notice?.text, "Bookmarks couldn't be saved. Check that your disk isn't full.")
    }

    func testBookmarksSurviveARestart() {
        browser.bookmarks.add(title: "Tea", url: tea)
        browser.bookmarks.addFolder(named: "Food")
        let again = Support.browser(folder: folder)
        XCTAssertEqual(again.bookmarks.items, browser.bookmarks.items)
        XCTAssertNil(again.notice)
    }

    func testDamagedBookmarksAreSaidOutLoud() throws {
        try Data("{oops".utf8).write(to: folder.appending(path: "Bookmarks.json"))
        let again = Support.browser(folder: folder)
        XCTAssertEqual(again.bookmarks.items, [])
        XCTAssertEqual(
            again.notice?.text,
            "Your bookmarks file was damaged, so Calm started a new one. The old file is still in its folder.")
        XCTAssertNotNil(again.notice?.file)
    }

    func testSettingsAreSaved() {
        browser.settings.searchEngine = .brave
        XCTAssertEqual(Support.browser(folder: folder).settings.searchEngine, .brave)
    }

    func testFileIsReadable() throws {
        browser.bookmarks.add(title: "Tea", url: tea)
        let text = try String(contentsOf: folder.appending(path: "Bookmarks.json"), encoding: .utf8)
        XCTAssertTrue(text.contains("\"title\" : \"Tea\""), text)
        XCTAssertTrue(text.contains("\"https://tea.example/green\""), text)
        XCTAssertTrue(text.contains("\n"), text)
    }

    func testAddingAPageTwiceKeepsOne() {
        browser.bookmarks.add(title: "Tea", url: tea)
        browser.bookmarks.add(title: "Tea again", url: tea)
        XCTAssertEqual(names(browser.bookmarks.items), ["Tea"])
        XCTAssertTrue(browser.bookmarks.contains(tea))
        XCTAssertFalse(browser.bookmarks.contains(rice))
    }

    func testRename() {
        browser.bookmarks.add(title: "Tea", url: tea)
        browser.bookmarks.addFolder(named: "Food")
        browser.bookmarks.rename(browser.bookmarks.items[0].id, to: "Green")
        browser.bookmarks.rename(browser.bookmarks.items[1].id, to: "Meals")
        XCTAssertEqual(names(browser.bookmarks.items), ["Green", "Meals()"])
    }

    func testMoveIntoAndOutOfAFolder() {
        browser.bookmarks.add(title: "Tea", url: tea)
        browser.bookmarks.add(title: "Rice", url: rice)
        browser.bookmarks.addFolder(named: "Food")
        let ids = browser.bookmarks.items.map(\.id)

        browser.bookmarks.move(ids[0], toFolder: ids[2], at: 0)
        browser.bookmarks.move(ids[1], toFolder: ids[2], at: 0)
        XCTAssertEqual(names(browser.bookmarks.items), ["Food(Rice,Tea)"])

        browser.bookmarks.move(ids[0], toFolder: nil, at: 0)
        XCTAssertEqual(names(browser.bookmarks.items), ["Tea", "Food(Rice)"])

        browser.bookmarks.move(ids[2], toFolder: nil, at: 0)
        XCTAssertEqual(names(browser.bookmarks.items), ["Food(Rice)", "Tea"])
    }

    func testAFolderCantGoIntoAFolder() {
        browser.bookmarks.addFolder(named: "One")
        browser.bookmarks.addFolder(named: "Two")
        let ids = browser.bookmarks.items.map(\.id)
        browser.bookmarks.move(ids[1], toFolder: ids[0], at: 0)
        XCTAssertEqual(names(browser.bookmarks.items), ["One()", "Two()"])
    }

    func testDeletingAFolderDeletesItsBookmarks() {
        browser.bookmarks.add(title: "Tea", url: tea)
        browser.bookmarks.addFolder(named: "Food")
        let ids = browser.bookmarks.items.map(\.id)
        browser.bookmarks.move(ids[0], toFolder: ids[1], at: 0)
        browser.bookmarks.delete(ids[1])
        XCTAssertEqual(browser.bookmarks.items, [])
        XCTAssertFalse(browser.bookmarks.contains(tea))
    }
}
