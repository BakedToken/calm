import AppKit
import SwiftUI
import WebKit

/// Everything beside the sidebar: a message line when needed, and the page.
@MainActor
final class PageArea: NSViewController {
    var onCloseNotice: () -> Void = {}
    var onRetry: () -> Void = {}
    var onSearch: (String) -> Void = { _ in }
    private var problemView: NSHostingView<ProblemView>?
    private(set) var shownProblem: PageProblem?
    private(set) var shownPage: WKWebView?

    let findBar = FindBar()
    private let container = NSView()
    private let noticeLabel = NSTextField(wrappingLabelWithString: "")
    private let showFileButton = NSButton(title: "Show in Finder", target: nil, action: nil)
    private var noticeBar = NSStackView()
    private var noticeFile: URL?
    private let stack = NSStackView()

    override func loadView() {
        view = ColoredView(frame: NSRect(x: 0, y: 0, width: 800, height: 700))
    }

    /// Behind the find bar, the toolbar and a blank tab.
    var color: NSColor? {
        get { (view as? ColoredView)?.color }
        set { (view as? ColoredView)?.color = newValue }
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        setUp()
    }

    private var isSetUp = false

    private func setUp() {
        guard !isSetUp else { return }
        isSetUp = true
        let close = NSButton(
            image: NSImage(systemSymbolName: "xmark", accessibilityDescription: "Close message")!,
            target: self, action: #selector(closeNotice))
        close.isBordered = false
        close.setAccessibilityLabel("Close message")
        showFileButton.target = self
        showFileButton.action = #selector(showFile)
        showFileButton.controlSize = .small
        noticeLabel.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        noticeLabel.setContentHuggingPriority(.defaultLow, for: .horizontal)
        noticeBar = NSStackView(views: [noticeLabel, showFileButton, close])
        noticeBar.edgeInsets = NSEdgeInsets(top: 6, left: 12, bottom: 6, right: 12)
        noticeBar.isHidden = true

        findBar.isHidden = true
        findBar.page = { [weak self] in self?.shownPage }
        container.setContentHuggingPriority(.init(1), for: .vertical)
        stack.orientation = .vertical
        stack.spacing = 0
        stack.distribution = .fill
        stack.addArrangedSubview(noticeBar)
        stack.addArrangedSubview(findBar)
        stack.addArrangedSubview(container)
        stack.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            stack.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            stack.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            noticeBar.widthAnchor.constraint(equalTo: stack.widthAnchor),
            findBar.widthAnchor.constraint(equalTo: stack.widthAnchor),
            container.widthAnchor.constraint(equalTo: stack.widthAnchor),
        ])
    }

    /// Puts a tab's page on screen. A blank tab shows nothing.
    func show(_ tab: BrowserTab) {
        loadViewIfNeeded()
        setUp()
        let page = tab.webView
        defer { showProblem(of: tab) }
        // Only on a change, so a video in full screen isn't pulled back.
        guard page !== shownPage else { return }
        shownPage?.removeFromSuperview()
        shownPage = page
        guard let page else { return }
        page.frame = container.bounds
        page.autoresizingMask = [.width, .height]
        container.addSubview(page)
    }

    private func showProblem(of tab: BrowserTab) {
        shownPage?.isHidden = tab.problem != nil
        guard tab.problem != shownProblem else { return }
        shownProblem = tab.problem
        problemView?.removeFromSuperview()
        problemView = nil
        guard let problem = tab.problem else { return }
        let view = NSHostingView(
            rootView: ProblemView(
                problem: problem, search: tab.searchOffer,
                retry: { [weak self] in self?.onRetry() },
                searchFor: { [weak self] in self?.onSearch($0) }))
        view.sizingOptions = []
        view.frame = container.bounds
        view.autoresizingMask = [.width, .height]
        container.addSubview(view)
        problemView = view
    }

    func show(_ notice: Notice?) {
        loadViewIfNeeded()
        setUp()
        noticeBar.isHidden = notice == nil
        noticeLabel.stringValue = notice?.text ?? ""
        noticeFile = notice?.file
        showFileButton.isHidden = notice?.file == nil
    }

    var shownNotice: String? { noticeBar.isHidden ? nil : noticeLabel.stringValue }

    @objc private func closeNotice() { onCloseNotice() }

    @objc private func showFile() {
        guard let noticeFile else { return }
        NSWorkspace.shared.activateFileViewerSelecting([noticeFile])
    }
}

private final class ColoredView: NSView {
    var color: NSColor? {
        didSet { if color != oldValue { needsDisplay = true } }
    }

    override func draw(_ dirtyRect: NSRect) {
        guard let color else { return }
        color.setFill()
        dirtyRect.fill()
    }
}
