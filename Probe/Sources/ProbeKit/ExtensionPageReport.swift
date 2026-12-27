import WebKit

/// Explains why one of the extension's own pages stays empty.
@MainActor
public enum ExtensionPageReport {
    /// Remembers errors from the start of each page, so the report can list them.
    static let errorLog = WKUserScript(
        source: """
            window.probeLog = [];
            const note = (kind, detail) => window.probeLog.push(kind + ': ' + String(detail).slice(0, 300));
            addEventListener('error', (event) => note('error', event.message + ' ' + (event.filename ?? '')));
            addEventListener('unhandledrejection', (event) => note('rejection', event.reason?.stack ?? event.reason));
            for (const kind of ['error', 'warn']) {
              const original = console[kind];
              console[kind] = (...parts) => { note('console.' + kind, parts.join(' ')); original.apply(console, parts); };
            }
            """,
        injectionTime: .atDocumentStart, forMainFrameOnly: true)

    public static func make(for webView: WKWebView) async -> String {
        let summary = "loading: \(webView.isLoading), address: \(webView.url?.absoluteString ?? "none")\n"
        do {
            let report = try await webView.callAsyncJavaScript(questions, contentWorld: .page)
            return summary + (report as? String ?? "no report")
        } catch {
            return summary + "The page couldn't be asked: \(error)"
        }
    }

    /// Each question gets 8 seconds, so one that hangs doesn't hide the others.
    private static let questions = """
        const ask = (name, work) => Promise.race([
          Promise.resolve().then(work).then(
            (value) => name + ': ' + (JSON.stringify(value) ?? 'undefined').slice(0, 400),
            (error) => name + ': threw ' + String(error).slice(0, 400)),
          new Promise((done) => setTimeout(() => done(name + ': no answer in 8 seconds'), 8000)),
        ]);
        const send = (type, payload) => browser.runtime.sendMessage({type, payload});
        const background = () => browser.runtime.getBackgroundPage();
        const answers = await Promise.all([
          ask('page', () => ({
            state: document.readyState, visible: document.visibilityState,
            root: document.getElementById('root')?.innerHTML.slice(0, 200),
            text: document.body.innerText.slice(0, 100)})),
          ask('engine', () => navigator.userAgent),
          ask('offscreen in this page', () => typeof browser.offscreen),
          ask('offscreen in background', async () => typeof (await background()).browser.offscreen),
          ask('offscreen document open', () => browser.offscreen?.hasDocument?.()),
          ask('settings message', () => send('PASSKEY_PROVIDER_SET_ENABLED', {enabled: false})),
          ask('is it locked', () => send('CRYPTO_IS_LOCKED')),
          ask('session storage', async () => Object.keys(await browser.storage.session.get(null))),
          ask('local storage', async () => Object.keys(await browser.storage.local.get(null))),
          ask('encryption module', async () => {
            const reply = await fetch('/wasm/vault_crypto_bg.wasm');
            const bytes = await reply.arrayBuffer();
            await WebAssembly.compile(bytes);
            return [reply.status, reply.headers.get('content-type'), bytes.byteLength];
          }),
        ]);
        answers.push('errors here: ' + JSON.stringify(window.probeLog ?? 'not recorded'));
        answers.push(await ask('errors in background', async () => (await background()).probeLog ?? 'not recorded'));
        return answers.join('\\n');
        """
}
