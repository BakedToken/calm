import Foundation

/// The choices that are remembered.
struct Settings: Codable, Equatable {
    var searchEngine = SearchEngine.duckDuckGo
    var closesOldTabs = true
    var hidesSidebar = false
    var revealsSidebarOnHover = false
    var theme = Theme.system
}

extension Settings {
    /// A file from an older version lacks the newer choices, which keep their usual values.
    init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        self.init()
        theme = try values.decodeIfPresent(Theme.self, forKey: .theme) ?? theme
        searchEngine = try values.decodeIfPresent(SearchEngine.self, forKey: .searchEngine) ?? searchEngine
        closesOldTabs = try values.decodeIfPresent(Bool.self, forKey: .closesOldTabs) ?? closesOldTabs
        hidesSidebar = try values.decodeIfPresent(Bool.self, forKey: .hidesSidebar) ?? hidesSidebar
        revealsSidebarOnHover =
            try values.decodeIfPresent(Bool.self, forKey: .revealsSidebarOnHover) ?? revealsSidebarOnHover
    }
}
