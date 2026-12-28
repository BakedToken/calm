import AppKit

/// The menu bar. Actions go to whatever is in front: a page, its window, or the app.
@MainActor
enum MainMenu {
    static func make() -> NSMenu {
        let bar = NSMenu()
        add(to: bar, "Calm", [
            item("About Calm", #selector(NSApplication.orderFrontStandardAboutPanel(_:))),
            .separator(),
            item("Settings…", #selector(CalmApp.showSettings(_:)), ","),
            .separator(),
            item("Hide Calm", #selector(NSApplication.hide(_:)), "h"),
            item("Hide Others", #selector(NSApplication.hideOtherApplications(_:)), "h", [.command, .option]),
            item("Show All", #selector(NSApplication.unhideAllApplications(_:))),
            .separator(),
            item("Quit Calm", #selector(NSApplication.terminate(_:)), "q"),
        ])
        add(to: bar, "File", [
            item("New Window", #selector(CalmApp.newWindow(_:)), "n"),
            item("New Tab", #selector(BrowserWindowController.newTab(_:)), "t"),
            item("Open Location…", #selector(BrowserWindowController.focusAddress(_:)), "l"),
            .separator(),
            item("Close Tab", #selector(BrowserWindowController.closeTab(_:)), "w"),
            item("Close Window", #selector(NSWindow.performClose(_:)), "w", [.command, .shift]),
            .separator(),
            item("Print…", #selector(BrowserWindowController.printPage(_:)), "p"),
        ])
        add(to: bar, "Edit", [
            item("Undo", Selector(("undo:")), "z"),
            item("Redo", Selector(("redo:")), "z", [.command, .shift]),
            .separator(),
            item("Cut", #selector(NSText.cut(_:)), "x"),
            item("Copy", #selector(NSText.copy(_:)), "c"),
            item("Paste", #selector(NSText.paste(_:)), "v"),
            item("Delete", #selector(NSText.delete(_:))),
            item("Select All", #selector(NSText.selectAll(_:)), "a"),
            .separator(),
            item("Find…", #selector(BrowserWindowController.showFind(_:)), "f"),
            item("Find Next", #selector(BrowserWindowController.findNext(_:)), "g"),
            item("Find Previous", #selector(BrowserWindowController.findPrevious(_:)), "g", [.command, .shift]),
        ])
        add(to: bar, "View", [
            item("Hide Sidebar", #selector(BrowserWindowController.toggleSidebar(_:)), "s", [.command, .control]),
            item("Reload Page", #selector(BrowserWindowController.reloadPage(_:)), "r"),
            item("Stop", #selector(BrowserWindowController.stopPage(_:)), "."),
            .separator(),
            item("Actual Size", #selector(BrowserWindowController.actualSize(_:)), "0"),
            item("Zoom In", #selector(BrowserWindowController.zoomIn(_:)), "+"),
            hidden(item("Zoom In", #selector(BrowserWindowController.zoomIn(_:)), "=")),
            item("Zoom Out", #selector(BrowserWindowController.zoomOut(_:)), "-"),
            .separator(),
            item("Enter Full Screen", #selector(NSWindow.toggleFullScreen(_:)), "f", [.command, .control]),
        ])
        add(to: bar, "History", [
            item("Back", #selector(BrowserWindowController.goBack(_:)), "["),
            item("Forward", #selector(BrowserWindowController.goForward(_:)), "]"),
            .separator(),
            item("Reopen Closed Tab", #selector(BrowserWindowController.reopenClosedTab(_:)), "t", [.command, .shift]),
        ])
        add(to: bar, "Bookmarks", [
            item("Add Bookmark", #selector(BrowserWindowController.addBookmark(_:)), "d")
        ])
        let windows = add(to: bar, "Window", [
            item("Minimize", #selector(NSWindow.performMiniaturize(_:)), "m"),
            item("Zoom", #selector(NSWindow.performZoom(_:))),
            .separator(),
            item("Show Next Tab", #selector(BrowserWindowController.showNextTab(_:)), "\t", [.control]),
            // Shift turns Tab into this character.
            item("Show Previous Tab", #selector(BrowserWindowController.showPreviousTab(_:)), "\u{19}", [.control, .shift]),
            .separator(),
            item("Bring All to Front", #selector(NSApplication.arrangeInFront(_:))),
        ])
        NSApplication.shared.windowsMenu = windows
        return bar
    }

    @discardableResult
    private static func add(to bar: NSMenu, _ title: String, _ items: [NSMenuItem]) -> NSMenu {
        let menu = NSMenu(title: title)
        items.forEach(menu.addItem)
        let holder = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        holder.submenu = menu
        bar.addItem(holder)
        return menu
    }

    /// A second key for a menu item, without a second line in the menu.
    private static func hidden(_ item: NSMenuItem) -> NSMenuItem {
        item.isHidden = true
        item.allowsKeyEquivalentWhenHidden = true
        return item
    }

    private static func item(
        _ title: String, _ action: Selector, _ key: String = "", _ modifiers: NSEvent.ModifierFlags = .command
    ) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: key)
        item.keyEquivalentModifierMask = key.isEmpty ? [] : modifiers
        return item
    }
}
