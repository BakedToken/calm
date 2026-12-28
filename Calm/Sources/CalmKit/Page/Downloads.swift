import CoreServices
import Foundation
import Observation
import WebKit

/// One file being fetched, or fetched.
@MainActor
@Observable
final class Download: Identifiable {
    enum State { case running, done, failed }

    nonisolated let id = UUID()
    var name = "Download"
    var file: URL?
    var progress = 0.0
    var state = State.running
    @ObservationIgnored let download: WKDownload
    @ObservationIgnored var watch: NSKeyValueObservation?

    init(_ download: WKDownload) {
        self.download = download
    }
}

/// The downloads since Calm was opened. The list is only in memory.
@MainActor
@Observable
final class Downloads: NSObject, WKDownloadDelegate {
    private(set) var items: [Download] = []
    @ObservationIgnored var folder = URL.downloadsDirectory

    func add(_ download: WKDownload) {
        let item = Download(download)
        item.watch = download.progress.observe(\.fractionCompleted) { [weak item] progress, _ in
            let done = progress.fractionCompleted
            Task { @MainActor in item?.progress = done }
        }
        items.append(item)
        download.delegate = self
    }

    func cancel(_ item: Download) {
        item.download.cancel { _ in
            MainActor.assumeIsolated {
                if let file = item.file { try? FileManager.default.removeItem(at: file) }
            }
        }
        items.removeAll { $0 === item }
    }

    /// A name that stays inside the folder, doesn't hide the file and isn't taken.
    static func safeName(_ suggested: String, in folder: URL, taken: Set<String> = []) -> URL {
        // Control characters, and the hidden marks that turn text around, have no place in a name.
        let turning: Set<Unicode.Scalar> = [
            "\u{061C}", "\u{200E}", "\u{200F}", "\u{202A}", "\u{202B}", "\u{202C}", "\u{202D}", "\u{202E}",
            "\u{2066}", "\u{2067}", "\u{2068}", "\u{2069}",
        ]
        var scalars = String.UnicodeScalarView()
        for scalar in suggested.unicodeScalars
        where scalar.properties.generalCategory != .control && !turning.contains(scalar) {
            scalars.append(scalar)
        }
        var name = ""
        for character in String(scalars) {
            name.append("/:".contains(character) ? "-" : character)
        }
        while let first = name.first, ".- ".contains(first) { name.removeFirst() }
        if name.isEmpty { name = "Download" }
        // The Mac writes "é" as a letter and an accent, which is longer. Measure the name as written.
        name = name.decomposedStringWithCanonicalMapping

        var ending = (name as NSString).pathExtension
        var stem = (name as NSString).deletingPathExtension
        if ending.utf8.count > 20 { (stem, ending) = (name, "") }
        // File names may not be longer than 255 bytes.
        while stem.utf8.count > 200 { stem.removeLast() }
        let suffix = ending.isEmpty ? "" : ".\(ending)"

        let used = Set(taken.map { $0.lowercased() })
        var candidate = stem + suffix
        var number = 2
        while used.contains(candidate.lowercased())
            || FileManager.default.fileExists(atPath: folder.appending(path: candidate).path)
        {
            candidate = "\(stem) \(number)\(suffix)"
            number += 1
        }
        return folder.appending(path: candidate, directoryHint: .notDirectory)
    }

    func download(
        _ download: WKDownload, decideDestinationUsing response: URLResponse, suggestedFilename: String
    ) async -> URL? {
        let taken = Set(items.compactMap { $0.state == .running ? $0.file?.lastPathComponent : nil })
        let file = Self.safeName(suggestedFilename, in: folder, taken: taken)
        if let item = item(download) {
            item.file = file
            item.name = file.lastPathComponent
        }
        return file
    }

    func downloadDidFinish(_ download: WKDownload) {
        guard let item = item(download) else { return }
        if let file = item.file { Self.markAsDownloaded(file) }
        item.progress = 1
        item.state = .done
    }

    func download(_ download: WKDownload, didFailWithError error: any Error, resumeData: Data?) {
        item(download)?.state = .failed
    }

    private func item(_ download: WKDownload) -> Download? {
        items.first { $0.download === download }
    }

    /// Marks the file so the Mac checks it before opening it, without noting where it came from.
    private static func markAsDownloaded(_ file: URL) {
        var values = URLResourceValues()
        values.quarantineProperties = [
            kLSQuarantineTypeKey as String: kLSQuarantineTypeWebDownload as String,
            kLSQuarantineAgentNameKey as String: "Calm",
        ]
        var marked = file
        try? marked.setResourceValues(values)
        removexattr(file.path, "com.apple.metadata:kMDItemWhereFroms", 0)
    }
}
