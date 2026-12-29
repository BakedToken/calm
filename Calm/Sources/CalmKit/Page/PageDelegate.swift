import AppKit
import WebKit

/// Hears from one tab's page: where it wants to go and what it asks for.
@MainActor
final class PageDelegate: NSObject, WKNavigationDelegate, WKUIDelegate {
    private weak var tab: BrowserTab?
    /// How many questions this page has asked, and whether it has been told to stop.
    private var questions = 0
    private var stopped = false
    private var refusedOtherApp = false
    private var isAskingOtherApp = false
    /// When this page last opened a tab.
    private var lastOpened = Date.distantPast
    /// When "Download" was chosen from the right-click menu, until the window it leads to is asked for.
    private var downloadAsked: Date?
    /// Answers to give if the tab closes while a question is open.
    private var waiting: [UUID: () -> Void] = [:]

    init(tab: BrowserTab?) {
        self.tab = tab
    }

    /// The person went somewhere themselves, so what they stopped or refused no longer counts. A page
    /// that reloads or moves on by itself doesn't get a fresh start.
    func personNavigated() {
        questions = 0
        stopped = false
        refusedOtherApp = false
    }

    /// The next window asked for, if it comes at once, is a file to download.
    func downloadNextWindow() {
        downloadAsked = Date()
    }

    // MARK: Going somewhere

    static func isForAnotherApp(_ url: URL) -> Bool {
        !["http", "https", "about", "blob", "data", "file", "javascript"].contains(url.scheme?.lowercased() ?? "")
    }

    static func opensInBackground(
        _ type: WKNavigationType, _ modifiers: NSEvent.ModifierFlags, button: Int
    ) -> Bool {
        // WebKit calls the middle button 4.
        type == .linkActivated && (modifiers.contains(.command) || button == 4)
    }

    func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction) async -> WKNavigationActionPolicy {
        guard let url = action.request.url, let tab else { return .cancel }
        // WebKit reports button 0 for what nobody clicked, such as a script's own click.
        let clicked = action.buttonNumber != 0
        if clicked { personNavigated() }
        if Self.isForAnotherApp(url) {
            let site = action.sourceFrame.securityOrigin.host
            let onLink = clicked && action.navigationType == .linkActivated
            Task { await openElsewhere(url, site: site, clicked: onLink) }
            return .cancel
        }
        // Calm runs no script from the address bar, and pages can't reach files on this Mac.
        if url.scheme == "javascript" || (url.isFileURL && webView.url?.isFileURL != true) { return .cancel }
        if action.shouldPerformDownload { return .download }
        if Self.opensInBackground(action.navigationType, action.modifierFlags, button: action.buttonNumber) {
            tab.list?.open(url, inBackground: true)
            return .cancel
        }
        return .allow
    }

    func webView(
        _ webView: WKWebView, decidePolicyFor response: WKNavigationResponse
    ) async -> WKNavigationResponsePolicy {
        let disposition = (response.response as? HTTPURLResponse)?.value(forHTTPHeaderField: "Content-Disposition")
        if disposition?.lowercased().hasPrefix("attachment") == true { return .download }
        return response.canShowMIMEType ? .allow : .download
    }

    func webView(_ webView: WKWebView, navigationAction: WKNavigationAction, didBecome download: WKDownload) {
        tab?.browser.downloads.add(download)
    }

    func webView(_ webView: WKWebView, navigationResponse: WKNavigationResponse, didBecome download: WKDownload) {
        tab?.browser.downloads.add(download)
    }

    func openElsewhere(_ url: URL, site: String, clicked: Bool) async {
        if clicked { refusedOtherApp = false }
        // One question at a time, however often the page asks.
        guard !isAskingOtherApp, !stopped, !refusedOtherApp, let tab, let name = tab.browser.appName(url)
        else { return }
        isAskingOtherApp = true
        defer { isAskingOtherApp = false }
        guard await tab.waitUntilShown(), let dialogs = tab.list?.dialogs else { return }
        let id = tab.id
        let yes = await answerUnlessClosed(false) {
            await dialogs.mayOpenOtherApp(name, from: site, tab: id)
        }
        refusedOtherApp = !yes
        if yes { tab.browser.openElsewhere(url) }
    }

    // MARK: What happens to the page

    func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
        tab?.problem = nil
    }

    func webView(_ webView: WKWebView, didCommit navigation: WKNavigation!) {
        tab?.committed(webView.url)
    }

    func webView(
        _ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: any Error
    ) {
        guard !PageProblem.isStop(error) else { return }
        let url = (error as NSError).userInfo[NSURLErrorFailingURLErrorKey] as? URL ?? tab?.url
        tab?.problem = PageProblem(error, url: url)
    }

    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        tab?.fillsWindow = false
        tab?.problem = .crashed(tab?.url)
    }

    // MARK: Windows

    func webView(
        _ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration,
        for navigationAction: WKNavigationAction, windowFeatures: WKWindowFeatures
    ) -> WKWebView? {
        if let asked = downloadAsked {
            downloadAsked = nil
            if Date().timeIntervalSince(asked) < 5 {
                let downloads = tab?.browser.downloads
                webView.startDownload(using: navigationAction.request) { downloads?.add($0) }
                return nil
            }
        }
        // One click, one tab: WebKit would let a single click open any number of them.
        guard let tab, !stopped, tab.browser.now().timeIntervalSince(lastOpened) >= 1 else { return nil }
        lastOpened = tab.browser.now()
        return tab.list?.open(nil, configuration: configuration).webView
    }

    func webViewDidClose(_ webView: WKWebView) {
        if let tab { tab.list?.close(tab) }
    }

    // MARK: Questions

    static let captureDecision = WKPermissionDecision.prompt

    func webView(
        _ webView: WKWebView, requestMediaCapturePermissionFor origin: WKSecurityOrigin,
        initiatedByFrame frame: WKFrameInfo, type: WKMediaCaptureType,
        decisionHandler: @escaping @MainActor @Sendable (WKPermissionDecision) -> Void
    ) {
        decisionHandler(Self.captureDecision)
    }

    func webView(
        _ webView: WKWebView, runJavaScriptAlertPanelWithMessage message: String, initiatedByFrame frame: WKFrameInfo
    ) async {
        await alert(message, site: frame.securityOrigin.host)
    }

    func webView(
        _ webView: WKWebView, runJavaScriptConfirmPanelWithMessage message: String,
        initiatedByFrame frame: WKFrameInfo
    ) async -> Bool {
        await confirm(message, site: frame.securityOrigin.host)
    }

    func webView(
        _ webView: WKWebView, runJavaScriptTextInputPanelWithPrompt prompt: String, defaultText: String?,
        initiatedByFrame frame: WKFrameInfo
    ) async -> String? {
        await ask(prompt, default: defaultText ?? "", site: frame.securityOrigin.host)
    }

    func webView(
        _ webView: WKWebView, runOpenPanelWith parameters: WKOpenPanelParameters,
        initiatedByFrame frame: WKFrameInfo
    ) async -> [URL]? {
        let several = parameters.allowsMultipleSelection
        let folders = parameters.allowsDirectories
        guard let tab, await tab.waitUntilShown(), let dialogs = tab.list?.dialogs else { return nil }
        let id = tab.id
        return await answerUnlessClosed(nil) {
            await dialogs.chooseFiles(several: several, folders: folders, tab: id)
        }
    }

    func alert(_ message: String, site: String) async {
        _ = await question(unanswered: false) { dialogs, canStop, tab in
            (false, await dialogs.alert(message, from: site, canStop: canStop, tab: tab))
        }
    }

    func confirm(_ message: String, site: String) async -> Bool {
        await question(unanswered: false) { dialogs, canStop, tab in
            let answer = await dialogs.confirm(message, from: site, canStop: canStop, tab: tab)
            return (answer.yes, answer.stop)
        }
    }

    func ask(_ question: String, default text: String, site: String) async -> String? {
        await self.question(unanswered: nil) { dialogs, canStop, tab in
            let answer = await dialogs.ask(question, default: text, from: site, canStop: canStop, tab: tab)
            return (answer.text, answer.stop)
        }
    }

    /// Asks once the tab is on screen. From the second question in a row, stopping is offered.
    private func question<Answer>(
        unanswered: Answer,
        _ show: @escaping @MainActor (any PageDialogs, Bool, UUID) async -> (Answer, Bool)
    ) async -> Answer {
        guard !stopped, let tab, await tab.waitUntilShown(), !stopped, let dialogs = tab.list?.dialogs
        else { return unanswered }
        questions += 1
        let canStop = questions > 1
        let id = tab.id
        return await answerUnlessClosed(unanswered) {
            let (answer, stop) = await show(dialogs, canStop, id)
            if stop { self.stopped = true }
            return answer
        }
    }

    /// WebKit needs every question answered, even when the tab closes first.
    private func answerUnlessClosed<Answer>(
        _ unanswered: Answer, _ ask: @escaping @MainActor () async -> Answer
    ) async -> Answer {
        await withCheckedContinuation { continuation in
            let id = UUID()
            waiting[id] = { continuation.resume(returning: unanswered) }
            Task { @MainActor in
                let answer = await ask()
                if waiting.removeValue(forKey: id) != nil { continuation.resume(returning: answer) }
            }
        }
    }

    /// The tab is closing.
    func closed() {
        stopped = true
        let answers = Array(waiting.values)
        waiting = [:]
        answers.forEach { $0() }
        if !answers.isEmpty, let tab { tab.list?.dialogs?.dismiss(tab: tab.id) }
    }
}
