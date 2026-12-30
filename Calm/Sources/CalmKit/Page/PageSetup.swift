import WebKit

/// How every web page is set up.
@MainActor
enum PageSetup {
    static func configuration(for browser: Browser) -> WKWebViewConfiguration {
        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = browser.dataStore
        configuration.applicationNameForUserAgent = "Version/\(safariVersion) Safari/605.1.15"
        configuration.preferences.javaScriptCanOpenWindowsAutomatically = false
        configuration.preferences.isElementFullscreenEnabled = false
        FullScreenFill.install(in: configuration.userContentController)
        TypingWatcher.install(in: configuration.userContentController)
        return configuration
    }

    /// Many sites turn away browsers they don't know, so pages see the same name as in Safari.
    private static let safariVersion: String = {
        let safari = Bundle(url: URL(filePath: "/Applications/Safari.app"))
        let version = safari?.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String
        guard let version, version.wholeMatch(of: #/\d+(\.\d+)*/#) != nil else { return "26.0" }
        return version
    }()
}
