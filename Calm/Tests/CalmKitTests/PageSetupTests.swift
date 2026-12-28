import WebKit
import XCTest
@testable import CalmKit

@MainActor
final class PageSetupTests: XCTestCase {
    private var browser: Browser!

    override func setUp() async throws {
        browser = Support.browser()
    }

    func testNothingIsSavedByPages() {
        XCTAssertFalse(PageSetup.configuration(for: browser).websiteDataStore.isPersistent)
    }

    func testPagesShareSignIns() {
        let one = PageSetup.configuration(for: browser), two = PageSetup.configuration(for: browser)
        XCTAssertTrue(one.websiteDataStore === two.websiteDataStore)
    }

    func testPagesCantOpenWindowsByThemselves() {
        XCTAssertFalse(PageSetup.configuration(for: browser).preferences.javaScriptCanOpenWindowsAutomatically)
    }

    /// Many sites turn away browsers whose name doesn't end like this.
    func testSitesSeeSafari() async throws {
        let page = WKWebView(frame: .zero, configuration: PageSetup.configuration(for: browser))
        let agent = try await page.evaluateJavaScript("navigator.userAgent") as? String ?? ""
        XCTAssertNotNil(
            agent.range(of: #"Version/\d+(\.\d+)* Safari/605\.1\.15$"#, options: .regularExpression), agent)
    }
}
