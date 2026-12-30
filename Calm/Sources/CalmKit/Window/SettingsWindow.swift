import AppKit
import SwiftUI

enum SettingsSection { case general, about }

/// The one small settings window.
@MainActor
final class SettingsWindow: NSWindowController {
    init(browser: Browser, section: SettingsSection = .general) {
        let view = NSHostingController(rootView: SettingsView(browser: browser, section: section))
        let window = NSWindow(contentViewController: view)
        window.styleMask = [.titled, .closable]
        window.title = "Settings"
        window.isReleasedWhenClosed = false
        window.isRestorable = false
        window.center()
        super.init(window: window)
    }

    required init?(coder: NSCoder) { fatalError("The settings window is made in code.") }

    /// So that ⌘W closes this window too.
    @objc func closeTab(_ sender: Any?) {
        window?.close()
    }
}

private struct SettingsView: View {
    let browser: Browser
    @State var section: SettingsSection

    var body: some View {
        TabView(selection: $section) {
            GeneralSettings(browser: browser)
                .tabItem { Label("General", systemImage: "gearshape") }
                .tag(SettingsSection.general)
            AboutSettings(browser: browser)
                .tabItem { Label("About", systemImage: "info.circle") }
                .tag(SettingsSection.about)
        }
        .padding()
        .frame(width: 480, height: 360)
    }
}

private struct GeneralSettings: View {
    @Bindable var browser: Browser

    var body: some View {
        Form {
            Picker("Theme", selection: $browser.settings.theme) {
                ForEach(Theme.allCases, id: \.self) { Text($0.name).tag($0) }
            }
            Picker("Search with", selection: $browser.settings.searchEngine) {
                ForEach(SearchEngine.allCases, id: \.self) { Text($0.name).tag($0) }
            }
            Toggle("Close tabs I haven't looked at for 12 hours", isOn: $browser.settings.closesOldTabs)
            Toggle("Show the hidden sidebar when the pointer is at the left edge", isOn: $browser.settings.revealsSidebarOnHover)
        }
        .formStyle(.grouped)
    }
}

private struct AboutSettings: View {
    let browser: Browser

    private var version: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0"
    }

    var body: some View {
        VStack(spacing: 10) {
            Text("Calm \(version)").font(.headline)
            HStack {
                Button("Read the code") { open("https://github.com/BakedToken/calm") }
                Button("Get new versions") { open("https://github.com/BakedToken/calm/releases") }
            }
            Text("Security fixes for web pages come with macOS updates.")
                .foregroundStyle(.secondary)
            Button("Open Software Update") {
                let page = "x-apple.systempreferences:com.apple.Software-Update-Settings.extension"
                NSWorkspace.shared.open(URL(string: page)!)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func open(_ address: String) {
        let url = URL(string: address)!
        if let window = browser.frontWindow {
            window.tabs.open(url)
            window.window?.makeKeyAndOrderFront(nil)
        } else {
            browser.openWindow(url)
        }
    }
}

extension Browser {
    func showSettings() {
        let controller = settingsWindow ?? SettingsWindow(browser: self)
        settingsWindow = controller
        controller.showWindow(nil)
        controller.window?.makeKeyAndOrderFront(nil)
    }
}
