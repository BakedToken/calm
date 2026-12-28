import XCTest
@testable import CalmKit

@MainActor
final class DownloadsTests: XCTestCase {
    func testDownloadNames() throws {
        let folder = Support.newFolder()
        try Data().write(to: folder.appending(path: "report.pdf"))
        func name(_ suggested: String) -> String {
            let file = Downloads.safeName(suggested, in: folder)
            XCTAssertEqual(file.deletingLastPathComponent().standardizedFileURL.path, folder.standardizedFileURL.path)
            return file.lastPathComponent
        }
        XCTAssertEqual(name("../../.zshrc"), "zshrc")
        XCTAssertEqual(name("report.pdf"), "report 2.pdf")
        XCTAssertEqual(name(""), "Download")
        XCTAssertEqual(name(".."), "Download")
        XCTAssertEqual(name("a/b:c.txt"), "a-b-c.txt")
        XCTAssertEqual(name("two\nlines.txt"), "twolines.txt")
        // A hidden mark that turns text around would make an app look like a PDF.
        XCTAssertEqual(name("invoice\u{202E}fdp.app"), "invoicefdp.app")
        XCTAssertEqual(name("\u{2067}a\u{2069}.txt"), "a.txt")
        XCTAssertLessThanOrEqual(name(String(repeating: "é", count: 400) + ".pdf").utf8.count, 240)
        XCTAssertTrue(name(String(repeating: "a", count: 400) + ".pdf").hasSuffix(".pdf"))
        XCTAssertEqual(Downloads.safeName("x.txt", in: folder, taken: ["X.TXT"]).lastPathComponent, "x 2.txt")
    }

    func testDownloadIsMarkedAsFromTheInternet() async throws {
        let server = try await TestServer.start(
            [:], files: ["/file": .init(
                body: "hello",
                headers: ["Content-Type: application/octet-stream", "Content-Disposition: attachment; filename=\"note.txt\""])])
        let browser = Support.browser()
        browser.downloads.folder = Support.newFolder()
        let list = TabList(browser: browser)
        let tab = list.open(server.url("/file"))
        try await Support.wait(30) { browser.downloads.items.first?.state == .done }

        let file = try XCTUnwrap(browser.downloads.items.first?.file)
        XCTAssertEqual(file.lastPathComponent, "note.txt")
        XCTAssertEqual(try String(contentsOf: file, encoding: .utf8), "hello")
        XCTAssertGreaterThan(getxattr(file.path, "com.apple.quarantine", nil, 0, 0, 0), 0)
        // Where it came from isn't written down.
        XCTAssertEqual(getxattr(file.path, "com.apple.metadata:kMDItemWhereFroms", nil, 0, 0, 0), -1)
        XCTAssertNil(tab.problem)
    }

    func testButtonAppearsWithTheFirstDownload() async throws {
        let server = try await TestServer.start(
            [:], files: ["/file": .init(body: "hello", headers: ["Content-Type: application/octet-stream"])])
        let browser = Support.browser()
        browser.downloads.folder = Support.newFolder()
        let window = browser.openWindow()
        defer { window.close() }
        func hasButton() -> Bool {
            window.window?.toolbar?.items.contains { $0.itemIdentifier == .downloads } == true
        }
        XCTAssertFalse(hasButton())
        window.tabs.selected.open(server.url("/file"))
        try await Support.wait(30) { hasButton() }
    }
}
