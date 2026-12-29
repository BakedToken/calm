import AppKit
import SwiftUI

/// What a right-click in the bookmarks offers.
enum BookmarkAction: String {
    case openInNewTab = "Open in New Tab"
    case rename = "Rename"
    case delete = "Delete"
    case newFolder = "New Folder"

    static func menu(for item: BookmarkItem?) -> [BookmarkAction] {
        switch item {
        case nil: [.newFolder]
        case .bookmark: [.openInNewTab, .rename, .delete]
        case .folder: [.rename, .delete]
        }
    }
}

/// Bookmarks on top, open tabs below.
struct Sidebar: View {
    let browser: Browser
    let tabs: TabList
    /// The bookmark or folder whose name is being typed.
    @State private var renaming: UUID?

    var body: some View {
        List(selection: selection) {
            Section {
                ForEach(browser.bookmarks.items) { item in
                    Group {
                        switch item {
                        case .bookmark(let bookmark):
                            row(item, name: bookmark.title)
                        case .folder(let folder):
                            DisclosureGroup {
                                ForEach(folder.bookmarks) { row(.bookmark($0), name: $0.title) }
                            } label: {
                                row(item, name: folder.name)
                            }
                        }
                    }
                    .selectionDisabled()
                }
            } header: {
                Text("Bookmarks")
                    .contextMenu { newFolderButton }
                    .dropDestination(for: String.self) { dropped, _ in drop(dropped, on: nil) }
            }
            Section("Tabs") {
                ForEach(tabs.tabs) { TabRow(tab: $0, tabs: tabs) }
            }
        }
        .listStyle(.sidebar)
        .scrollContentBackground(browser.settings.theme == .system ? .automatic : .hidden)
        .background(browser.settings.theme.background.map { Color(nsColor: $0) } ?? .clear)
        .tint(browser.settings.theme.accent.map { Color(nsColor: $0) })
        // A right-click on the empty part of the sidebar.
        .contextMenu(forSelectionType: UUID.self) { ids in
            if ids.isEmpty { newFolderButton }
        }
    }

    private var selection: Binding<UUID?> {
        Binding(
            get: { tabs.selected.id },
            set: { id in
                if let tab = tabs.tabs.first(where: { $0.id == id }) { tabs.select(tab) }
            })
    }

    private var newFolderButton: some View {
        Button(BookmarkAction.newFolder.rawValue) {
            browser.bookmarks.addFolder(named: "New Folder")
            renaming = browser.bookmarks.items.last?.id
        }
    }

    private func row(_ item: BookmarkItem, name: String) -> some View {
        BookmarkRow(
            name: name, isRenaming: renaming == item.id,
            open: { open(item) },
            renamed: { newName in
                renaming = nil
                if !newName.isEmpty { browser.bookmarks.rename(item.id, to: newName) }
            }
        )
        .contextMenu {
            ForEach(BookmarkAction.menu(for: item), id: \.self) { action in
                Button(action.rawValue) { perform(action, on: item) }
            }
        }
        .draggable(item.id.uuidString)
        .dropDestination(for: String.self) { dropped, _ in drop(dropped, on: item.id) }
    }

    private func open(_ item: BookmarkItem) {
        guard case .bookmark(let bookmark) = item else { return }
        if NSEvent.modifierFlags.contains(.command) {
            tabs.open(bookmark.url, inBackground: true)
        } else {
            tabs.selected.open(bookmark.url)
        }
    }

    private func perform(_ action: BookmarkAction, on item: BookmarkItem) {
        switch action {
        case .openInNewTab:
            if case .bookmark(let bookmark) = item { tabs.open(bookmark.url) }
        case .rename: renaming = item.id
        case .delete: browser.bookmarks.delete(item.id)
        case .newFolder: break
        }
    }

    private func drop(_ dropped: [String], on target: UUID?) -> Bool {
        guard let id = dropped.first.flatMap(UUID.init(uuidString:)) else { return false }
        browser.bookmarks.drop(id, on: target)
        return true
    }
}

private struct BookmarkRow: View {
    let name: String
    let isRenaming: Bool
    let open: () -> Void
    let renamed: (String) -> Void
    @State private var typed = ""
    @FocusState private var isTyping: Bool

    var body: some View {
        if isRenaming {
            TextField("Name", text: $typed)
                .focused($isTyping)
                .onSubmit { renamed(typed) }
                .onExitCommand { renamed("") }
                .onAppear {
                    typed = name
                    isTyping = true
                }
        } else {
            Text(name).lineLimit(1).truncationMode(.tail)
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
                .onTapGesture(perform: open)
                .help(name)
                .accessibilityAddTraits(.isButton)
        }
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
