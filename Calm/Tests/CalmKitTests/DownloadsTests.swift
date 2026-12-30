import AppKit
import WebKit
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

    /// Stands in for WebKit's "Open Link in New Window" item.
    @MainActor
    private final class Opener: NSObject {
        let page: WKWebView
        init(_ page: WKWebView) { self.page = page }
        @objc func open() { page.evaluateJavaScript("window.open('/file'); 1", completionHandler: nil) }
    }

    /// WebKit's own right-click download items do nothing in an app like this.
    func testRightClickDownload() async throws {
        let server = try await TestServer.start(
            ["/": "<title>Page</title>"], files: ["/file": .init(body: "hello", headers: ["Content-Type: text/plain"])])
        let browser = Support.browser()
        browser.downloads.folder = Support.newFolder()
        let list = TabList(browser: browser)
        let tab = list.open(server.url("/"))
        try await Support.wait(30) { tab.title == "Page" }
        let page = try XCTUnwrap(tab.webView)
        let opener = Opener(page)
        let open = NSMenuItem(title: "Open Link in New Window", action: #selector(Opener.open), keyEquivalent: "")
        open.target = opener
        open.identifier = .init("WKMenuItemIdentifierOpenLinkInNewWindow")
        let download = NSMenuItem(title: "Download Linked File", action: nil, keyEquivalent: "")
        download.identifier = .init("WKMenuItemIdentifierDownloadLinkedFile")
        let menu = NSMenu()
        menu.autoenablesItems = false
        menu.addItem(open)
        menu.addItem(download)
        let click = try XCTUnwrap(
            NSEvent.mouseEvent(
                with: .rightMouseDown, location: .zero, modifierFlags: [], timestamp: 0, windowNumber: 0,
                context: nil, eventNumber: 0, clickCount: 1, pressure: 1))
        let tabsBefore = list.tabs.count

        page.willOpenMenu(menu, with: click)
        menu.performActionForItem(at: 1)

        try await Support.wait(30) { browser.downloads.items.first?.state == .done }
        let file = try XCTUnwrap(browser.downloads.items.first?.file)
        XCTAssertEqual(try String(contentsOf: file, encoding: .utf8), "hello")
        XCTAssertEqual(list.tabs.count, tabsBefore)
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
