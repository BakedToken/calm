import Foundation
import Observation

struct Bookmark: Codable, Equatable, Identifiable {
    let id: UUID
    var title: String
    var url: URL
}

struct BookmarkFolder: Codable, Equatable, Identifiable {
    let id: UUID
    var name: String
    var bookmarks: [Bookmark]
}

/// One line of the bookmarks list. In the file, a folder is the one with "bookmarks" inside.
enum BookmarkItem: Codable, Equatable, Identifiable {
    case bookmark(Bookmark)
    case folder(BookmarkFolder)

    var id: UUID {
        switch self {
        case .bookmark(let bookmark): bookmark.id
        case .folder(let folder): folder.id
        }
    }

    private enum Keys: String, CodingKey { case bookmarks }

    init(from decoder: any Decoder) throws {
        if try decoder.container(keyedBy: Keys.self).contains(.bookmarks) {
            self = .folder(try BookmarkFolder(from: decoder))
        } else {
            self = .bookmark(try Bookmark(from: decoder))
        }
    }

    func encode(to encoder: any Encoder) throws {
        switch self {
        case .bookmark(let bookmark): try bookmark.encode(to: encoder)
        case .folder(let folder): try folder.encode(to: encoder)
        }
    }
}

@MainActor
@Observable
final class Bookmarks {
    private(set) var items: [BookmarkItem]
    /// Called when something should be said to the person.
    @ObservationIgnored var report: (Notice) -> Void = { _ in }
    @ObservationIgnored private let file: SavedFile<[BookmarkItem]>
    /// Set when the file was damaged, so it can be said once someone is listening.
    @ObservationIgnored let damaged: URL?

    init(folder: URL) {
        file = SavedFile(folder.appending(path: "Bookmarks.json"), empty: [])
        let loaded = file.load()
        items = loaded.value
        damaged = loaded.setAside
    }

    /// Every bookmark, including those in folders.
    var all: [Bookmark] {
        items.flatMap {
            switch $0 {
            case .bookmark(let bookmark): [bookmark]
            case .folder(let folder): folder.bookmarks
            }
        }
    }

    func contains(_ url: URL) -> Bool {
        all.contains { $0.url == url }
    }

    func add(title: String, url: URL) {
        guard !contains(url) else { return }
        items.append(.bookmark(Bookmark(id: UUID(), title: title, url: url)))
        save()
    }

    func addFolder(named name: String) {
        items.append(.folder(BookmarkFolder(id: UUID(), name: name, bookmarks: [])))
        save()
    }

    func rename(_ id: UUID, to name: String) {
        items = items.map { item in
            switch item {
            case .bookmark(var bookmark):
                if bookmark.id == id { bookmark.title = name }
                return .bookmark(bookmark)
            case .folder(var folder):
                if folder.id == id { folder.name = name }
                for index in folder.bookmarks.indices where folder.bookmarks[index].id == id {
                    folder.bookmarks[index].title = name
                }
                return .folder(folder)
            }
        }
        save()
    }

    func delete(_ id: UUID) {
        _ = take(id)
        save()
    }

    /// `index` is the place in the list it goes to, counted once it has been taken out.
    func move(_ id: UUID, toFolder folderID: UUID?, at index: Int) {
        if let folderID {
            // Only a bookmark fits in a folder.
            guard case .bookmark(let bookmark)? = find(id), case .folder? = find(folderID) else { return }
            _ = take(id)
            items = items.map { item in
                guard case .folder(var folder) = item, folder.id == folderID else { return item }
                folder.bookmarks.insert(bookmark, at: min(max(index, 0), folder.bookmarks.count))
                return .folder(folder)
            }
        } else {
            guard let item = take(id) else { return }
            items.insert(item, at: min(max(index, 0), items.count))
        }
        save()
    }

    /// What happens when one line is dragged onto another: into a folder, or in front of a bookmark.
    /// With no target it goes to the end of the list.
    func drop(_ id: UUID, on target: UUID?) {
        guard id != target else { return }
        guard let target else { return move(id, toFolder: nil, at: items.count) }
        if case .folder(let folder)? = items.first(where: { $0.id == target }), case .bookmark? = find(id) {
            return move(id, toFolder: folder.id, at: folder.bookmarks.count)
        }
        for case .folder(let folder) in items where folder.bookmarks.contains(where: { $0.id == target }) {
            let rest = folder.bookmarks.filter { $0.id != id }
            return move(id, toFolder: folder.id, at: rest.firstIndex { $0.id == target } ?? rest.count)
        }
        let rest = items.filter { $0.id != id }
        move(id, toFolder: nil, at: rest.firstIndex { $0.id == target } ?? rest.count)
    }

    private func find(_ id: UUID) -> BookmarkItem? {
        items.first { $0.id == id } ?? all.first { $0.id == id }.map(BookmarkItem.bookmark)
    }

    private func take(_ id: UUID) -> BookmarkItem? {
        let found = find(id)
        items.removeAll { $0.id == id }
        items = items.map { item in
            guard case .folder(var folder) = item else { return item }
            folder.bookmarks.removeAll { $0.id == id }
            return .folder(folder)
        }
        return found
    }

    private func save() {
        do {
            try file.save(items)
        } catch {
            report(Notice(text: "Bookmarks couldn't be saved. Check that your disk isn't full."))
        }
    }
}
