import AppKit
import WebKit
import XCTest
@testable import CalmKit

/// Stands in for the person answering a page's questions.
@MainActor
private final class FakeDialogs: PageDialogs {
    private(set) var asked: [(message: String, canStop: Bool)] = []
    private(set) var dismissed = 0
    /// Which question to answer with "don't show more", counting from 1.
    var stopAt: Int?
    var yes = true
    /// Questions are left open, as when nobody clicks.
    var holds = false
    private var held: [CheckedContinuation<Void, Never>] = []

    private func answer(_ message: String, _ canStop: Bool) async -> Bool {
        asked.append((message, canStop))
        let number = asked.count
        if holds { await withCheckedContinuation { held.append($0) } }
        return number == stopAt
    }

    func alert(_ message: String, from site: String, canStop: Bool, tab: UUID) async -> Bool {
        await answer(message, canStop)
    }

    func confirm(_ message: String, from site: String, canStop: Bool, tab: UUID) async -> (yes: Bool, stop: Bool) {
        let stop = await answer(message, canStop)
        return (yes, stop)
    }

    func ask(
        _ question: String, default text: String, from site: String, canStop: Bool, tab: UUID
    ) async -> (text: String?, stop: Bool) {
        let stop = await answer(question, canStop)
        return (text, stop)
    }

    func chooseFiles(several: Bool, folders: Bool, tab: UUID) async -> [URL]? { nil }

    func mayOpenOtherApp(_ name: String, from site: String, tab: UUID) async -> Bool {
        _ = await answer(name, false)
        return yes
    }

    func dismiss(tab: UUID) {
        dismissed += 1
        held.forEach { $0.resume() }
        held = []
    }
}

@MainActor
final class PageDelegateTests: XCTestCase {
    private var browser: Browser!
    private var list: TabList!
    private let dialogs = FakeDialogs()
    private var openedElsewhere: [URL] = []

    override func setUp() async throws {
        browser = Support.browser()
        browser.appName = { _ in "Mail" }
        browser.openElsewhere = { [unowned self] in openedElsewhere.append($0) }
        list = TabList(browser: browser)
        list.dialogs = dialogs
    }

    private func loaded(_ pages: [String: String], title: String) async throws -> (BrowserTab, TestServer) {
        let server = try await TestServer.start(pages)
        let tab = list.open(server.url("/"))
        try await Support.wait { tab.title == title && !tab.isLoading }
        return (tab, server)
    }

    private func run(_ script: String, in tab: BrowserTab) async throws -> Any? {
        try await XCTUnwrap(tab.webView).callAsyncJavaScript(script, contentWorld: .page)
    }

    func testNewWindowLinkOpensATabThatKnowsItsOpener() async throws {
        let (tab, _) = try await loaded(["/": "<title>Home</title>", "/child": "<title>Child</title>"], title: "Home")
        let before = list.tabs.count
        _ = try await run("window.open('/child'); return 1", in: tab)
        try await Support.wait { self.list.tabs.count == before + 1 && self.list.selected.title == "Child" }
        let hasOpener = try await run("return window.opener !== null", in: list.selected)
        XCTAssertEqual(hasOpener as? Bool, true)
        XCTAssertTrue(list.selected.list === list)
    }

    func testCommandClickOpensInTheBackground() {
        XCTAssertTrue(PageDelegate.opensInBackground(.linkActivated, .command, button: 1))
        XCTAssertTrue(PageDelegate.opensInBackground(.linkActivated, [], button: 4))  // the middle button
        XCTAssertFalse(PageDelegate.opensInBackground(.linkActivated, [], button: 1))
        XCTAssertFalse(PageDelegate.opensInBackground(.other, .command, button: 1))
    }

    func testPageCantOpenTabsWithoutAClick() async throws {
        _ = try await loaded(["/": "<script>window.open('/child')</script><title>Tried</title>"], title: "Tried")
        let count = list.tabs.count
        try await Task.sleep(for: .seconds(1))
        XCTAssertEqual(list.tabs.count, count)
    }

    func testSecondDialogOffersToStop() async throws {
        let page = "<title>Home</title>"
        let (tab, server) = try await loaded(["/": page, "/next": "<title>Next</title>"], title: "Home")
        dialogs.stopAt = 2
        _ = try await run("alert(1); alert(2); alert(3); return 1", in: tab)
        XCTAssertEqual(dialogs.asked.map(\.message), ["1", "2"])
        XCTAssertEqual(dialogs.asked.map(\.canStop), [false, true])

        tab.open(server.url("/next"))
        try await Support.wait { tab.title == "Next" && !tab.isLoading }
        _ = try await run("alert(4); return 1", in: tab)
        XCTAssertEqual(dialogs.asked.map(\.message), ["1", "2", "4"])
        XCTAssertEqual(dialogs.asked.last?.canStop, false)
    }

    func testAnswersReachThePage() async throws {
        let (tab, _) = try await loaded(["/": "<title>Home</title>"], title: "Home")
        let answers = try await run("return [confirm('sure?'), prompt('name?', 'Sam')].join()", in: tab)
        XCTAssertEqual(answers as? String, "true,Sam")
    }

    func testClosingATabAnswersItsDialogs() async throws {
        let tab = list.open(nil)
        tab.makePage()
        let delegate = try XCTUnwrap(tab.delegate)
        dialogs.holds = true
        async let answer = delegate.confirm("Leave?", site: "x.example")
        try await Support.wait { !self.dialogs.asked.isEmpty }
        list.close(tab)
        let result = await answer
        XCTAssertFalse(result)
        XCTAssertEqual(dialogs.dismissed, 1)
    }

    func testABackgroundTabWaitsToBeSeenBeforeAsking() async throws {
        let tab = list.open(nil, inBackground: true)
        tab.makePage()
        let delegate = try XCTUnwrap(tab.delegate)
        async let answer = delegate.confirm("Hello?", site: "x.example")
        try await Task.sleep(for: .milliseconds(300))
        XCTAssertEqual(dialogs.asked.count, 0)
        list.select(tab)
        let result = await answer
        XCTAssertTrue(result)
    }

    func testOtherAppsAreAskedAbout() async throws {
        let tab = list.open(nil)
        tab.makePage()
        let delegate = try XCTUnwrap(tab.delegate)
        let mail = URL(string: "mailto:someone@example.com")!

        dialogs.yes = false
        await delegate.openElsewhere(mail, site: "x.example", clicked: true)
        XCTAssertEqual(dialogs.asked.map(\.message), ["Mail"])
        XCTAssertEqual(openedElsewhere, [])
        // Having said no, the person isn't pestered by the page itself.
        await delegate.openElsewhere(mail, site: "x.example", clicked: false)
        XCTAssertEqual(dialogs.asked.count, 1)

        dialogs.yes = true
        await delegate.openElsewhere(mail, site: "x.example", clicked: true)
        XCTAssertEqual(openedElsewhere, [mail])

        for address in ["javascript:alert(1)", "file:///etc/passwd", "https://a.example", "about:blank", "data:text/plain,a"] {
            XCTAssertFalse(PageDelegate.isForAnotherApp(URL(string: address)!), address)
        }
        XCTAssertTrue(PageDelegate.isForAnotherApp(mail))
    }

    func testCameraIsAskedAboutPerSite() {
        XCTAssertEqual(PageDelegate.captureDecision, .prompt)
    }

    func testUnknownSiteIsExplained() async throws {
        let tab = list.open(URL(string: "https://nothing.invalid"))
        try await Support.wait(30) { tab.problem != nil }
        XCTAssertEqual(tab.problem?.title, "Calm can't find nothing.invalid")
        XCTAssertEqual(tab.url?.host(), "nothing.invalid")
        XCTAssertEqual(tab.title, "nothing.invalid")
    }

    func testCrashedPageCanBeReloaded() async throws {
        let (tab, _) = try await loaded(["/": "<title>Home</title>"], title: "Home")
        let page = try XCTUnwrap(tab.webView)
        try XCTUnwrap(tab.delegate).webViewWebContentProcessDidTerminate(page)
        XCTAssertEqual(tab.problem?.title, "This page stopped working")
        tab.reload()
        XCTAssertNil(tab.problem)
        try await Support.wait { tab.title == "Home" && !tab.isLoading }
    }

    func testBackFromAProblemReturnsToThePage() async throws {
        let (tab, _) = try await loaded(["/": "<title>Home</title>"], title: "Home")
        tab.open(URL(string: "https://nothing.invalid")!)
        try await Support.wait(30) { tab.problem != nil }
        XCTAssertTrue(tab.canGoBack)
        tab.goBack()
        XCTAssertNil(tab.problem)
        XCTAssertEqual(tab.title, "Home")
    }

    func testDialogsAreSheetsOnTheWindow() async throws {
        let window = browser.openWindow()
        defer { window.close() }
        let tab = window.tabs.selected.id
        async let stop = window.alert("Hi", from: "x.example", canStop: false, tab: tab)
        try await Support.wait { window.window?.attachedSheet != nil }
        window.dismiss(tab: tab)
        _ = await stop
        try await Support.wait { window.window?.attachedSheet == nil }
    }

    func testOneQuestionAboutOtherAppsAtATime() async throws {
        let tab = list.open(nil)
        tab.makePage()
        let delegate = try XCTUnwrap(tab.delegate)
        let mail = URL(string: "mailto:someone@example.com")!
        dialogs.holds = true
        Task { await delegate.openElsewhere(mail, site: "x.example", clicked: true) }
        try await Support.wait { self.dialogs.asked.count == 1 }
        Task { await delegate.openElsewhere(mail, site: "x.example", clicked: true) }
        try await Task.sleep(for: .milliseconds(300))
        XCTAssertEqual(dialogs.asked.count, 1)
        list.close(tab)
    }

    func testAScriptsClickDoesntUndoARefusal() async throws {
        let (tab, _) = try await loaded(
            ["/": "<title>Home</title><a href='mailto:someone@example.com'>Mail</a>"], title: "Home")
        dialogs.yes = false
        _ = try await run("document.querySelector('a').click(); return 1", in: tab)
        try await Support.wait { self.dialogs.asked.count == 1 }
        try await Task.sleep(for: .milliseconds(300))
        _ = try await run("document.querySelector('a').click(); return 1", in: tab)
        try await Task.sleep(for: .seconds(1))
        XCTAssertEqual(dialogs.asked.count, 1)
    }

    func testAPageThatReloadsItselfCanStillBeStopped() async throws {
        dialogs.stopAt = 2
        let server = try await TestServer.start(["/": "<script>alert('again'); location.reload()</script>"])
        let tab = list.open(server.url("/"))
        try await Support.wait { self.dialogs.asked.count >= 2 }
        try await Task.sleep(for: .seconds(1))
        XCTAssertEqual(dialogs.asked.map(\.canStop), [false, true])
        list.close(tab)
    }

    func testOneClickOpensOneTab() async throws {
        let (tab, _) = try await loaded(["/": "<title>Home</title>", "/child": "<title>Child</title>"], title: "Home")
        let before = list.tabs.count
        _ = try await run("for (let i = 0; i < 5; i++) window.open('/child'); return 1", in: tab)
        try await Task.sleep(for: .seconds(1))
        XCTAssertEqual(list.tabs.count, before + 1)
    }

    func testClosingTakesDownEverySheetOfATab() async throws {
        let window = browser.openWindow()
        defer { window.close() }
        let tab = window.tabs.selected.id
        var answered = 0
        Task {
            _ = await window.mayOpenOtherApp("Mail", from: "x.example", tab: tab)
            answered += 1
        }
        Task {
            _ = await window.alert("Hi", from: "x.example", canStop: false, tab: tab)
            answered += 1
        }
        try await Support.wait { window.window?.attachedSheet != nil }
        try await Task.sleep(for: .milliseconds(500))
        window.dismiss(tab: tab)
        try await Support.wait { answered == 2 }
    }
}
