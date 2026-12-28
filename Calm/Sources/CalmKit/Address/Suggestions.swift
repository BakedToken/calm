import Foundation

/// A page offered while typing: an open tab or a bookmark.
struct Suggestion: Equatable {
    enum Kind: Equatable {
        case tab(UUID)
        case bookmark
    }

    let kind: Kind
    let title: String
    let url: URL
}

/// Matches what's typed against what's already on this Mac. Nothing is sent anywhere.
enum Suggestions {
    static func matches(
        _ typed: String, tabs: [(id: UUID, title: String, url: URL)], bookmarks: [Bookmark]
    ) -> [Suggestion] {
        let wanted = plain(typed.trimmingCharacters(in: .whitespacesAndNewlines))
        guard !wanted.isEmpty else { return [] }
        let candidates =
            tabs.map { Suggestion(kind: .tab($0.id), title: $0.title, url: $0.url) }
            + bookmarks.map { Suggestion(kind: .bookmark, title: $0.title, url: $0.url) }
        var seen: Set<String> = []
        var found: [Suggestion] = []
        for candidate in candidates where found.count < 6 && isMatch(wanted, candidate) {
            var address = candidate.url.absoluteString
            if address.hasSuffix("/") { address.removeLast() }
            if seen.insert(address).inserted { found.append(candidate) }
        }
        return found
    }

    private static func isMatch(_ wanted: String, _ candidate: Suggestion) -> Bool {
        var host = candidate.url.host() ?? ""
        if host.hasPrefix("www.") { host.removeFirst(4) }
        let address = plain(host + candidate.url.path())
        return startsAWord(wanted, in: plain(candidate.title)) || startsAWord(wanted, in: plain(host))
            || address.hasPrefix(wanted)
    }

    private static func plain(_ text: String) -> String {
        text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
    }

    private static func startsAWord(_ wanted: String, in text: String) -> Bool {
        var from = text.startIndex
        while let range = text.range(of: wanted, range: from..<text.endIndex) {
            if range.lowerBound == text.startIndex { return true }
            let before = text[text.index(before: range.lowerBound)]
            if !before.isLetter && !before.isNumber { return true }
            from = text.index(after: range.lowerBound)
        }
        return false
    }
}
