import Foundation

/// What Bramble tells or asks the app, through `runtime.sendNativeMessage`.
enum AppMessage: Equatable {
    /// Show Touch ID before going on. `reason` finishes the sentence "Calm Probe is trying to".
    case confirmOwner(reason: String)
    case vault(isLocked: Bool)

    init?(_ message: Any) {
        guard let message = message as? [String: Any] else { return nil }
        switch message["type"] as? String {
        case "confirm-owner":
            guard let site = message["site"] as? String, !site.isEmpty else { return nil }
            switch message["action"] as? String {
            case "use-passkey": self = .confirmOwner(reason: "sign in to \(site) with your passkey")
            case "save-passkey": self = .confirmOwner(reason: "save a passkey for \(site)")
            case "fill": self = .confirmOwner(reason: "fill in what you saved in Bramble on \(site)")
            default: return nil
            }
        case "lock-state":
            guard let isLocked = message["locked"] as? Bool else { return nil }
            self = .vault(isLocked: isLocked)
        default:
            return nil
        }
    }
}
