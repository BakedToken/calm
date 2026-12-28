import WebKit
import XCTest
@testable import CalmKit

@MainActor
final class PageProblemTests: XCTestCase {
    private let url = URL(string: "https://bank.example/login")!

    private func problem(_ code: Int) -> PageProblem {
        PageProblem(NSError(domain: NSURLErrorDomain, code: code), url: url)
    }

    func testPlainTitles() {
        XCTAssertEqual(problem(NSURLErrorCannotFindHost).title, "Calm can't find bank.example")
        XCTAssertEqual(problem(NSURLErrorNotConnectedToInternet).title, "You're not connected to the internet")
        XCTAssertEqual(problem(NSURLErrorTimedOut).title, "bank.example took too long to answer")
        XCTAssertEqual(problem(NSURLErrorCannotConnectToHost).title, "This page didn't open")
    }

    func testCertificateProblemOffersNoWayPast() {
        XCTAssertEqual(
            problem(NSURLErrorServerCertificateUntrusted).title, "Calm can't be sure this is really bank.example")
        // Nothing answers WebKit's question about certificates, so its own refusal stands.
        let delegate = PageDelegate(tab: nil)
        XCTAssertFalse(
            delegate.responds(to: NSSelectorFromString("webView:didReceiveAuthenticationChallenge:completionHandler:")))
    }

    func testStoppingIsNotAProblem() {
        XCTAssertTrue(PageProblem.isStop(NSError(domain: NSURLErrorDomain, code: NSURLErrorCancelled)))
        XCTAssertTrue(PageProblem.isStop(NSError(domain: "WebKitErrorDomain", code: 102)))
        XCTAssertFalse(PageProblem.isStop(NSError(domain: NSURLErrorDomain, code: NSURLErrorTimedOut)))
    }

    func testOnlyAnUnknownSiteOffersASearch() {
        XCTAssertTrue(problem(NSURLErrorCannotFindHost).offersSearch)
        XCTAssertFalse(problem(NSURLErrorTimedOut).offersSearch)
    }

    func testSearchIsOfferedOnlyForWhatWasTyped() {
        let tab = TabList(browser: Support.browser()).selected
        let unknown = NSError(domain: NSURLErrorDomain, code: NSURLErrorCannotFindHost)
        tab.typed = "nothing.invalid"
        tab.problem = PageProblem(unknown, url: URL(string: "https://nothing.invalid/"))
        XCTAssertEqual(tab.searchOffer, "nothing.invalid")
        // A link on a page led there, not what was typed.
        tab.problem = PageProblem(unknown, url: URL(string: "https://other.invalid/"))
        XCTAssertNil(tab.searchOffer)
    }
}
