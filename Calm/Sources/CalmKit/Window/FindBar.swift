import AppKit
import WebKit

/// Finds words on the page.
@MainActor
final class FindBar: NSView, NSSearchFieldDelegate {
    var page: () -> WKWebView? = { nil }
    var onClose: () -> Void = {}

    let field = NSSearchField()
    private let message = NSTextField(labelWithString: "")

    var text: String {
        get { field.stringValue }
        set { field.stringValue = newValue }
    }

    var shownMessage: String { message.stringValue }

    init() {
        super.init(frame: .zero)
        field.placeholderString = "Find on this page"
        field.delegate = self
        field.sendsSearchStringImmediately = false
        field.sendsWholeSearchString = true
        message.textColor = .secondaryLabelColor
        let previous = button("chevron.up", "Previous match", #selector(findPrevious))
        let next = button("chevron.down", "Next match", #selector(findNext))
        let done = button("xmark", "Close find", #selector(close))
        let spacer = NSView()
        spacer.setContentHuggingPriority(.init(1), for: .horizontal)
        let row = NSStackView(views: [spacer, message, field, previous, next, done])
        row.edgeInsets = NSEdgeInsets(top: 6, left: 12, bottom: 6, right: 12)
        row.translatesAutoresizingMaskIntoConstraints = false
        addSubview(row)
        NSLayoutConstraint.activate([
            row.topAnchor.constraint(equalTo: topAnchor),
            row.bottomAnchor.constraint(equalTo: bottomAnchor),
            row.leadingAnchor.constraint(equalTo: leadingAnchor),
            row.trailingAnchor.constraint(equalTo: trailingAnchor),
            field.widthAnchor.constraint(equalToConstant: 240),
        ])
    }

    required init?(coder: NSCoder) { fatalError("The find bar is made in code.") }

    private func button(_ symbol: String, _ label: String, _ action: Selector) -> NSButton {
        let button = NSButton(
            image: NSImage(systemSymbolName: symbol, accessibilityDescription: label)!, target: self, action: action)
        button.isBordered = false
        button.setAccessibilityLabel(label)
        button.toolTip = label
        return button
    }

    func find(backwards: Bool = false) async {
        guard let page = page(), !text.isEmpty else {
            clearHighlights()
            return message.stringValue = ""
        }
        let found = try? await page.callAsyncJavaScript(
            FindScript.find, arguments: ["text": text, "step": backwards ? -1 : 1], contentWorld: FindScript.world)
        if let counts = found as? [Int], counts.count == 2, counts[1] > 0 {
            return message.stringValue = "\(counts[0]) of \(counts[1])"
        }
        // In a frame or a PDF, which the script doesn't read, WebKit can still jump to it.
        let configuration = WKFindConfiguration()
        configuration.backwards = backwards
        let result = try? await page.find(text, configuration: configuration)
        message.stringValue = result?.matchFound == true ? "" : "No matches"
    }

    func clearHighlights() {
        message.stringValue = ""
        let page = page()
        Task { _ = try? await page?.callAsyncJavaScript(FindScript.clear, contentWorld: FindScript.world) }
    }

    func controlTextDidChange(_ notification: Notification) {
        Task { await find() }
    }

    @objc func findNext() { Task { await find() } }
    @objc func findPrevious() { Task { await find(backwards: true) } }
    @objc func close() {
        clearHighlights()
        onClose()
    }

    func control(_ control: NSControl, textView: NSTextView, doCommandBy command: Selector) -> Bool {
        switch command {
        case #selector(NSResponder.insertNewline(_:)):
            NSApp.currentEvent?.modifierFlags.contains(.shift) == true ? findPrevious() : findNext()
            return true
        case #selector(NSResponder.cancelOperation(_:)):
            close()
            return true
        default:
            return false
        }
    }
}
