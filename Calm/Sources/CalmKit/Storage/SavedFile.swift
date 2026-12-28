import Foundation

/// A small readable file holding one thing, such as the bookmarks.
struct SavedFile<Value: Codable> {
    let url: URL
    let empty: Value

    init(_ url: URL, empty: Value) {
        self.url = url
        self.empty = empty
    }

    /// A damaged file is renamed, not replaced, and the new name is returned.
    func load() -> (value: Value, setAside: URL?) {
        guard FileManager.default.fileExists(atPath: url.path) else { return (empty, nil) }
        if let value = read() { return (value, nil) }
        return (empty, try? moveAside())
    }

    func save(_ value: Value) throws {
        // Never write over a file that can't be read back.
        if FileManager.default.fileExists(atPath: url.path), read() == nil { _ = try moveAside() }
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try encoder.encode(value).write(to: url, options: .atomic)
    }

    private func read() -> Value? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(Value.self, from: data)
    }

    private func moveAside() throws -> URL {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd 'at' HH.mm.ss"
        let name = url.deletingPathExtension().lastPathComponent + " (damaged \(formatter.string(from: Date())))"
        let folder = url.deletingLastPathComponent()
        var target = folder.appending(path: "\(name).json")
        var number = 2
        while FileManager.default.fileExists(atPath: target.path) {
            target = folder.appending(path: "\(name) \(number).json")
            number += 1
        }
        try FileManager.default.moveItem(at: url, to: target)
        return target
    }
}
