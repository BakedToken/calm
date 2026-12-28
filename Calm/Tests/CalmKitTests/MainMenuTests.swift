import AppKit
import XCTest
@testable import CalmKit

@MainActor
final class MainMenuTests: XCTestCase {
    private func items(_ menu: NSMenu) -> [NSMenuItem] {
        menu.items.flatMap { [$0] + ($0.submenu.map(items) ?? []) }
    }

    private func menuTitle(for shortcut: String) -> String? {
        let names: [Character: NSEvent.ModifierFlags] = ["⌘": .command, "⇧": .shift, "⌃": .control, "⌥": .option]
        var modifiers: NSEvent.ModifierFlags = []
        var key = shortcut
        while key.count > 1, let modifier = names[key.first!] {
            modifiers.insert(modifier)
            key.removeFirst()
        }
        if key == "⇥" { key = modifiers.contains(.shift) ? "\u{19}" : "\t" }
        return items(MainMenu.make()).first {
            $0.keyEquivalent == key.lowercased() && $0.keyEquivalentModifierMask == modifiers
        }?.title
    }

    func testShortcuts() {
        for (key, title) in [
            "⌘T": "New Tab", "⌘N": "New Window", "⌘W": "Close Tab", "⇧⌘W": "Close Window",
            "⇧⌘T": "Reopen Closed Tab", "⌘L": "Open Location…", "⌃⌘S": "Hide Sidebar", "⌘R": "Reload Page",
            "⌘D": "Add Bookmark", "⌘F": "Find…", "⌘G": "Find Next", "⇧⌘G": "Find Previous", "⌘+": "Zoom In", "⌘-": "Zoom Out",
            "⌘0": "Actual Size", "⌘P": "Print…", "⌘,": "Settings…", "⌘[": "Back", "⌘]": "Forward", "⌃⇥": "Show Next Tab", "⌃⇧⇥": "Show Previous Tab",
        ] {
            XCTAssertEqual(menuTitle(for: key), title, key)
        }
    }
}
