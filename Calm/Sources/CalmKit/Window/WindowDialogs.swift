import AppKit

/// A page's questions, shown as sheets on the window that name the site.
extension BrowserWindowController: PageDialogs {
    func alert(_ message: String, from site: String, canStop: Bool, tab: UUID) async -> Bool {
        let alert = sheet(site, message, canStop: canStop)
        alert.addButton(withTitle: "OK")
        _ = await present(alert, tab: tab)
        return alert.suppressionButton?.state == .on
    }

    func confirm(_ message: String, from site: String, canStop: Bool, tab: UUID) async -> (yes: Bool, stop: Bool) {
        let alert = sheet(site, message, canStop: canStop)
        alert.addButton(withTitle: "OK")
        alert.addButton(withTitle: "Cancel")
        let response = await present(alert, tab: tab)
        return (response == .alertFirstButtonReturn, alert.suppressionButton?.state == .on)
    }

    func ask(
        _ question: String, default text: String, from site: String, canStop: Bool, tab: UUID
    ) async -> (text: String?, stop: Bool) {
        let alert = sheet(site, question, canStop: canStop)
        let field = NSTextField(string: text)
        field.frame = NSRect(x: 0, y: 0, width: 300, height: 24)
        alert.accessoryView = field
        alert.addButton(withTitle: "OK")
        alert.addButton(withTitle: "Cancel")
        alert.window.initialFirstResponder = field
        let response = await present(alert, tab: tab)
        let answer = response == .alertFirstButtonReturn ? field.stringValue : nil
        return (answer, alert.suppressionButton?.state == .on)
    }

    func chooseFiles(several: Bool, folders: Bool, tab: UUID) async -> [URL]? {
        guard let window else { return nil }
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = several
        panel.canChooseDirectories = folders
        panel.canChooseFiles = true
        sheets[tab, default: []].append(panel)
        let response = await panel.beginSheetModal(for: window)
        sheets[tab]?.removeAll { $0 === panel }
        return response == .OK ? panel.urls : nil
    }

    func mayOpenOtherApp(_ name: String, from site: String, tab: UUID) async -> Bool {
        let alert = NSAlert()
        alert.messageText = "Open \(name)?"
        alert.informativeText = "\(site.isEmpty ? "This page" : site) wants to open another app."
        alert.addButton(withTitle: "Open \(name)")
        alert.addButton(withTitle: "Cancel")
        return await present(alert, tab: tab) == .alertFirstButtonReturn
    }

    func dismiss(tab: UUID) {
        // Those still waiting their turn go first, so none of them appears on the way.
        for sheet in (sheets.removeValue(forKey: tab) ?? []).reversed() {
            window?.endSheet(sheet, returnCode: .abort)
        }
    }

    private func sheet(_ site: String, _ message: String, canStop: Bool) -> NSAlert {
        let alert = NSAlert()
        alert.messageText = site.isEmpty ? "This page says" : "\(site) says"
        alert.informativeText = String(message.prefix(1000))
        if canStop {
            alert.showsSuppressionButton = true
            alert.suppressionButton?.title = "Don't show more from this page"
        }
        return alert
    }

    private func present(_ alert: NSAlert, tab: UUID) async -> NSApplication.ModalResponse {
        guard let window else { return .abort }
        let sheet = alert.window
        sheets[tab, default: []].append(sheet)
        let response = await alert.beginSheetModal(for: window)
        sheets[tab]?.removeAll { $0 === sheet }
        return response
    }
}
