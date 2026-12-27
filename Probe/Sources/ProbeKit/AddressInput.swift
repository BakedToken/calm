import Foundation

/// Turns what someone types in the address field into an address.
public enum AddressInput {
    /// Returns nil for anything that can't be an address, such as several words.
    public static func url(from text: String) -> URL? {
        let text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, !text.contains(where: \.isWhitespace) else { return nil }
        let lowercased = text.lowercased()
        let hasScheme = lowercased.hasPrefix("https://") || lowercased.hasPrefix("http://")
        return URL(string: hasScheme ? text : "https://\(text)")
    }
}
