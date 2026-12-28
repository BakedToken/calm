import Foundation

/// What someone meant by the text in the address field.
enum AddressInput: Equatable {
    case nothing
    case address(URL)
    case search(String)

    init(_ typed: String) {
        let text = typed.trimmingCharacters(in: .whitespacesAndNewlines)
        if text.isEmpty {
            self = .nothing
        } else if let url = Self.address(in: text) {
            self = .address(url)
        } else {
            self = .search(text)
        }
    }

    /// Only web addresses count. Anything else, such as `javascript:`, is searched for and never run.
    private static func address(in text: String) -> URL? {
        guard !text.contains(where: \.isWhitespace) else { return nil }
        var rest = text[...]
        var hasScheme = false
        for scheme in ["https://", "http://"] where text.lowercased().hasPrefix(scheme) {
            rest = text.dropFirst(scheme.count)
            hasScheme = true
        }

        // The part before any path. An "@" there means an email address, or a disguised site.
        let authority = rest.prefix { !"/?#".contains($0) }
        guard !authority.contains("@") else { return nil }
        var host = authority
        if let colon = authority.lastIndex(of: ":"), !authority.hasSuffix("]") {
            let port = authority[authority.index(after: colon)...]
            guard UInt16(port) != nil else { return nil }
            host = authority[..<colon]
        }
        guard !host.isEmpty, hasScheme || looksLikeHost(String(host)) else { return nil }
        return URL(string: hasScheme ? text : "https://\(text)")
    }

    private static func looksLikeHost(_ host: String) -> Bool {
        if host.lowercased() == "localhost" { return true }
        var parts = host.split(separator: ".", omittingEmptySubsequences: false)
        if parts.count > 1, parts.last == "" { parts.removeLast() }
        guard parts.count > 1, !parts.contains("") else { return false }
        if parts.count == 4, parts.allSatisfy({ UInt8($0) != nil }) { return true }
        let allowed = host.allSatisfy { $0.isLetter || $0.isNumber || ".-_".contains($0) }
        return allowed && parts.last?.first?.isLetter == true
    }
}
