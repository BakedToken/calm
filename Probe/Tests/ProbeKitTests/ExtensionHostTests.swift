import AppKit
import WebKit
import XCTest
@testable import ProbeKit

/// Loads the real Bramble extension and checks that a web page can reach it.
/// These need Probe/Extensions/Bramble, which Probe/scripts/build-bramble.sh makes.
@MainActor
final class ExtensionHostTests: XCTestCase {
    /// Every host made so far. WebKit stops the program when its processes are thrown away while an
    /// extension is still loaded. The app keeps its host until it quits, so the tests do too.
    private static var hosts: [ExtensionHost] = []

    /// Pages in a window aren't slowed down the way hidden ones are.
    private var windows: [NSWindow] = []

    override func tearDown() async throws {
        windows.forEach { $0.close() }
        windows = []
    }

    func testLoadsWithoutErrors() async throws {
        let host = try await loadedHost()
        let context = try XCTUnwrap(host.context)

        try await context.loadBackgroundContent()

        XCTAssertTrue(context.isLoaded)
        XCTAssertEqual(context.errors.map(\.localizedDescription), [])
        XCTAssertEqual(context.baseURL.scheme, "safari-web-extension")
    }

    func testPasskeyCallsAreReplaced() async throws {
        let host = try await loadedHost()
        let page = try await openPage(in: host)

        let isNative = try await page.callAsyncJavaScript(
            "return CredentialsContainer.prototype.create.toString().includes('[native code]')",
            contentWorld: .page)

        XCTAssertEqual(isNative as? Bool, false)
    }

    /// From the page, through Bramble's scripts, to its background and back.
    func testBackgroundAnswersThePage() async throws {
        let host = try await loadedHost()
        let page = try await openPage(in: host)
        let settings = try await openExtensionPage("options.html", in: host)

        let before = try await passkeysAvailable(in: page)
        XCTAssertEqual(before, false, "Bramble's passkeys are off until switched on")

        try await switchOnPasskeys(from: settings)

        let after = try await passkeysAvailable(in: page)
        XCTAssertEqual(after, true)
    }

    /// macOS puts an extension's background to sleep after 30 seconds, even while it waits for someone
    /// to click. A passkey card left open for longer would then do nothing.
    func testBackgroundStaysAwake() async throws {
        let host = try await loadedHost()
        let page = try await openPage(in: host)
        // This switch isn't saved, only remembered, so Bramble forgets it if it goes to sleep.
        try await switchOnPasskeys(from: openExtensionPage("options.html", in: host))
        windows.removeLast().close()

        try await Task.sleep(for: .seconds(45))

        let stillOn = try await passkeysAvailable(in: page)
        XCTAssertEqual(stillOn, true)
    }

    /// The screen where the vault is made and unlocked.
    func testBrambleScreenAppears() async throws {
        let host = try await loadedHost(recordsErrors: true)
        let popup = try await openExtensionPage("popup.html", in: host)

        try await assertShowsText(popup)
    }

    func testButtonOpensBramble() async throws {
        let host = try await loadedHost(recordsErrors: true)
        _ = try await openPage(in: host)
        var opened: WKWebExtension.Action?
        host.showPopup = { opened = $0 }

        try await host.openAction()
        for _ in 0..<50 where opened == nil { try await Task.sleep(for: .milliseconds(200)) }

        let popup = try XCTUnwrap(opened?.popupWebView, "The button didn't open anything in 10 seconds")
        try await assertShowsText(popup)
    }

    func testStorageSurvivesReload() async throws {
        let storeID = UUID()
        let first = try await loadedHost(storeID: storeID)
        let page = try await openExtensionPage("options.html", in: first)
        _ = try await page.callAsyncJavaScript(
            "await browser.storage.local.set({probe: 1}); return true", contentWorld: .page)
        try first.unload()

        let second = try await loadedHost(storeID: storeID)
        let reopened = try await openExtensionPage("options.html", in: second)
        let saved = try await reopened.callAsyncJavaScript(
            "return (await browser.storage.local.get('probe')).probe", contentWorld: .page)

        XCTAssertEqual(saved as? Int, 1)
    }

    /// Bramble keeps its unlock key here, so the vault locks when the app quits.
    func testSessionStorageIsForgotten() async throws {
        let storeID = UUID()
        let first = try await loadedHost(storeID: storeID)
        let page = try await openExtensionPage("options.html", in: first)
        _ = try await page.callAsyncJavaScript(
            "await browser.storage.session.set({probe: 1}); return true", contentWorld: .page)
        try first.unload()

        let second = try await loadedHost(storeID: storeID)
        let reopened = try await openExtensionPage("options.html", in: second)
        let saved = try await reopened.callAsyncJavaScript(
            "return (await browser.storage.session.get('probe')).probe ?? null", contentWorld: .page)

        XCTAssertNil(saved as? Int)
    }

    // MARK: - Touch ID

    func testBrambleCanAskForTheOwner() async throws {
        let host = try await loadedHost()
        let settings = try await openExtensionPage("options.html", in: host)
        let question = """
            const reply = await browser.runtime.sendNativeMessage(
                'app.calm', {type: 'confirm-owner', action: 'use-passkey', site: 'probe.test'});
            return reply.confirmed === true;
            """

        let unset = try await settings.callAsyncJavaScript(question, contentWorld: .page)
        XCTAssertEqual(unset as? Bool, false, "Nobody is let through until the app can ask")

        let owner = Owner(says: true)
        host.confirmOwner = owner.confirm
        let yes = try await settings.callAsyncJavaScript(question, contentWorld: .page)
        XCTAssertEqual(yes as? Bool, true)
        XCTAssertEqual(owner.asked, ["sign in to probe.test with your passkey"])

        owner.answer = false
        let no = try await settings.callAsyncJavaScript(question, contentWorld: .page)
        XCTAssertEqual(no as? Bool, false)
    }

    /// From the page, through Bramble with an open vault, to the app and back into the page.
    func testFillingAPasswordNeedsTheOwner() async throws {
        let host = try await loadedHost()
        let owner = Owner(says: false)
        host.confirmOwner = owner.confirm
        let page = try await openPage(in: host, html: Self.loginForm)
        let settings = try await openExtensionPage("options.html", in: host)
        try await openTestVault(from: settings)

        // Bramble fills only a page that has the focus.
        page.window?.makeFirstResponder(page)
        let hasFocus = try await page.callAsyncJavaScript(
            "document.querySelector('[name=username]').focus(); return document.hasFocus()",
            contentWorld: .page)
        XCTAssertEqual(hasFocus as? Bool, true)

        try await pressFillShortcut(from: settings)
        try await waitUntil { owner.asked.count == 1 }
        try await Task.sleep(for: .seconds(1))
        let refused = try await password(in: page)
        XCTAssertEqual(refused, "", "Nothing is filled in after a no")

        owner.answer = true
        let world = WKContentWorld.world(name: "WebExtension-calm-bramble")
        let answer = try? await page.callAsyncJavaScript(
            """
            if (typeof browser === 'undefined') return 'no browser here';
            const q = await browser.runtime.sendMessage({type: 'AUTOFILL_QUERY', hasLogin: true});
            const r = await browser.runtime.sendMessage({type: 'AUTOFILL_SELECT', payload: {entryId: 'login1', isAuto: false, otpOnly: false}});
            return JSON.stringify({focus: document.hasFocus(), visible: document.visibilityState, active: document.activeElement?.name, q, r});
            """, contentWorld: world)
        print("PROBE answer:", answer ?? "nil", owner.asked)
        try await pressFillShortcut(from: settings)
        for _ in 0..<12 {
            try await Task.sleep(for: .milliseconds(250))
            let state = try await page.callAsyncJavaScript(
                "return JSON.stringify([document.hasFocus(), document.activeElement?.name, [...document.querySelectorAll('input')].map(i => i.value), document.documentElement.outerHTML.length])", contentWorld: .page)
            print("PROBE state:", state ?? "nil", owner.asked.count)
        }
        try await Task.sleep(for: .seconds(1))
        let filled = try await password(in: page)
        XCTAssertEqual(filled, "made-up")
        XCTAssertEqual(owner.asked.last, "fill in what you saved in Bramble on probe.test")
    }

    func testOpeningAnOpenVaultNeedsTheOwner() async throws {
        let host = try await loadedHost()
        _ = try await openPage(in: host)
        let settings = try await openExtensionPage("options.html", in: host)
        let owner = Owner(says: false)
        host.confirmOwner = owner.confirm
        var shown: [WKWebExtension.Action] = []
        host.showPopup = { shown.append($0) }

        try await host.openAction()
        try await waitUntil { shown.count == 1 }
        XCTAssertEqual(owner.asked, [], "A locked vault asks for its password instead")
        shown.first?.closePopup()

        try await openTestVault(from: settings)
        try await host.openAction()
        try await waitUntil { owner.asked == ["open Bramble"] }
        try await Task.sleep(for: .seconds(1))
        XCTAssertEqual(shown.count, 1, "Bramble stays closed after a no")

        let opened = try await settings.callAsyncJavaScript(
            """
            try { return !!(await browser.windows.create({url: 'popup.html?detached=1', type: 'popup'})); }
            catch { return false; }
            """, contentWorld: .page)
        XCTAssertEqual(opened as? Bool, false, "So does its own window")
        XCTAssertEqual(owner.asked.count, 2)

        owner.answer = true
        try await host.openAction()
        try await waitUntil { shown.count == 2 }
    }

    // MARK: - Helpers

    private func loadedHost(
        storeID: UUID = UUID(), recordsErrors: Bool = false
    ) async throws -> ExtensionHost {
        let host = ExtensionHost(storeID: storeID, recordsErrors: recordsErrors)
        Self.hosts.append(host)
        try await host.load(from: Self.brambleFolder())
        return host
    }

    /// The tests aren't the app in front, so their windows only say that they have the focus.
    private final class FocusedWindow: NSWindow {
        override var isKeyWindow: Bool { true }
    }

    /// Stands in for the person at the Mac.
    @MainActor
    private final class Owner {
        var answer: Bool
        private(set) var asked: [String] = []

        init(says answer: Bool) { self.answer = answer }

        func confirm(_ reason: String) async -> Bool {
            asked.append(reason)
            return answer
        }
    }

    private static let loginForm = """
        <!doctype html><title>Test page</title>
        <form><input name="username" autocomplete="username">
        <input name="password" type="password" autocomplete="current-password"><button>Sign in</button></form>
        """

    /// Opens a vault with one made-up login, the way Bramble's own screens do.
    private func openTestVault(from settings: WKWebView) async throws {
        let problem = try await settings.callAsyncJavaScript(
            """
            const send = (message) => browser.runtime.sendMessage(message);
            await browser.storage.session.set({'vault.activeId': 'v1'});
            const opened = await send({type: 'CRYPTO_GENERATE_VEK', vaultId: 'v1', payload: {}});
            if (!opened?.ok) return 'open: ' + JSON.stringify(opened);
            const owner = await send({type: 'AUTOFILL_GET_SESSION_OWNER'});
            if (!owner?.ok) return 'owner: ' + JSON.stringify(owner);
            const saved = await send({type: 'AUTOFILL_SET_INDEX', payload: {owner: owner.data, entries: [{
                type: 'login', id: 'login1', hostnames: ['probe.test'], name: 'Test',
                username: 'someone', password: 'made-up', customFields: []}]}});
            return saved?.ok ? null : 'login: ' + JSON.stringify(saved);
            """, contentWorld: .page)
        XCTAssertNil(problem as? String)
    }

    private func pressFillShortcut(from settings: WKWebView) async throws {
        _ = try await settings.callAsyncJavaScript(
            """
            for (const tab of await browser.tabs.query({})) {
                await browser.tabs.sendMessage(tab.id, {type: 'AUTOFILL_SHORTCUT'}).catch(() => {});
            }
            return true;
            """, contentWorld: .page)
    }

    private func password(in page: WKWebView) async throws -> String? {
        try await page.callAsyncJavaScript(
            "return document.querySelector('[name=password]').value", contentWorld: .page) as? String
    }

    private func waitUntil(_ condition: () -> Bool, line: UInt = #line) async throws {
        for _ in 0..<50 {
            if condition() { return }
            try await Task.sleep(for: .milliseconds(200))
        }
        XCTFail("It didn't happen in 10 seconds", line: line)
    }

    private func openPage(
        in host: ExtensionHost, html: String = "<!doctype html><title>Test page</title><p>Hello"
    ) async throws -> WKWebView {
        let page = host.makePageWebView()
        show(page)
        let address = try XCTUnwrap(URL(string: "https://probe.test/"))
        page.loadSimulatedRequest(
            URLRequest(url: address), responseHTML: html)
        try await waitUntilLoaded(page, at: "https://probe.test/")
        return page
    }

    private func openExtensionPage(_ path: String, in host: ExtensionHost) async throws -> WKWebView {
        let page = host.makeExtensionPageWebView(path: path)
        show(page)
        try await waitUntilLoaded(page, at: "safari-web-extension://")
        return page
    }

    private func switchOnPasskeys(from settings: WKWebView) async throws {
        let reply = try await settings.callAsyncJavaScript(
            """
            const reply = await browser.runtime.sendMessage(
                {type: 'PASSKEY_PROVIDER_SET_ENABLED', payload: {enabled: true}});
            return reply.ok;
            """,
            contentWorld: .page)
        XCTAssertEqual(reply as? Bool, true)
    }

    private func assertShowsText(_ page: WKWebView) async throws {
        for _ in 0..<100 {
            let text = try await page.callAsyncJavaScript(
                "return document.body.innerText.trim()", contentWorld: .page) as? String
            if text?.isEmpty == false { return }
            try await Task.sleep(for: .milliseconds(200))
        }
        XCTFail("The page stayed empty for 20 seconds.\n\(await ExtensionPageReport.make(for: page))")
    }

    private func passkeysAvailable(in page: WKWebView) async throws -> Bool? {
        try await page.callAsyncJavaScript(
            "return await PublicKeyCredential.isUserVerifyingPlatformAuthenticatorAvailable()",
            contentWorld: .page) as? Bool
    }

    private func show(_ webView: WKWebView) {
        let window = FocusedWindow(
            contentRect: NSRect(x: 0, y: 0, width: 600, height: 400),
            styleMask: [.titled], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        webView.frame = NSRect(x: 0, y: 0, width: 600, height: 400)
        window.contentView = webView
        window.orderFront(nil)
        windows.append(window)
    }

    private func waitUntilLoaded(_ webView: WKWebView, at prefix: String) async throws {
        for _ in 0..<150 {
            if webView.url?.absoluteString.hasPrefix(prefix) == true, !webView.isLoading { return }
            try await Task.sleep(for: .milliseconds(200))
        }
        XCTFail("\(prefix) didn't load in 30 seconds. It's at \(webView.url?.absoluteString ?? "no address").")
    }

    private static func brambleFolder() throws -> URL {
        let folder: URL
        if let path = ProcessInfo.processInfo.environment["BRAMBLE_DIR"] {
            folder = URL(fileURLWithPath: path)
        } else {
            folder = URL(fileURLWithPath: #filePath)
                .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
                .appendingPathComponent("Extensions/Bramble")
        }
        guard FileManager.default.fileExists(atPath: folder.appendingPathComponent("manifest.json").path) else {
            throw MissingBramble()
        }
        return folder
    }

    private struct MissingBramble: LocalizedError {
        var errorDescription: String? { "Run Probe/scripts/build-bramble.sh first" }
    }
}
