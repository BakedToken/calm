import Foundation

/// What Bramble tells or asks the app, through `runtime.sendNativeMessage`.
enum AppMessage: Equatable {
    /// Show Touch ID before going on. `reason` finishes the sentence "Calm Probe is trying to".
    case confirmOwner(reason: String)
    case vault(isLocked: Bool)

    init?(_ message: Any) {
        return nil
    }
}
