import Foundation

/// Whether the Mac encrypts its site-name lookups.
public enum LookupResult: Equatable {
    case encrypted, notEncrypted, unknown

    /// Anything short of a clear answer is `unknown`, so the app never claims more than it saw.
    public init(domainProtocol: URLSessionTaskMetrics.DomainResolutionProtocol?, failed: Bool) {
        guard !failed, let domainProtocol else {
            self = .unknown
            return
        }
        switch domainProtocol {
        case .https, .tls: self = .encrypted
        case .udp, .tcp: self = .notEncrypted
        default: self = .unknown
        }
    }

    public var text: String {
        switch self {
        case .encrypted: "Encrypted"
        case .notEncrypted: "Not encrypted"
        case .unknown: "Couldn't check"
        }
    }
}

/// Opens one address and looks at how the Mac looked up its name.
public enum LookupCheck {
    public static func run() async -> LookupResult {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForResource = 15
        return await withCheckedContinuation { continuation in
            let watcher = Watcher { continuation.resume(returning: $0) }
            let session = URLSession(configuration: configuration, delegate: watcher, delegateQueue: nil)
            session.dataTask(with: URL(string: "https://on.quad9.net/")!).resume()
            session.finishTasksAndInvalidate()
        }
    }

    /// The session reports the lookup first, then that the task is over. Both arrive on its one queue.
    private final class Watcher: NSObject, URLSessionDataDelegate, @unchecked Sendable {
        private var domainProtocol: URLSessionTaskMetrics.DomainResolutionProtocol?
        private let finish: (LookupResult) -> Void

        init(finish: @escaping (LookupResult) -> Void) { self.finish = finish }

        func urlSession(
            _ session: URLSession, task: URLSessionTask, didFinishCollecting metrics: URLSessionTaskMetrics
        ) {
            domainProtocol = metrics.transactionMetrics.last?.domainResolutionProtocol
        }

        func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: (any Error)?) {
            finish(LookupResult(domainProtocol: domainProtocol, failed: error != nil))
        }
    }
}
