import AppKit

extension Browser {
    /// The window in front, if any.
    var frontWindow: BrowserWindowController? {
        let ordered = NSApplication.shared.orderedWindows.compactMap { $0.windowController as? BrowserWindowController }
        return ordered.first { window in windows.contains { $0 === window } } ?? windows.last
    }

    @discardableResult
    func openWindow(_ url: URL? = nil) -> BrowserWindowController {
        let previous = frontWindow?.window
        let controller = BrowserWindowController(browser: self)
        if let window = controller.window {
            if let previous {
                window.setFrameTopLeftPoint(
                    window.cascadeTopLeft(from: NSPoint(x: previous.frame.minX + 24, y: previous.frame.maxY - 24)))
            } else {
                window.center()
            }
        }
        windows.append(controller)
        controller.showWindow(nil)
        controller.window?.makeKeyAndOrderFront(nil)
        if let url {
            controller.tabs.selected.open(url)
            controller.refresh()
        } else {
            controller.focusAddress(nil)
        }
        return controller
    }
}
