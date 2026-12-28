import SwiftUI

/// Bookmarks on top, open tabs below.
struct Sidebar: View {
    let browser: Browser
    let tabs: TabList

    var body: some View {
        List(selection: selection) {
            Section("Bookmarks") {
                ForEach(browser.bookmarks.items) { item in
                    Group {
                        switch item {
                        case .bookmark(let bookmark):
                            BookmarkRow(bookmark: bookmark, tabs: tabs)
                        case .folder(let folder):
                            DisclosureGroup(folder.name) {
                                ForEach(folder.bookmarks) { BookmarkRow(bookmark: $0, tabs: tabs) }
                            }
                        }
                    }
                    .selectionDisabled()
                }
            }
            Section("Tabs") {
                ForEach(tabs.tabs) { TabRow(tab: $0, tabs: tabs) }
            }
        }
        .listStyle(.sidebar)
    }

    private var selection: Binding<UUID?> {
        Binding(
            get: { tabs.selected.id },
            set: { id in
                if let tab = tabs.tabs.first(where: { $0.id == id }) { tabs.select(tab) }
            })
    }
}

private struct BookmarkRow: View {
    let bookmark: Bookmark
    let tabs: TabList

    var body: some View {
        Button {
            tabs.selected.open(bookmark.url)
        } label: {
            Text(bookmark.title).lineLimit(1).truncationMode(.tail)
                .frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(bookmark.title)
    }
}

private struct TabRow: View {
    let tab: BrowserTab
    let tabs: TabList
    @State private var isPointedAt = false

    var body: some View {
        HStack(spacing: 4) {
            Text(tab.title).lineLimit(1).truncationMode(.tail)
            Spacer(minLength: 0)
            Button {
                tabs.close(tab)
            } label: {
                Image(systemName: "xmark").font(.caption)
            }
            .buttonStyle(.borderless)
            .opacity(isPointedAt ? 1 : 0)
            .accessibilityLabel("Close tab")
        }
        .help(tab.title)
        .contentShape(Rectangle())
        .onHover { isPointedAt = $0 }
    }
}
