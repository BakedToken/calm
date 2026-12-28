import Foundation

/// What a page can ask of the person. A window answers with sheets; tests stand in for one.
/// `canStop` offers "Don't show more from this page", and the answer says if it was chosen.
@MainActor
protocol PageDialogs: AnyObject {
    func alert(_ message: String, from site: String, canStop: Bool, tab: UUID) async -> Bool
    func confirm(_ message: String, from site: String, canStop: Bool, tab: UUID) async -> (yes: Bool, stop: Bool)
    func ask(
        _ question: String, default text: String, from site: String, canStop: Bool, tab: UUID
    ) async -> (text: String?, stop: Bool)
    func chooseFiles(several: Bool, folders: Bool, tab: UUID) async -> [URL]?
    func mayOpenOtherApp(_ name: String, from site: String, tab: UUID) async -> Bool
    /// Takes down whatever is showing for a tab that's closing.
    func dismiss(tab: UUID)
}
