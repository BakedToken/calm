import Foundation

/// Why a page didn't open, in plain words.
struct PageProblem: Equatable {
    let title: String
    let detail: String
    let failedURL: URL?
    /// Only worth offering when the address led nowhere.
    var offersSearch = false

    init(title: String, detail: String, url: URL?) {
        self.title = title
        self.detail = detail
        failedURL = url
    }

    init(_ error: any Error, url: URL?) {
        let error = error as NSError
        let site = url?.host() ?? "this site"
        failedURL = url
        switch (error.domain, error.code) {
        case (NSURLErrorDomain, NSURLErrorCannotFindHost), (NSURLErrorDomain, NSURLErrorDNSLookupFailed):
            title = "Calm can't find \(site)"
            detail = "Check the address for typing mistakes."
            offersSearch = true
        case (NSURLErrorDomain, NSURLErrorNotConnectedToInternet):
            title = "You're not connected to the internet"
            detail = "Connect to Wi-Fi or a cable, then try again."
        case (NSURLErrorDomain, NSURLErrorTimedOut):
            title = "\(site) took too long to answer"
            detail = "The site may be busy or down."
        case (NSURLErrorDomain, NSURLErrorServerCertificateHasBadDate),
            (NSURLErrorDomain, NSURLErrorServerCertificateUntrusted),
            (NSURLErrorDomain, NSURLErrorServerCertificateHasUnknownRoot),
            (NSURLErrorDomain, NSURLErrorServerCertificateNotYetValid):
            title = "Calm can't be sure this is really \(site)"
            detail = "Its security certificate isn't valid, so Calm didn't open it."
        default:
            title = "This page didn't open"
            detail = error.localizedDescription
        }
    }

    static func crashed(_ url: URL?) -> PageProblem {
        PageProblem(title: "This page stopped working", detail: "Something went wrong while showing it.", url: url)
    }

    /// Pressing stop, or a link turning into a download, isn't something to report.
    static func isStop(_ error: any Error) -> Bool {
        let error = error as NSError
        return (error.domain == NSURLErrorDomain && error.code == NSURLErrorCancelled)
            || (error.domain == "WebKitErrorDomain" && error.code == 102)
    }
}
