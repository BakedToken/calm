import AppKit

/// The colors around the page. Websites keep their own.
enum Theme: String, Codable, CaseIterable {
    case system, sand, ocean, forest, plum, midnight

    var name: String { rawValue.capitalized }

    /// Nil leaves the Mac's own look.
    var background: NSColor? { Self.backgrounds[self] }

    var accent: NSColor? {
        switch self {
        case .system: nil
        case .sand: .systemBrown
        case .ocean: .systemBlue
        case .forest: .systemGreen
        case .plum: .systemPurple
        case .midnight: .systemIndigo
        }
    }

    /// Midnight is always dark. The others follow the Mac's light or dark mode.
    var appearance: NSAppearance? { self == .midnight ? NSAppearance(named: .darkAqua) : nil }

    /// Made once, so that each is the same color every time it's asked for.
    private static let backgrounds: [Theme: NSColor] = [
        .sand: color(light: 0xF3E6CC, dark: 0x3A3021),
        .ocean: color(light: 0xD6E8F8, dark: 0x14293D),
        .forest: color(light: 0xDBEDD9, dark: 0x172E1F),
        .plum: color(light: 0xEEDDF1, dark: 0x311E38),
        .midnight: color(light: 0x151931, dark: 0x151931),
    ]

    private static func color(light: Int, dark: Int) -> NSColor {
        func solid(_ hex: Int) -> NSColor {
            NSColor(
                srgbRed: CGFloat(hex >> 16 & 0xFF) / 255, green: CGFloat(hex >> 8 & 0xFF) / 255,
                blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
        }
        return NSColor(name: nil) { $0.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? solid(dark) : solid(light) }
    }
}
