import AppKit
import ProbeKit
import UniformTypeIdentifiers
import UserNotifications

/// One button for each thing to test, with its result underneath.
@MainActor
final class ChecksPanel: NSStackView, UNUserNotificationCenterDelegate {
    private weak var probe: ProbeWindowController?
    private var actions: [() -> Void] = []

    init(probe: ProbeWindowController) {
        self.probe = probe
        super.init(frame: .zero)
        orientation = .vertical
        alignment = .leading
        spacing = 6
        edgeInsets = NSEdgeInsets(top: 12, left: 16, bottom: 12, right: 16)

        addCheck("Open passkey test site") { [weak self] _ in
            self?.probe?.open(URL(string: "https://webauthn.io")!)
        }
        addCheck("Save lookup settings file") { [weak self] result in self?.saveLookupSettings(result) }
        addCheck("Check lookups") { result in
            result.stringValue = "Checking…"
            Task { result.stringValue = await LookupCheck.run().text }
        }
        addCheck("Send a test notification") { [weak self] result in self?.sendNotification(result) }
        addCheck("Open login test page") { [weak self] _ in
            self?.probe?.showPage(html: TestPages.login, url: TestPages.loginURL)
        }
        addCheck("Open microphone test page") { [weak self] _ in
            self?.probe?.showPage(html: TestPages.microphone, url: TestPages.microphoneURL)
        }
        UNUserNotificationCenter.current().delegate = self
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("This panel isn't loaded from a file") }

    private func addCheck(_ title: String, action: @escaping (NSTextField) -> Void) {
        let button = NSButton(title: title, target: self, action: #selector(runCheck))
        button.tag = actions.count
        let result = NSTextField(wrappingLabelWithString: "")
        result.isSelectable = true
        result.preferredMaxLayoutWidth = 248
        actions.append { action(result) }
        addArrangedSubview(button)
        addArrangedSubview(result)
        setCustomSpacing(14, after: result)
    }

    @objc private func runCheck(_ sender: NSButton) { actions[sender.tag]() }

    private func saveLookupSettings(_ result: NSTextField) {
        let panel = NSSavePanel()
        panel.nameFieldStringValue = "Calm Probe lookups.mobileconfig"
        if let type = UTType(filenameExtension: "mobileconfig") { panel.allowedContentTypes = [type] }
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            try DNSProfile.quad9().write(to: url)
            result.stringValue = "Saved. Double-click the file, then approve it in System Settings."
        } catch {
            result.stringValue = error.localizedDescription
        }
    }

    private func sendNotification(_ result: NSTextField) {
        result.stringValue = "Asking the Mac…"
        Task {
            let center = UNUserNotificationCenter.current()
            do {
                guard try await center.requestAuthorization(options: [.alert, .sound]) else {
                    result.stringValue = "The Mac didn't allow notifications."
                    return
                }
                let content = UNMutableNotificationContent()
                content.title = "Time to lock in again"
                content.sound = .default
                try await center.add(
                    UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: nil))
                result.stringValue = "Allowed"
            } catch {
                let error = error as NSError
                result.stringValue = "\(error.localizedDescription) (\(error.domain) \(error.code))"
            }
        }
    }

    /// Without this, the Mac hides notifications from the app that's in front.
    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter, willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .sound])
    }
}
