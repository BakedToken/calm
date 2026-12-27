import AppKit
import WebKit
import XCTest
@testable import ProbeKit

/// Loads the real Bramble extension and checks that a web page can reach it.
/// These need Probe/Extensions/Bramble, which Probe/scripts/build-bramble.sh makes.
@MainActor
final class ExtensionHostTests: XCTestCase {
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

    // MARK: - Helpers

    private func loadedHost(
        storeID: UUID = UUID(), recordsErrors: Bool = false
    ) async throws -> ExtensionHost {
        let host = ExtensionHost(storeID: storeID, recordsErrors: recordsErrors)
        try await host.load(from: Self.brambleFolder())
        return host
    }

    private func openPage(in host: ExtensionHost) async throws -> WKWebView {
        let page = host.makePageWebView()
        show(page)
        let address = try XCTUnwrap(URL(string: "https://probe.test/"))
        page.loadSimulatedRequest(
            URLRequest(url: address), responseHTML: "<!doctype html><title>Test page</title><p>Hello")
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
        let window = NSWindow(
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
