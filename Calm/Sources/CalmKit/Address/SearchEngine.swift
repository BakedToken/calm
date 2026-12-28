import Foundation

/// Where words typed in the address field are searched for.
enum SearchEngine: String, Codable, CaseIterable {
    case duckDuckGo, startpage, brave, google

    var name: String {
        switch self {
        case .duckDuckGo: "DuckDuckGo"
        case .startpage: "Startpage"
        case .brave: "Brave Search"
        case .google: "Google"
        }
    }

    func url(for words: String) -> URL {
        let page = switch self {
        case .duckDuckGo: "https://duckduckgo.com/"
        case .startpage: "https://www.startpage.com/do/search"
        case .brave: "https://search.brave.com/search"
        case .google: "https://www.google.com/search"
        }
        // Only plain letters and digits are left as they are, so nothing typed changes the address.
        let plain = CharacterSet(charactersIn: "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-._~")
        return URL(string: "\(page)?q=\(words.addingPercentEncoding(withAllowedCharacters: plain) ?? "")")!
    }
}

extension URL {
    /// The short form the address field shows. Names with non-Latin letters stay in their coded
    /// form (xn--…), so a look-alike address can't pass for a real one.
    var shownAddress: String {
        guard var host = URLComponents(url: self, resolvingAgainstBaseURL: false)?.encodedHost, !host.isEmpty
        else { return absoluteString }
        if host.hasPrefix("www.") { host.removeFirst(4) }
        if let port { host += ":\(port)" }
        return host
    }
}
