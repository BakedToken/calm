import AppKit

/// The one field for addresses and search, with the lock, the reload button and the loading line.
@MainActor
final class AddressBar: NSView, NSTextFieldDelegate {
    var onReturn: (String) -> Void = { _ in }
    var onTyping: (String) -> Void = { _ in }
    var onLeave: () -> Void = {}
    var onReloadOrStop: () -> Void = {}
    /// An arrow key, -1 or 1. Returns false when there's no list to move in.
    var onArrow: (Int) -> Bool = { _ in false }
    var onEditingEnded: () -> Void = {}

    let field = AddressField()
    private let lock = NSImageView()
    private let warning = NSTextField(labelWithString: "Not secure")
    private let button = NSButton()
    private let line = NSView()
    private var lineWidth: NSLayoutConstraint?
    /// The whole address, and the short form shown until the field is clicked.
    private var address = ""
    private var shown = ""

    var text: String {
        get { field.stringValue }
        set { field.stringValue = newValue }
    }

    init() {
        super.init(frame: NSRect(x: 0, y: 0, width: 420, height: 28))
        wantsLayer = true
        layer?.cornerRadius = 7
        layer?.masksToBounds = true

        field.placeholderString = "Search or enter address"
        field.isBordered = false
        field.drawsBackground = false
        field.focusRingType = .none
        field.lineBreakMode = .byTruncatingTail
        field.usesSingleLineMode = true
        field.cell?.isScrollable = true
        field.delegate = self
        field.setAccessibilityLabel("Address")
        field.onFocus = { [weak self] in
            guard let self else { return }
            field.stringValue = address
        }

        lock.image = NSImage(systemSymbolName: "lock.fill", accessibilityDescription: "Connection is encrypted")
        lock.contentTintColor = .secondaryLabelColor
        warning.font = .systemFont(ofSize: NSFont.smallSystemFontSize)
        warning.textColor = .secondaryLabelColor
        button.isBordered = false
        button.target = self
        button.action = #selector(reloadOrStop)
        line.wantsLayer = true

        let row = NSStackView(views: [lock, warning, field, button])
        row.spacing = 6
        row.edgeInsets = NSEdgeInsets(top: 0, left: 8, bottom: 0, right: 8)
        field.setContentHuggingPriority(.defaultLow, for: .horizontal)
        field.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        for view in [row, line] {
            view.translatesAutoresizingMaskIntoConstraints = false
            addSubview(view)
        }
        translatesAutoresizingMaskIntoConstraints = false
        let width = widthAnchor.constraint(equalToConstant: 520)
        width.priority = .defaultHigh
        let lineWidth = line.widthAnchor.constraint(equalToConstant: 0)
        self.lineWidth = lineWidth
        NSLayoutConstraint.activate([
            width, widthAnchor.constraint(greaterThanOrEqualToConstant: 220),
            heightAnchor.constraint(equalToConstant: 28),
            row.leadingAnchor.constraint(equalTo: leadingAnchor),
            row.trailingAnchor.constraint(equalTo: trailingAnchor),
            row.centerYAnchor.constraint(equalTo: centerYAnchor),
            line.leadingAnchor.constraint(equalTo: leadingAnchor),
            line.bottomAnchor.constraint(equalTo: bottomAnchor),
            line.heightAnchor.constraint(equalToConstant: 2),
            lineWidth,
        ])
        show(url: nil, connection: .none, isLoading: false, progress: 0)
    }

    required init?(coder: NSCoder) { fatalError("The address bar is made in code.") }

    override func updateLayer() {
        layer?.backgroundColor = NSColor.quaternaryLabelColor.withAlphaComponent(0.12).cgColor
        line.layer?.backgroundColor = NSColor.controlAccentColor.cgColor
    }

    override var wantsUpdateLayer: Bool { true }

    func show(url: URL?, connection: Connection, isLoading: Bool, progress: Double) {
        address = url?.absoluteString ?? ""
        shown = url?.shownAddress ?? ""
        if field.currentEditor() == nil { field.stringValue = shown }
        lock.isHidden = connection != .encrypted
        warning.isHidden = connection != .notEncrypted
        button.isHidden = url == nil
        let (symbol, label) = isLoading ? ("xmark", "Stop loading") : ("arrow.clockwise", "Reload page")
        button.image = NSImage(systemSymbolName: symbol, accessibilityDescription: label)
        button.setAccessibilityLabel(label)
        button.toolTip = label
        line.isHidden = !isLoading
        lineWidth?.constant = bounds.width * progress
    }

    func abandonEditing(in window: NSWindow?) {
        if field.currentEditor() != nil { window?.makeFirstResponder(nil) }
    }

    @objc private func reloadOrStop() { onReloadOrStop() }

    func controlTextDidChange(_ notification: Notification) {
        onTyping(field.stringValue)
    }

    func controlTextDidEndEditing(_ notification: Notification) {
        field.stringValue = shown
        onEditingEnded()
    }

    func control(_ control: NSControl, textView: NSTextView, doCommandBy command: Selector) -> Bool {
        switch command {
        case #selector(NSResponder.insertNewline(_:)):
            let typed = field.stringValue
            onReturn(typed)
            onLeave()
            return true
        case #selector(NSResponder.cancelOperation(_:)):
            onLeave()
            // With no page to go to, the field still has to be left.
            abandonEditing(in: window)
            return true
        case #selector(NSResponder.moveDown(_:)):
            return onArrow(1)
        case #selector(NSResponder.moveUp(_:)):
            return onArrow(-1)
        default:
            return false
        }
    }
}

/// A text field that shows the whole address, all selected, when it's clicked.
final class AddressField: NSTextField {
    var onFocus: () -> Void = {}

    override func becomeFirstResponder() -> Bool {
        onFocus()
        return super.becomeFirstResponder()
    }

    override func mouseDown(with event: NSEvent) {
        if currentEditor() == nil {
            window?.makeFirstResponder(self)
        } else {
            super.mouseDown(with: event)
        }
    }
}
