import AppKit
import SwiftUI

/// The list behind the toolbar's download button.
struct DownloadsView: View {
    let downloads: Downloads

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if downloads.items.isEmpty {
                Text("No downloads").foregroundStyle(.secondary)
            }
            ForEach(downloads.items.reversed()) { item in
                HStack(spacing: 8) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(item.name).lineLimit(1).truncationMode(.middle)
                        switch item.state {
                        case .running: ProgressView(value: item.progress)
                        case .done: Text("Downloaded").font(.caption).foregroundStyle(.secondary)
                        case .failed: Text("Didn't finish").font(.caption).foregroundStyle(.secondary)
                        }
                    }
                    Spacer(minLength: 8)
                    switch item.state {
                    case .running:
                        Button("Cancel") { downloads.cancel(item) }
                    case .done:
                        Button("Show in Finder") {
                            if let file = item.file { NSWorkspace.shared.activateFileViewerSelecting([file]) }
                        }
                    case .failed:
                        EmptyView()
                    }
                }
            }
        }
        .padding(12)
        .frame(width: 320, alignment: .leading)
    }
}
