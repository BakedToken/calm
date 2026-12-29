import AppKit
import WebKit
import XCTest
@testable import CalmKit

@MainActor
final class OldTabsTests: XCTestCase {
    private final class Clock {
        var now = Date(timeIntervalSince1970: 1_800_000_000)
    }

    /// Acts as if it's in front, so the page in it takes key presses.
    private final class FocusedWindow: NSWindow {
        override var isKeyWindow: Bool { true }
        override var occlusionState: NSWindow.OcclusionState { .visible }
    }

    private let clock = Clock()
    private var browser: Browser!
    private var window: BrowserWindowController!
    private var others: [NSWindow] = []
    private let hours = 3600.0

    override func setUp() async throws {
        browser = Support.browser(now: { [clock] in clock.now })
        window = browser.openWindow()
    }

    override func tearDown() async throws {
        others.forEach { $0.close() }
        browser.windows.forEach { $0.close() }
    }

    private var tabs: TabList { window.tabs }
    private func background(_ url: URL? = nil) -> BrowserTab { tabs.open(url, inBackground: true) }
    private func isOpen(_ tab: BrowserTab) -> Bool { tabs.tabs.contains { $0 === tab } }

    /// Loads a page in a background tab and puts it where it can be typed into.
    private func typingPage(_ html: String) async throws -> (BrowserTab, PageWebView, NSWindow, TestServer) {
        let server = try await TestServer.start(["/": html, "/next": "<title>Next</title>"])
        let tab = background(server.url("/"))
        let page = try XCTUnwrap(tab.webView)
        let holder = FocusedWindow(
            contentRect: NSRect(x: 0, y: 0, width: 400, height: 300), styleMask: [.titled],
            backing: .buffered, defer: false)
        holder.isReleasedWhenClosed = false
        holder.contentView = page
        holder.makeKeyAndOrderFront(nil)
        holder.makeFirstResponder(page)
        others.append(holder)
        try await Support.wait { tab.title == "Form" && !tab.isLoading }
        _ = try await page.callAsyncJavaScript(
            "document.querySelector('input').focus(); return 1", contentWorld: .page)
        return (tab, page, holder, server)
    }

    private func press(_ character: String, _ page: WKWebView, _ window: NSWindow) throws {
        for type in [NSEvent.EventType.keyDown, .keyUp] {
            let event = try XCTUnwrap(
                NSEvent.keyEvent(
                    with: type, location: .zero, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
                    windowNumber: window.windowNumber, context: nil, characters: character,
                    charactersIgnoringModifiers: character, isARepeat: false, keyCode: 0))
            type == .keyDown ? page.keyDown(with: event) : page.keyUp(with: event)
        }
    }

    func testClosesAfterTwelveHours() async {
        let old = background(), newer = background()
        old.lastSeen = clock.now - (12 * hours + 60)
        newer.lastSeen = clock.now - (12 * hours - 60)
        await OldTabs.close(in: browser)
        XCTAssertFalse(isOpen(old))
        XCTAssertTrue(isOpen(newer))
    }

    func testTabOnScreenStays() async {
        let second = browser.openWindow()
        clock.now += 72 * hours
        await OldTabs.close(in: browser)
        XCTAssertEqual(window.tabs.tabs.count, 1)
        XCTAssertEqual(second.tabs.tabs.count, 1)
    }

    func testClockSetBackClosesNothing() async {
        let tab = background()
        tab.lastSeen = clock.now + 100 * hours
        await OldTabs.close(in: browser)
        XCTAssertTrue(isOpen(tab))
    }

    func testSwitchedOffClosesNothing() async {
        browser.settings.closesOldTabs = false
        let tab = background()
        clock.now += 72 * hours
        await OldTabs.close(in: browser)
        XCTAssertTrue(isOpen(tab))
    }

    func testTabPlayingSoundStays() async throws {
        let server = try await TestServer.start(["/": """
            <title>Sound</title><script>
            const rate = 8000, length = rate * 2, bytes = new Uint8Array(44 + length), data = new DataView(bytes.buffer);
            const text = (at, words) => [...words].forEach((c, i) => bytes[at + i] = c.charCodeAt(0));
            text(0, 'RIFF'); data.setUint32(4, 36 + length, true); text(8, 'WAVEfmt ');
            data.setUint32(16, 16, true); data.setUint16(20, 1, true); data.setUint16(22, 1, true);
            data.setUint32(24, rate, true); data.setUint32(28, rate, true); data.setUint16(32, 1, true);
            data.setUint16(34, 8, true); text(36, 'data'); data.setUint32(40, length, true);
            for (let i = 0; i < length; i++) bytes[44 + i] = 128 + Math.round(40 * Math.sin(i / 3));
            const sound = new Audio(URL.createObjectURL(new Blob([bytes], { type: 'audio/wav' })));
            sound.loop = true;
            sound.play().then(() => document.title = 'Playing', error => document.title = 'Blocked ' + error);
            </script>
            """])
        let first = tabs.selected
        let tab = background(server.url("/"))
        // WebKit loads no sound until the page has been in a window, so it's looked at first.
        tabs.select(tab)
        do {
            try await Support.wait { tab.title.hasPrefix("Playing") || tab.title.hasPrefix("Blocked") }
        } catch {
            let state = try? await tab.webView?.callAsyncJavaScript(
                """
                return [document.title, document.visibilityState, sound.paused, sound.readyState,
                    sound.networkState, sound.error && sound.error.code].join(' ')
                """, contentWorld: .page)
            XCTFail("Sound page: \(String(describing: state))")
            throw error
        }
        XCTAssertEqual(tab.title, "Playing")
        var playing = false
        for _ in 0..<100 where !playing {
            playing = await tab.isPlayingSound()
            if !playing { try await Task.sleep(for: .milliseconds(100)) }
        }
        XCTAssertTrue(playing)
        tabs.select(first)
        try await Support.wait { tab.webView?.window == nil }
        clock.now += 13 * hours
        await OldTabs.close(in: browser)
        XCTAssertTrue(isOpen(tab))
    }

    func testTabWithTypingStays() async throws {
        let (tab, page, holder, _) = try await typingPage("<title>Form</title><input>")
        try press("a", page, holder)
        try await Support.wait { tab.hasTyping }

        let (scripted, _, _, _) = try await typingPage("""
            <title>Form</title><input><script>
            addEventListener('load', () => {
              const field = document.querySelector('input');
              field.value = 'set by the page';
              field.dispatchEvent(new Event('input', { bubbles: true }));
            });
            </script>
            """)
        try await Task.sleep(for: .seconds(1))
        XCTAssertFalse(scripted.hasTyping)

        clock.now += 13 * hours
        await OldTabs.close(in: browser)
        XCTAssertTrue(isOpen(tab))
        XCTAssertFalse(isOpen(scripted))
    }

    func testTypingIsForgottenOnANewPage() async throws {
        let (tab, page, holder, server) = try await typingPage("<title>Form</title><input>")
        try press("a", page, holder)
        try await Support.wait { tab.hasTyping }
        tab.open(server.url("/next"))
        try await Support.wait { tab.title == "Next" }
        XCTAssertFalse(tab.hasTyping)
    }

    func testClosedTabCanBeReopened() async {
        let tab = background(URL(string: "http://127.0.0.1:9/old")!)
        clock.now += 13 * hours
        await OldTabs.close(in: browser)
        XCTAssertFalse(isOpen(tab))
        XCTAssertEqual(browser.closedTabs.last?.url, URL(string: "http://127.0.0.1:9/old"))
    }

    func testTimeIsCountedWhateverTheClockSays() {
        var passed = Duration.zero
        let start = Date(timeIntervalSince1970: 1000)
        let now = Browser.steadyNow(from: start, elapsed: { passed })
        XCTAssertEqual(now(), start)
        passed = .seconds(90.5)
        XCTAssertEqual(now(), start + 90.5)
    }
}
