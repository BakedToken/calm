import AppKit
import Observation
import SwiftUI

/// The list under the address field. It never takes the keyboard: the field keeps typing.
@MainActor
@Observable
final class SuggestionList {
    private(set) var items: [Suggestion] = []
    private(set) var highlighted: Int?
    @ObservationIgnored var onChoose: (Suggestion) -> Void = { _ in }
    @ObservationIgnored private var panel: NSPanel?

    var chosen: Suggestion? { highlighted.map { items[$0] } }

    func show(_ items: [Suggestion], under anchor: NSView) {
        self.items = items
        highlighted = nil
        guard !items.isEmpty, let window = anchor.window, window.isVisible else { return closePanel() }
        let panel = self.panel ?? makePanel()
        self.panel = panel
        let field = window.convertToScreen(anchor.convert(anchor.bounds, to: nil))
        let height = CGFloat(items.count) * SuggestionRows.rowHeight + 10
        panel.setFrame(
            NSRect(x: field.minX, y: field.minY - height - 4, width: field.width, height: height), display: true)
        if panel.parent !== window { window.addChildWindow(panel, ordered: .above) }
    }

    /// Returns false when there's no list, so the key does its usual job.
    func move(_ step: Int) -> Bool {
        guard !items.isEmpty else { return false }
        let next = (highlighted ?? -1) + step
        highlighted = next < 0 ? nil : min(next, items.count - 1)
        return true
    }

    func hide() {
        items = []
        highlighted = nil
        closePanel()
    }

    private func closePanel() {
        guard let panel else { return }
        panel.parent?.removeChildWindow(panel)
        panel.orderOut(nil)
    }

    private func makePanel() -> NSPanel {
        let panel = NSPanel(
            contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.isReleasedWhenClosed = false
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        let background = NSVisualEffectView()
        background.material = .menu
        background.state = .active
        background.wantsLayer = true
        background.layer?.cornerRadius = 8
        let rows = FirstClickView(rootView: SuggestionRows(list: self))
        rows.sizingOptions = []
        rows.frame = background.bounds
        rows.autoresizingMask = [.width, .height]
        background.addSubview(rows)
        panel.contentView = background
        return panel
    }
}

/// Lets a click on the list count even though its window never has the keyboard.
private final class FirstClickView: NSHostingView<SuggestionRows> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

private struct SuggestionRows: View {
    static let rowHeight: CGFloat = 30
    let list: SuggestionList

    var body: some View {
        VStack(spacing: 0) {
            ForEach(Array(list.items.enumerated()), id: \.offset) { index, item in
                HStack(spacing: 8) {
                    Image(systemName: item.kind == .bookmark ? "bookmark" : "square.on.square")
                        .accessibilityLabel(item.kind == .bookmark ? "Bookmark" : "Open tab")
                    Text(item.title).lineLimit(1)
                    Text(item.url.shownAddress).lineLimit(1).foregroundStyle(.secondary)
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 8)
                .frame(height: Self.rowHeight)
                .background(
                    list.highlighted == index ? Color.accentColor.opacity(0.25) : .clear,
                    in: RoundedRectangle(cornerRadius: 5))
                .contentShape(Rectangle())
                .onTapGesture { list.onChoose(item) }
                .accessibilityAddTraits(.isButton)
            }
        }
        .padding(5)
        .frame(maxHeight: .infinity, alignment: .top)
    }
}
