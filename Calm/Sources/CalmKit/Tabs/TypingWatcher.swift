import WebKit

/// Notices that something was typed into a page, never what, so the tab isn't closed under it.
@MainActor
final class TypingWatcher: NSObject, WKScriptMessageHandler {
    /// Apart from the page's own scripts, which can't see it or speak to it.
    private static let world = WKContentWorld.world(name: "Calm")
    private static let script = """
        (() => {
          const tell = typing => window.webkit.messageHandlers.calmTyping.postMessage(typing);
          const texts = ['text', 'search', 'email', 'url', 'tel', 'password', 'number'];
          addEventListener('input', event => {
            const field = event.composedPath()[0];
            if (!event.isTrusted || !field) return;
            if (field.isContentEditable || field.tagName === 'TEXTAREA'
                || (field.tagName === 'INPUT' && texts.includes(field.type))) tell(true);
          }, true);
          addEventListener('submit', event => { if (event.isTrusted) tell(false); }, true);
        })();
        """

    static func install(in controller: WKUserContentController) {
        controller.addUserScript(
            WKUserScript(source: script, injectionTime: .atDocumentStart, forMainFrameOnly: false, in: world))
        controller.add(TypingWatcher(), contentWorld: world, name: "calmTyping")
    }

    func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage) {
        (message.webView as? PageWebView)?.tab?.hasTyping = message.body as? Bool ?? false
    }
}
