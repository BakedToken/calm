import AppKit
import LocalAuthentication

/// Shows Touch ID, or asks for the Mac's password if Touch ID can't be used right now.
@MainActor
enum OwnerCheck {
    /// `reason` finishes the sentence "Calm Probe is trying to". A new check never reuses an earlier one.
    static func confirm(_ reason: String) async -> Bool {
        let context = LAContext()
        let confirmed = await withCheckedContinuation { continuation in
            context.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: reason) { confirmed, _ in
                continuation.resume(returning: confirmed)
            }
        }
        context.invalidate()
        // The Touch ID window took the focus, and Bramble fills only a page that has it.
        NSApp.activate()
        return confirmed
    }
}
