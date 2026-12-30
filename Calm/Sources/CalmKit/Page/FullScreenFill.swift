import WebKit

/// Full screen that stays in Calm's window: the page's element fills the page, and the window goes
/// full screen around it. WebKit's own would open a separate screen.
@MainActor
final class FullScreenFill: NSObject, WKScriptMessageHandler {
    static let leave = "window.__calmLeaveFullscreen?.()"

    /// Stands in for the page's full screen functions, so it has to run among the page's own scripts.
    private static let script = """
        (() => {
          const mark = 'data-calm-full';
          let full = null, child = null;
          const css = '[' + mark + '] { position: fixed !important; inset: 0 !important; width: 100% !important;'
            + 'height: 100% !important; max-width: none !important; max-height: none !important;'
            + 'margin: 0 !important; padding: 0 !important; border: 0 !important; transform: none !important;'
            + 'background: black !important; object-fit: contain; z-index: 2147483647 !important; }';
          const tell = on => {
            if (window !== top) parent.postMessage({ calmFull: on }, '*');
            else window.webkit.messageHandlers.calmFullscreen.postMessage(on);
          };
          const changed = element => {
            const target = element.isConnected ? element : document;
            for (const name of ['fullscreenchange', 'webkitfullscreenchange'])
              target.dispatchEvent(new Event(name, { bubbles: true, composed: true }));
            dispatchEvent(new Event('resize'));
          };
          const enter = element => {
            if (full === element) return;
            if (full) leave();
            full = element;
            const root = element.getRootNode();
            const style = document.createElement('style');
            style.textContent = css;
            (root === document ? document.documentElement : root).append(style);
            element.calmStyle = style;
            element.setAttribute(mark, '');
            // The top layer, which nothing around the element can clip or cover.
            if (!element.hasAttribute('popover')) {
              element.setAttribute('popover', 'manual');
              element.calmPopover = true;
            }
            try { element.showPopover(); } catch {}
            tell(true);
            changed(element);
          };
          const leave = () => {
            const element = full;
            if (!element) return;
            full = null;
            try { element.hidePopover(); } catch {}
            if (element.calmPopover) element.removeAttribute('popover');
            element.removeAttribute(mark);
            element.calmStyle?.remove();
            child?.postMessage({ calmLeave: true }, '*');
            child = null;
            tell(false);
            changed(element);
          };
          addEventListener('message', event => {
            if (event.data?.calmLeave === true && event.source === parent) leave();
            if (event.data?.calmFull === false && event.source === child) { child = null; leave(); }
            if (event.data?.calmFull === true) {
              const frame = [...document.querySelectorAll('iframe')].find(f => f.contentWindow === event.source);
              if (frame && (frame.allowFullscreen || frame.allow.includes('fullscreen'))) {
                enter(frame);
                child = event.source;
              }
            }
          });
          addEventListener('keydown', event => {
            if (event.key === 'Escape' && full) { event.preventDefault(); leave(); }
          }, true);
          const request = function () { enter(this); return Promise.resolve(); };
          for (const name of ['requestFullscreen', 'webkitRequestFullscreen', 'webkitRequestFullScreen'])
            Element.prototype[name] = request;
          for (const name of ['webkitEnterFullscreen', 'webkitEnterFullScreen'])
            HTMLVideoElement.prototype[name] = request;
          for (const name of ['exitFullscreen', 'webkitExitFullscreen', 'webkitCancelFullScreen'])
            Document.prototype[name] = () => { leave(); return Promise.resolve(); };
          const give = (name, get) => Object.defineProperty(Document.prototype, name, { configurable: true, get });
          for (const name of ['fullscreenElement', 'webkitFullscreenElement', 'webkitCurrentFullScreenElement'])
            give(name, () => full);
          for (const name of ['fullscreenEnabled', 'webkitFullscreenEnabled']) give(name, () => true);
          give('webkitIsFullScreen', () => full !== null);
          window.__calmLeaveFullscreen = leave;
        })();
        """

    static func install(in controller: WKUserContentController) {
        controller.addUserScript(
            WKUserScript(source: script, injectionTime: .atDocumentStart, forMainFrameOnly: false))
        controller.add(FullScreenFill(), name: "calmFullscreen")
    }

    func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage) {
        guard message.frameInfo.isMainFrame, let page = message.webView as? PageWebView, let tab = page.tab
        else { return }
        guard message.body as? Bool == true else { return tab.fillsWindow = false }
        // Only just after a click or a key press: a page mustn't take over the screen by itself.
        if Date().timeIntervalSince(page.lastTouched) < 3 {
            tab.fillsWindow = true
        } else {
            tab.leaveFullScreen()
        }
    }
}
